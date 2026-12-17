"""Source contracts for one-chart portfolio context lifecycle wiring."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


class PortfolioRuntimeWiringTests(unittest.TestCase):
    def test_portfolio_context_is_included_and_owned_by_ea(self):
        self.assertIn('#include <AutopsyX/MultiSymbolPortfolioContext.mqh>', EA)
        self.assertIn('CMultiSymbolPortfolioContext g_multiSymbolPortfolio;', EA)

    def test_configurable_symbol_universe_defaults_to_chart_symbol(self):
        self.assertIn('input string InpPortfolioSymbols', EA)
        self.assertIn('if(StringLen(portfolioSymbols)==0) portfolioSymbols=_Symbol;', EA)

    def test_contexts_initialize_with_precision_configuration(self):
        self.assertIn('g_multiSymbolPortfolio.Init(portfolioSymbols,InpPrecisionTimeframe,', EA)
        self.assertIn('g_multiSymbolPortfolio.ReadyCount()', EA)

    def test_all_symbol_contexts_update_from_tick_and_timer(self):
        self.assertGreaterEqual(EA.count('g_multiSymbolPortfolio.UpdateAll(false);'), 2)

    def test_context_resources_release_on_deinit(self):
        deinit = EA[EA.index('void OnDeinit(const int reason)'):]
        self.assertIn('g_multiSymbolPortfolio.Release();', deinit)

    def test_timer_reports_each_symbol_score_and_direction_qualification(self):
        timer = EA[EA.index("void OnTimer(void)"):]
        self.assertIn("g_multiSymbolPortfolio.GetSnapshotAt(symbolIndex,symbolSnapshot)", timer)
        self.assertIn("symbolSnapshot.score.buyScore", timer)
        self.assertIn("symbolSnapshot.score.sellScore", timer)
        self.assertIn("symbolSnapshot.allowsBuy", timer)
        self.assertIn("symbolSnapshot.allowsSell", timer)
        self.assertIn("FLIPDEMON PORTFOLIO SCAN", timer)
        self.assertIn("portfolioNow-g_multiSymbolLastScanReport>=60", timer)

    def test_portfolio_lot_sizing_uses_the_same_symbol_owned_market_context(self):
        trend = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolTrendContext.mqh").read_text(encoding="utf-8")
        portfolio = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolPortfolioContext.mqh").read_text(encoding="utf-8")
        timer = EA[EA.index("void OnTimer(void)"):]
        self.assertIn('#include "MultiSymbolRiskRegistry.mqh"', trend)
        self.assertIn("riskRegistry.CalculateLotSizeFromMoney(m_symbol,m_market,", trend)
        self.assertIn("m_contexts[index].CalculateLotSizeFromMoney(", portfolio)
        self.assertIn("g_multiSymbolPortfolio.CalculateLotSizeFromMoney(", timer)
        self.assertIn("g_multiSymbolRiskRegistry,selectedOpportunity.symbol", timer)
        self.assertNotIn("g_multiSymbolRiskRegistry.CalculateLotSizeFromMoney(\n                        selectedOpportunity.symbol", timer)

    def test_off_chart_execution_feedback_is_attributed_to_symbol_risk_ledger(self):
        tx = EA[EA.index("void OnTradeTransaction("):]
        request = tx.index("bool portfolioExecutionRequest=")
        failure = tx.index("g_multiSymbolRiskRegistry.RegisterExecutionFailure(symbol);", request)
        accepted = tx.index("requestAccepted=", request)
        ambiguous = tx.index("requestAmbiguous=", request)
        self.assertLess(request, accepted)
        self.assertLess(accepted, ambiguous)
        self.assertLess(ambiguous, failure)
        self.assertIn("request.action==TRADE_ACTION_DEAL", tx[request:failure])
        persist_start = EA.index("bool AxPersistConfirmedPortfolioPosition(")
        persist_end = EA.index("void AxReconcileConfirmedPortfolioFills(", persist_start)
        persist = EA[persist_start:persist_end]
        self.assertIn("RegisterExecutionSuccessOnce(symbol,positionId)", persist)
        self.assertIn("RegisterTradeClosedOnce(", EA)

    def test_live_and_paper_portfolio_execution_are_wired_separately(self):
        self.assertIn("AxExecutePortfolioOpportunity(selectedOpportunity);", EA)
        router = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolExecutionRouter.mqh").read_text(encoding="utf-8")
        self.assertIn("OpenMarketWithOrderTicket(", router)
        self.assertIn("AxExecutePortfolioPaperOpportunity(selectedOpportunity", EA)
        self.assertIn("g_multiSymbolPaperExecution.Manage(", EA)
        self.assertIn("MULTI-SYMBOL PAPER READY", EA)
        self.assertIn("MULTI-SYMBOL LIVE:", EA)

    def test_portfolio_fails_closed_when_no_symbol_context_was_created(self):
        portfolio = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolPortfolioContext.mqh").read_text(encoding="utf-8")
        self.assertIn("int viableContextCount=0;", portfolio)
        self.assertIn("bool contextInitialized=m_contexts[m_count].IsInitialized();", portfolio)
        self.assertIn("if(contextInitialized)", portfolio)
        self.assertIn('m_lastError="NO_INITIALIZED_SYMBOL_CONTEXTS";', portfolio)
        self.assertIn("if(viableContextCount<=0)", portfolio)

    def test_unready_history_context_can_recover_without_disabling_other_symbols(self):
        portfolio = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolPortfolioContext.mqh").read_text(encoding="utf-8")
        self.assertIn("bool contextInitialized=m_contexts[m_count].IsInitialized();", portfolio)
        self.assertIn("if(!ready)", portfolio)
        self.assertIn("m_contexts[i].Update(force)", portfolio)
        self.assertIn("if(m_contexts[i].Update(force))", portfolio)
        self.assertIn("m_readyCount++;", portfolio)

    def test_partial_profit_execution_path_is_removed(self):
        self.assertNotIn("#define AX_ENABLE_PARTIAL_PROFIT_EXITS", EA)
        self.assertNotIn("bool AxManageHedgingPartialCloseTickets(", EA)
        self.assertNotIn("void AxExecutePartialClose(", EA)
        self.assertNotIn("g_exec.ClosePartial(", EA)
        self.assertNotIn("AxRetryPendingPartialClose", EA)
        self.assertIn("AxRecoverLockedPartialCloseActions()", EA)
        recovery = EA[EA.index("bool AxRecoverLockedPartialCloseActions"):
                      EA.index("bool AxBuildHedgingFullCloseRecord")]
        self.assertNotIn("OrderSend(", recovery)
        self.assertNotIn("g_exec.ClosePartial(", recovery)

    def test_trailing_stop_execution_is_not_enabled(self):
        self.assertNotIn("InpUseTrailing", EA)
        self.assertNotIn("InpTrailing", EA)
        self.assertNotIn("trailingActive=true", EA)
        self.assertNotIn("AX_EXIT_TRAILING", EA)
        self.assertNotIn("TRAILING_STOP", EA)


if __name__ == "__main__":
    unittest.main(verbosity=2)

    def test_hedging_manager_can_snapshot_all_symbols_owned_by_magic(self):
        manager = (ROOT / "MQL5/Include/AutopsyX/HedgingPositionManager.mqh").read_text(encoding="utf-8")
        self.assertIn("bool RefreshAll(const ulong magic)", manager)
        self.assertIn("RefreshInternal(\"\",magic,true)", manager)
        self.assertIn("positionMagic!=magic || (!allSymbols && positionSymbol!=symbol)", manager)
        self.assertIn("SymbolInfoTick(p.symbol,positionTick)", manager)

    def test_portfolio_lifecycle_uses_account_wide_hedging_snapshots(self):
        self.assertNotIn("g_hedgingPositionManager.Refresh(_Symbol,InpMagicNumber)", EA)
        self.assertGreaterEqual(EA.count("g_hedgingPositionManager.RefreshAll(InpMagicNumber)"), 9)
