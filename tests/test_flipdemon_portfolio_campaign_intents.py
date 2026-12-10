"""Regression contracts for portfolio-scoped durable campaign intents."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
REGISTRY = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolCampaignIntentRegistry.mqh").read_text(encoding="utf-8")
JOURNAL = (ROOT / "MQL5/Include/AutopsyX/CampaignIntentJournal.mqh").read_text(encoding="utf-8")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


class PortfolioCampaignIntentTests(unittest.TestCase):
    def test_each_symbol_owns_a_separate_durable_journal(self):
        self.assertIn('CCampaignIntentJournal m_journals[];', REGISTRY)
        self.assertIn('m_journals[m_count].Init(magic,symbol)', REGISTRY)
        self.assertIn('FindSymbol(intent.symbol)', REGISTRY)
        self.assertIn('m_journals[index].CreateIntent(intent)', REGISTRY)
        self.assertIn('m_journals[index].BuildBrokerComment(intentId,fullMargin)', REGISTRY)
        self.assertIn('m_journals[index].BindOrder(intentId,orderTicket)', REGISTRY)

    def test_intent_journal_requires_prepared_record_and_exact_broker_binding(self):
        self.assertIn('WriteEvent(item,"PREPARE")', JOURNAL)
        self.assertIn('WriteEvent(item,"BIND")', JOURNAL)
        self.assertIn('ORDER_COMMENT', JOURNAL)
        self.assertIn('ORDER_MAGIC', JOURNAL)
        self.assertIn('ORDER_SYMBOL', JOURNAL)
        self.assertIn('ORDER_VOLUME_INITIAL', JOURNAL)
        self.assertIn('ORDER_SL', JOURNAL)
        self.assertIn('tokenMatches!=1', JOURNAL)

    def test_ea_initializes_and_retries_unresolved_portfolio_intents(self):
        self.assertIn('g_multiSymbolCampaignIntentRegistry.Init(portfolioSymbols,InpMagicNumber)', EA)
        self.assertIn('g_multiSymbolCampaignIntentRegistry.ReconcilePreparedOrders(', EA)
        self.assertIn('g_multiSymbolCampaignIntentRegistry.HasUnresolvedIntent()', EA)
        self.assertIn('g_multiSymbolCampaignIntentRegistry.Deinit();', EA)
        timer = EA[EA.index('void OnTimer(void)'):]
        self.assertIn('g_multiSymbolCampaignIntentReady &&', timer)
        self.assertIn('g_recoveryReady=false;', timer)


if __name__ == "__main__":
    unittest.main(verbosity=2)
