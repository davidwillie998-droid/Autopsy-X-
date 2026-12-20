"""Source contracts for position-weighted account-currency portfolio scenarios."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
RISK = (ROOT / "MQL5/Include/AutopsyX/AccountRiskCalculator.mqh").read_text(encoding="utf-8-sig")
MODEL = (ROOT / "MQL5/Include/AutopsyX/PortfolioScenarioValuation.mqh").read_text(encoding="utf-8-sig")
CORR = (ROOT / "MQL5/Include/AutopsyX/PortfolioCorrelationEngine.mqh").read_text(encoding="utf-8-sig")
BUDGET = (ROOT / "MQL5/Include/AutopsyX/AccountSurvivalBudget.mqh").read_text(encoding="utf-8-sig")
DOCS = (ROOT / "docs/MODULE_WIRING.md").read_text(encoding="utf-8-sig")

class PortfolioScenarioValuationContractTests(unittest.TestCase):
    def test_snapshot_preserves_each_position_and_executable_side(self):
        self.assertIn("CaptureOpenPositionScenarioLegs", RISK)
        self.assertIn("POSITION_VOLUME", RISK)
        self.assertIn("tick.bid:tick.ask", RISK)
        self.assertIn("PENDING_ORDERS_NOT_YET_MODELLED_IN_PORTFOLIO_SCENARIOS", RISK)
        self.assertIn("PORTFOLIO_SCENARIO_SNAPSHOT_CHANGED_DURING_CAPTURE", RISK)
        self.assertIn("MathAbs(equityAfter-equity)>equityTolerance", RISK)
        self.assertIn("PORTFOLIO_SCENARIO_POSITION_MUTATED_DURING_CAPTURE", RISK)
        self.assertIn("MathAbs(verifyVolume-legs[verify].volume)>volumeTolerance", RISK)
        self.assertIn("quoteTimeMsc", RISK)
        self.assertIn("PORTFOLIO_SCENARIO_QUOTE_CHANGED_DURING_CAPTURE", RISK)
        self.assertIn("PORTFOLIO_SCENARIO_LIQUIDATION_MARK_CHANGED", RISK)
        self.assertIn("verifyTick.time_msc!=legs[verify].quoteTimeMsc", RISK)

    def test_joint_returns_are_applied_to_matching_symbol_positions(self):
        self.assertIn("BuildJointReturns", CORR)
        self.assertIn("jointReturns[scenario*symbolCount+symbolIndex[leg]]", MODEL)
        self.assertIn("SCENARIO_SYMBOL_MISSING_FOR_POSITION", MODEL)

    def test_pnl_is_revalued_in_account_currency_and_losses_are_not_netted(self):
        self.assertIn("OrderCalcProfit", MODEL)
        self.assertIn("grossLoss+=MathAbs(pnl)", MODEL)
        self.assertIn("AccountInfoString(ACCOUNT_CURRENCY)", MODEL)

    def test_tail_statistics_are_diagnostic_not_policy_capacity(self):
        self.assertIn("empiricalVaR95Money", MODEL)
        self.assertIn("empiricalExpectedShortfall95Money", MODEL)
        self.assertIn("concentrationReserveMoney", BUDGET)
        self.assertIn("do not populate `concentrationReserveMoney` from empirical VaR/ES diagnostics", DOCS)
        self.assertIn("concentrationReserveKnown=false", (ROOT / "MQL5/Include/AutopsyX/AdaptiveSurvivalCapacity.mqh").read_text(encoding="utf-8-sig"))

    def test_no_trade_authority_or_arbitrary_percentage_is_added(self):
        self.assertNotIn("OrderSend(", MODEL)
        self.assertNotIn("EvaluateMonetary(", MODEL)
        self.assertNotIn("0.02", MODEL)

if __name__ == "__main__":
    unittest.main(verbosity=2)
