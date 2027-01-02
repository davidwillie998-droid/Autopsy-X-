"""Source-contract tests for opportunity-driven full-capacity allocation.

These checks validate the allocation policy wiring. They do not establish
profitability or replace MetaEditor, Strategy Tester, or broker-forward tests.
"""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
ALLOCATOR = ROOT / "MQL5/Include/AutopsyX/OpportunityRiskAllocator.mqh"


class FullCapacityAllocationTests(unittest.TestCase):
    def test_qualified_opportunity_receives_full_remaining_capacity(self):
        source = ALLOCATOR.read_text(encoding="utf-8")
        self.assertIn("selectedScore<score.minimumScoreToAct", source)
        self.assertIn("score.scoreGap<score.minimumGapToAct", source)
        self.assertIn("score.confidence<=0.0", source)
        self.assertIn("score.confidence>100.0", source)
        self.assertIn("allocationFraction=1.0", source)
        self.assertIn("FULL_REMAINING_SURVIVAL_CAPACITY_ALLOCATED", source)

    def test_invalid_or_neutral_opportunity_is_rejected_before_allocation(self):
        source = ALLOCATOR.read_text(encoding="utf-8")
        neutral = source.index('reason="NO_DIRECTIONAL_OPPORTUNITY"')
        thresholds = source.index("selectedScore<score.minimumScoreToAct")
        full_capacity = source.index("allocationFraction=1.0")
        self.assertLess(neutral, full_capacity)
        self.assertLess(thresholds, full_capacity)

    def test_allocator_does_not_create_survival_capacity(self):
        source = ALLOCATOR.read_text(encoding="utf-8")
        self.assertIn("full remaining monetary survival capacity", source)
        self.assertNotIn("AccountInfoDouble", source)
        self.assertNotIn("AccountInfoInteger", source)


if __name__ == "__main__":
    unittest.main()
