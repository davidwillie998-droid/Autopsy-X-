"""Safety contracts for the journal-first portfolio entry controller."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
CONTROLLER = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolEntryController.mqh").read_text(encoding="utf-8")
MAIN = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


class MultiSymbolEntryControllerTests(unittest.TestCase):
    def test_durable_prepare_precedes_the_single_broker_submission(self):
        prepare = CONTROLLER.index("journal.CreateIntent(intent)")
        submit = CONTROLLER.index("router.OpenMarketWithOrderTicket(")
        bind = CONTROLLER.index("journal.BindOrder(")
        self.assertLess(prepare, submit)
        self.assertLess(submit, bind)

    def test_ambiguous_broker_outcome_keeps_prepared_intent_unresolved(self):
        branch = CONTROLLER[CONTROLLER.index("if(!confirmed)"):CONTROLLER.index("if(result.orderTicket==0") ]
        self.assertIn("if(outcomeUncertain)", branch)
        self.assertIn("AX_PORTFOLIO_ENTRY_UNCERTAIN", branch)
        self.assertNotIn("journal.RejectIntent(intent.symbol,intent.intentId)", branch.split("if(outcomeUncertain)")[1].split("else if")[0])

    def test_only_definitive_failure_rejects_the_prepared_intent(self):
        branch = CONTROLLER[CONTROLLER.index("if(!confirmed)"):CONTROLLER.index("if(result.orderTicket==0") ]
        self.assertIn("else if(!journal.RejectIntent(intent.symbol,intent.intentId))", branch)

    def test_unresolved_intent_serializes_sends_without_limiting_open_campaigns(self):
        self.assertIn("journal.HasUnresolvedIntent()", CONTROLLER)
        self.assertNotIn("PositionCount", CONTROLLER)
        self.assertNotIn("MaxPositions", CONTROLLER)

    def test_controller_is_registered_but_execution_guard_remains_in_place(self):
        self.assertIn("#include <AutopsyX/MultiSymbolEntryController.mqh>", MAIN)
        self.assertIn("CMultiSymbolEntryController g_multiSymbolEntryController;", MAIN)
        self.assertIn("independent per-symbol decision, risk, campaign and exit routing is not yet integrated", MAIN)

    def test_portfolio_candidate_scan_runs_each_timer_event(self):
        timer = MAIN[MAIN.index("void OnTimer(void)"):MAIN.index("void OnDeinit(")]
        scan = timer[timer.index("datetime portfolioNow=TimeCurrent();"):timer.index("AxObserveGapHour();")]
        self.assertIn("bool reportPortfolioScan=(g_multiSymbolLastScanReport==0", scan)
        self.assertIn("portfolioNow-g_multiSymbolLastScanReport>=60", scan)
        self.assertNotIn("if(InpVerboseLogging &&", scan)
        self.assertIn("OnTimer is armed at one-second resolution.", scan)
        self.assertIn("EventSetTimer(1)", MAIN)
        selector = scan.index("g_multiSymbolPortfolio.SelectBestOpportunity(")
        diagnostic_close = scan.index("   // OnTimer is armed at one-second resolution.")
        self.assertLess(diagnostic_close, selector)
        self.assertIn("reportPortfolioScan && InpVerboseLogging", scan)

    def test_portfolio_lot_plan_passes_account_wide_monetary_gate(self):
        timer = MAIN[MAIN.index("void OnTimer(void)"):MAIN.index("void OnDeinit(")]
        scan = timer[timer.index("datetime portfolioNow=TimeCurrent();"):timer.index("AxObserveGapHour();")]
        sizing = scan.index("g_multiSymbolPortfolio.CalculateLotSizeFromMoney(")
        account_gate = scan.index("g_accountRisk.EvaluateMonetaryWithReservations(")
        ready_log = scan.index("FLIPDEMON ADAPTIVE LOT PLAN READY")
        self.assertLess(sizing, account_gate)
        self.assertLess(account_gate, ready_log)
        self.assertIn("selectedOpportunity.symbol,selectedOpportunity.direction", scan)
        self.assertIn("candidateLots,candidateStop,candidateDeviationPoints", scan)
        self.assertIn("grossCapacity,reservedCapacity", scan)
        self.assertIn("FLIPDEMON PORTFOLIO ACCOUNT RISK BLOCKED", scan)
        self.assertIn("action=PLAN_ONLY", scan)


if __name__ == "__main__":
    unittest.main(verbosity=2)
