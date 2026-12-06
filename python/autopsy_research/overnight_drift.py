"""Offline research tools for fixed-window and conditional overnight drift.

Engineering research code only. It is deliberately not imported by MQL5 and
cannot submit orders. Input timestamps must be timezone-aware. Returns use
executable bid/ask sides for a long trade; fees and slippage are explicit
price-equivalent costs supplied by the researcher.
"""
from __future__ import annotations

from dataclasses import dataclass
from datetime import time
from zoneinfo import ZoneInfo

import numpy as np
import pandas as pd


@dataclass(frozen=True)
class OvernightWindow:
    entry: time = time(17, 5)
    exit: time = time(3, 0)
    timezone: str = "America/Chicago"
    max_entry_delay_minutes: int = 5
    max_exit_staleness_minutes: int = 5

    def __post_init__(self) -> None:
        if self.entry == self.exit:
            raise ValueError("entry and exit times must differ")
        if self.max_entry_delay_minutes < 0 or self.max_exit_staleness_minutes < 0:
            raise ValueError("quote-age tolerances cannot be negative")
        ZoneInfo(self.timezone)


def _validated_quotes(quotes: pd.DataFrame) -> pd.DataFrame:
    required = {"timestamp", "bid", "ask"}
    missing = required.difference(quotes.columns)
    if missing:
        raise ValueError(f"missing quote columns: {sorted(missing)}")
    frame = quotes.loc[:, ["timestamp", "bid", "ask"]].copy()
    parsed = []
    for value in frame["timestamp"]:
        try:
            stamp = pd.Timestamp(value)
        except (TypeError, ValueError):
            raise ValueError("timestamps contain invalid values") from None
        if pd.isna(stamp):
            raise ValueError("timestamps contain invalid values")
        if stamp.tzinfo is None:
            raise ValueError("timestamps must include a timezone or UTC offset")
        parsed.append(stamp)
    frame["timestamp"] = pd.to_datetime(parsed, utc=True)
    frame["bid"] = pd.to_numeric(frame["bid"], errors="coerce")
    frame["ask"] = pd.to_numeric(frame["ask"], errors="coerce")
    if not np.isfinite(frame[["bid", "ask"]].to_numpy(dtype=float)).all():
        raise ValueError("bid/ask contain non-finite values")
    if (frame["bid"] <= 0).any() or (frame["ask"] < frame["bid"]).any():
        raise ValueError("quotes must have positive bid and ask >= bid")
    frame = frame.sort_values("timestamp", kind="stable").reset_index(drop=True)
    if frame["timestamp"].duplicated().any():
        raise ValueError("duplicate quote timestamps are ambiguous")
    return frame


