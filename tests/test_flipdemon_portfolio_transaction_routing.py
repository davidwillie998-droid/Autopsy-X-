"""Contracts for symbol-filtered portfolio transaction telemetry."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


class PortfolioTransactionRoutingTests(unittest.TestCase):
    def test_legacy_campaign_finalization_stays_chart_symbol_scoped(self):
        handler = EA[EA.index("void OnTradeTransaction("):EA.index("void OnChartEvent(", EA.index("void OnTradeTransaction("))]
        self.assertIn("relevant=(symbol==_Symbol && magic==InpMagicNumber);", handler)
        self.assertIn("if(!relevant) return;", handler)

    def test_telemetry_accepts_only_configured_symbols_with_matching_magic(self):
        handler = EA[EA.index("void OnTradeTransaction("):EA.index("void OnChartEvent(", EA.index("void OnTradeTransaction("))]
        self.assertIn("magic==InpMagicNumber && StringLen(symbol)>0", handler)
        self.assertIn("g_multiSymbolPortfolio.GetSnapshot(symbol,telemetrySnapshot)", handler)
        self.assertIn("if(portfolioRelevant && g_iq200TelemetryReady)", handler)

    def test_cross_symbol_slippage_does_not_pollute_chart_feedback_engine(self):
        handler = EA[EA.index("void OnTradeTransaction("):EA.index("void OnChartEvent(", EA.index("void OnTradeTransaction("))]
        self.assertIn("if(relevant)", handler)
        self.assertIn("g_executionFeedback.RecordFill(MathMax(0.0,signedSlippage));", handler)

    def test_telemetry_rows_keep_broker_symbol_and_magic_identity(self):
        handler = EA[EA.index("void OnTradeTransaction("):EA.index("void OnChartEvent(", EA.index("void OnTradeTransaction("))]
        self.assertIn("g_iq200Telemetry.NewEvent(telemetryEvent,AX_IQ200_BROKER_ACK,symbol,magic);", handler)
        self.assertIn("g_iq200Telemetry.NewEvent(telemetryEvent,fillEventType,symbol,magic);", handler)
        self.assertIn("g_iq200Telemetry.NewEvent(telemetryEvent,AX_IQ200_POSITION_CLOSED,symbol,magic);", handler)

    def test_shared_iq200_file_is_named_for_the_portfolio_stream(self):
        self.assertIn('g_iq200Telemetry.Init("PORTFOLIO",InpMagicNumber)', EA)

    def test_multi_symbol_live_routing_requires_exact_entry_gates(self):
        self.assertIn("if(InpExecutionMode!=AX_EXEC_LIVE)", EA)
        live_start = EA.index("bool AxExecutePortfolioOpportunity(")
        live_end = EA.index("void AxReconcileAccountRiskOnTimer(", live_start)
        live_body = EA[live_start:live_end]
        self.assertIn(
            "if(AccountInfoInteger(ACCOUNT_TRADE_MODE)!=ACCOUNT_TRADE_MODE_DEMO)",
            live_body,
        )
        self.assertIn("FLIPDEMON PORTFOLIO LIVE BLOCKED: demo account required", live_body)
        self.assertIn("g_emergency.CanEnterDirection(direction,entryGateReason)", EA)
        self.assertIn("g_multiSymbolPortfolio.SignalAllowsDirection(symbol,direction)", EA)
        self.assertIn("AxExecutePortfolioOpportunity(selectedOpportunity);", EA)
        self.assertIn("AxExecutePortfolioPaperOpportunity(selectedOpportunity", EA)
        self.assertIn("g_multiSymbolPaperExecution.Manage(", EA)

    def test_unmanaged_pending_orders_are_cancelled_outside_transaction_callback(self):
        self.assertIn("void AxQueueUnmanagedPortfolioOrder(const ulong ticket)", EA)
        self.assertIn("void AxCancelUnmanagedPortfolioOrders(void)", EA)
        self.assertIn("void AxQueueUnmanagedPortfolioOrdersFromBroker(void)", EA)
        self.assertIn("OrdersTotal()-1", EA)
        self.assertIn("cancelRequest.action=TRADE_ACTION_REMOVE", EA)
        self.assertIn("cancelResult.retcode==TRADE_RETCODE_DONE", EA)
        self.assertIn("OrderSelect(ticket)", EA)
        self.assertIn("AxCancelUnmanagedPortfolioOrders();", EA[EA.index("void OnTick(void)"):EA.index("void OnTimer(void)")])
        self.assertIn("AxQueueUnmanagedPortfolioOrder(trans.order)", EA[EA.index("void OnTradeTransaction("):])
        self.assertIn("Ticket retained for broker-state retry", EA)

    def test_non_chart_pending_order_is_quarantined_before_fill(self):
        handler = EA[EA.index("void OnTradeTransaction("):]
        order_branch = handler[handler.index("TRADE_TRANSACTION_ORDER_ADD"):handler.index("TRADE_TRANSACTION_HISTORY_ADD")]
        self.assertIn("TRADE_TRANSACTION_ORDER_UPDATE", order_branch)
        self.assertIn("OrderSelect(trans.order)", order_branch)
        self.assertIn("g_multiSymbolPortfolio.ContainsSymbol(symbol)", order_branch)
        self.assertIn("g_recoveryReady=false", order_branch)
        self.assertIn("g_accountRiskIntegrityLock=true", order_branch)
        self.assertIn("new execution locked.", order_branch)

    def test_prepared_portfolio_market_order_is_exempt_from_unmanaged_quarantine(self):
        handler = EA[EA.index("void OnTradeTransaction("):]
        order_branch = handler[handler.index("TRADE_TRANSACTION_ORDER_ADD"):handler.index("TRADE_TRANSACTION_HISTORY_ADD")]
        self.assertIn("FindByBrokerComment(", order_branch)
        self.assertIn("orderIntent.status==\"PREPARED\"", order_branch)
        self.assertIn("orderIntent.status==\"BOUND\"", order_branch)
        self.assertIn("ORDER_TYPE_BUY", order_branch)
        self.assertIn("ORDER_TYPE_SELL", order_branch)
        self.assertIn("ORDER_VOLUME_INITIAL", order_branch)
        self.assertIn("ORDER_SL", order_branch)
        self.assertIn("!preparedPortfolioOrder", order_branch)
        journal = (ROOT / "MQL5/Include/AutopsyX/CampaignIntentJournal.mqh").read_text(encoding="utf-8")
        self.assertIn("bool FindByBrokerComment(const string brokerComment", journal)

    def test_portfolio_fill_block_gates_legacy_single_symbol_entries_and_pyramids(self):
        entry = EA[EA.index("bool AxAttemptEntry("):EA.index("void AxProcessTick(void)")]
        self.assertIn("if(g_portfolioFillReconciliationBlocked)", entry)
        pyramid = EA[EA.index("bool AxAttemptPyramidNettingAdd("):]
        self.assertIn("g_portfolioFillReconciliationBlocked", pyramid[:5000])

    def test_transient_portfolio_fill_handover_does_not_set_restart_only_locks(self):
        start = EA.index("bool AxExecutePortfolioOpportunity(")
        end = EA.index("void AxReconcileAccountRiskOnTimer(", start)
        controller = EA[start:end]
        failure = controller[controller.index("if(!lifecyclePersisted)"):controller.index("if(reservationActive)", controller.index("if(!lifecyclePersisted)"))]
        self.assertIn("g_portfolioFillReconciliationBlocked=true", failure)
        self.assertIn("g_accountRiskIntegrityLock=true", failure)
        self.assertNotIn("g_hedgingLifecycleLock=true", failure)
        self.assertNotIn("g_recoveryReady=false", failure)

    def test_off_chart_definitive_rejection_resolves_its_distributed_reservation(self):
        handler = EA[EA.index("void OnTradeTransaction("):EA.index("void OnChartEvent(")]
        self.assertIn("bool portfolioExecutionRequest=false;", handler)
        self.assertIn("(relevant || portfolioExecutionRequest)", handler)
        self.assertIn("request.action==TRADE_ACTION_DEAL", handler)
        history_start = handler.index("TRADE_TRANSACTION_HISTORY_ADD")
        history_end = handler.index("// Only a definitive response", history_start)
        history = handler[history_start:history_end]
        self.assertIn("FindByBrokerComment(", history)
        self.assertIn("portfolioIntentHistoryOrder", history)
        self.assertIn("(relevant || portfolioIntentHistoryOrder)", history)
        self.assertIn("g_distributedRejectedCallbackPending=true", history)

    def test_confirmed_non_chart_portfolio_fill_queues_exact_intent_reconciliation(self):
        start = EA.index("void OnTradeTransaction(")
        handler = EA[start:EA.index("void OnChartEvent(", start)]
        handover = handler[handler.index("bool portfolioFill"):handler.index("// Entry deals dirty the campaign ledger")]
        self.assertIn("magic==InpMagicNumber && symbol!=_Symbol", handover)
        self.assertIn("g_multiSymbolPortfolio.ContainsSymbol(symbol)", handover)
        self.assertIn("g_accountRiskReconciliationPending=true", handover)
        self.assertIn("position_identifier=%I64u", handover)
        self.assertNotIn("g_recoveryReady=false", handover)
        self.assertNotIn("g_accountRiskIntegrityLock=true", handover)

        timer_start = EA.index("void AxReconcileAccountRiskOnTimer(")
        timer = EA[timer_start:EA.index("void OnTimer(", timer_start)]
        self.assertIn("g_accountRisk.Scan(transactionRisk)", timer)
        self.assertIn("g_distributedRiskCoordinator.Reconcile(", timer)
        self.assertIn("g_accountRiskIntegrityLock=true", timer)

    def test_timer_retries_all_confirmed_portfolio_position_ledgers_idempotently(self):
        start = EA.index("void AxReconcileConfirmedPortfolioFills(")
        reconcile = EA[start:EA.index("bool AxProcessOffChartPositionLifecycle(", start)]
        self.assertIn("AxPersistConfirmedPortfolioPosition(ticket)", reconcile)
        self.assertIn("g_portfolioFillReconciliationBlocked=true", reconcile)
        self.assertIn("g_accountRiskIntegrityLock=true", reconcile)
        self.assertNotIn("g_hedgingLifecycleLock=true", reconcile)
        self.assertNotIn("g_recoveryReady=false", reconcile)
        self.assertIn("idempotent retry", reconcile)

        timer = EA[EA.index("void OnTimer(void)"): ]
        self.assertLess(timer.index("ReconcilePreparedOrders("),
                        timer.index("AxReconcileConfirmedPortfolioFills();"))


if __name__ == "__main__":
    unittest.main(verbosity=2)
