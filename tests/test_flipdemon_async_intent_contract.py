from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]
JOURNAL = ROOT / "MQL5" / "Include" / "AutopsyX" / "CampaignIntentJournal.mqh"
REGISTRY = ROOT / "MQL5" / "Include" / "AutopsyX" / "MultiSymbolCampaignIntentRegistry.mqh"
EA = ROOT / "MQL5" / "Experts" / "AutopsyX" / "AutopsyX_FlipDemon_Extreme.mq5"


class AsyncIntentFoundationTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.journal = JOURNAL.read_text(encoding="utf-8")
        cls.registry = REGISTRY.read_text(encoding="utf-8")
        cls.ea = EA.read_text(encoding="utf-8")

    def test_reservation_id_used_by_journal_is_declared_in_intent_record(self):
        record = self.journal.split("struct SAxCampaignIntent", 1)[1].split("};", 1)[0]
        self.assertIn("string   reservationId;", record)
        self.assertIn("item.reservationId", self.journal)
        self.assertIn('"RESERVE"', self.journal)

    def test_prepared_intent_is_durable_before_broker_submission(self):
        create = self.ea.find("g_multiSymbolCampaignIntentRegistry.CreateIntent(")
        submit = self.ea.find("g_exec.OpenMarket(")
        self.assertGreaterEqual(create, 0)
        self.assertGreaterEqual(submit, 0)
        self.assertLess(create, submit)

    def test_async_submission_is_not_misrepresented_as_implemented(self):
        engine = (ROOT / "MQL5" / "Include" / "AutopsyX" / "ExecutionEngine.mqh").read_text(encoding="utf-8")
        self.assertIn("m_trade.SetAsyncMode(false);", engine)
        self.assertNotIn("OrderSendAsync(", engine)


if __name__ == "__main__":
    unittest.main()
