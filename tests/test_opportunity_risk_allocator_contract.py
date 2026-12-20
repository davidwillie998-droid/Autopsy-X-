from pathlib import Path
import unittest
import re


ROOT = Path(__file__).resolve().parents[1]
EA = ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"
SELECTOR = ROOT / "MQL5/Include/AutopsyX/MultiSymbolAIOpportunitySelector.mqh"
ALLOCATOR = ROOT / "MQL5/Include/AutopsyX/OpportunityRiskAllocator.mqh"


class OpportunityRiskAllocatorContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ea = EA.read_text(encoding="utf-8")
        cls.selector = SELECTOR.read_text(encoding="utf-8")
        cls.allocator = ALLOCATOR.read_text(encoding="utf-8")

    def test_ranked_portfolio_candidate_retains_full_score_evidence(self):
        self.assertIn("SAxScore      score;", self.selector)
        self.assertIn("candidate.score=score;", self.selector)

    def test_allocator_uses_directional_separation_and_calibrated_confidence(self):
        self.assertIn("0.40*directionalStrength", self.allocator)
        self.assertIn("0.25*separationStrength", self.allocator)
        self.assertIn("0.35*confidenceStrength", self.allocator)
        self.assertIn("MathPow(evidence,1.15)", self.allocator)
        self.assertIn("not win probabilities", self.allocator.lower())

    def test_all_entry_and_pyramid_paths_allocate_before_monetary_sizing(self):
        # All entry and pyramid paths use the shared wrapper. The wrapper is
        # the single authority that calls the allocator before monetary sizing.
        self.assertGreaterEqual(self.ea.count("AxCalculateOpportunityAllocation("), 6)
        self.assertEqual(self.ea.count("g_opportunityRiskAllocator.Calculate("), 1)
        self.assertIn("AxCalculateOpportunityAllocation(score,opportunityAllocationFraction", self.ea)
        for budget in (
            "opportunityRiskBudgetMoney",
            "pyramidRiskBudget",
            "opportunityBudget",
        ):
            self.assertIn(budget, self.ea)
        self.assertIn("selectedOpportunity.score", self.ea)
        self.assertIn("entrySnapshot.score", self.ea)
        self.assertIn("pyramidSnapshot.score", self.ea)
        self.assertIn("lockedCampaignSnapshot.score", self.ea)

    def test_opportunity_allocation_only_scales_approved_capacity(self):
        self.assertRegex(self.ea, r"remainingNewRiskMoney\s*\*\s*opportunityAllocationFraction")
        self.assertIn("remainingNewRiskMoney*pyramidAllocation", self.ea)
        self.assertIn("remainingCapacity*opportunityAllocation", self.ea)
        self.assertIn("CalculateKnownRemainingRiskMoney", self.ea)

    def test_hybrid_sizer_does_not_apply_opportunity_evidence_twice(self):
        self.assertIn("double hybridSurvivalBudget=opportunityRiskBudgetMoney;", self.ea)
        self.assertNotIn("hybridOpportunityFactor", self.ea)
        self.assertIn("sizingDecision.riskBudgetMoney=hybridDecision.survivalRiskBudgetMoney;", self.ea)

    def test_pyramid_tier_growth_is_scaled_by_live_opportunity_evidence(self):
        self.assertIn("double AxOpportunityPyramidMultiplier(", self.ea)
        self.assertIn("score.action!=campaignDirection", self.ea)
        self.assertIn("0.40*directionalStrength", self.ea)
        self.assertIn("0.25*separationStrength", self.ea)
        self.assertIn("0.35*confidenceStrength", self.ea)
        self.assertIn("MathPow(evidence,1.25)", self.ea)
        self.assertIn("score.confidence<InpMinConfidenceToEnter", self.ea)
        self.assertGreaterEqual(self.ea.count("AxOpportunityPyramidMultiplier("), 3)
        self.assertIn("MathMin(tierLots,allowedLots)", self.ea)
        self.assertIn("MathMin(candidateLots,survivalAllowedLots)", self.ea)
        self.assertIn("pyramidSnapshot.score.action==campaign.dir", self.ea)

    def test_monetary_stop_distance_sizer_remains_volume_authority(self):
        self.assertIn("CalculateLotSizeFromMoney(", self.ea)
        self.assertIn("OrderCalcProfit", (ROOT / "MQL5/Include/AutopsyX/RiskEngine.mqh").read_text(encoding="utf-8"))
        self.assertIn("NormalizeVolume", (ROOT / "MQL5/Include/AutopsyX/RiskEngine.mqh").read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
