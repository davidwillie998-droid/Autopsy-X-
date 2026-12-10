"""Regression contract for selected-symbol entry-plan integration."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


class PortfolioEntryPlanRuntimeTests(unittest.TestCase):
    def test_selected_opportunity_uses_its_own_symbol_entry_plan(self):
        timer = EA[EA.index("void OnTimer(void)"):]
        selected = timer.index("g_multiSymbolPortfolio.SelectBestOpportunity(selectedOpportunity,120)")
        plan = timer.index("g_multiSymbolPortfolio.BuildEntryPlan(", selected)
        self.assertLess(selected, plan)
        self.assertIn("selectedOpportunity.symbol,selectedOpportunity.direction,g_exit", timer[plan:plan + 700])
        self.assertIn("action=PLAN_ONLY", timer[plan:plan + 1400])

    def test_selected_symbol_flows_through_its_own_pretrade_gate_and_adaptive_sizing(self):
        timer = EA[EA.index("void OnTimer(void)"):]
        start = timer.index("g_multiSymbolPortfolio.BuildEntryPlan(")
        end = timer.index("AxObserveGapHour();", start)
        plan = timer[start:end]
        self.assertIn("g_multiSymbolRiskRegistry.PreTradeAllowed(", plan)
        self.assertIn("g_adaptiveSurvivalCapacity.CalculateKnownRemainingRiskMoney(", plan)
        self.assertIn("g_multiSymbolRiskRegistry.CalculateLotSizeFromMoney(", plan)
        self.assertIn("selectedOpportunity.symbol,candidateEntry,candidateStop", plan)
        self.assertIn("action=PLAN_ONLY", plan)

    def test_planning_path_does_not_claim_to_submit_orders(self):
        timer = EA[EA.index("void OnTimer(void)"):]
        start = timer.index("g_multiSymbolPortfolio.BuildEntryPlan(")
        end = timer.index("AxObserveGapHour();", start)
        plan = timer[start:end]
        self.assertNotIn("OpenMarket(", plan)
        self.assertIn("action=PLAN_ONLY", plan)
        self.assertIn("independent per-symbol decision, risk, campaign and exit routing is not yet integrated", EA)


if __name__ == "__main__":
    unittest.main(verbosity=2)
