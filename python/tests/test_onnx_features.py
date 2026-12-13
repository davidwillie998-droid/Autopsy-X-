"""Parity and fail-closed tests for the ONNX training/serving feature contract."""
import unittest

import numpy as np

from autopsy_research.onnx_features import (
    FEATURE_NAMES,
    FEATURE_SCHEMA_VERSION,
    INPUT_SHAPE,
    OUTPUT_NAMES,
    OUTPUT_SHAPE,
    build_onnx_features,
)


class OnnxFeatureContractTests(unittest.TestCase):
    def setUp(self):
        # Newest completed bar first, matching the MQL5 series-array indexing.
        self.bars = [
            {"open": 105.0, "high": 110.0, "low": 103.0, "close": 108.0},
            {"open": 100.0, "high": 106.0, "low": 99.0, "close": 104.0},
            {"open": 96.0, "high": 102.0, "low": 95.0, "close": 100.0},
            {"open": 92.0, "high": 98.0, "low": 91.0, "close": 96.0},
        ]

    def test_schema_is_fixed_and_ordered(self):
        self.assertEqual(FEATURE_SCHEMA_VERSION, "AX-OHLC3-5OUT-v1")
        self.assertEqual(INPUT_SHAPE, (1, 12))
        self.assertEqual(OUTPUT_SHAPE, (1, 5))
        self.assertEqual(
            FEATURE_NAMES,
            tuple(
                f"{bar}_{field}"
                for bar in ("bar_1", "bar_2", "bar_3")
                for field in ("open", "high", "low", "close")
            ),
        )
        self.assertEqual(len(OUTPUT_NAMES), 5)

    def test_exact_feature_order_and_normalisation(self):
        actual = build_onnx_features(self.bars)
        expected = np.asarray(
            [[
                105 / 104 - 1, 110 / 104 - 1, 103 / 104 - 1, 108 / 104 - 1,
                100 / 100 - 1, 106 / 100 - 1, 99 / 100 - 1, 104 / 100 - 1,
                96 / 96 - 1, 102 / 96 - 1, 95 / 96 - 1, 100 / 96 - 1,
            ]],
            dtype=np.float32,
        )
        self.assertEqual(actual.shape, INPUT_SHAPE)
        self.assertEqual(actual.dtype, np.float32)
        np.testing.assert_array_equal(actual, expected)

    def test_rejects_wrong_bar_count_and_bad_prices(self):
        with self.assertRaises(ValueError):
            build_onnx_features(self.bars[:3])
        bad = [dict(row) for row in self.bars]
        bad[1]["close"] = 0.0
        with self.assertRaises(ValueError):
            build_onnx_features(bad)
        bad = [dict(row) for row in self.bars]
        bad[0]["high"] = float("nan")
        with self.assertRaises(ValueError):
            build_onnx_features(bad)

    def test_newest_first_order_is_material(self):
        newest_first = build_onnx_features(self.bars)
        oldest_first = build_onnx_features(list(reversed(self.bars)))
        self.assertFalse(np.array_equal(newest_first, oldest_first))


if __name__ == "__main__":
    unittest.main()
