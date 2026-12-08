"""Point-in-time contract tests for macro swing holding evidence."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
HEADER = ROOT / "MQL5/Include/AutopsyX/MacroSwingHoldingIntelligence.mqh"


class MacroSwingHoldingContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = HEADER.read_text(encoding="utf-8-sig")

    def test_header_guard_and_observational_scope(self):
        self.assertIn("#ifndef AX_MACROSWINGHOLDINGINTELLIGENCE_MQH", self.source)
        self.assertIn("#endif // AX_MACROSWINGHOLDINGINTELLIGENCE_MQH", self.source)
        self.assertIn("Advisory only", self.source)
        self.assertIsNone(re.search(r"\b(OrderSend|PositionOpen|CTrade)\b", self.source))

    def test_all_evidence_carries_point_in_time_provenance(self):
        for field in ("observationTime", "publicationTime", "receivedTime",
                      "periodEndTime", "sampleCount", "confidence"):
            self.assertIn(field, self.source)

    def test_future_publication_and_receipt_are_rejected(self):
        self.assertIn("item.publicationTime>asOf", self.source)
        self.assertIn("item.receivedTime>asOf", self.source)
        self.assertIn("item.receivedTime<item.publicationTime", self.source)

    def test_stale_records_are_rejected(self):
        self.assertIn("(long)(asOf-item.publicationTime)>m_maxAgeSeconds", self.source)

    def test_quarterly_shift_and_seasonality_require_completed_history(self):
        self.assertIn("AX_MACRO_SWING_QUARTERLY_SHIFT", self.source)
        self.assertIn("const SAxMacroSwingObservation &quarterly", self.source)
        self.assertIn("SAxMacroSwingObservation items[4]", self.source)
        self.assertIn("bool requiresCompletedHistory=(i>=2)", self.source)
        self.assertIn("item.periodEndTime>asOf", self.source)
        self.assertIn("item.sampleCount<m_minCompletedHistorySamples", self.source)

    def test_unavailable_evidence_is_neutral_and_non_authoritative(self):
        self.assertIn("AX_MACRO_SWING_DIR_NEUTRAL", self.source)
        self.assertIn("MACRO_EVIDENCE_UNAVAILABLE_OR_STALE", self.source)
        self.assertIn("macroAligned", self.source)
        self.assertIn("macroOpposed", self.source)


if __name__ == "__main__":
    unittest.main(verbosity=2)
