"""Reference implementation of the AUTOPSY X ONNX serving feature schema.

Input bars must be four completed OHLC bars ordered newest first. The return
value is a NumPy float32 tensor with shape (1, 12), matching MQL5 exactly.
"""
from __future__ import annotations

from collections.abc import Mapping, Sequence

import numpy as np

SCHEMA_VERSION = "AX-OHLC3-DUALDIR6-v2"
FEATURE_NAMES = tuple(
    f"bar_{bar}_{field}"
    for bar in (1, 2, 3)
    for field in ("open", "high", "low", "close")
)
OHLC_FIELDS = ("open", "high", "low", "close")


def build_features(bars: Sequence[Mapping[str, float]]) -> np.ndarray:
    """Build the [1, 12] float32 tensor from four closed bars, newest first.

    For each of the three newest bars, append O/H/L/C divided by the next
    older bar's close, minus one. The fourth bar supplies the final divisor.
    """
    if len(bars) != 4:
        raise ValueError("exactly four completed bars are required")

    values: list[float] = []
    for index, bar in enumerate(bars):
        if not isinstance(bar, Mapping):
            raise TypeError(f"bar {index} must be a mapping")
        for field in OHLC_FIELDS:
            if field not in bar:
                raise ValueError(f"bar {index} is missing {field}")
            value = float(bar[field])
            if not np.isfinite(value) or value <= 0.0:
                raise ValueError(f"bar {index} {field} must be finite and positive")
        if float(bar["high"]) < max(float(bar["open"]), float(bar["close"]), float(bar["low"])):
            raise ValueError(f"bar {index} high is inconsistent")
        if float(bar["low"]) > min(float(bar["open"]), float(bar["close"]), float(bar["high"])):
            raise ValueError(f"bar {index} low is inconsistent")

    for index in range(3):
        denominator = float(bars[index + 1]["close"])
        if not np.isfinite(denominator) or denominator <= 0.0:
            raise ValueError(f"bar {index + 1} close must be finite and positive")
        for field in OHLC_FIELDS:
            normalized = float(bars[index][field]) / denominator - 1.0
            if not np.isfinite(normalized) or abs(normalized) > 100.0:
                raise ValueError("normalised feature is non-finite or out of range")
            values.append(normalized)

    tensor = np.asarray(values, dtype=np.float32).reshape(1, 12)
    if not np.isfinite(tensor).all():
        raise ValueError("float32 feature conversion produced a non-finite value")
    return tensor
