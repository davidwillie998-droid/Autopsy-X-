"""Async portfolio dispatch must remain pending until broker fills and protection reconcile."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
CONTROLLER = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolEntryController.mqh").read_text(encoding="utf-8")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
ENGINE = (ROOT / "MQL5/Include/AutopsyX/ExecutionEngine.mqh").read_text(encoding="utf-8")
REGISTRY = (ROOT / "MQL5/Include/AutopsyX/CampaignIntentJournal.mqh").read_text(encoding="utf-8")


class AsyncPortfolioDispatchTests(unittest.TestCase):
    def test_analysis_only_remains_default_and_live_execution_forces_async(self):
        self.assertIn("InpExecutionMode = AX_EXEC_ANALYSIS_ONLY", EA)
        self.assertIn("InpEnableAsyncPortfolioSubmission = false", EA)
        self.assertIn("if(InpExecutionMode==AX_EXEC_LIVE || InpEnableAsyncPortfolioSubmission)", EA)
        self.assertIn("g_multiSymbolEntryController.ExecuteAsync(", EA)
        dispatch = EA[EA.index("if(InpExecutionMode==AX_EXEC_LIVE || InpEnableAsyncPortfolioSubmission)"):EA.index("if(InpExecutionMode==AX_EXEC_LIVE || InpEnableAsyncPortfolioSubmission)")+900]
        self.assertIn("g_multiSymbolEntryController.ExecuteAsync(", dispatch)
        self.assertIn("else", dispatch)
        self.assertIn("g_multiSymbolEntryController.Execute(", dispatch)

    def test_async_controller_requires_prepared_intent_and_live_reservation(self):
        self.assertIn("bool ExecuteAsync(", CONTROLLER)
        self.assertIn("intentAlreadyPrepared=true", CONTROLLER)
        self.assertIn("requireReservation=false", CONTROLLER)
        self.assertIn('(requireReservation && persisted.reservationId=="")', CONTROLLER)

    def test_queued_request_is_reported_as_uncertain_not_confirmed(self):
        self.assertIn("AX_PORTFOLIO_ENTRY_UNCERTAIN", CONTROLLER)
        self.assertIn("ASYNC_REQUEST_QUEUED request_id=%u", CONTROLLER)
        self.assertNotIn("AX_PORTFOLIO_ENTRY_CONFIRMED", CONTROLLER[CONTROLLER.index("bool ExecuteAsync("):])

    def test_ea_routes_async_only_through_pending_state_controller(self):
        self.assertIn("g_multiSymbolEntryController.ExecuteAsync(", EA)
        self.assertIn("entryResult.state==AX_PORTFOLIO_ENTRY_UNCERTAIN", EA)
        self.assertIn("g_distributedRecoveryPending=true;", EA)

    def test_definitive_async_rejection_is_persistently_retired(self):
        self.assertIn("ASYNC DEFINITIVE REJECTION COULD NOT BE JOURNALED", EA)
        self.assertIn("g_multiSymbolCampaignIntentRegistry.RejectIntent(", EA)
        self.assertIn("requestAmbiguous", EA)
        self.assertIn('WriteEvent(item,"REJECT")', REGISTRY)

    def test_request_id_does_not_authorize_fill_or_protection(self):
        method = ENGINE[ENGINE.index("bool              SubmitMarketAsync"):ENGINE.index("// Verify broker-retained protection")]
        self.assertNotIn("ConfirmMarketOrder", method)
        self.assertNotIn("EnsurePostFillProtection", method)
        self.assertIn("fill and protection remain unconfirmed", method)


if __name__ == "__main__":
    unittest.main(verbosity=2)
