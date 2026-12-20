"""Contract tests for broker-tick overnight feature construction."""
import pandas as pd
import pytest

from python.autopsy_research.broker_overnight_features import (
    build_broker_overnight_sessions,
)


def make_ticks(include_volume=True):
    data = {
        "timestamp": [
            "2026-12-07T09:30:00Z",
            "2026-12-07T09:40:00Z",
            "2026-12-07T09:50:00Z",
            "2026-12-07T10:00:00Z",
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
    }
    if include_volume:
        data["buy_volume"] = [4.0, 8.0, 2.0, 6.0, 100.0]
        data["sell_volume"] = [2.0, 2.0, 6.0, 2.0, 0.0]
    return pd.DataFrame(data)


def make_outcomes():
    return pd.DataFrame({
        "entry_timestamp_utc": ["2026-12-07T10:00:00Z"],
        "net_return": [0.002],
    })


def test_builds_pre_entry_spread_volatility_and_activity_features():
    result = build_broker_overnight_sessions(
        make_ticks(), make_outcomes(), lookback_minutes=30,
        expected_symbol="XAUUSD",
    )
    assert len(result) == 1
    row = result.iloc[0]
    assert row["session_id"].startswith("XAUUSD:")
    assert row["mean_spread_points"] == pytest.approx(20.0)
    assert row["quote_activity_per_minute"] > 0
    assert row["mid_return_volatility"] >= 0
    assert row["mid_range_points"] > 0
    assert row["tick_observations"] == 4
    assert row["feature_available_at_utc"] == row["entry_timestamp_utc"]


def test_closing_imbalance_uses_only_trade_side_volume_available_by_entry():
    result = build_broker_overnight_sessions(
        make_ticks(), make_outcomes(), lookback_minutes=30,
    )
    # The large buy volume one second after entry must not enter the feature.
    # Included volumes: buy=20, sell=12.
    assert result.iloc[0]["closing_imbalance"] == pytest.approx(0.25)


def test_quote_only_data_does_not_fabricate_order_imbalance():
    result = build_broker_overnight_sessions(
        make_ticks(include_volume=False), make_outcomes(),
    )
    assert "closing_imbalance" not in result.columns


def test_rejects_post_entry_feature_availability():
    outcomes = make_outcomes()
    outcomes.loc[0, "entry_timestamp_utc"] = "2026-12-07T09:55:00Z"
    result = build_broker_overnight_sessions(
        make_ticks(), outcomes, lookback_minutes=30,
    )
    assert result.empty or (
        result.iloc[0]["feature_available_at_utc"] <=
        result.iloc[0]["entry_timestamp_utc"]
    )


def test_rejects_naive_outcome_entry_timestamp():
    outcomes = make_outcomes()
    outcomes.loc[0, "entry_timestamp_utc"] = "2026-12-07 10:00:00"
    with pytest.raises(ValueError, match="timezone-aware"):
        build_broker_overnight_sessions(make_ticks(), outcomes)


def test_rejects_invalid_trade_side_volume():
    ticks = make_ticks()
    ticks.loc[0, "buy_volume"] = -1.0
    with pytest.raises(ValueError, match="non-negative"):
        build_broker_overnight_sessions(ticks, make_outcomes())


def test_rejects_missing_broker_tick_cost_provenance():
    ticks = make_ticks().drop(columns=["commission_per_lot_round_turn_account_ccy"])
    with pytest.raises(ValueError, match="missing broker tick columns"):
        build_broker_overnight_sessions(ticks, make_outcomes())
