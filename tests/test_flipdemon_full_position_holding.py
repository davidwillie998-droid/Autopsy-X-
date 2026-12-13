"""Full-position holding policy source-contract tests."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8-sig")


class FullPositionHoldingTests(unittest.TestCase):
    def test_partial_profit_exits_are_disabled_and_legacy_recovery_is_not_an_entry_path(self):
        self.assertIn("#define AX_ENABLE_PARTIAL_PROFIT_EXITS false", EA)
        start = EA.index("bool AxManageHedgingPartialCloseTickets(void)")
        end = EA.index("void AxProcessTick(void)", start)
        manager = EA[start:end]
        self.assertIn("return(true);", manager)
        self.assertNotIn("ClosePartial(", manager)
        self.assertNotIn("AxManageHedgingPartialCloseTickets();", EA)
        self.assertIn("AxRetryPendingPartialClose();", EA)
        self.assertIn("if(!AxManageHedgingSignalExitTickets(g_lastScore,isNewBarThisTick,", EA)

    def test_live_position_manager_does_not_trigger_scale_out(self):
        self.assertNotIn("g_exit.CheckPartialTakeProfit(", EA)
        self.assertNotIn("AxExecutePartialClose(volToClose)", EA)

    def test_full_exit_uses_initial_protection_without_break_even_or_trailing(self):
        self.assertIn("if(dec.shouldExit)", EA)
        self.assertIn("AxCloseAndRecord(dec.reason)", EA)
        self.assertNotIn("g_exit.CheckBreakEven(", EA)
        self.assertNotIn("AxManageHedgingBreakEvenTickets(", EA)
        self.assertNotIn("RecordBreakEven(", EA)
        self.assertNotIn("g_exit.CheckTrailing(", EA)
        self.assertNotIn("AxManageHedgingTrailingTickets(", EA)
        self.assertNotIn("InpTrailStartPoints", EA)
        self.assertNotIn("InpTrailDistancePoints", EA)
        self.assertNotIn("RecordTrailingStop(", EA)
        self.assertIn("RecordRecoveredProtectionStop", EA)

    def test_legacy_partial_reconciliation_is_retained_for_restart_safety(self):
        self.assertIn("AxRetryPendingPartialClose();", EA)


if __name__ == "__main__":
    unittest.main(verbosity=2)
