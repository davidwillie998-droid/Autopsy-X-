"""Policy contracts proving that active trailing-stop execution is absent."""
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


class HedgingTrailingManagerContractTests(unittest.TestCase):
    def test_no_active_trailing_manager_or_inputs_exist(self):
        self.assertNotIn("AxManageHedgingTrailingTickets(", EA)
        self.assertNotIn("g_exit.CheckTrailing(", EA)
        self.assertNotIn("InpTrailStartPoints", EA)
        self.assertNotIn("InpTrailDistancePoints", EA)
        self.assertNotIn("bool AxManageHedgingTrailingTickets(", EA)

    def test_exit_engine_has_no_trailing_decision_method(self):
        self.assertNotIn("CheckTrailing(", EXIT)
        self.assertNotIn("m_trailStartPts", EXIT)
        self.assertNotIn("m_trailDistancePts", EXIT)

    def test_legacy_trailing_state_is_not_written_or_advanced(self):
        self.assertNotIn("RecordTrailingStop(", REGISTRY)
        self.assertIn("RecordRecoveredProtectionStop(", REGISTRY)
        self.assertNotIn("trailingActive", REGISTRY)
        self.assertNotIn("trailingStopPrice", REGISTRY)
        self.assertNotIn("breakEvenDone", REGISTRY)

    def test_legacy_broker_stop_recovery_does_not_restore_trailing(self):
        self.assertIn("RecordRecoveredProtectionStop", EA)
        self.assertNotIn("g_virtualExitRegistry.RecordTrailingStop(", EA)
        self.assertNotIn("exitRecord.trailingActive", EA)
        self.assertNotIn("exitRecord.trailingStopPrice", EA)
        self.assertNotIn("exitRecord.breakEvenDone", EA)


if __name__ == "__main__":
    unittest.main(verbosity=2)
