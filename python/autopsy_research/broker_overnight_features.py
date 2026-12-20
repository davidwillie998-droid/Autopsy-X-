"""Build leakage-safe overnight features from validated broker tick history.

Quote-derived activity and volatility are explicitly labelled as proxies.
Closing order imbalance is emitted only when genuine buy/sell volume is
present in the source. This module is offline research infrastructure.
"""
from __future__ import annotations

import numpy as np
import pandas as pd

from .broker_tick_contract import validate_broker_tick_data
from .scheduled_event_calendar import build_scheduled_event_features


def build_broker_overnight_sessions(
    ticks: pd.DataFrame,
    outcomes: pd.DataFrame,
    *,
    lookback_minutes: int = 30,
    expected_broker: str | None = None,
    expected_server: str | None = None,
    expected_symbol: str | None = None,
    expected_asset_class: str | None = None,
    calendar_events: pd.DataFrame | None = None,
    symbol_currencies: dict[str, tuple[str, ...] | list[str]] | None = None,
    calendar_coverage_start_utc: str | pd.Timestamp | None = None,
    calendar_coverage_end_utc: str | pd.Timestamp | None = None,
    calendar_retrieved_at_utc: str | pd.Timestamp | None = None,
    calendar_horizon_hours: int = 24,
) -> pd.DataFrame:
    """Join realized overnight outcomes to features observable by each entry.

    outcomes must contain entry_timestamp_utc and net_return. Each feature
    window is [entry-lookback, entry], with no post-entry tick. The latest
    included tick becomes feature_available_at_utc and must be no later
    than entry. If buy_volume and sell_volume are both present, closing
    imbalance is computed from those trade-side quantities only. Quote count
    is reported as quote_activity_per_minute, never as market depth.
    """
    if not isinstance(lookback_minutes, int) or lookback_minutes < 1:
        raise ValueError("lookback_minutes must be a positive integer")
    required_outcomes = {"entry_timestamp_utc", "net_return"}
    missing = required_outcomes.difference(outcomes.columns)
    if missing:
        raise ValueError(f"missing outcome columns: {sorted(missing)}")

    frame = validate_broker_tick_data(
        ticks,
        expected_broker=expected_broker,
        expected_server=expected_server,
        expected_symbol=expected_symbol,
        expected_asset_class=expected_asset_class,
    )
    data = outcomes.loc[:, ["entry_timestamp_utc", "net_return"]].copy()
    parsed_entries = []
    for value in data["entry_timestamp_utc"]:
        stamp = pd.Timestamp(value)
        if pd.isna(stamp) or stamp.tzinfo is None:
            raise ValueError("outcome entry timestamps must be timezone-aware")
        parsed_entries.append(stamp)
    data["entry_timestamp_utc"] = pd.to_datetime(parsed_entries, utc=True)
    data["net_return"] = pd.to_numeric(data["net_return"], errors="coerce")
    if not np.isfinite(data["net_return"].to_numpy(dtype=float)).all():
        raise ValueError("outcome net_return values must be finite")
    if (data["net_return"] <= -1.0).any():
        raise ValueError("outcome net_return must be greater than -100%")
    if data["entry_timestamp_utc"].duplicated().any():
        raise ValueError("outcome entry timestamps must be unique")
    data = data.sort_values("entry_timestamp_utc", kind="stable").reset_index(drop=True)

    has_trade_side_volume = {"buy_volume", "sell_volume"}.issubset(ticks.columns)
    if has_trade_side_volume:
        volume = ticks.loc[:, ["timestamp", "buy_volume", "sell_volume"]].copy()
        parsed_volume_times = []
        for value in volume["timestamp"]:
            stamp = pd.Timestamp(value)
            if pd.isna(stamp) or stamp.tzinfo is None:
                raise ValueError("trade-side volume timestamps must be timezone-aware")
            parsed_volume_times.append(stamp)
        volume["timestamp_utc"] = pd.to_datetime(parsed_volume_times, utc=True)
        for column in ("buy_volume", "sell_volume"):
            volume[column] = pd.to_numeric(volume[column], errors="coerce")
        if not np.isfinite(volume[["buy_volume", "sell_volume"]].to_numpy(dtype=float)).all():
            raise ValueError("trade-side volumes must be finite")
        if (volume[["buy_volume", "sell_volume"]] < 0).any().any():
            raise ValueError("trade-side volumes must be non-negative")
        frame = frame.merge(
            volume[["timestamp_utc", "buy_volume", "sell_volume"]],
            on="timestamp_utc",
            how="left",
            validate="one_to_one",
        )

    symbol = str(frame["symbol"].iloc[0])
    rows = []
    for _, outcome in data.iterrows():
        entry = outcome["entry_timestamp_utc"]
        start = entry - pd.Timedelta(minutes=lookback_minutes)
        window = frame.loc[
            (frame["timestamp_utc"] >= start) &
            (frame["timestamp_utc"] <= entry)
        ].copy()
        if window.empty:
            continue
        mid = (window["bid"].to_numpy(dtype=float) +
               window["ask"].to_numpy(dtype=float)) / 2.0
        spread_points = (
            (window["ask"].to_numpy(dtype=float) -
             window["bid"].to_numpy(dtype=float)) /
            window["point_size"].to_numpy(dtype=float)
        )
        returns = pd.Series(mid).pct_change().dropna().to_numpy(dtype=float)
        elapsed_minutes = max(
            (window["timestamp_utc"].iloc[-1] -
             window["timestamp_utc"].iloc[0]).total_seconds() / 60.0,
            1.0 / 60.0,
        )
        row = {
            "session_id": f"{symbol}:{entry.isoformat()}",
            "symbol": symbol,
            "entry_timestamp_utc": entry,
            "feature_available_at_utc": window["timestamp_utc"].iloc[-1],
            "net_return": float(outcome["net_return"]),
            "mean_spread_points": float(np.mean(spread_points)),
            "median_spread_points": float(np.median(spread_points)),
            "spread_p95_points": float(np.quantile(spread_points, 0.95)),
            "quote_activity_per_minute": float(len(window) / elapsed_minutes),
            "mid_return_volatility": (
                float(np.std(returns, ddof=1)) if len(returns) > 1 else 0.0
            ),
            "mid_range_points": float(
                (np.max(mid) - np.min(mid)) /
                float(window["point_size"].iloc[-1])
            ),
            "tick_observations": int(len(window)),
        }
        if has_trade_side_volume:
            buy = float(window["buy_volume"].sum())
            sell = float(window["sell_volume"].sum())
            total = buy + sell
            if total > 0.0:
                row["closing_imbalance"] = (buy - sell) / total
        rows.append(row)

    result = pd.DataFrame(rows)
    if result.empty:
        return result
    calendar_arguments = (
        symbol_currencies,
        calendar_coverage_start_utc,
        calendar_coverage_end_utc,
        calendar_retrieved_at_utc,
    )
    if calendar_events is None:
        if any(value is not None for value in calendar_arguments):
            raise ValueError("calendar metadata cannot be supplied without calendar_events")
    else:
        if any(value is None for value in calendar_arguments):
            raise ValueError("calendar_events requires explicit currency mapping and coverage metadata")
        event_features = build_scheduled_event_features(
            result,
            calendar_events,
            symbol_currencies=symbol_currencies,
            coverage_start_utc=calendar_coverage_start_utc,
            coverage_end_utc=calendar_coverage_end_utc,
            retrieved_at_utc=calendar_retrieved_at_utc,
            horizon_hours=calendar_horizon_hours,
        )
        result = result.merge(
            event_features,
            on=["symbol", "entry_timestamp_utc"],
            how="left",
            validate="one_to_one",
        )
    if (result["feature_available_at_utc"] >
            result["entry_timestamp_utc"]).any():
        raise AssertionError("feature builder included post-entry observations")
    return result.reset_index(drop=True)
