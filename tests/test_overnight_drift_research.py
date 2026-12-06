"""Synthetic contract tests for offline overnight-drift research."""
import unittest
from datetime import datetime, timezone

import pandas as pd

from python.autopsy_research.overnight_drift import (
    OvernightWindow, build_overnight_trades, chronological_split, summarize_returns,
)


class OvernightDriftResearchTests(unittest.TestCase):
    def quotes(self):
        stamps = [
            "2026-12-07T23:04:00Z",  # 17:04 CT, before entry
            "2026-12-07T23:05:00Z",  # 17:05 CT, entry
            "2026-12-08T08:00:00Z",  # 02:00 CT, overnight
            "2026-12-08T09:00:00Z",  # 03:00 CT, exit
        ]
        return pd.DataFrame({
            "timestamp": stamps,
            "bid": [100.0, 101.0, 102.0, 103.0],
            "ask": [100.2, 101.2, 102.2, 103.2],
        })

    def test_long_trade_uses_ask_entry_and_bid_exit(self):
        trades = build_overnight_trades(self.quotes())
        self.assertEqual(len(trades), 1)
        self.assertAlmostEqual(trades.iloc[0]["gross_points"], 1.8)
        self.assertAlmostEqual(trades.iloc[0]["gross_return"], 1.8 / 101.2)

    def test_commission_and_slippage_reduce_net_return(self):
        baseline = build_overnight_trades(self.quotes()).iloc[0]["net_return"]
        costly = build_overnight_trades(
            self.quotes(), commission_price_equivalent=0.4,
            slippage_price_per_side=0.1,
        ).iloc[0]["net_return"]
        self.assertLess(costly, baseline)

    def test_rejects_naive_timestamps(self):
        quotes = self.quotes()
        quotes["timestamp"] = pd.to_datetime(quotes["timestamp"]).dt.tz_localize(None)
        with self.assertRaises(ValueError):
            build_overnight_trades(quotes)

    def test_rejects_duplicate_timestamps(self):
        quotes = self.quotes()
        quotes.loc[3, "timestamp"] = quotes.loc[2, "timestamp"]
        with self.assertRaises(ValueError):
            build_overnight_trades(quotes)

    def test_stale_entry_is_not_forward_filled(self):
        quotes = self.quotes().iloc[[0, 2, 3]].copy()
        trades = build_overnight_trades(quotes)
        self.assertTrue(trades.empty)

    def test_exit_must_be_at_or_before_deadline(self):
        quotes = self.quotes().iloc[:3].copy()
        trades = build_overnight_trades(quotes)
        self.assertTrue(trades.empty)

    def test_dst_conversion_uses_central_timezone(self):
        stamps = [
            "2026-07-06T22:05:00Z",  # 17:05 CDT
            "2026-07-07T08:00:00Z",  # 03:00 CDT
        ]
        quotes = pd.DataFrame({"timestamp": stamps, "bid": [10.0, 11.0], "ask": [10.1, 11.1]})
        trades = build_overnight_trades(quotes)
        self.assertEqual(len(trades), 1)

    def test_mixed_explicit_offsets_are_normalized(self):
        quotes = pd.DataFrame({
            "timestamp": [
                "2026-01-01T17:05:00-06:00",
                "2026-01-02T03:00:00-06:00",
                "2026-07-02T17:05:00-05:00",
                "2026-07-03T03:00:00-05:00",
            ],
            "bid": [10.0, 11.0, 20.0, 21.0],
            "ask": [10.1, 11.1, 20.1, 21.1],
        })
        trades = build_overnight_trades(quotes)
        self.assertEqual(len(trades), 2)

    def test_rejects_infinite_summary_returns(self):
        trades = pd.DataFrame({"net_return": [0.01, float("inf")]})
        with self.assertRaises(ValueError):
            summarize_returns(trades)

    def test_exit_quote_outside_staleness_tolerance_is_rejected(self):
        quotes = pd.DataFrame({
            "timestamp": [
                "2026-12-07T23:05:00Z",
                "2026-12-08T08:50:00Z",  # 10 minutes before 03:00 CT
            ],
            "bid": [100.0, 101.0],
            "ask": [100.2, 101.2],
        })
        self.assertTrue(build_overnight_trades(quotes).empty)

    def test_summary_and_chronological_split(self):
        trades = pd.DataFrame({
            "entry_timestamp_utc": pd.date_range("2026-01-01", periods=10, tz="UTC"),
            "net_return": [0.01, -0.005] * 5,
        })
        summary = summarize_returns(trades)
        self.assertEqual(summary["trades"], 10)
        train, test = chronological_split(trades, 0.6)
        self.assertEqual(len(train), 6)
        self.assertEqual(len(test), 4)
        self.assertLess(train["entry_timestamp_utc"].max(), test["entry_timestamp_utc"].min())


if __name__ == "__main__":
    unittest.main()
