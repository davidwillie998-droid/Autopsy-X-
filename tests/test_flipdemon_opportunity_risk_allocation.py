"""Regression contracts for opportunity-weighted account-flipping allocation."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8-sig")
ALLOCATOR = (ROOT / "MQL5/Include/AutopsyX/OpportunityRiskAllocator.mqh").read_text(encoding="utf-8-sig")
RISK = (ROOT / "MQL5/Include/AutopsyX/RiskEngine.mqh").read_text(encoding="utf-8-sig")
ACCOUNT_FLIP = (ROOT / "MQL5/Include/AutopsyX/AccountFlipEngine.mqh").read_text(encoding="utf-8-sig")


class OpportunityRiskAllocationTests(unittest.TestCase):
    def test_allocator_uses_directional_score_and_score_separation(self):
        self.assertIn("selectedScore/100.0", ALLOCATOR)
        self.assertIn("score.scoreGap/100.0", ALLOCATOR)
        self.assertIn("0.40*directionalStrength", ALLOCATOR)
        self.assertIn("0.25*separationStrength", ALLOCATOR)
        self.assertIn("0.35*confidenceStrength", ALLOCATOR)
        self.assertIn("MathPow(evidence,1.15)", ALLOCATOR)
        self.assertIn("score.confidence", ALLOCATOR)

    def test_allocator_never_creates_or_exceeds_monetary_capacity(self):
        self.assertIn("allocationFraction=AxClampD", ALLOCATOR)
        self.assertIn("0.0,1.0", ALLOCATOR)
        self.assertIn("remainingNewRiskMoney*\n                                      opportunityAllocationFraction", EA)
        self.assertIn("opportunityRiskBudgetMoney", EA)

    def test_allocator_is_wired_before_symbol_specific_lot_sizing(self):
        allocation = EA.index("g_opportunityRiskAllocator.Calculate(")
        sizing = EA.index("g_multiSymbolRiskRegistry.CalculateLotSizeFromMoney(", allocation)
        self.assertLess(allocation, sizing)
        self.assertIn("#include <AutopsyX/OpportunityRiskAllocator.mqh>", EA)

    def test_loss_streak_count_lockout_is_disabled_by_default(self):
        self.assertIn("InpMaxConsecutiveLosses    = 0", EA)
        self.assertIn("m_maxConsecutiveLosses>0 &&", RISK)

    def test_equity_milestones_do_not_reduce_allocation(self):
        method = ACCOUNT_FLIP.split("MultiplierForMilestone", 1)[1].split("public:", 1)[0]
        self.assertIn("return(1.00);", method)
        self.assertNotIn("return(0.", method)

    def test_no_fixed_trade_count_or_position_count_cap_is_introduced(self):
        self.assertIn("InpMaxFlipsPerDay          = 0", EA)
        self.assertIn("InpMaxTradesPerRollingPeriod = 0", EA)
        self.assertNotIn("InpMaxOpenPositions", EA)
        self.assertNotIn("InpMaxPositionsPerSymbol", EA)


if __name__ == "__main__":
    unittest.main(verbosity=2)
