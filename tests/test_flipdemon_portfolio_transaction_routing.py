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

    def test_multi_symbol_execution_guard_is_not_removed(self):
        self.assertIn("if(g_multiSymbolPortfolio.SymbolCount()>1 && InpExecutionMode!=AX_EXEC_ANALYSIS_ONLY)", EA)
        self.assertIn("independent per-symbol decision, risk, campaign and exit routing is not yet integrated", EA)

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
        self.assertIn("New execution locked before any fill", order_branch)

    def test_confirmed_non_chart_portfolio_fill_is_quarantined(self):
        handler = EA[EA.index("void OnTradeTransaction("):EA.index("void OnChartEvent(", EA.index("void OnTradeTransaction("))]
        quarantine = handler[handler.index("bool unmanagedPortfolioFill"):handler.index("// Entry deals dirty the campaign ledger")]
        self.assertIn("magic==InpMagicNumber && symbol!=_Symbol", quarantine)
        self.assertIn("g_multiSymbolPortfolio.ContainsSymbol(symbol)", quarantine)
        self.assertIn("g_recoveryReady=false", quarantine)
        self.assertNotIn("g_hedgingLifecycleLock=true", quarantine)
        self.assertIn("g_accountRiskIntegrityLock=true", quarantine)
        tick = EA[EA.index("void AxProcessTick(void)"):EA.index("void OnTick(void)")]
        self.assertIn("if(g_hedgingLifecycleLock)", tick)
        self.assertIn("if(!g_recoveryReady)", EA[EA.index("bool AxAttemptEntry("):EA.index("void AxProcessTick(void)")])
        self.assertIn("position_identifier=%I64u", quarantine)


if __name__ == "__main__":
    unittest.main(verbosity=2)
