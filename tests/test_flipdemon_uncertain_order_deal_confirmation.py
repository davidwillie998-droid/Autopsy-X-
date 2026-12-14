"""Regression contracts for uncertain broker-order recovery evidence."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
JOURNAL = (ROOT / "MQL5/Include/AutopsyX/CampaignIntentJournal.mqh").read_text(encoding="utf-8")


class UncertainOrderDealConfirmationTests(unittest.TestCase):
    def test_filled_order_state_alone_cannot_bind_an_intent(self):
        start = JOURNAL.index("double matchingDealVolume=0.0;")
        end = JOURNAL.index("bool CreateIntent(", start)
        recovery = JOURNAL[start:end]
        self.assertIn("dealEntry!=DEAL_ENTRY_IN", recovery)
        self.assertIn("expectedDealType", recovery)
        self.assertIn("dealMagic!=(long)m_magic", recovery)
        self.assertIn("dealSymbol!=intent.symbol", recovery)
        self.assertIn("matchingDealVolume>0.0", recovery)
        self.assertIn("matchingDealVolume<=intent.requestedVolume+dealTolerance", recovery)
        self.assertIn("if(exactOpeningFill)", recovery)
        self.assertNotIn("matchedState==ORDER_STATE_FILLED || matchedState==ORDER_STATE_PARTIAL || hasDeal", recovery)

    def test_all_partial_entry_deals_must_share_one_stable_position_identifier(self):
        start = JOURNAL.index("double matchingDealVolume=0.0;")
        end = JOURNAL.index("bool CreateIntent(", start)
        recovery = JOURNAL[start:end]
        self.assertIn("DEAL_POSITION_ID", recovery)
        self.assertIn("ulong matchingPositionId=0;", recovery)
        self.assertIn("dealPositionId==0", recovery)
        self.assertIn("matchingPositionId!=dealPositionId", recovery)
        self.assertIn("matchingPositionId=dealPositionId;", recovery)
        self.assertIn("matchingPositionId>0 && matchingDealVolume>0.0", recovery)

    def test_partial_open_fill_can_bind_only_with_matching_entry_deals(self):
        start = JOURNAL.index("double matchingDealVolume=0.0;")
        end = JOURNAL.index("bool CreateIntent(", start)
        recovery = JOURNAL[start:end]
        self.assertIn("matchingDealVolume+=dealVolume;", recovery)
        self.assertIn("dealVolume<=0.0 || !MathIsValidNumber(dealVolume)", recovery)
        self.assertIn("dealMetadataMismatch", recovery)
        self.assertIn("matchedState==ORDER_STATE_CANCELED", recovery)
        self.assertLess(recovery.index("matchedState==ORDER_STATE_CANCELED"), recovery.index("if(exactOpeningFill)"))
        self.assertIn("if(brokerOrderStillActive || !brokerOrderTerminal)", recovery)

    def test_unresolved_or_inconsistent_broker_evidence_stays_quarantined(self):
        start = JOURNAL.index("double matchingDealVolume=0.0;")
        end = JOURNAL.index("bool CreateIntent(", start)
        recovery = JOURNAL[start:end]
        self.assertIn("else\n            ambiguousCount++;", recovery)
        self.assertIn("else if(dealMetadataMismatch ||", recovery)


if __name__ == "__main__":
    unittest.main(verbosity=2)
