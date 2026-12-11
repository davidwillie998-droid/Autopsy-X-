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
        cleanup = controller.index("if(failureReason!="" && !g_distributedRecoveryPending", submit)
        self.assertLess(guard, submit)
        self.assertLess(submit, cleanup)
        self.assertIn('RejectIntent(symbol,intentId,', controller) if False else self.assertIn(
            'RejectIntent(symbol,intentId)', controller
        )


if __name__ == "__main__":
    unittest.main(verbosity=2)
