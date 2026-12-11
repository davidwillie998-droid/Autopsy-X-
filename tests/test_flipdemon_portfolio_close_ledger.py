"""Regression contract for durable multi-symbol campaign close accounting."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
LEDGER = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolHedgingFullCloseLedger.mqh").read_text(encoding="utf-8")
SYMBOL_LEDGER = (ROOT / "MQL5/Include/AutopsyX/HedgingFullCloseLedger.mqh").read_text(encoding="utf-8")
RISK = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolRiskRegistry.mqh").read_text(encoding="utf-8")


class PortfolioCloseLedgerTests(unittest.TestCase):
    def test_full_close_record_is_routed_by_symbol_and_portfolio_magic(self):
        start = LEDGER.index("bool Record(const SAxFullCloseLedgerRecord &record)")
        end = LEDGER.index("bool Find(", start)
        record = LEDGER[start:end]
        self.assertIn("record.magic!=m_magic", record)
        self.assertIn("int index=FindSymbol(record.symbol);", record)
        self.assertIn("FULL_CLOSE_SYMBOL_OUTSIDE_CONFIGURED_PORTFOLIO", record)
        self.assertIn("m_ledgers[index].Record(record)", record)

    def test_position_identifier_lookup_rejects_cross_symbol_duplicates(self):
        start = LEDGER.index("bool Find(const ulong positionIdentifier")
        end = LEDGER.index("bool GetAt(", start)
        lookup = LEDGER[start:end]
        self.assertIn("if(found) return(false);", lookup)
        self.assertIn("recordOut=candidate;", lookup)

    def test_symbol_ledger_accepts_only_identical_retries_for_existing_position(self):
        start = SYMBOL_LEDGER.index("bool Record(const SAxFullCloseLedgerRecord &record)")
        end = SYMBOL_LEDGER.index("bool Find(", start)
        record = SYMBOL_LEDGER[start:end]
        self.assertIn("if(index>=0) return(SameRecord(m_records[index],record));", record)
        self.assertIn("if(Rewrite()) return(true);", record)
        self.assertIn("m_count--;", record)

    def test_full_close_is_durable_and_verified_before_risk_application_or_cleanup(self):
        start = EA.index("bool AxFinalizeHedgingFullClose(")
        end = EA.index("// Restart/tick recovery", start)
        finalize = EA[start:end]
        ledger_write = finalize.index("g_hedgingFullCloseLedger.Record(finalRecord)")
        ledger_verify = finalize.index("g_hedgingFullCloseLedger.Find(saved.positionIdentifier,verified)")
        risk_apply = finalize.index("g_multiSymbolRiskRegistry.RegisterTradeClosedOnce(")
        state_remove = finalize.index("g_positionStateRegistry.Remove(saved.positionIdentifier)")
        virtual_remove = finalize.index("g_virtualExitRegistry.Remove(saved.positionIdentifier)")
        self.assertLess(ledger_write, ledger_verify)
        self.assertLess(ledger_verify, risk_apply)
        self.assertLess(risk_apply, state_remove)
        self.assertLess(state_remove, virtual_remove)

    def test_restart_replay_restores_historical_streak_without_new_trade_timestamps(self):
        start = EA.index("bool AxReplayPortfolioClosedCampaignOutcomes(void)")
        end = EA.index("bool AxFinalizeHedgingFullClose(", start)
        replay = EA[start:end]
        self.assertIn("g_hedgingFullCloseLedger.GetAt(i,record)", replay)
        self.assertIn("g_multiSymbolRiskRegistry.RestoreTradeClosedOnce(", replay)
        self.assertNotIn("RegisterTradeClosedOnce(", replay)
        self.assertIn("record.symbol,record.positionIdentifier,record.netProfit", replay)


    def test_existing_campaign_lifecycle_is_a_fail_closed_gate_before_portfolio_entries(self):
        timer_start = EA.index("void OnTimer(void)")
        timer_end = EA.index("//+------------------------------------------------------------------+", timer_start)
        timer = EA[timer_start:timer_end]
        reconcile = timer.index("AxReconcileConfirmedPortfolioFills();")
        manage = timer.index("if(!AxProcessOffChartPositionLifecycle())")
        rank = timer.index("GetRankedOpportunities(portfolioOpportunities,120)")
        execute = timer.index("AxExecutePortfolioOpportunity(selectedOpportunity)")
        self.assertLess(reconcile, manage)
        self.assertLess(manage, rank)
        self.assertLess(rank, execute)
        failure_gate = timer[manage:rank]
        self.assertIn("return;", failure_gate)
        self.assertIn("new orders blocked for this cycle", failure_gate)

    def test_close_outcome_receipts_are_scoped_by_symbol_and_position_identity(self):
        start = RISK.index("bool RegisterTradeClosedOnce(")
        end = RISK.index("bool RestoreTradeClosedOnce(", start)
        register = RISK[start:end]
        self.assertIn("m_appliedCloseIdentifiers[i]==positionIdentifier", register)
        self.assertIn("m_appliedCloseSymbols[i]==symbol", register)
        self.assertIn("m_engines[index].RegisterTradeClosed(netProfit);", register)
        restore_start = RISK.index("bool RestoreTradeClosedOnce(")
        restore_end = RISK.index("void RegisterFlip(", restore_start)
        restore = RISK[restore_start:restore_end]
        self.assertIn("m_engines[index].RestoreTradeClosed(netProfit);", restore)
        self.assertNotIn("RegisterTradeClosed(netProfit)", restore)


if __name__ == "__main__":
    unittest.main(verbosity=2)
