"""Tests for leakage-safe conditional overnight research data."""
import unittest

import pandas as pd

from python.autopsy_research.conditional_overnight import (
    split_conditional_sessions, validate_conditional_sessions,
)


class ConditionalOvernightContractTests(unittest.TestCase):
    def sessions(self):
        entries = pd.date_range("2026-01-01T17:05:00Z", periods=10, freq="D")
        return pd.DataFrame({
            "session_id": [f"s{i}" for i in range(10)],
            "entry_timestamp_utc": entries,
            "feature_available_at_utc": entries - pd.Timedelta(minutes=1),
            "net_return": [0.01, -0.005] * 5,
            "closing_imbalance": [float(i - 5) for i in range(10)],
            "pre_entry_spread": [0.2 + i / 100 for i in range(10)],
        })

    def test_valid_features_must_be_available_before_entry(self):
        result = validate_conditional_sessions(
            self.sessions(), ["closing_imbalance", "pre_entry_spread"]
        )
        self.assertEqual(len(result), 10)

    def test_rejects_post_entry_feature_leakage(self):
        data = self.sessions()
        data.loc[4, "feature_available_at_utc"] = data.loc[4, "entry_timestamp_utc"] + pd.Timedelta(seconds=1)
        with self.assertRaisesRegex(ValueError, "after entry"):
            validate_conditional_sessions(data, ["closing_imbalance"])

    def test_rejects_naive_feature_timestamp(self):
        data = self.sessions()
        data["feature_available_at_utc"] = data["feature_available_at_utc"].dt.tz_localize(None)
        with self.assertRaisesRegex(ValueError, "timezone-aware"):
            validate_conditional_sessions(data, ["closing_imbalance"])

    def test_rejects_duplicate_session_ids(self):
        data = self.sessions()
        data.loc[1, "session_id"] = data.loc[0, "session_id"]
        with self.assertRaisesRegex(ValueError, "unique"):
            validate_conditional_sessions(data, ["closing_imbalance"])

    def test_rejects_non_finite_features(self):
        data = self.sessions()
        data.loc[2, "closing_imbalance"] = float("inf")
        with self.assertRaisesRegex(ValueError, "finite"):
            validate_conditional_sessions(data, ["closing_imbalance"])

    def test_chronological_split_does_not_shuffle(self):
        train, test = split_conditional_sessions(
            self.sessions(), ["closing_imbalance", "pre_entry_spread"], 0.6
        )
        self.assertEqual(len(train), 6)
        self.assertEqual(len(test), 4)
        self.assertLess(train["entry_timestamp_utc"].max(), test["entry_timestamp_utc"].min())


if __name__ == "__main__":
    unittest.main()
