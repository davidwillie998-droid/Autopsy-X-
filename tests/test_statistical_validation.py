"""Tests for dependence-aware statistical validation helpers."""
import unittest

import numpy as np

from python.autopsy_research.statistical_validation import (
    block_bootstrap_mean_ci, block_bootstrap_one_sided_pvalue,
    effective_sample_size, holm_adjust,
)


class StatisticalValidationTests(unittest.TestCase):
    def test_effective_sample_size_detects_positive_dependence(self):
        independent = np.array([1.0, -1.0, 1.0, -1.0] * 25)
        persistent = np.repeat(np.linspace(-1.0, 1.0, 10), 10)
        self.assertLess(effective_sample_size(persistent), effective_sample_size(independent))

    def test_block_bootstrap_ci_is_reproducible(self):
        values = np.linspace(-0.02, 0.04, 80)
        first = block_bootstrap_mean_ci(values, 4, repetitions=300, seed=7)
        second = block_bootstrap_mean_ci(values, 4, repetitions=300, seed=7)
        self.assertEqual(first, second)
        self.assertLessEqual(first["lower"], first["mean"])
        self.assertGreaterEqual(first["upper"], first["mean"])

    def test_holm_adjustment_preserves_order_and_controls_family(self):
        adjusted = holm_adjust([0.01, 0.04, 0.03])
        self.assertEqual(len(adjusted), 3)
        self.assertAlmostEqual(adjusted[0], 0.03)
        self.assertAlmostEqual(adjusted[1], 0.06)
        self.assertAlmostEqual(adjusted[2], 0.06)

    def test_block_bootstrap_pvalue_is_bounded(self):
        p = block_bootstrap_one_sided_pvalue(
            np.linspace(0.001, 0.02, 50), 3, repetitions=300, seed=11
        )
        self.assertGreaterEqual(p, 0.0)
        self.assertLessEqual(p, 1.0)

    def test_rejects_invalid_inputs(self):
        with self.assertRaises(ValueError):
            effective_sample_size(np.array([1.0, np.nan]))
        with self.assertRaises(ValueError):
            holm_adjust([0.2, 1.2])


if __name__ == "__main__":
    unittest.main()
