"""Leakage controls and feature contract for conditional overnight research.

Features must be timestamped when they became observable. This module does
not fit a trading signal or infer profitability; it rejects datasets that
could leak post-entry information into a pre-entry decision.
"""
from __future__ import annotations

import numpy as np
import pandas as pd


REQUIRED_COLUMNS = {
    "session_id",
    "entry_timestamp_utc",
    "feature_available_at_utc",
    "net_return",
}


def validate_conditional_sessions(
    sessions: pd.DataFrame,
    feature_columns: list[str],
) -> pd.DataFrame:
    """Validate one row per session and prove every feature existed by entry.

    `feature_available_at_utc` is the latest availability timestamp among
    the supplied feature values for that session. A value observed after the
    entry timestamp is rejected, not silently dropped or shifted.
    """
    if not feature_columns:
        raise ValueError("at least one conditional feature is required")
    missing = (REQUIRED_COLUMNS | set(feature_columns)).difference(sessions.columns)
    if missing:
        raise ValueError(f"missing conditional columns: {sorted(missing)}")

    frame = sessions.loc[
        :, ["session_id", "entry_timestamp_utc", "feature_available_at_utc",
            "net_return", *feature_columns]
    ].copy()
    if frame["session_id"].isna().any() or frame["session_id"].duplicated().any():
        raise ValueError("session_id values must be present and unique")

    for column in ("entry_timestamp_utc", "feature_available_at_utc"):
        parsed = []
        for value in frame[column]:
            stamp = pd.Timestamp(value)
            if pd.isna(stamp) or stamp.tzinfo is None:
                raise ValueError(f"{column} must contain timezone-aware timestamps")
            parsed.append(stamp)
        frame[column] = pd.to_datetime(parsed, utc=True)

    if (frame["feature_available_at_utc"] > frame["entry_timestamp_utc"]).any():
        raise ValueError("conditional feature availability occurs after entry")

    frame["net_return"] = pd.to_numeric(frame["net_return"], errors="coerce")
    if not np.isfinite(frame["net_return"].to_numpy(dtype=float)).all():
        raise ValueError("net_return must contain finite realized outcomes")
    if (frame["net_return"] <= -1.0).any():
        raise ValueError("net_return must be greater than -100%")

    for column in feature_columns:
        frame[column] = pd.to_numeric(frame[column], errors="coerce")
        if not np.isfinite(frame[column].to_numpy(dtype=float)).all():
            raise ValueError(f"feature {column!r} must contain finite numeric values")

    frame = frame.sort_values("entry_timestamp_utc", kind="stable").reset_index(drop=True)
    return frame


def split_conditional_sessions(
    sessions: pd.DataFrame,
    feature_columns: list[str],
    train_fraction: float = 0.7,
) -> tuple[pd.DataFrame, pd.DataFrame]:
    """Validate then split chronologically, keeping session rows intact."""
    if not 0.0 < train_fraction < 1.0:
        raise ValueError("train_fraction must be in (0, 1)")
    ordered = validate_conditional_sessions(sessions, feature_columns)
    split = int(len(ordered) * train_fraction)
    if split < 1 or split >= len(ordered):
        raise ValueError("not enough sessions for non-empty train and test sets")
    train = ordered.iloc[:split].copy()
    test = ordered.iloc[split:].copy()
    if train["entry_timestamp_utc"].max() >= test["entry_timestamp_utc"].min():
        raise ValueError("chronological split boundary is not strictly ordered")
    return train, test
