"""Regression contracts for durable broker-confirmed multi-fill recovery."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
JOURNAL = (ROOT / "MQL5/Include/AutopsyX/CampaignDealFillJournal.mqh").read_text(encoding="utf-8")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


class CampaignDealFillJournalTests(unittest.TestCase):
    def test_deal_ledger_persists_full_broker_fill_identity(self):
        for field in ("dealTicket", "orderTicket", "positionIdentifier", "symbol",
                      "direction", "volume", "price", "timeMsc", "intentId"):
            self.assertIn(field, JOURNAL)
        self.assertIn("AXDF|1|", JOURNAL)
        self.assertIn("HashText(payload)", JOURNAL)
        self.assertIn("FileFlush(m_handle)", JOURNAL)

    def test_replay_rejects_sequence_gaps_corruption_and_duplicate_deal_tickets(self):
        self.assertIn("sequence!=previous+1", JOURNAL)
        self.assertIn("FindDeal(fill.dealTicket)>=0", JOURNAL)
        self.assertIn("HashText(StringSubstr(line,0,delimiter))", JOURNAL)

    def test_duplicate_deal_callback_is_idempotent_but_conflicting_data_fails(self):
        self.assertIn("int existing=FindDeal(fill.dealTicket);", JOURNAL)
        self.assertIn("old.orderTicket==fill.orderTicket", JOURNAL)
        self.assertIn("old.positionIdentifier==fill.positionIdentifier", JOURNAL)
        self.assertIn("old.intentId==fill.intentId", JOURNAL)

    def test_multi_fill_aggregate_is_reconciled_to_broker_history(self):
        self.assertIn("AggregateOrder(const ulong orderTicket", JOURNAL)
        self.assertIn("volume+=m_fills[i].volume;", JOURNAL)
        self.assertIn("journaledEntryVolume-entryVolume", EA)
        self.assertIn("journaledDealCount", EA)

    def test_every_opening_deal_is_written_under_exact_bound_campaign_intent(self):
        start = EA.index("bool AxPersistConfirmedPortfolioPosition")
        end = EA.index("void AxReconcileConfirmedPortfolioFills", start)
        helper = EA[start:end]
        self.assertIn("FindByOrderTicket(openingOrder,intent)", helper)
        self.assertIn("HistoryDealGetInteger(dealTicket,DEAL_ENTRY)!=DEAL_ENTRY_IN", helper)
        self.assertIn("fill.dealTicket=dealTicket;", helper)
        self.assertIn("fill.orderTicket!=openingOrder", helper)
        self.assertIn("fill.positionIdentifier!=positionId", helper)
        self.assertIn("fill.intentId=intent.intentId;", helper)
        self.assertIn("g_campaignDealFillJournal.Record(fill)", helper)

    def test_deal_journal_is_initialized_before_recovery_and_released(self):
        self.assertIn("g_campaignDealFillJournal.Init(InpMagicNumber,dealJournalSymbols)", EA)
        self.assertIn("!g_campaignDealFillJournal.IsReady()", EA)
        self.assertIn("g_campaignDealFillJournal.Deinit();", EA)


if __name__ == "__main__":
    unittest.main(verbosity=2)