def build_overnight_trades(
    quotes: pd.DataFrame,
    window: OvernightWindow = OvernightWindow(),
    commission_price_equivalent: float = 0.0,
    slippage_price_per_side: float = 0.0,
) -> pd.DataFrame:
    """Build one long trade per local entry date without look-ahead.

    Entry is the first quote at/after the configured local entry time, bounded
    by max_entry_delay_minutes. Exit is the last quote at/before the next
    local exit time, bounded by max_exit_staleness_minutes. Long entry pays
    ask; long exit receives bid. Costs are price units per instrument unit.
    Missing/stale windows are omitted, never forward-filled.
    """
    if not np.isfinite(commission_price_equivalent) or commission_price_equivalent < 0:
        raise ValueError("commission price equivalent must be finite and non-negative")
    if not np.isfinite(slippage_price_per_side) or slippage_price_per_side < 0:
        raise ValueError("slippage per side must be finite and non-negative")

    frame = _validated_quotes(quotes)
    zone = ZoneInfo(window.timezone)
    local = frame["timestamp"].dt.tz_convert(zone)
    frame["local_time"] = local
    frame["entry_date"] = local.dt.date
    rows: list[dict] = []

    for session_date, day in frame.groupby("entry_date", sort=True):
        entry_target = pd.Timestamp.combine(session_date, window.entry).tz_localize(zone)
        exit_date = session_date
        if window.exit <= window.entry:
            exit_date = (pd.Timestamp(session_date) + pd.Timedelta(days=1)).date()
        exit_target = pd.Timestamp.combine(exit_date, window.exit).tz_localize(zone)

        entry_candidates = day[day["timestamp"] >= entry_target.tz_convert("UTC")]
        if entry_candidates.empty:
            continue
        entry = entry_candidates.iloc[0]
        entry_age = (entry["timestamp"] - entry_target.tz_convert("UTC")).total_seconds() / 60.0
        if entry_age > window.max_entry_delay_minutes:
            continue

        exit_candidates = frame[
            (frame["timestamp"] >= entry["timestamp"]) &
            (frame["timestamp"] <= exit_target.tz_convert("UTC"))
        ]
        if exit_candidates.empty:
            continue
        exit_quote = exit_candidates.iloc[-1]
        exit_age = (exit_target.tz_convert("UTC") - exit_quote["timestamp"]).total_seconds() / 60.0
        if exit_age < 0 or exit_age > window.max_exit_staleness_minutes:
            continue

        entry_px = float(entry["ask"]) + slippage_price_per_side
        exit_px = float(exit_quote["bid"]) - slippage_price_per_side
        gross_points = float(exit_quote["bid"]) - float(entry["ask"])
        net_points = gross_points - 2.0 * slippage_price_per_side - commission_price_equivalent
        rows.append({
            "session_date": str(session_date),
            "entry_timestamp_utc": entry["timestamp"],
            "exit_timestamp_utc": exit_quote["timestamp"],
            "entry_ask": float(entry["ask"]),
            "exit_bid": float(exit_quote["bid"]),
            "gross_points": gross_points,
            "net_points": net_points - (entry_px - float(entry["ask"])) -
                          (float(exit_quote["bid"]) - exit_px) +
                          2.0 * slippage_price_per_side,
            "gross_return": gross_points / float(entry["ask"]),
            "net_return": net_points / float(entry["ask"]),
            "entry_quote_delay_minutes": entry_age,
            "exit_quote_staleness_minutes": exit_age,
        })
    return pd.DataFrame(rows)


def summarize_returns(trades: pd.DataFrame) -> dict[str, float | int]:
    """Descriptive, non-inferential summary of net session returns."""
    if trades.empty:
        return {"trades": 0, "mean_net_return": float("nan"),
                "median_net_return": float("nan"), "win_rate": float("nan"),
                "total_compounded_return": float("nan"), "max_drawdown": float("nan")}
    values = pd.to_numeric(trades["net_return"], errors="coerce").dropna()
    if values.empty or (values <= -1.0).any():
        raise ValueError("net returns must be finite and greater than -100%")
    equity = (1.0 + values).cumprod()
    drawdown = equity / equity.cummax() - 1.0
    return {
        "trades": int(values.size),
        "mean_net_return": float(values.mean()),
        "median_net_return": float(values.median()),
        "win_rate": float((values > 0.0).mean()),
        "total_compounded_return": float(equity.iloc[-1] - 1.0),
        "max_drawdown": float(drawdown.min()),
    }


def chronological_split(trades: pd.DataFrame, train_fraction: float = 0.7) -> tuple[pd.DataFrame, pd.DataFrame]:
    """Chronological split; never shuffle session outcomes."""
    if not 0.0 < train_fraction < 1.0:
        raise ValueError("train_fraction must be in (0, 1)")
    ordered = trades.sort_values("entry_timestamp_utc", kind="stable").reset_index(drop=True)
    split = int(len(ordered) * train_fraction)
    if split < 1 or split >= len(ordered):
        raise ValueError("not enough trades for non-empty train and test sets")
    return ordered.iloc[:split].copy(), ordered.iloc[split:].copy()
