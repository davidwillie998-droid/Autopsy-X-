"""Source-contract tests for the MQL5 circular block-bootstrap engine.

These tests verify the MQL5 source contract. They are not a substitute for
native MetaEditor compilation or Strategy Tester execution.
"""
from __future__ import annotations

from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
SOURCE = (ROOT / "MQL5/Include/AutopsyX/MonteCarlo.mqh").read_text(
    encoding="utf-8-sig"
)


class MonteCarloBlockBootstrapContractTests(unittest.TestCase):
    def test_existing_run_call_signature_remains_source_compatible(self):
        self.assertIn(
            "Run(const double &rMultiples[],const int simulations=1000,const int blockSize=5,const uint seed=0) const",
            SOURCE,
        )
        # The original three arguments remain in their original order and
        # retain defaults, so existing call sites remain source-compatible.
        self.assertIn("const int simulations=1000,const int blockSize=5,const uint seed=0", SOURCE)
        self.assertIn("rep.blockSize=blockSize;", SOURCE)

    def test_samples_contiguous_circular_blocks_not_individual_trades(self):
        self.assertIn("while(t<rep.sampleTrades)", SOURCE)
        self.assertIn("RandomIndex(rep.sampleTrades,blockStart)", SOURCE)
        self.assertIn("(blockStart+offset)%rep.sampleTrades", SOURCE)
        self.assertIn("offset<blockSize && t<rep.sampleTrades", SOURCE)
        self.assertNotIn("int idx = (int)MathRand() % rep.sampleTrades", SOURCE)

    def test_invalid_samples_and_block_sizes_fail_closed(self):
        self.assertIn("if(blockSize<1 || blockSize>rep.sampleTrades)", SOURCE)
        self.assertIn("if(!MathIsValidNumber(rMultiples[validationIndex]))", SOURCE)
        self.assertIn("Invalid non-finite R-multiple", SOURCE)
        self.assertIn("Random index generation failed during block bootstrap", SOURCE)

    def test_random_start_index_uses_rejection_sampling(self):
        self.assertIn("const long range=1073741824;", SOURCE)
        self.assertIn("const long limit=range-(range%upperExclusive);", SOURCE)
        self.assertIn("if(raw<limit)", SOURCE)
        self.assertIn("raw%upperExclusive", SOURCE)

    def test_result_buffer_allocation_is_checked(self):
        self.assertIn("ArrayResize(ddResults,simulations)!=simulations", SOURCE)
        self.assertIn("ArrayResize(streakResults,simulations)!=simulations", SOURCE)
        self.assertIn("ArrayResize(retResults,simulations)!=simulations", SOURCE)

    def test_report_only_boundary_is_preserved(self):
        self.assertIn("REPORT ONLY", SOURCE)
        self.assertNotIn("CTrade", SOURCE)
        self.assertNotIn("OrderSend(", SOURCE)
        self.assertNotIn("PositionOpen(", SOURCE)
        self.assertNotIn("survivalRiskBudgetMoney", SOURCE)


if __name__ == "__main__":
    unittest.main()
