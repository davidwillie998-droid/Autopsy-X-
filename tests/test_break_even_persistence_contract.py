"""Contracts proving that break-even stop management and persistence are absent."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
SOURCE = (ROOT / "MQL5/Include/AutopsyX/VirtualExitRegistry.mqh").read_text(
    encoding="utf-8-sig"
)
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(
    encoding="utf-8-sig"
)


class BreakEvenPersistenceContractTests(unittest.TestCase):
    def test_registry_has_no_break_even_writer(self):
        self.assertNotIn("RecordBreakEven(", SOURCE)
        self.assertNotIn("record.breakEvenDone=true;", SOURCE)

    def test_legacy_protection_recovery_does_not_enable_break_even(self):
        self.assertIn("RecordRecoveredProtectionStop(", SOURCE)
        self.assertNotIn("record.breakEvenDone=true;", SOURCE)
        self.assertNotIn("RecordBreakEven(", EA)

    def test_no_active_break_even_manager_or_exit_method(self):
        self.assertNotIn("CheckBreakEven(", EA)
        self.assertNotIn("AxManageHedgingBreakEvenTickets(", EA)
        self.assertNotIn("CheckBreakEven(", (ROOT / "MQL5/Include/AutopsyX/ExitEngine.mqh").read_text(
            encoding="utf-8-sig"
        ))


if __name__ == "__main__":
    unittest.main(verbosity=2)
