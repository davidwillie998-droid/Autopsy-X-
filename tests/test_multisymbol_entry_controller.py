"""Safety contracts for the journal-first portfolio entry controller."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
CONTROLLER = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolEntryController.mqh").read_text(encoding="utf-8")
MAIN = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


class MultiSymbolEntryControllerTests(unittest.TestCase):
    def test_durable_prepare_precedes_the_single_broker_submission(self):
        prepare = CONTROLLER.index("journal.CreateIntent(intent)")
        submit = CONTROLLER.index("router.OpenMarketWithOrderTicket(")
        bind = CONTROLLER.index("journal.BindOrder(")
        self.assertLess(prepare, submit)
        self.assertLess(submit, bind)

    def test_ambiguous_broker_outcome_keeps_prepared_intent_unresolved(self):
        branch = CONTROLLER[CONTROLLER.index("if(!confirmed)"):CONTROLLER.index("if(result.orderTicket==0") ]
        self.assertIn("if(outcomeUncertain)", branch)
        self.assertIn("AX_PORTFOLIO_ENTRY_UNCERTAIN", branch)
        self.assertNotIn("journal.RejectIntent(intent.symbol,intent.intentId)", branch.split("if(outcomeUncertain)")[1].split("else if")[0])

    def test_only_definitive_failure_rejects_the_prepared_intent(self):
        branch = CONTROLLER[CONTROLLER.index("if(!confirmed)"):CONTROLLER.index("if(result.orderTicket==0") ]
        self.assertIn("else if(!journal.RejectIntent(intent.symbol,intent.intentId))", branch)

    def test_unresolved_intent_serializes_sends_without_limiting_open_campaigns(self):
        self.assertIn("journal.HasUnresolvedIntent()", CONTROLLER)
        self.assertNotIn("PositionCount", CONTROLLER)
        self.assertNotIn("MaxPositions", CONTROLLER)

    def test_controller_is_registered_and_live_portfolio_route_is_wired(self):
        self.assertIn("#include <AutopsyX/MultiSymbolEntryController.mqh>", MAIN)
        self.assertIn("CMultiSymbolEntryController g_multiSymbolEntryController;", MAIN)
        self.assertIn("AxExecutePortfolioOpportunity(selectedOpportunity);", MAIN)
        self.assertIn("g_multiSymbolEntryController.Execute(", MAIN)
        self.assertIn("if(InpExecutionMode!=AX_EXEC_LIVE) return(false);", MAIN)
        self.assertIn("g_emergency.CanEnterDirection(direction,entryGateReason)", MAIN)
        self.assertIn("InpExecutionMode==AX_EXEC_PAPER", MAIN)

    def test_portfolio_candidate_scan_runs_each_timer_event(self):
        timer = MAIN[MAIN.index("void OnTimer(void)"):MAIN.index("void OnDeinit(")]
        scan = timer[timer.index("datetime portfolioNow=TimeCurrent();"):timer.index("AxObserveGapHour();")]
        self.assertIn("bool reportPortfolioScan=(g_multiSymbolLastScanReport==0", scan)
        self.assertIn("portfolioNow-g_multiSymbolLastScanReport>=60", scan)
        self.assertNotIn("if(InpVerboseLogging &&", scan)
        self.assertIn("OnTimer is armed at one-second resolution.", scan)
        self.assertIn("EventSetTimer(1)", MAIN)
        selector = scan.index("g_multiSymbolPortfolio.SelectBestOpportunity(")
        diagnostic_close = scan.index("   // OnTimer is armed at one-second resolution.")
        self.assertLess(diagnostic_close, selector)
        self.assertIn("reportPortfolioScan && InpVerboseLogging", scan)

    def test_portfolio_lot_plan_passes_account_wide_monetary_gate(self):
        timer = MAIN[MAIN.index("void OnTimer(void)"):MAIN.index("void OnDeinit(")]
        scan = timer[timer.index("datetime portfolioNow=TimeCurrent();"):timer.index("AxObserveGapHour();")]
        sizing = scan.index("g_multiSymbolPortfolio.CalculateLotSizeFromMoney(")
        account_gate = scan.index("g_accountRisk.EvaluateMonetaryWithReservations(")
        ready_log = scan.index("FLIPDEMON ADAPTIVE LOT PLAN READY")
        self.assertLess(sizing, account_gate)
        self.assertLess(account_gate, ready_log)
        self.assertIn("selectedOpportunity.symbol,selectedOpportunity.direction", scan)
        self.assertIn("candidateLots,candidateStop,candidateDeviationPoints", scan)
        self.assertIn("grossCapacity,reservedCapacity", scan)
        self.assertIn("FLIPDEMON PORTFOLIO ACCOUNT RISK BLOCKED", scan)
        self.assertIn("action=%s", scan)
        self.assertIn("PORTFOLIO_CONTROLLER", scan)



    def test_prepared_intent_is_verified_without_a_second_prepare_write(self):
        self.assertIn("const bool intentAlreadyPrepared=false", CONTROLLER)
        prepared = CONTROLLER[CONTROLLER.index("if(intentAlreadyPrepared)"):CONTROLLER.index("string brokerComment=")]
        self.assertIn("journal.FindByIntentId", prepared)
        self.assertIn('persistedIntent.status!="PREPARED"', prepared)
        self.assertIn("persistedIntent.signalKey!=intent.signalKey", prepared)
        self.assertIn("persistedIntent.riskBudgetMoney-intent.riskBudgetMoney", prepared)

    def test_main_portfolio_path_orders_prepare_reserve_uncertainty_send_and_handover(self):
        helper = MAIN[MAIN.index("bool AxExecutePortfolioOpportunity"):MAIN.index("void AxReconcileAccountRiskOnTimer")]
        prepare = helper.index("g_multiSymbolCampaignIntentRegistry.CreateIntent(intent)")
        reserve = helper.index("g_distributedRiskCoordinator.Reserve(")
        uncertainty = helper.index("g_distributedRiskCoordinator.MarkExecutionUncertain(")
        send = helper.index("g_multiSymbolEntryController.Execute(")
        persist = helper.index("AxPersistConfirmedPortfolioPosition(entryResult.positionTicket)")
        settle = helper.index("g_distributedRiskCoordinator.Settle(")
        self.assertLess(prepare, reserve)
        self.assertLess(reserve, uncertainty)
        self.assertLess(uncertainty, send)
        self.assertLess(send, persist)
        self.assertLess(persist, settle)
        self.assertIn("g_accountRiskCoordinator.TryAcquire()", helper)
        self.assertIn("g_accountRiskCoordinator.Release()", helper)
        self.assertIn("g_multiSymbolRiskRegistry.PreTradeAllowed", helper)
        self.assertIn("g_accountRisk.EvaluateMonetaryWithReservations", helper)
        self.assertIn("g_multiSymbolBrokerPreflight.ValidateMarketEntry", helper)

    def test_real_router_is_never_used_for_analysis_or_paper_mode(self):
        helper = MAIN[MAIN.index("bool AxExecutePortfolioOpportunity"):MAIN.index("void AxReconcileAccountRiskOnTimer")]
        self.assertIn("if(InpExecutionMode!=AX_EXEC_LIVE) return(false);", helper)
        self.assertIn("if(InpExecutionMode==AX_EXEC_LIVE &&", MAIN)

    def test_multi_symbol_chart_and_pyramid_routes_cannot_bypass_portfolio_controller(self):
        attempt = MAIN[MAIN.index("bool AxAttemptEntry"):MAIN.index("bool AxAttemptPyramidNettingAdd")]
        self.assertIn("g_multiSymbolPortfolio.SymbolCount()>1", attempt)
        pyramid = MAIN[MAIN.index("bool AxAttemptPyramidNettingAdd"):MAIN.index("bool AxExecutePortfolioOpportunity")]
        self.assertIn("if(g_multiSymbolPortfolio.SymbolCount()>1) return(false);", pyramid)

    def test_off_chart_fill_is_reconciled_before_next_portfolio_entry(self):
        timer = MAIN[MAIN.index("void OnTimer(void)"):MAIN.index("void OnDeinit(")]
        self.assertLess(timer.index("AxReconcileConfirmedPortfolioFills();"),
                        timer.index("g_multiSymbolPortfolio.SelectBestOpportunity("))
        reconcile = MAIN[MAIN.index("void AxReconcileConfirmedPortfolioFills"):MAIN.index("bool AxProcessOffChartPositionLifecycle")]
        self.assertIn("AxPersistConfirmedPortfolioPosition(ticket)", reconcile)
        self.assertIn("g_portfolioFillReconciliationBlocked=!allPortfolioFillsPersisted", reconcile)

    def test_no_send_reservation_has_a_distinct_recovery_path(self):
        coordinator = (ROOT / "MQL5/Include/AutopsyX/DistributedRiskCoordinator.mqh").read_text(encoding="utf-8")
        self.assertIn("bool ResolveNoSend(", coordinator)
        self.assertIn("g_distributedNoSendPending", MAIN)
        self.assertIn("g_distributedRiskCoordinator.ResolveNoSend(", MAIN)


    def test_fill_success_receipt_is_once_per_position_identity(self):
        registry = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolRiskRegistry.mqh").read_text(encoding="utf-8")
        self.assertIn("RegisterExecutionSuccessOnce", registry)
        self.assertIn("m_appliedOpenIdentifiers", registry)
        self.assertIn("m_appliedOpenSymbols", registry)
        persistence = MAIN[MAIN.index("bool AxPersistConfirmedPortfolioPosition"):MAIN.index("void AxReconcileConfirmedPortfolioFills")]
        self.assertEqual(persistence.count("RegisterExecutionSuccessOnce("), 1)
        self.assertNotIn("g_recoveryReady=false", persistence)
        self.assertNotIn("g_hedgingLifecycleLock=true", persistence)

    def test_portfolio_request_failures_are_attributed_for_chart_and_off_chart_symbols(self):
        callback = MAIN[MAIN.index("void OnTradeTransaction"):MAIN.index("void OnDeinit(")]
        request = callback[callback.index("bool portfolioExecutionRequest"):callback.index("if(relevant)")]
        self.assertIn("g_multiSymbolPortfolio.SymbolCount()>1", request)
        self.assertIn("RegisterExecutionFailure(symbol)", request)
        self.assertNotIn("symbol!=_Symbol", request)
        self.assertNotIn("RegisterExecutionSuccess(symbol)", callback)

    def test_adaptive_deviation_and_order_latency_are_used_by_portfolio_router(self):
        helper = MAIN[MAIN.index("bool AxExecutePortfolioOpportunity"):MAIN.index("void AxReconcileAccountRiskOnTimer")]
        self.assertIn("g_multiSymbolExecutionRouter.SetDeviationPoints(symbol,deviationPoints)", helper)
        self.assertIn("g_executionLatency.RecordOrderCall(GetMicrosecondCount()-portfolioOrderCallStartUs)", helper)

    def test_quote_freshness_rejects_future_and_stale_ticks(self):
        preflight = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolBrokerPreflight.mqh").read_text(encoding="utf-8")
        self.assertIn("tick.time>quoteClock", preflight)
        self.assertIn("(quoteClock-tick.time)>maxQuoteAgeSeconds", preflight)
        self.assertIn("SYMBOL_QUOTE_STALE_OR_FUTURE_DATED", preflight)


    def test_multi_symbol_live_is_demo_only_and_chart_symbol_is_optional(self):
        init = MAIN[MAIN.index("if(g_multiSymbolPortfolio.SymbolCount()==1"):MAIN.index("if(InpExecutionMode==AX_EXEC_ANALYSIS_ONLY)")]
        self.assertIn("g_multiSymbolPortfolio.SymbolCount()>1 && InpExecutionMode==AX_EXEC_LIVE", init)
        self.assertIn("ACCOUNT_TRADE_MODE)!=ACCOUNT_TRADE_MODE_DEMO", init)
        self.assertIn("g_distributedRiskCoordinator.Shutdown()", init)
        chart_guard = MAIN[MAIN.index("if(g_multiSymbolPortfolio.SymbolCount()==1"):MAIN.index("if(g_multiSymbolPortfolio.SymbolCount()>1 && InpExecutionMode==AX_EXEC_PAPER)")]
        self.assertIn("!g_multiSymbolPortfolio.ContainsSymbol(_Symbol)", chart_guard)

if __name__ == "__main__":
    unittest.main(verbosity=2)
