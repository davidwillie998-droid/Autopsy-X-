"""Parity tests for the AUTOPSY X ONNX Python feature contract."""
import unittest

import numpy as np

from autopsy_research.onnx_features import (
    FEATURE_NAMES,
    SCHEMA_VERSION,
    build_features,
)


def make_bar(base):
    return {
        "open": base + 1.0,
        "high": base + 3.0,
        "low": base - 2.0,
        "close": base + 2.0,
    }


class OnnxFeatureSchemaTests(unittest.TestCase):
    def setUp(self):
        self.bars = [make_bar(104.0), make_bar(102.0),
                     make_bar(100.0), make_bar(98.0)]

    def test_schema_version_and_feature_order_are_stable(self):
        self.assertEqual(SCHEMA_VERSION, "AX-OHLC3-DUALDIR2-v3")
        self.assertEqual(
            FEATURE_NAMES,
            tuple(f"bar_{bar}_{field}" for bar in (1, 2, 3)
                  for field in ("open", "high", "low", "close")),
        )

    def test_shape_and_dtype_match_mql5_tensor(self):
        result = build_features(self.bars)
        self.assertEqual(result.shape, (1, 12))
        self.assertEqual(result.dtype, np.float32)
        self.assertTrue(np.isfinite(result).all())

    def test_exact_normalisation_and_newest_first_order(self):
        result = build_features(self.bars)[0]
        expected = []
        for index in range(3):
            divisor = self.bars[index + 1]["close"]
            expected.extend(self.bars[index][field] / divisor - 1.0
                            for field in ("open", "high", "low", "close"))
        np.testing.assert_allclose(result, np.asarray(expected, dtype=np.float32),
                                   rtol=0.0, atol=0.0)
        self.assertAlmostEqual(float(result[0]),
                               self.bars[0]["open"] / self.bars[1]["close"] - 1.0)

    def test_requires_exactly_four_closed_bars(self):
        with self.assertRaises(ValueError):
            build_features(self.bars[:3])
        with self.assertRaises(ValueError):
            build_features(self.bars + [make_bar(96.0)])

    def test_rejects_missing_nonfinite_and_nonpositive_prices(self):
        missing = [dict(bar) for bar in self.bars]
        del missing[0]["open"]
        with self.assertRaises(ValueError):
            build_features(missing)

        nonfinite = [dict(bar) for bar in self.bars]
        nonfinite[0]["high"] = float("nan")
        with self.assertRaises(ValueError):
            build_features(nonfinite)

        nonpositive = [dict(bar) for bar in self.bars]
        nonpositive[3]["close"] = 0.0
        with self.assertRaises(ValueError):
            build_features(nonpositive)

    def test_rejects_inconsistent_ohlc(self):
        invalid = [dict(bar) for bar in self.bars]
        invalid[1]["high"] = invalid[1]["low"] - 1.0
        with self.assertRaises(ValueError):
            build_features(invalid)


if __name__ == "__main__":
    unittest.main()
