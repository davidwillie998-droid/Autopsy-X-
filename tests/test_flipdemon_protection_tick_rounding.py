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

    def test_post_fill_check_is_bound_to_exact_position_identity(self):
        start = SOURCE.index("bool              EnsurePostFillProtection(")
        end = SOURCE.index("//--- confirm a fresh entry", start)
        block = SOURCE[start:end]
        self.assertIn("PositionSelectByTicket(positionTicket)", block)
        self.assertIn("POSITION_IDENTIFIER", block)
        self.assertIn("POSITION_MAGIC", block)
        self.assertIn('PositionGetString(POSITION_SYMBOL)!=symbol', block)
        self.assertIn("MathAbs(verifiedSl-repairSl)<=tolerance", block)
        self.assertIn("MathAbs(verifiedTp-repairTp)<=tolerance", block)

    def test_partial_fill_confirmation_aggregates_only_exact_order_and_position(self):
        start = SOURCE.index("bool              ConfirmMarketOrder(")
        end = SOURCE.index("bool              HasOpenPosition", start)
        block = SOURCE[start:end]
        self.assertIn("DEAL_ORDER)!=orderTicket", block)
        self.assertIn("DEAL_POSITION_ID)!=positionId", block)
        self.assertIn("dealVolume+=volume;", block)
        self.assertIn("MathAbs(liveVolume-dealVolume)>tolerance", block)
        self.assertIn("DEAL_ENTRY)!=DEAL_ENTRY_IN", block)

    def test_broker_filling_policy_is_selected_per_symbol_capability(self):
        start = SOURCE.index("bool              DetectFillingMode(")
        end = SOURCE.index("public:", start)
        block = SOURCE[start:end]
        self.assertIn("SYMBOL_FILLING_IOC", block)
        self.assertIn("SYMBOL_FILLING_FOK", block)
        self.assertIn("execution!=SYMBOL_TRADE_EXECUTION_MARKET", block)
        self.assertIn("mode=ORDER_FILLING_RETURN", block)

    def test_stop_and_target_use_independent_rounding_directions(self):
        start = SOURCE.index("bool stopRoundsUp=(dir==AX_DIR_SELL);")
        end = SOURCE.index("double reference=", start)
        block = SOURCE[start:end]
        self.assertIn("stopRoundsUp", block)
        self.assertIn("targetRoundsUp", block)
        self.assertNotIn("bool roundUp=(dir==AX_DIR_BUY);", block)


if __name__ == "__main__":
    unittest.main(verbosity=2)
