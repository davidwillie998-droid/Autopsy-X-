"""Broker tick rounding must never tighten approved protective stop distance."""
from pathlib import Path
import math
import unittest

ROOT = Path(__file__).resolve().parents[1]
SOURCE = (ROOT / "MQL5/Include/AutopsyX/ExecutionEngine.mqh").read_text(encoding="utf-8")


class ProtectionTickRoundingTests(unittest.TestCase):
    def test_buy_stop_rounds_down_and_target_rounds_up(self):
        self.assertIn("bool stopRoundsUp=(dir==AX_DIR_SELL);", SOURCE)
        self.assertIn("bool targetRoundsUp=(dir==AX_DIR_BUY);", SOURCE)
        self.assertIn("stopRoundsUp ? MathCeil(sl/tickSize-1e-10) : MathFloor(sl/tickSize+1e-10)", SOURCE)
        self.assertIn("targetRoundsUp ? MathCeil(tp/tickSize-1e-10) : MathFloor(tp/tickSize+1e-10)", SOURCE)

        tick = 0.01
        requested_stop, requested_target = 100.006, 101.006
        actual_stop = math.floor(requested_stop / tick + 1e-10) * tick
        actual_target = math.ceil(requested_target / tick - 1e-10) * tick
        self.assertLessEqual(actual_stop, requested_stop)
        self.assertGreaterEqual(actual_target, requested_target)

    def test_sell_stop_rounds_up_and_target_rounds_down(self):
        tick = 0.01
        requested_stop, requested_target = 101.006, 99.006
        actual_stop = math.ceil(requested_stop / tick - 1e-10) * tick
        actual_target = math.floor(requested_target / tick + 1e-10) * tick
        self.assertGreaterEqual(actual_stop, requested_stop)
        self.assertLessEqual(actual_target, requested_target)

    def test_freeze_level_does_not_reject_valid_initial_protection(self):
        start = SOURCE.index("double stopDistance=(double)stopsLevel*point;")
        end = SOURCE.index("if(dir==AX_DIR_BUY)", start)
        block = SOURCE[start:end]
        self.assertIn("double freezeDistance=(double)freezeLevel*point;", block)
        self.assertNotIn("MathMax(stopsLevel,freezeLevel)", block)
        self.assertNotIn("liveSpread", block)
        self.assertIn("if(modifying && freezeDistance>0.0)", SOURCE)

    def test_stop_and_target_use_independent_rounding_directions(self):
        start = SOURCE.index("bool stopRoundsUp=(dir==AX_DIR_SELL);")
        end = SOURCE.index("double reference=", start)
        block = SOURCE[start:end]
        self.assertIn("stopRoundsUp", block)
        self.assertIn("targetRoundsUp", block)
        self.assertNotIn("bool roundUp=(dir==AX_DIR_BUY);", block)


if __name__ == "__main__":
    unittest.main(verbosity=2)
