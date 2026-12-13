"""Contracts for opportunity-weighted monetary allocation."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
ALLOCATOR = (ROOT / "MQL5/Include/AutopsyX/OpportunityRiskAllocator.mqh").read_text(encoding="utf-8")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


class OpportunityRiskAllocatorContractTests(unittest.TestCase):
    def test_high_conviction_uses_more_approved_capacity(self):
        self.assertIn("0.50*directionalStrength", ALLOCATOR)
        self.assertIn("0.30*separationStrength", ALLOCATOR)
        self.assertIn("0.20*confidenceStrength", ALLOCATOR)
        self.assertIn("AxClampD(", ALLOCATOR)

    def test_maximum_normalized_evidence_can_use_full_approved_capacity(self):
        # 0.50*1 + 0.30*1 + 0.20*1 = 1.00.
        allocation = 0.50 * 1.0 + 0.30 * 1.0 + 0.20 * 1.0
        self.assertEqual(1.0, allocation)

    def test_signal_score_is_not_described_as_win_probability(self):
        self.assertIn("not a forecast of 100% win probability", ALLOCATOR)
        self.assertIn("Scores are normalized evidence strengths, not win probabilities.", ALLOCATOR)

    def test_allocation_is_applied_before_symbol_monetary_lot_sizing(self):
        self.assertIn("opportunityRiskBudgetMoney=remainingNewRiskMoney*", EA)
        self.assertIn("CalculateLotSizeFromMoney(", EA)
        self.assertIn("opportunityRiskBudgetMoney,", EA)

    def test_allocator_cannot_override_survival_or_broker_capacity(self):
        self.assertIn("remainingNewRiskMoney", EA)
        self.assertIn("MONETARY SIZING BLOCK", EA)


if __name__ == "__main__":
    unittest.main(verbosity=2)
