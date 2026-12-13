"""Python reference implementation of the AUTOPSY X MQL5 ONNX feature schema.

Rows must be ordered newest CLOSED bar first, matching MQL5 CopyRates(..., 1, 4).
The current forming bar must never be passed to this function.
"""
from __future__ import annotations

from collections.abc import Mapping, Sequence

import numpy as np

FEATURE_SCHEMA_VERSION = "AX-OHLC3-5OUT-v1"
FEATURE_NAMES = tuple(
    f"{bar}_{field}"
    for bar in ("bar_1", "bar_2", "bar_3")
    for field in ("open", "high", "low", "close")
)
INPUT_SHAPE = (1, 12)
OUTPUT_SHAPE = (1, 5)
OUTPUT_NAMES = (
    "direction_up_probability",
    "trending_regime_probability",
    "continuation_probability",
    "reversal_probability",
    "execution_difficulty_probability",
)


def build_onnx_features(
    closed_bars_newest_first: Sequence[Mapping[str, float]],
) -> np.ndarray:
    """Return the exact float32 [1,12] serving tensor used by MQL5.

    Four closed bars are required. The newest three supply OHLC values;
    each is divided by the immediately older bar's close and shifted by -1.
    The fourth, oldest bar is used only as the denominator for bar_3.
    """
    if len(closed_bars_newest_first) != 4:
        raise ValueError("exactly four closed bars, newest first, are required")

    result: list[float] = []
    fields = ("open", "high", "low", "close")
    for index in range(3):
        current = closed_bars_newest_first[index]
        older = closed_bars_newest_first[index + 1]
        try:
            denominator = float(older["close"])
            values = [float(current[field]) for field in fields]
        except (KeyError, TypeError, ValueError) as exc:
            raise ValueError("each bar must contain numeric open/high/low/close") from exc

        if not np.isfinite(denominator) or denominator <= 0.0:
            raise ValueError("older-bar close must be finite and positive")
        if not np.isfinite(values).all() or any(value <= 0.0 for value in values):
            raise ValueError("OHLC values must be finite and positive")

        for value in values:
            normalized = value / denominator - 1.0
            if not np.isfinite(normalized) or abs(normalized) > 100.0:
                raise ValueError("normalised feature is outside the serving range")
            result.append(normalized)

    tensor = np.asarray(result, dtype=np.float32).reshape(INPUT_SHAPE)
    if tensor.shape != INPUT_SHAPE or not np.isfinite(tensor).all():
        raise ValueError("feature tensor failed shape or finite-value validation")
    return tensor
