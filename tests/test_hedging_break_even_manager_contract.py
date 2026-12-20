"""Contracts proving ticket-specific break-even management is absent."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(
    encoding="utf-8-sig"
)
EXIT = (ROOT / "MQL5/Include/AutopsyX/ExitEngine.mqh").read_text(
    encoding="utf-8-sig"
)
REGISTRY = (ROOT / "MQL5/Include/AutopsyX/VirtualExitRegistry.mqh").read_text(
    encoding="utf-8-sig"
)


class HedgingBreakEvenManagerContractTests(unittest.TestCase):
    def test_no_break_even_manager_or_call_sites_exist(self):
        self.assertNotIn("AxManageHedgingBreakEvenTickets(", EA)
        self.assertNotIn("CheckBreakEven(", EA)
        self.assertNotIn("CheckBreakEven(", EXIT)

    def test_no_break_even_persistence_writer_exists(self):
        self.assertNotIn("RecordBreakEven(", EA)
        self.assertNotIn("RecordBreakEven(", REGISTRY)
        self.assertNotIn("record.breakEvenDone=true;", REGISTRY)

    def test_initial_protective_stop_and_recovery_are_preserved(self):
        self.assertIn("ComputeInitialStops", EA)
        self.assertIn("RecordRecoveredProtectionStop(", EA)
        self.assertIn("RecordRecoveredProtectionStop(", REGISTRY)

    def test_trailing_stop_management_remains_absent(self):
        self.assertNotIn("CheckTrailing(", EXIT)
        self.assertNotIn("AxManageHedgingTrailingTickets(", EA)
        self.assertNotIn("RecordTrailingStop(", REGISTRY)


if __name__ == "__main__":
    unittest.main(verbosity=2)
