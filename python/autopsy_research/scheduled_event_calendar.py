"""Point-in-time scheduled-event calendar contract for offline research.

Only calendar revisions published by the feature timestamp are visible.
Coverage must be explicitly declared; an empty event list is not silently
interpreted as a complete calendar with no events.
"""
from __future__ import annotations

import numpy as np
import pandas as pd

REQUIRED_EVENT_COLUMNS = {
    "event_id", "event_time_utc", "published_at_utc", "currency",
    "impact", "source", "status",
}
ALLOWED_IMPACT = {"low", "medium", "high"}
ALLOWED_STATUS = {"scheduled", "cancelled"}


def _utc_timestamp(value: object, field: str) -> pd.Timestamp:
    stamp = pd.Timestamp(value)
    if pd.isna(stamp) or stamp.tzinfo is None:
        raise ValueError(f"{field} must be a valid timezone-aware timestamp")
    return stamp.tz_convert("UTC")


def build_scheduled_event_features(
    entries: pd.DataFrame,
    calendar_events: pd.DataFrame,
    *,
    symbol_currencies: dict[str, tuple[str, ...] | list[str]],
    coverage_start_utc: str | pd.Timestamp,
    coverage_end_utc: str | pd.Timestamp,
    retrieved_at_utc: str | pd.Timestamp,
    horizon_hours: int = 24,
) -> pd.DataFrame:
    """Create point-in-time event-risk features for each symbol/session.

    Entries require symbol and entry_timestamp_utc. Calendar rows represent
    immutable revisions: a later publication for an event supersedes earlier
    revisions only from its publication time onward. A cancellation is a
    revision too. For each entry, only the latest revision published no later
    than entry is considered.

    The declared calendar coverage must include every entry through the full
    forward horizon. This prevents missing calendar data being interpreted as
    zero event risk. All matching currencies are supplied explicitly by the
    caller; this function never guesses an instrument's currency exposure.
    """
    if not isinstance(horizon_hours, int) or horizon_hours < 1:
        raise ValueError("horizon_hours must be a positive integer")
    required_entries = {"symbol", "entry_timestamp_utc"}
    if required_entries.difference(entries.columns):
        raise ValueError(
            f"entries missing columns: {sorted(required_entries.difference(entries.columns))}"
        )
    missing = REQUIRED_EVENT_COLUMNS.difference(calendar_events.columns)
    if missing:
        raise ValueError(f"calendar missing columns: {sorted(missing)}")

    coverage_start = _utc_timestamp(coverage_start_utc, "coverage_start_utc")
    coverage_end = _utc_timestamp(coverage_end_utc, "coverage_end_utc")
    retrieved_at = _utc_timestamp(retrieved_at_utc, "retrieved_at_utc")
    if coverage_end <= coverage_start:
        raise ValueError("calendar coverage_end_utc must follow coverage_start_utc")
    if retrieved_at < coverage_end:
        raise ValueError("calendar retrieval timestamp cannot precede coverage end")

    events = calendar_events.loc[:, sorted(REQUIRED_EVENT_COLUMNS)].copy()
    for column in ("event_id", "currency", "source", "impact", "status"):
        events[column] = events[column].astype("string").str.strip()
        if events[column].isna().any() or (events[column] == "").any():
            raise ValueError(f"calendar {column} must be populated")
    events["impact"] = events["impact"].str.lower()
    events["status"] = events["status"].str.lower()
    if not set(events["impact"]).issubset(ALLOWED_IMPACT):
        raise ValueError("calendar impact must be low, medium or high")
    if not set(events["status"]).issubset(ALLOWED_STATUS):
        raise ValueError("calendar status must be scheduled or cancelled")
    events["event_time_utc"] = [
        _utc_timestamp(value, "event_time_utc")
        for value in events["event_time_utc"]
    ]
    events["published_at_utc"] = [
        _utc_timestamp(value, "published_at_utc")
        for value in events["published_at_utc"]
    ]
    if events.duplicated(["event_id", "published_at_utc"]).any():
        raise ValueError("calendar event revisions must have unique publication times")
    if (events["published_at_utc"] > retrieved_at).any():
        raise ValueError("calendar revision publication cannot follow snapshot retrieval")
    if (events["event_time_utc"] < coverage_start).any() or (
        events["event_time_utc"] > coverage_end
    ).any():
        raise ValueError("calendar event time falls outside declared coverage")

    rows = []
    for _, entry_row in entries.iterrows():
        symbol = str(entry_row["symbol"]).strip()
        if symbol not in symbol_currencies:
            raise ValueError(f"missing explicit currency mapping for {symbol}")
        currencies = {str(value).strip().upper() for value in symbol_currencies[symbol]}
        if not currencies or "" in currencies:
            raise ValueError(f"currency mapping for {symbol} must be non-empty")
        entry_time = _utc_timestamp(
            entry_row["entry_timestamp_utc"], "entry_timestamp_utc"
        )
        horizon_end = entry_time + pd.Timedelta(hours=horizon_hours)
        if entry_time < coverage_start or horizon_end > coverage_end:
            raise ValueError(
                f"calendar coverage does not include {symbol} entry and forward horizon"
            )
        if retrieved_at < entry_time:
            raise ValueError("calendar snapshot was retrieved before the entry timestamp")

        known = events.loc[events["published_at_utc"] <= entry_time].copy()
        known = known.sort_values(
            ["event_id", "published_at_utc"], kind="stable"
        ).drop_duplicates("event_id", keep="last")
        known = known.loc[
            (known["status"] == "scheduled") &
            (known["currency"].str.upper().isin(currencies)) &
            (known["event_time_utc"] >= entry_time) &
            (known["event_time_utc"] <= horizon_end)
        ]
        high = known.loc[known["impact"] == "high", "event_time_utc"]
        next_high_minutes = (
            float((high.min() - entry_time).total_seconds() / 60.0)
            if not high.empty else np.nan
        )
        rows.append({
            "symbol": symbol,
            "entry_timestamp_utc": entry_time,
            "calendar_source_count": int(events["source"].nunique()),
            "calendar_retrieved_at_utc": retrieved_at,
            "calendar_coverage_start_utc": coverage_start,
            "calendar_coverage_end_utc": coverage_end,
            "scheduled_event_count": int(len(known)),
            "scheduled_low_impact_count": int((known["impact"] == "low").sum()),
            "scheduled_medium_impact_count": int((known["impact"] == "medium").sum()),
            "scheduled_high_impact_count": int((known["impact"] == "high").sum()),
            "minutes_to_next_high_impact_event": next_high_minutes,
            "scheduled_event_horizon_hours": int(horizon_hours),
        })
    return pd.DataFrame(rows)
