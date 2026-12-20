"""Train and export the supervised AUTOPSY X dual-horizon direction model.

Input CSV is one symbol/timeframe, chronological oldest first, with columns:
timestamp,open,high,low,close,atr,round_trip_cost

The exporter writes a single-input [1,12], single-output [1,2] float32 ONNX
graph. Outputs are sigmoid scores for up direction at 10 and 20 bars. They
are model scores, not calibrated probabilities or trade permissions.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
from dataclasses import dataclass
from pathlib import Path

import numpy as np

from .onnx_features import SCHEMA_VERSION, build_features
from .onnx_labels import HORIZONS, LABEL_SCHEMA_VERSION, build_direction_targets

REQUIRED_COLUMNS = ("timestamp", "open", "high", "low", "close", "atr", "round_trip_cost")
MINIMUM_CLASS_SAMPLES = 25


@dataclass(frozen=True)
class LogisticModel:
    weights: np.ndarray
    bias: float
    mean: np.ndarray
    scale: np.ndarray
    train_rows: int


@dataclass(frozen=True)
class TrainingResult:
    models: tuple[LogisticModel, ...]
    metrics: tuple[dict, ...]
    train_end_timestamp: str
    validation_start_timestamp: str
    input_sha256: str


def _sigmoid(values: np.ndarray) -> np.ndarray:
    clipped = np.clip(values, -40.0, 40.0)
    return 1.0 / (1.0 + np.exp(-clipped))


def _load_csv(path: Path) -> dict[str, np.ndarray]:
    with path.open("r", newline="", encoding="utf-8-sig") as handle:
        reader = csv.DictReader(handle)
        if reader.fieldnames is None or not set(REQUIRED_COLUMNS).issubset(reader.fieldnames):
            raise ValueError(f"CSV must contain columns: {', '.join(REQUIRED_COLUMNS)}")
        rows = list(reader)
    if len(rows) < 100:
        raise ValueError("at least 100 chronological bars are required")
    timestamps = [row["timestamp"].strip() for row in rows]
    if any(not value for value in timestamps) or timestamps != sorted(timestamps):
        raise ValueError("timestamps must be non-empty and strictly chronological")
    if len(set(timestamps)) != len(timestamps):
        raise ValueError("duplicate timestamps are not allowed")
    values = {}
    for name in REQUIRED_COLUMNS[1:]:
        try:
            values[name] = np.asarray([float(row[name]) for row in rows], dtype=np.float64)
        except (TypeError, ValueError) as exc:
            raise ValueError(f"column {name} contains a non-numeric value") from exc
        if not np.isfinite(values[name]).all():
            raise ValueError(f"column {name} contains non-finite values")
    for name in ("open", "high", "low", "close"):
        if np.any(values[name] <= 0.0):
            raise ValueError(f"column {name} must contain positive prices")
    if np.any(values["atr"] < 0.0) or np.any(values["round_trip_cost"] < 0.0):
        raise ValueError("ATR and round_trip_cost must be non-negative")
    return {"timestamp": np.asarray(timestamps), **values}


def _make_dataset(data: dict[str, np.ndarray], min_move_atr: float) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    closes = data["close"]
    targets = build_direction_targets(
        closes, data["atr"], data["round_trip_cost"],
        horizons=HORIZONS, min_move_atr=min_move_atr,
    )
    features = []
    indices = []
    for index in range(3, len(closes)):
        # Current origin bar and its three older completed bars, newest first.
        bars = [
            {field: float(data[field][index - offset])
             for field in ("open", "high", "low", "close")}
            for offset in range(4)
        ]
        features.append(build_features(bars)[0])
        indices.append(index)
    idx = np.asarray(indices, dtype=np.int64)
    x = np.asarray(features, dtype=np.float32)
    y = targets.direction_up[idx]
    mask = targets.valid_mask[idx]
    return x, y, mask, idx


def _fit_logistic(x: np.ndarray, y: np.ndarray, *, epochs: int, learning_rate: float, l2: float) -> LogisticModel:
    if x.ndim != 2 or x.shape[1] != 12 or y.ndim != 1 or len(x) != len(y):
        raise ValueError("invalid logistic training arrays")
    mean = x.mean(axis=0, dtype=np.float64)
    scale = x.std(axis=0, dtype=np.float64)
    scale = np.where(scale < 1e-8, 1.0, scale)
    z = (x.astype(np.float64) - mean) / scale
    weights = np.zeros(12, dtype=np.float64)
    bias = 0.0
    for _ in range(epochs):
        probabilities = _sigmoid(z @ weights + bias)
        error = probabilities - y
        weights -= learning_rate * ((z.T @ error) / len(y) + l2 * weights)
        bias -= learning_rate * float(error.mean())
    raw_weights = weights / scale
    raw_bias = bias - float(mean @ raw_weights)
    return LogisticModel(raw_weights.astype(np.float32), float(raw_bias), mean, scale, len(y))


def _binary_metrics(y: np.ndarray, scores: np.ndarray) -> dict:
    eps = 1e-7
    clipped = np.clip(scores, eps, 1.0 - eps)
    predicted = scores >= 0.5
    return {
        "rows": int(len(y)),
        "accuracy_at_0_5": float(np.mean(predicted == y)),
        "brier_score": float(np.mean((scores - y) ** 2)),
        "log_loss": float(-np.mean(y * np.log(clipped) + (1 - y) * np.log(1 - clipped))),
        "positive_rate": float(np.mean(y)),
    }


def train_from_csv(
    path: str | Path,
    *,
    train_fraction: float = 0.70,
    embargo_bars: int = 20,
    min_move_atr: float = 0.25,
    epochs: int = 3000,
    learning_rate: float = 0.05,
    l2: float = 1e-3,
    minimum_class_samples: int = MINIMUM_CLASS_SAMPLES,
) -> TrainingResult:
    source = Path(path)
    data = _load_csv(source)
    x, labels, masks, indices = _make_dataset(data, min_move_atr)
    if not 0.5 <= train_fraction <= 0.9 or embargo_bars < max(HORIZONS):
        raise ValueError("train_fraction must be 0.5..0.9 and embargo must be at least 20 bars")
    if epochs <= 0 or learning_rate <= 0.0 or l2 < 0.0:
        raise ValueError("invalid optimiser settings")
    split = int(len(x) * train_fraction)
    train_end = split - embargo_bars
    validation_start = split
    if train_end <= 0 or validation_start >= len(x):
        raise ValueError("insufficient rows after chronological split and embargo")

    models = []
    metrics = []
    for column, horizon in enumerate(HORIZONS):
        train_mask = masks[:train_end, column]
        valid_mask = masks[validation_start:, column]
        train_y_all = labels[:train_end, column]
        valid_y_all = labels[validation_start:, column]
        train_x = x[:train_end][train_mask]
        train_y = train_y_all[train_mask].astype(np.float64)
        valid_x = x[validation_start:][valid_mask]
        valid_y = valid_y_all[valid_mask].astype(np.float64)
        if len(train_y) == 0 or len(valid_y) == 0:
            raise ValueError(f"horizon {horizon}: no usable train or validation labels")
        for class_value in (0.0, 1.0):
            if int(np.sum(train_y == class_value)) < minimum_class_samples:
                raise ValueError(f"horizon {horizon}: insufficient training samples for class {int(class_value)}")
            if int(np.sum(valid_y == class_value)) < minimum_class_samples:
                raise ValueError(f"horizon {horizon}: insufficient validation samples for class {int(class_value)}")
        model = _fit_logistic(train_x, train_y, epochs=epochs, learning_rate=learning_rate, l2=l2)
        scores = _sigmoid(valid_x.astype(np.float64) @ model.weights.astype(np.float64) + model.bias)
        models.append(model)
        metrics.append({"horizon_bars": horizon, **_binary_metrics(valid_y, scores)})
    digest = hashlib.sha256(source.read_bytes()).hexdigest()
    return TrainingResult(
        tuple(models), tuple(metrics),
        str(data["timestamp"][indices[train_end - 1]]),
        str(data["timestamp"][indices[validation_start]]),
        digest,
    )


def export_onnx(result: TrainingResult, output_path: str | Path) -> Path:
    try:
        import onnx
        from onnx import TensorProto, helper, numpy_helper
    except ImportError as exc:
        raise RuntimeError("ONNX export requires the 'onnx' package: pip install onnx") from exc

    weights = np.column_stack([model.weights for model in result.models]).astype(np.float32)
    bias = np.asarray([model.bias for model in result.models], dtype=np.float32)
    graph = helper.make_graph(
        nodes=[
            helper.make_node("Gemm", ["features", "weights", "bias"], ["logits"], transB=0),
            helper.make_node("Sigmoid", ["logits"], ["direction_scores"]),
        ],
        name="AutopsyXDualHorizonDirection",
        inputs=[helper.make_tensor_value_info("features", TensorProto.FLOAT, [1, 12])],
        outputs=[helper.make_tensor_value_info("direction_scores", TensorProto.FLOAT, [1, 2])],
        initializer=[
            numpy_helper.from_array(weights, name="weights"),
            numpy_helper.from_array(bias, name="bias"),
        ],
    )
    model = helper.make_model(graph, opset_imports=[helper.make_opsetid("", 13)])
    model.ir_version = min(model.ir_version, 9)
    metadata = {
        "feature_schema": SCHEMA_VERSION,
        "label_schema": LABEL_SCHEMA_VERSION,
        "horizons": json.dumps(HORIZONS),
        "input_sha256": result.input_sha256,
        "train_end_timestamp": result.train_end_timestamp,
        "validation_start_timestamp": result.validation_start_timestamp,
        "validation_metrics": json.dumps(result.metrics, sort_keys=True),
        "output_semantics": "uncalibrated sigmoid direction scores; order 10-bar,20-bar",
    }
    for key, value in metadata.items():
        prop = model.metadata_props.add()
        prop.key, prop.value = key, str(value)
    onnx.checker.check_model(model)
    destination = Path(output_path)
    destination.parent.mkdir(parents=True, exist_ok=True)
    onnx.save(model, destination)
    return destination


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("csv", type=Path, help="single-symbol/timeframe chronological OHLC dataset")
    parser.add_argument("--output", type=Path, default=Path("artifacts/autopsy_x_shadow.onnx"))
    parser.add_argument("--train-fraction", type=float, default=0.70)
    parser.add_argument("--embargo-bars", type=int, default=20)
    parser.add_argument("--min-move-atr", type=float, default=0.25)
    parser.add_argument("--minimum-class-samples", type=int, default=MINIMUM_CLASS_SAMPLES)
    args = parser.parse_args()
    result = train_from_csv(
        args.csv, train_fraction=args.train_fraction,
        embargo_bars=args.embargo_bars, min_move_atr=args.min_move_atr,
        minimum_class_samples=args.minimum_class_samples,
    )
    model_path = export_onnx(result, args.output)
    print(json.dumps({
        "model_path": str(model_path),
        "feature_schema": SCHEMA_VERSION,
        "label_schema": LABEL_SCHEMA_VERSION,
        "validation_metrics": result.metrics,
        "input_sha256": result.input_sha256,
        "train_end_timestamp": result.train_end_timestamp,
        "validation_start_timestamp": result.validation_start_timestamp,
        "model_scores_are_calibrated": False,
    }, indent=2))


if __name__ == "__main__":
    main()
