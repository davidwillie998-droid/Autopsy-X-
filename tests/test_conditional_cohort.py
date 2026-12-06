"""Tests for training-only conditional cohort selection."""
import unittest

import pandas as pd

from python.autopsy_research.conditional_cohort import (\n    fit_single_feature_cohort, walk_forward_cohort_evaluation,\n)


class ConditionalCohortTests(unittest.TestCase):
    def data(self):
        n = 100
        entries = pd.date_range("2026-01-01T17:05:00Z", periods=n, freq="D")
        feature = list(range(n))
        # Training and holdout outcomes are deterministic synthetic fixtures.
        returns = [0.02 if x >= 60 else -0.01 for x in feature]
        return pd.DataFrame({
            "session_id": [f"session-{i}" for i in range(n)],
            "entry_timestamp_utc": entries,
            "feature_available_at_utc": entries - pd.Timedelta(minutes=1),
            "net_return": returns,
            "closing_imbalance": feature,
        })

    def test_rule_is_selected_from_training_and_scored_on_holdout(self):
        result = fit_single_feature_cohort(
            self.data(), ["closing_imbalance"],
            train_fraction=0.7, min_train_observations=10,
        )
        self.assertEqual(result["selection_scope"], "training_only_single_feature")
        self.assertEqual(result["train_sessions"], 70)
        self.assertEqual(result["holdout_sessions"], 30)
        self.assertGreater(result["holdout_count"], 0)

    def test_rejects_too_small_training_sample(self):
        with self.assertRaises(ValueError):
            fit_single_feature_cohort(
                self.data(), ["closing_imbalance"],
                train_fraction=0.1, min_train_observations=20,
            )


    def test_reports_corrected_selection_and_holdout_uncertainty(self):
        result = fit_single_feature_cohort(
            self.data(), ["closing_imbalance"],
            train_fraction=0.7, min_train_observations=10,
            bootstrap_repetitions=200, minimum_effective_holdout=5,
        )
        self.assertGreaterEqual(result["candidate_count"], 1)
        self.assertIn("train_holm_adjusted_p_value", result)
        self.assertIn("holdout_mean_bootstrap_ci", result)
        self.assertGreaterEqual(result["holdout_effective_sample_size"], 1)

    def test_walk_forward_uses_expanding_training_and_later_test_blocks(self):
        results = walk_forward_cohort_evaluation(
            self.data(), ["closing_imbalance"],
            initial_train_sessions=50, test_sessions=20,
            min_train_observations=10, bootstrap_repetitions=200,
        )
        self.assertEqual(len(results), 3)
        self.assertEqual(results[0]["train_sessions"], 50)
        self.assertEqual(results[0]["holdout_sessions"], 20)
        self.assertEqual(results[1]["train_sessions"], 70)
        self.assertEqual(results[1]["holdout_sessions"], 20)
        self.assertLess(results[0]["test_end_utc"], results[1]["test_start_utc"])

    def test_rejects_feature_leakage_before_selection(self):
        data = self.data()
        data.loc[5, "feature_available_at_utc"] = data.loc[5, "entry_timestamp_utc"] + pd.Timedelta(seconds=1)
        with self.assertRaisesRegex(ValueError, "after entry"):
            fit_single_feature_cohort(data, ["closing_imbalance"])


if __name__ == "__main__":
    unittest.main()
