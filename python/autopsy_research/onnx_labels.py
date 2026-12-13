"""Leakage-aware direction targets for the AUTOPSY X ONNX research pipeline.

Bars are chronological (oldest first). Features at index t may only use
information available at t. Labels use the close h bars later and are
masked when the move does not clear both a volatility and transaction-cost
deadband. These labels are research targets, not trading instructions.
"""
from __future__ import annotations

from dataclasses import dataclass

import numpy as np

HORIZONS = (10, 20)
LABEL_SCHEMA_VERSION = "AX-DIRECTION-MASKED-10-20-v1"


@dataclass(frozen=True)
class DirectionTargets:
    """Aligned targets and masks for each forward horizon."""

    direction_up: np.ndarray
    valid_mask: np.ndarray
    horizons: tuple[int, ...]
    schema_version: str = LABEL_SCHEMA_VERSION


def build_direction_targets(
    closes,
    atr,
    round_trip_cost,
    *,
    horizons: tuple[int, ...] = HORIZONS,
    min_move_atr: float = 0.25,
    cost_multiple: float = 1.0,
) -> DirectionTargets:
    """Build binary up/down labels with a neutral-zone loss mask.

    closes and atr are chronological arrays. round_trip_cost is either
    a non-negative scalar or a same-length array in price units. At origin t,
    threshold = max(min_move_atr * ATR[t], cost_multiple * cost[t]).
    A future return above threshold is labelled up (1), below its negative
    is labelled down (0). Returns inside the band are masked from direction
    loss. The last max(horizons) rows are masked because their future close
    does not exist.
    """
    close = np.asarray(closes, dtype=np.float64)
    volatility = np.asarray(atr, dtype=np.float64)
    if close.ndim != 1 or volatility.ndim != 1 or close.size != volatility.size:
        raise ValueError("closes and atr must be one-dimensional arrays of equal length")
    if close.size == 0 or not np.isfinite(close).all() or np.any(close <= 0.0):
        raise ValueError("closes must be finite positive prices")
    if not np.isfinite(volatility).all() or np.any(volatility < 0.0):
        raise ValueError("ATR must be finite and non-negative")

    costs = np.asarray(round_trip_cost, dtype=np.float64)
    if costs.ndim == 0:
        costs = np.full(close.shape, float(costs), dtype=np.float64)
    if costs.ndim != 1 or costs.size != close.size:
        raise ValueError("round_trip_cost must be scalar or match closes length")
    if not np.isfinite(costs).all() or np.any(costs < 0.0):
        raise ValueError("round-trip costs must be finite and non-negative")

    if not horizons or any(not isinstance(h, int) or h <= 0 for h in horizons):
        raise ValueError("horizons must contain positive integers")
    if len(set(horizons)) != len(horizons):
        raise ValueError("horizons must be unique")
    if not np.isfinite(min_move_atr) or min_move_atr < 0.0:
        raise ValueError("min_move_atr must be finite and non-negative")
    if not np.isfinite(cost_multiple) or cost_multiple < 0.0:
        raise ValueError("cost_multiple must be finite and non-negative")

    rows = close.size
    labels = np.zeros((rows, len(horizons)), dtype=np.float32)
    masks = np.zeros((rows, len(horizons)), dtype=np.bool_)
    for column, horizon in enumerate(horizons):
        stop = rows - horizon
        if stop <= 0:
            continue
        forward_return = close[horizon:] - close[:-horizon]
        threshold = np.maximum(
            min_move_atr * volatility[:-horizon],
            cost_multiple * costs[:-horizon],
        )
        up = forward_return > threshold
        down = forward_return < -threshold
        labels[:stop, column] = up.astype(np.float32)
        masks[:stop, column] = up | down

    return DirectionTargets(labels, masks, tuple(horizons))
