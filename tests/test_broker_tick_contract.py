"""Synthetic tests for broker tick provenance and quality validation."""
import unittest

import pandas as pd

from python.autopsy_research.broker_tick_contract import (
    tick_quality_report, validate_broker_tick_data,
)


class BrokerTickContractTests(unittest.TestCase):
    def ticks(self):
        return pd.DataFrame({
            "timestamp": [
                "2026-12-07T10:00:02+02:00",
                "2026-12-07T10:00:00+02:00",
                "2026-12-07T10:00:01+02:00",
            ],
            "broker": ["Exness"] * 3,
            "server": ["Exness-MT5Real"] * 3,
            "symbol": ["XAUUSD"] * 3,
            "asset_class": ["precious_metal"] * 3,
            "bid": [2650.1, 2650.0, 2650.05],
            "ask": [2650.3, 2650.2, 2650.25],
            "point_size": [0.01] * 3,
            "commission_per_lot_round_turn_account_ccy": [7.0] * 3,
            "swap_long_per_lot_per_rollover_account_ccy": [-3.0] * 3,
            "swap_short_per_lot_per_rollover_account_ccy": [1.0] * 3,
            "slippage_points_round_turn": [1.5] * 3,
        })

    def test_normalizes_and_sorts_timezone_aware_ticks(self):
        result = validate_broker_tick_data(self.ticks(), expected_symbol="XAUUSD")
        self.assertEqual(str(result.iloc[0]["timestamp_utc"]), "2026-12-07 08:00:00+00:00")
        self.assertTrue(result["timestamp_utc"].is_monotonic_increasing)

    def test_rejects_naive_timestamp(self):
        frame = self.ticks()
        frame.loc[0, "timestamp"] = "2026-12-07 10:00:02"
        with self.assertRaises(ValueError):
            validate_broker_tick_data(frame)

    def test_rejects_mixed_instrument_identity(self):
        frame = self.ticks()
        frame.loc[0, "symbol"] = "GBPJPY"
        with self.assertRaises(ValueError):
            validate_broker_tick_data(frame)

    def test_rejects_expected_identity_mismatch(self):
        with self.assertRaises(ValueError):
            validate_broker_tick_data(self.ticks(), expected_broker="Deriv")

    def test_accepts_timestamped_historical_cost_changes(self):
        frame = self.ticks()
        frame.loc[0, "commission_per_lot_round_turn_account_ccy"] = 9.0
        result = validate_broker_tick_data(frame)
        self.assertEqual(
            result["commission_per_lot_round_turn_account_ccy"].nunique(), 2
        )

    def test_rejects_missing_cost_metadata(self):
        with self.assertRaises(ValueError):
            validate_broker_tick_data(self.ticks().drop(columns=["slippage_points_round_turn"]))

    def test_rejects_invalid_bid_ask(self):
        frame = self.ticks()
        frame.loc[0, "ask"] = frame.loc[0, "bid"] - 0.1
        with self.assertRaises(ValueError):
            validate_broker_tick_data(frame)

    def test_rejects_negative_commission(self):
        frame = self.ticks()
        frame.loc[:, "commission_per_lot_round_turn_account_ccy"] = -1.0
        with self.assertRaises(ValueError):
            validate_broker_tick_data(frame)

    def test_rejects_duplicate_utc_instants_with_different_offsets(self):
        frame = self.ticks()
        frame.loc[0, "timestamp"] = "2026-12-07T12:00:00+04:00"
        frame.loc[1, "timestamp"] = "2026-12-07T10:00:00+02:00"
        with self.assertRaises(ValueError):
            validate_broker_tick_data(frame)

    def test_reports_gaps_without_filling_them(self):
        frame = self.ticks()
        frame.loc[2, "timestamp"] = "2026-12-07T10:00:20+02:00"
        validated = validate_broker_tick_data(frame)
        report = tick_quality_report(validated, gap_threshold_seconds=5)
        self.assertEqual(report["tick_count"], 3)
        self.assertEqual(report["gap_count"], 1)
        self.assertEqual(report["max_interquote_gap_seconds"], 18.0)

    def test_gap_threshold_must_be_positive(self):
        validated = validate_broker_tick_data(self.ticks())
        with self.assertRaises(ValueError):
            tick_quality_report(validated, gap_threshold_seconds=0)


if __name__ == "__main__":
    unittest.main()
