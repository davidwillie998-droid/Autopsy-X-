"""Durable, idempotent per-symbol campaign outcome recovery contracts."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
RISK = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolRiskRegistry.mqh").read_text(encoding="utf-8")
FULL_CLOSE = (ROOT / "MQL5/Include/AutopsyX/HedgingFullCloseLedger.mqh").read_text(encoding="utf-8")
PORTFOLIO_LEDGER = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolHedgingFullCloseLedger.mqh").read_text(encoding="utf-8")


class PortfolioCampaignOutcomeRecoveryTests(unittest.TestCase):
    def test_risk_registry_deduplicates_by_symbol_and_position_identifier(self):
        self.assertIn("bool RegisterTradeClosedOnce(", RISK)
        self.assertIn("m_appliedCloseIdentifiers[i]==positionIdentifier", RISK)
        self.assertIn("m_appliedCloseSymbols[i]==symbol", RISK)
        self.assertIn("m_engines[index].RegisterTradeClosed(netProfit)", RISK)

    def test_full_close_ledger_exposes_ordered_durable_records(self):
        self.assertIn("bool GetAt(const int index,SAxFullCloseLedgerRecord &recordOut) const", FULL_CLOSE)
        self.assertIn("recordOut=m_records[index]", FULL_CLOSE)
        self.assertIn("bool GetAt(const int index,SAxFullCloseLedgerRecord &recordOut) const", PORTFOLIO_LEDGER)
        self.assertIn("m_ledgers[i].GetAt(offset,recordOut)", PORTFOLIO_LEDGER)

    def test_startup_replays_every_confirmed_close_before_entries_can_resume(self):
        self.assertIn("bool AxReplayPortfolioClosedCampaignOutcomes(void)", EA)
        self.assertIn("g_hedgingFullCloseLedger.GetAt(i,record)", EA)
        self.assertIn("record.symbol,record.positionIdentifier,record.netProfit", EA)
        self.assertIn("RestoreTradeClosedOnce(", EA)
        self.assertIn("RestoreTradeClosed(const double netProfit)", (ROOT / "MQL5/Include/AutopsyX/RiskEngine.mqh").read_text(encoding="utf-8"))
        init = EA[EA.index("int OnInit(void)"):]
        ledger_init = init.index("g_hedgingFullCloseLedger.Init(")
        replay = init.index("AxReplayPortfolioClosedCampaignOutcomes()")
        housekeeping = init.index("g_risk.OnTickHousekeeping()")
        self.assertLess(ledger_init, replay)
        self.assertLess(replay, housekeeping)
        self.assertIn("return(INIT_FAILED)", init[replay:housekeeping])

    def test_live_finalization_applies_outcome_only_after_ledger_verification(self):
        start = EA.index("bool AxFinalizeHedgingFullClose(")
        end = EA.index("bool AxRecoverLockedHedgingFullCloseActions", start)
        finalizer = EA[start:end]
        verified = finalizer.index("g_hedgingFullCloseLedger.Find(")
        applied = finalizer.index("RegisterTradeClosedOnce(")
        cleanup = finalizer.index("RemoveOpenSetupByPositionIdentifier")
        self.assertLess(verified, applied)
        self.assertLess(applied, cleanup)
        self.assertIn("verified.symbol,verified.positionIdentifier,verified.netProfit", finalizer)


if __name__ == "__main__":
    unittest.main(verbosity=2)
