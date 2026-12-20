"""Tests for leakage-aware 10/20 bar ONNX direction labels."""
import unittest

import numpy as np

from autopsy_research.onnx_labels import (
    HORIZONS,
    LABEL_SCHEMA_VERSION,
    build_direction_targets,
)


class OnnxLabelTests(unittest.TestCase):
    def test_default_horizons_and_schema(self):
        self.assertEqual(HORIZONS, (10, 20))
        self.assertEqual(LABEL_SCHEMA_VERSION, "AX-DIRECTION-MASKED-10-20-v1")

    def test_up_and_down_labels_are_separate_by_horizon(self):
        closes = np.full(40, 100.0)
        closes[10:] = 102.0
        closes[20:] = 97.0
        result = build_direction_targets(closes, np.ones(40), 0.1)
        self.assertEqual(result.direction_up.shape, (40, 2))
        self.assertTrue(result.valid_mask[0, 0])
        self.assertEqual(result.direction_up[0, 0], 1.0)
        self.assertTrue(result.valid_mask[0, 1])
        self.assertEqual(result.direction_up[0, 1], 0.0)

    def test_neutral_move_is_masked_not_mislabelled_down(self):
        closes = np.full(30, 100.0)
        closes[10:] = 100.1
        result = build_direction_targets(
            closes, np.ones(30), 0.2, horizons=(10,), min_move_atr=0.25
        )
        self.assertFalse(result.valid_mask[0, 0])
        self.assertEqual(result.direction_up[0, 0], 0.0)

    def test_transaction_cost_deadband_is_applied(self):
        closes = np.full(25, 100.0)
        closes[10:] = 100.5
        costs = np.full(25, 0.6)
        result = build_direction_targets(
            closes, np.ones(25), costs, horizons=(10,), min_move_atr=0.1
        )
        self.assertFalse(result.valid_mask[0, 0])

    def test_unavailable_future_rows_are_masked_per_horizon(self):
        closes = np.linspace(100.0, 110.0, 50)
        result = build_direction_targets(closes, np.ones(50), 0.01)
        self.assertFalse(result.valid_mask[-10:, 0].any())
        self.assertFalse(result.valid_mask[-20:, 1].any())
        self.assertTrue(result.valid_mask[0].all())

    def test_rejects_invalid_inputs(self):
        with self.assertRaises(ValueError):
            build_direction_targets([100.0, 101.0], [1.0], 0.1)
        with self.assertRaises(ValueError):
            build_direction_targets([100.0, float("nan")], [1.0, 1.0], 0.1)
        with self.assertRaises(ValueError):
            build_direction_targets([100.0, 101.0], [1.0, 1.0], -0.1)
        with self.assertRaises(ValueError):
            build_direction_targets([100.0, 101.0], [1.0, 1.0], 0.1, horizons=(0,))


if __name__ == "__main__":
    unittest.main()
