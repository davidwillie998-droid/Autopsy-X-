"""Point-in-time scheduled-event calendar feature tests."""
import pandas as pd
import pytest

from python.autopsy_research.scheduled_event_calendar import (
    build_scheduled_event_features,
)
from python.autopsy_research.broker_overnight_features import (
    build_broker_overnight_sessions,
)


ENTRY = "2026-12-07T10:00:00Z"
COVERAGE_START = "2026-12-07T09:00:00Z"
COVERAGE_END = "2026-12-08T11:00:00Z"
RETRIEVED = "2026-12-09T00:00:00Z"


def events():
    return pd.DataFrame([
        {
            "event_id": "USD-CPI",
            "event_time_utc": "2026-12-07T13:00:00Z",
            "published_at_utc": "2026-12-01T12:00:00Z",
            "currency": "USD",
            "impact": "high",
            "source": "official_calendar",
            "status": "scheduled",
        },
        {
            "event_id": "USD-RATE",
            "event_time_utc": "2026-12-07T15:00:00Z",
            "published_at_utc": "2026-12-02T12:00:00Z",
            "currency": "USD",
            "impact": "high",
            "source": "official_calendar",
            "status": "scheduled",
        },
        {
            "event_id": "USD-RATE",
            "event_time_utc": "2026-12-07T15:00:00Z",
            "published_at_utc": "2026-12-07T09:00:00Z",
            "currency": "USD",
            "impact": "high",
            "source": "official_calendar",
            "status": "cancelled",
        },
        {
            "event_id": "USD-CPI",
            "event_time_utc": "2026-12-07T13:30:00Z",
            "published_at_utc": "2026-12-07T10:30:00Z",
            "currency": "USD",
            "impact": "high",
            "source": "official_calendar",
            "status": "scheduled",
        },
        {
            "event_id": "CAD-JOBS",
            "event_time_utc": "2026-12-07T12:00:00Z",
            "published_at_utc": "2026-12-01T12:00:00Z",
            "currency": "CAD",
            "impact": "high",
            "source": "official_calendar",
            "status": "scheduled",
        },
    ])


def entries():
    return pd.DataFrame({
        "symbol": ["XAUUSD"],
        "entry_timestamp_utc": [ENTRY],
    })


def test_only_events_published_by_entry_are_visible_and_revisions_apply():
    result = build_scheduled_event_features(
        entries(), events(), symbol_currencies={"XAUUSD": ["USD"]},
        coverage_start_utc=COVERAGE_START,
        coverage_end_utc=COVERAGE_END,
        retrieved_at_utc=RETRIEVED,
    )
    row = result.iloc[0]
    # USD-RATE cancellation is known at entry; the later CPI time revision is not.
    assert row["scheduled_event_count"] == 1
    assert row["scheduled_high_impact_count"] == 1
    assert row["minutes_to_next_high_impact_event"] == pytest.approx(180.0)


def test_currency_relevance_is_explicit():
    result = build_scheduled_event_features(
        entries(), events(), symbol_currencies={"XAUUSD": ["CAD"]},
        coverage_start_utc=COVERAGE_START,
        coverage_end_utc=COVERAGE_END,
        retrieved_at_utc=RETRIEVED,
    )
    assert result.iloc[0]["scheduled_event_count"] == 1
    assert result.iloc[0]["minutes_to_next_high_impact_event"] == pytest.approx(120.0)


def test_requires_complete_forward_calendar_coverage():
    with pytest.raises(ValueError, match="coverage does not include"):
        build_scheduled_event_features(
            entries(), events(), symbol_currencies={"XAUUSD": ["USD"]},
            coverage_start_utc=COVERAGE_START,
            coverage_end_utc="2026-12-07T20:00:00Z",
            retrieved_at_utc=RETRIEVED,
        )


def test_rejects_naive_publication_timestamp():
    bad = events()
    bad.loc[0, "published_at_utc"] = "2026-12-01 12:00:00"
    with pytest.raises(ValueError, match="timezone-aware"):
        build_scheduled_event_features(
            entries(), bad, symbol_currencies={"XAUUSD": ["USD"]},
            coverage_start_utc=COVERAGE_START,
            coverage_end_utc=COVERAGE_END,
            retrieved_at_utc=RETRIEVED,
        )


