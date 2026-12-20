"""PAPER mode must not bypass unresolved broker or portfolio recovery locks."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


class PaperRecoveryGateTests(unittest.TestCase):
    def test_paper_entry_requires_clean_broker_and_portfolio_recovery(self):
        start = EA.index("bool AxExecutePortfolioPaperOpportunity(")
        end = EA.index("bool AxExecutePortfolioOpportunity(", start)
        gate = EA[start:end]
        required = (
            "g_distributedRecoveryPending",
            "g_campaignIntentRecoveryBlocked",
            "g_portfolioFillReconciliationBlocked",
            "!g_recoveryReady",
            "!g_multiSymbolCampaignIntentReady",
            "!g_multiSymbolCampaignIntentRegistry.IsReady()",
            "g_multiSymbolCampaignIntentRegistry.HasUnresolvedIntent()",
        )
        for condition in required:
            with self.subTest(condition=condition):
                self.assertIn(condition, gate)

    def test_paper_entry_still_uses_virtual_execution_only(self):
        start = EA.index("bool AxExecutePortfolioPaperOpportunity(")
        end = EA.index("bool AxExecutePortfolioOpportunity(", start)
        paper = EA[start:end]
        self.assertIn("g_multiSymbolPaperExecution.Open(", paper)
        self.assertNotIn("m_trade.Buy(", paper)
        self.assertNotIn("m_trade.Sell(", paper)
        self.assertNotIn("OrderSend(", paper)


if __name__ == "__main__":
    unittest.main(verbosity=2)
