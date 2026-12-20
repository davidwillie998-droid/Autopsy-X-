"""Source-contract tests for the observational swing intelligence layer."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
HEADER = ROOT / "MQL5" / "Include" / "AutopsyX" / "SwingIntelligence.mqh"


class SwingIntelligenceContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = HEADER.read_text(encoding="utf-8-sig")

    def test_header_guard_is_unique_and_well_formed(self):
        self.assertRegex(self.source, r"(?m)^#ifndef AX_SWINGINTELLIGENCE_MQH$")
        self.assertRegex(self.source, r"(?m)^#define AX_SWINGINTELLIGENCE_MQH$")
        self.assertIn("#endif // AX_SWINGINTELLIGENCE_MQH", self.source)

    def test_dynamic_string_result_is_reset_without_zero_memory(self):
        self.assertNotIn("ZeroMemory(out)", self.source)
        self.assertIn('out.reason="SWING_EVIDENCE_INSUFFICIENT"', self.source)

    def test_multitimeframe_evidence_is_explicit_and_closed_bar_stamped(self):
        for field in (
            "w1Direction", "d1Direction", "h4Direction", "h1Direction",
            "m15Direction", "w1ClosedBarTime", "d1ClosedBarTime",
            "h4ClosedBarTime", "h1ClosedBarTime", "m15ClosedBarTime",
        ):
            self.assertIn(field, self.source)

    def test_higher_timeframes_define_thesis_and_m15_only_confirms_timing(self):
        self.assertIn("W1/D1 define strategic direction", self.source)
        self.assertIn("M15 confirms timing only", self.source)
        self.assertIn("evidence.m15TriggerConfirmed", self.source)
        self.assertIn("out.strategicAlignment", self.source)
        self.assertIn("out.tacticalAlignment", self.source)

    def test_invalid_or_missing_provenance_fails_closed(self):
        self.assertIn("CLOSED_BAR_PROVENANCE_MISSING", self.source)
        self.assertIn("return(false);", self.source)
        self.assertIn("SWING_EVIDENCE_INSUFFICIENT", self.source)

    def test_layer_has_no_order_execution_authority(self):
        forbidden = re.compile(r"\b(OrderSend|PositionOpen|Buy\s*\(|Sell\s*\(|CTrade)\b")
        self.assertIsNone(forbidden.search(self.source))
        self.assertIn("observational only", self.source.lower())

    def test_directional_thresholds_are_bounded(self):
        self.assertIn("minDirectionalScore>100", self.source)
        self.assertIn("minAlignmentRatio>1.0", self.source)
        self.assertIn("MathIsValidNumber(minAlignmentRatio)", self.source)


if __name__ == "__main__":
    unittest.main()
