"""Regression contract for selected-symbol entry-plan integration."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
TREND = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolTrendContext.mqh").read_text(encoding="utf-8")
PORTFOLIO = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolPortfolioContext.mqh").read_text(encoding="utf-8")
SELECTOR = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolAIOpportunitySelector.mqh").read_text(encoding="utf-8")


class PortfolioEntryPlanRuntimeTests(unittest.TestCase):
    def test_selected_opportunity_uses_its_own_symbol_entry_plan(self):
        timer = EA[EA.index("void OnTimer(void)"):]
        selected = timer.index("g_multiSymbolPortfolio.GetRankedOpportunities(portfolioOpportunities,120)")
        plan = timer.index("g_multiSymbolPortfolio.BuildEntryPlan(", selected)
        self.assertLess(selected, plan)
        self.assertIn("selectedOpportunity.symbol,selectedOpportunity.direction,g_exit", timer[plan:plan + 700])
        self.assertIn("action=PLAN_ONLY", timer[plan:plan + 1400])

    def test_selected_symbol_flows_through_its_own_pretrade_gate_and_adaptive_sizing(self):
        timer = EA[EA.index("void OnTimer(void)"):]
        start = timer.index("g_multiSymbolPortfolio.BuildEntryPlan(")
        end = timer.index("AxObserveGapHour();", start)
        plan = timer[start:end]
        self.assertIn("g_multiSymbolRiskRegistry.PreTradeAllowed(", plan)
        self.assertIn("g_adaptiveSurvivalCapacity.CalculateKnownRemainingRiskMoney(", plan)
        self.assertIn("g_multiSymbolPortfolio.CalculateLotSizeFromMoney(", plan)
        self.assertIn("g_multiSymbolRiskRegistry,selectedOpportunity.symbol", plan)
        self.assertIn("riskRegistry.CalculateLotSizeFromMoney(m_symbol,m_market,", TREND)
        self.assertIn("selectedOpportunity.symbol,selectedOpportunity.direction,g_exit,", plan)
        self.assertIn("action=PLAN_ONLY", plan)

    def test_ranked_fallback_skips_rejected_candidates_and_submits_only_one(self):
        self.assertIn("SAxAIOpportunity m_candidates[];", SELECTOR)
        self.assertIn("bool IsBetter(", SELECTOR)
        self.assertIn("bool GetAt(const int rank", SELECTOR)
        self.assertIn("m_candidates[insertAt]=candidate;", SELECTOR)
        self.assertIn("int GetRankedOpportunities(", PORTFOLIO)
        self.assertIn("selector.GetAt(rank,opportunities[rank])", PORTFOLIO)

        timer = EA[EA.index("void OnTimer(void)"):]
        self.assertIn("for(int candidateIndex=0;candidateIndex<portfolioOpportunityCount;candidateIndex++)", timer)
        self.assertIn("!g_multiSymbolBrokerPreflight.ValidateMarketEntry(", timer)
        self.assertIn("InpExecutionMode!=AX_EXEC_PAPER", timer)
        self.assertIn("continue;", timer)
        self.assertIn("portfolioPlanApproved=true;", timer)
        self.assertIn("AxExecutePortfolioOpportunity(selectedOpportunity);", timer)
        self.assertIn("break;", timer)

    def test_held_positions_use_symbol_owned_w1_d1_h4_exit_authority(self):
        start = TREND.index("bool EvaluateHoldingExit(")
        end = TREND.index("string Symbol(void)", start)
        evaluator = TREND[start:end]
        self.assertIn("m_w1Ready || !m_d1Ready || !m_h4Ready", evaluator)
        self.assertIn("w1Snapshot.bias==AX_W1_BEARISH", evaluator)
        self.assertIn("d1Snapshot.bias==AX_D1_BEARISH", evaluator)
        self.assertIn("h4Bias==AX_DIR_SELL", evaluator)
        self.assertIn("w1Snapshot.bias==AX_W1_BULLISH", evaluator)
        self.assertIn("d1Snapshot.bias==AX_D1_BULLISH", evaluator)
        self.assertIn("h4Bias==AX_DIR_BUY", evaluator)
        self.assertIn("opposingStructureCount==3", evaluator)
        self.assertIn("AxMacroConfirmsStructuralReversal", evaluator)
        self.assertNotIn("iClose(m_symbol,m_regimeTimeframe,1)", evaluator)
        self.assertIn("exitEngine.Evaluate(state,thesisInvalidated)", evaluator)
        self.assertNotIn("AX_VWAP_EXIT_OFF", evaluator)
        self.assertIn("alignedStructureCount<2 && opposingStructureCount<2", evaluator)
        self.assertIn("macroConfirmedReversal", evaluator)

    def test_portfolio_routes_exit_evaluation_to_matching_symbol_context(self):
        self.assertIn("m_contexts[index].EvaluateHoldingExit(state,exitEngine", PORTFOLIO)
        start = EA.index("bool AxManageHedgingSignalExitTickets")
        end = EA.index("bool AxManageHedgingVirtualExitTickets", start)
        manager = EA[start:end]
        self.assertNotIn("if(live.symbol!=_Symbol)", manager)
        self.assertIn("g_multiSymbolPortfolio.EvaluateHoldingExit(", manager)
        self.assertIn("live.symbol,saved.state,g_exit", manager)

    def test_off_chart_positions_are_managed_from_timer_without_chart_ticks(self):
        start = EA.index("bool AxProcessOffChartPositionLifecycle(void)")
        end = EA.index("void OnTimer(void)", start)
        timer_manager = EA[start:end]
        timer = EA[EA.index("void OnTimer(void)"):]
        self.assertIn("g_hedgingPositionManager.RefreshAll(InpMagicNumber)", timer_manager)
        self.assertIn("AxManageHedgingVirtualExitTickets()", timer_manager)
        self.assertIn("g_risk.IsKilled() || g_risk.DailyLossLimitBreached()", timer_manager)
        self.assertIn("AxCloseOneHedgingPositionForRiskShutdown()", timer_manager)
        self.assertIn("AxManageHedgingSignalExitTickets(closeAttempted,!multiSymbolMode)", timer_manager)
        self.assertIn("!multiSymbolMode)", timer_manager)
        self.assertIn("g_multiSymbolPortfolio.EvaluateHoldingExit(", EA)
        self.assertIn("if(!AxProcessOffChartPositionLifecycle())", timer)
        self.assertIn("if(offChartOnly && live.symbol==_Symbol)", EA)

    def test_single_off_chart_position_enters_portfolio_lifecycle_not_chart_legacy_path(self):
        start = EA.index("void AxProcessTick(void)")
        end = EA.index("//--- MANAGE / FLIP / EXIT ---", start)
        tick = EA[start:end]
        self.assertIn("bool portfolioPositionLifecycleRequired=(g_multiSymbolPortfolio.SymbolCount()>1 ||", tick)
        self.assertIn("g_hedgingPositionManager.HasMultiplePositions());", tick)
        self.assertIn("if(portfolioPosition.symbol!=_Symbol)", tick)
        self.assertIn("AxManageHedgingVirtualExitTickets()", tick)
        self.assertIn("if(portfolioPositionLifecycleRequired)", tick)
        self.assertIn("if(g_hedgingPositionManager.Count()==1 && !portfolioPositionLifecycleRequired)", tick)

    def test_off_chart_campaign_full_close_uses_symbol_execution_router(self):
        start = EA.index("bool AxCloseHedgingPositionByTicket")
        end = EA.index("bool AxManageHedgingVirtualExitTickets", start)
        close = EA[start:end]
        self.assertIn("g_multiSymbolExecutionRouter.ClosePosition(", close)
        self.assertIn("g_multiSymbolExecutionRouter.Contains(live.symbol)", close)

    def test_live_portfolio_controller_is_called_only_after_broker_preflight(self):
        timer = EA[EA.index("void OnTimer(void)"):]
        start = timer.index("g_multiSymbolPortfolio.BuildEntryPlan(")
        end = timer.index("AxObserveGapHour();", start)
        plan = timer[start:end]
        preflight = plan.index("g_multiSymbolBrokerPreflight.ValidateMarketEntry(")
        submit = plan.index("AxExecutePortfolioOpportunity(selectedOpportunity);")
        self.assertLess(preflight, submit)
        self.assertNotIn("OpenMarket(", plan)
        controller = EA[EA.index("bool AxExecutePortfolioOpportunity("):EA.index("void OnTimer(void)")]
        self.assertIn("g_multiSymbolEntryController.Execute(", controller)
        self.assertIn("AxPersistConfirmedPortfolioPosition(entryResult.positionTicket)", controller)
        self.assertIn("g_multiSymbolCampaignIntentRegistry.HasUnresolvedIntent()", controller)
        self.assertIn("action=PLAN_ONLY", plan)


    def test_netting_mode_preserves_symbol_ownership_without_hedging_position_cap(self):
        controller = EA[EA.index("bool AxExecutePortfolioOpportunity("):EA.index("void AxReconcileAccountRiskOnTimer(")]
        self.assertIn("ACCOUNT_MARGIN_MODE_RETAIL_NETTING", controller)
        self.assertIn("ACCOUNT_MARGIN_MODE_EXCHANGE", controller)
        self.assertIn("NETTING_SYMBOL_ALREADY_HAS_ACTIVE_PORTFOLIO_CAMPAIGN", controller)
        self.assertIn("NETTING_SYMBOL_HAS_FOREIGN_POSITION", controller)
        self.assertIn("Hedging accounts retain independent same-direction tickets with no EA cap.", controller)
        self.assertNotIn("InpMaxOpenPositions", EA)
        self.assertNotIn("InpMaxPositionsPerSymbol", EA)


if __name__ == "__main__":
    unittest.main(verbosity=2)