def test_rejects_duplicate_revision_publication_time():
    bad = pd.concat([events(), events().iloc[[0]]], ignore_index=True)
    with pytest.raises(ValueError, match="unique publication times"):
        build_scheduled_event_features(
            entries(), bad, symbol_currencies={"XAUUSD": ["USD"]},
            coverage_start_utc=COVERAGE_START,
            coverage_end_utc=COVERAGE_END,
            retrieved_at_utc=RETRIEVED,
        )


def test_requires_explicit_symbol_currency_mapping():
    with pytest.raises(ValueError, match="missing explicit currency mapping"):
        build_scheduled_event_features(
            entries(), events(), symbol_currencies={},
            coverage_start_utc=COVERAGE_START,
            coverage_end_utc=COVERAGE_END,
            retrieved_at_utc=RETRIEVED,
        )


def test_event_features_attach_to_broker_session_builder():
    ticks = pd.DataFrame({
        "timestamp": [
            "2026-12-07T09:30:00Z",
            "2026-12-07T09:40:00Z",
            "2026-12-07T09:50:00Z",
            ENTRY,
            "2026-12-07T10:00:01Z",
        ],
        "broker": ["Exness"] * 5,
        "server": ["Exness-MT5Real"] * 5,
        "symbol": ["XAUUSD"] * 5,
        "asset_class": ["precious_metal"] * 5,
        "bid": [2650.00, 2650.10, 2650.05, 2650.20, 2650.30],
        "ask": [2650.20, 2650.30, 2650.25, 2650.40, 2650.50],
        "point_size": [0.01] * 5,
        "commission_per_lot_round_turn_account_ccy": [7.0] * 5,
        "swap_long_per_lot_per_rollover_account_ccy": [-3.0] * 5,
        "swap_short_per_lot_per_rollover_account_ccy": [1.0] * 5,
        "slippage_points_round_turn": [1.5] * 5,
    })
    outcomes = pd.DataFrame({
        "entry_timestamp_utc": [ENTRY],
        "net_return": [0.002],
    })
    result = build_broker_overnight_sessions(
        ticks,
        outcomes,
        expected_symbol="XAUUSD",
        calendar_events=events(),
        symbol_currencies={"XAUUSD": ["USD"]},
        calendar_coverage_start_utc=COVERAGE_START,
        calendar_coverage_end_utc=COVERAGE_END,
        calendar_retrieved_at_utc=RETRIEVED,
    )
    assert result.iloc[0]["scheduled_high_impact_count"] == 1
    assert result.iloc[0]["minutes_to_next_high_impact_event"] == pytest.approx(180.0)


def test_calendar_metadata_without_events_is_rejected():
    ticks = pd.DataFrame({
        "timestamp": [
            "2026-12-07T09:30:00Z",
            "2026-12-07T10:00:00Z",
        ],
        "broker": ["Exness"] * 2,
        "server": ["Exness-MT5Real"] * 2,
        "symbol": ["XAUUSD"] * 2,
        "asset_class": ["precious_metal"] * 2,
        "bid": [2650.00, 2650.20],
        "ask": [2650.20, 2650.40],
        "point_size": [0.01] * 2,
        "commission_per_lot_round_turn_account_ccy": [7.0] * 2,
        "swap_long_per_lot_per_rollover_account_ccy": [-3.0] * 2,
        "swap_short_per_lot_per_rollover_account_ccy": [1.0] * 2,
        "slippage_points_round_turn": [1.5] * 2,
    })
    outcomes = pd.DataFrame({
        "entry_timestamp_utc": [ENTRY],
        "net_return": [0.002],
    })
    with pytest.raises(ValueError, match="without calendar_events"):
        build_broker_overnight_sessions(
            ticks, outcomes,
            symbol_currencies={"XAUUSD": ["USD"]},
        )
