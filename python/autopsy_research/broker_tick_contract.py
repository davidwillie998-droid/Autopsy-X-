"""Broker tick provenance and quality contract for offline research datasets.

This module validates data identity, executable quotes and explicitly-unitized
cost metadata. It does not infer missing costs or create trading signals.
"""
from __future__ import annotations

import numpy as np
import pandas as pd


IDENTITY_COLUMNS = ("broker", "server", "symbol", "asset_class")
COST_COLUMNS = (
    "point_size",
    "commission_per_lot_round_turn_account_ccy",
    "swap_long_per_lot_per_rollover_account_ccy",
    "swap_short_per_lot_per_rollover_account_ccy",
    "slippage_points_round_turn",
)
REQUIRED_COLUMNS = {
    "timestamp", "bid", "ask", *IDENTITY_COLUMNS, *COST_COLUMNS,
}


def validate_broker_tick_data(
    ticks: pd.DataFrame,
    *,
    expected_broker: str | None = None,
    expected_server: str | None = None,
    expected_symbol: str | None = None,
    expected_asset_class: str | None = None,
) -> pd.DataFrame:
    """Validate one broker/symbol tick series and add normalized UTC timestamps.

    The input timestamp must preserve its original timezone or UTC offset.
    Cost metadata is required, finite and constant within the supplied
    instrument dataset. Swap values may be negative; commission and slippage
    must be non-negative. Values are not converted between account currencies.
    """
    missing = REQUIRED_COLUMNS.difference(ticks.columns)
    if missing:
        raise ValueError(f"missing broker tick columns: {sorted(missing)}")
    frame = ticks.loc[:, sorted(REQUIRED_COLUMNS)].copy()

    for column in IDENTITY_COLUMNS:
        values = frame[column]
        if values.isna().any() or (values.astype(str).str.strip() == "").any():
            raise ValueError(f"{column} must be present on every row")
        if values.nunique(dropna=False) != 1:
            raise ValueError(f"{column} must identify one dataset")
    expected = {
        "broker": expected_broker,
        "server": expected_server,
        "symbol": expected_symbol,
        "asset_class": expected_asset_class,
    }
    for column, value in expected.items():
        if value is not None and str(frame[column].iloc[0]) != value:
            raise ValueError(f"{column} does not match expected dataset identity")

    parsed = []
    for value in frame["timestamp"]:
        try:
            stamp = pd.Timestamp(value)
        except (TypeError, ValueError):
            raise ValueError("timestamps contain invalid values") from None
        if pd.isna(stamp) or stamp.tzinfo is None:
            raise ValueError("timestamps must be valid and timezone-aware")
        parsed.append(stamp)
    frame["timestamp_utc"] = pd.to_datetime(parsed, utc=True)

    for column in ("bid", "ask", *COST_COLUMNS):
        frame[column] = pd.to_numeric(frame[column], errors="coerce")
    numeric = frame[["bid", "ask", *COST_COLUMNS]].to_numpy(dtype=float)
    if not np.isfinite(numeric).all():
        raise ValueError("quotes and cost metadata must be finite")
    if (frame["bid"] <= 0).any() or (frame["ask"] < frame["bid"]).any():
        raise ValueError("quotes must have positive bid and ask >= bid")
    if (frame["point_size"] <= 0).any():
        raise ValueError("point_size must be positive")
    for column in (
        "commission_per_lot_round_turn_account_ccy",
        "slippage_points_round_turn",
    ):
        if (frame[column] < 0).any():
            raise ValueError(f"{column} must be non-negative")
    for column in COST_COLUMNS:
        if frame[column].nunique(dropna=False) != 1:
            raise ValueError(f"{column} must be constant within one dataset")

    frame = frame.sort_values("timestamp_utc", kind="stable").reset_index(drop=True)
    if frame["timestamp_utc"].duplicated().any():
        raise ValueError("duplicate normalized UTC timestamps are ambiguous")
    return frame


def tick_quality_report(
    validated_ticks: pd.DataFrame,
    *,
    gap_threshold_seconds: float,
) -> dict[str, int | float]:
    """Describe sampling gaps without fabricating or forward-filling quotes."""
    if not np.isfinite(gap_threshold_seconds) or gap_threshold_seconds <= 0:
        raise ValueError("gap_threshold_seconds must be finite and positive")
    if "timestamp_utc" not in validated_ticks.columns:
        raise ValueError("validated UTC timestamps are required")
    timestamps = pd.to_datetime(validated_ticks["timestamp_utc"], utc=True)
    if timestamps.isna().any() or timestamps.duplicated().any():
        raise ValueError("UTC timestamps must be valid and unique")
    gaps = timestamps.sort_values().diff().dt.total_seconds().dropna()
    return {
        "tick_count": int(len(timestamps)),
        "gap_count": int((gaps > gap_threshold_seconds).sum()),
        "max_interquote_gap_seconds": float(gaps.max()) if len(gaps) else 0.0,
        "gap_threshold_seconds": float(gap_threshold_seconds),
    }
