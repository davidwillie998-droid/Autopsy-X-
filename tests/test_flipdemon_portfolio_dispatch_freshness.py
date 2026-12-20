"""Regression contracts for signal freshness at portfolio order dispatch."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


class PortfolioDispatchFreshnessTests(unittest.TestCase):
    def test_signal_freshness_is_rechecked_after_preflight_and_reservation(self):
        controller = EA[EA.index("bool AxExecutePortfolioOpportunity("):EA.index("void AxReconcileAccountRiskOnTimer(")]
        reserve = controller.index("g_distributedRiskCoordinator.Reserve(")
        dispatch_guard = controller.index("PORTFOLIO_SIGNAL_EXPIRED_BEFORE_ORDER_SUBMISSION")
        submit = controller.index("g_multiSymbolEntryController.Execute(")
        self.assertLess(reserve, dispatch_guard)
        self.assertLess(dispatch_guard, submit)
        self.assertIn("(dispatchTime-opportunity.signalTime)>120", controller)
        self.assertIn("dispatchTime<opportunity.signalTime", controller)

    def test_directional_authority_is_rechecked_at_dispatch(self):
        controller = EA[EA.index("bool AxExecutePortfolioOpportunity("):EA.index("void AxReconcileAccountRiskOnTimer(")]
        guard = controller.index("PORTFOLIO_SIGNAL_AUTHORITY_INVALIDATED_BEFORE_ORDER_SUBMISSION")
        submit = controller.index("g_multiSymbolEntryController.Execute(")
        self.assertLess(guard, submit)
        self.assertIn("g_multiSymbolPortfolio.SignalAllowsDirection(symbol,direction)", controller)

    def test_expired_signal_skips_submission_and_enters_existing_no_send_cleanup(self):
        controller = EA[EA.index("bool AxExecutePortfolioOpportunity("):EA.index("void AxReconcileAccountRiskOnTimer(")]
        guard = controller.index("PORTFOLIO_SIGNAL_EXPIRED_BEFORE_ORDER_SUBMISSION")
        submit = controller.index("g_multiSymbolEntryController.Execute(")
        cleanup = controller.index('if(failureReason!="" && !g_distributedRecoveryPending', submit)
        self.assertLess(guard, submit)
        self.assertLess(submit, cleanup)
        self.assertIn('RejectIntent(symbol,intentId)', controller)


    def test_executable_quote_is_rechecked_after_reservation_and_before_order_send(self):
        controller = EA[EA.index("bool AxExecutePortfolioOpportunity("):EA.index("void AxReconcileAccountRiskOnTimer(")]
        reserve = controller.index("g_distributedRiskCoordinator.Reserve(")
        quote_guard = controller.index("PORTFOLIO_EXECUTABLE_PRICE_MOVED_BEYOND_APPROVED_DEVIATION")
        submit = controller.index("g_multiSymbolEntryController.Execute(")
        self.assertLess(reserve, quote_guard)
        self.assertLess(quote_guard, submit)
        self.assertIn("SymbolInfoTick(symbol,dispatchQuote)", controller)
        self.assertIn("dispatchQuote.time>quoteClock", controller)
        self.assertIn("(quoteClock-dispatchQuote.time)>5", controller)
        self.assertIn("MathAbs(dispatchPrice-entryPrice)", controller)
        self.assertIn("maxDriftPoints*dispatchPoint+dispatchTickSize*0.5", controller)

    def test_quote_drift_failure_uses_no_send_rejection_cleanup(self):
        controller = EA[EA.index("bool AxExecutePortfolioOpportunity("):EA.index("void AxReconcileAccountRiskOnTimer(")]
        guard = controller.index("PORTFOLIO_EXECUTABLE_PRICE_MOVED_BEYOND_APPROVED_DEVIATION")
        submit = controller.index("g_multiSymbolEntryController.Execute(")
        cleanup = controller.index('if(failureReason!="" && !g_distributedRecoveryPending', submit)
        self.assertLess(guard, submit)
        self.assertLess(submit, cleanup)
        self.assertIn('RejectIntent(symbol,intentId)', controller)


    def test_final_volume_is_revalued_in_account_currency_at_dispatch_quote(self):
        controller = EA[EA.index("bool AxExecutePortfolioOpportunity("):EA.index("void AxReconcileAccountRiskOnTimer(")]
        quote_guard = controller.index("PORTFOLIO_DISPATCH_STOP_RISK_CANNOT_BE_VALUED")
        submit = controller.index("g_multiSymbolEntryController.Execute(")
        self.assertLess(quote_guard, submit)
        self.assertIn("OrderCalcProfit(dispatchOrderType,symbol,lots,dispatchPrice", controller)
        self.assertIn("dispatchStopRisk>remainingCapacity+0.01", controller)
        self.assertIn("dispatchStopRisk>accountDecision.proposedRiskMoney+riskTolerance", controller)

    def test_dispatch_risk_failure_blocks_order_and_uses_no_send_cleanup(self):
        controller = EA[EA.index("bool AxExecutePortfolioOpportunity("):EA.index("void AxReconcileAccountRiskOnTimer(")]
        risk_guard = controller.index("PORTFOLIO_DISPATCH_RISK_EXCEEDS_APPROVED_RESERVATION")
        submit = controller.index("g_multiSymbolEntryController.Execute(")
        cleanup = controller.index('if(failureReason!="" && !g_distributedRecoveryPending', submit)
        self.assertLess(risk_guard, submit)
        self.assertLess(submit, cleanup)
        self.assertIn('RejectIntent(symbol,intentId)', controller)


if __name__ == "__main__":
    unittest.main(verbosity=2)
