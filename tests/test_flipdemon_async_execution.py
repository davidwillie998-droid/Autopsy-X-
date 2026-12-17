"""Source-contract checks for the explicit asynchronous MT5 submission API.

These checks do not replace MetaEditor compilation or broker-side execution tests.
"""
from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]
ENGINE = ROOT / "MQL5/Include/AutopsyX/ExecutionEngine.mqh"


class AsyncExecutionSourceContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = ENGINE.read_text(encoding="utf-8")

    def test_async_market_api_uses_native_order_send_async(self):
        method = self.source.split("bool              SubmitMarketAsync(", 1)[1].split(
            "//--- confirm actual open position", 1
        )[0]
        self.assertIn("OrderSendAsync(request,result)", method)
        self.assertIn("request.action=TRADE_ACTION_DEAL", method)
        self.assertIn("request.magic=m_magic", method)

    def test_async_request_carries_symbol_side_volume_and_protection(self):
        method = self.source.split("bool              SubmitMarketAsync(", 1)[1].split(
            "//--- confirm actual open position", 1
        )[0]
        for expression in (
            "request.symbol=symbol",
            "request.volume=lots",
            "request.type=(dir==AX_DIR_BUY)?ORDER_TYPE_BUY:ORDER_TYPE_SELL",
            "request.sl=slPrice",
            "request.tp=tpPrice",
            "request.type_filling=DetectFillingMode(symbol)",
            "request.comment=comment",
        ):
            self.assertIn(expression, method)

    def test_async_api_returns_request_correlation_and_broker_order(self):
        method = self.source.split("bool              SubmitMarketAsync(", 1)[1].split(
            "//--- confirm actual open position", 1
        )[0]
        self.assertIn("requestIdOut=result.request_id", method)
        self.assertIn("orderTicketOut=result.order", method)
        self.assertIn("ASYNC_DISPATCH_AMBIGUOUS_NO_REQUEST_ID", method)

    def test_async_dispatch_is_not_misrepresented_as_a_confirmed_fill(self):
        method = self.source.split("bool              SubmitMarketAsync(", 1)[1].split(
            "//--- confirm actual open position", 1
        )[0]
        self.assertIn("It is NOT a fill confirmation", self.source)
        self.assertNotIn("ConfirmPosition(", method)
        self.assertNotIn("Sleep(", method)
        self.assertNotIn("m_trade.Buy(", method)
        self.assertNotIn("m_trade.Sell(", method)

    def test_request_id_ledger_tracks_and_reconciles_async_requests(self):
        for expression in (
            "SAxPendingAsyncRequest",
            "m_asyncRequests[]",
            "m_asyncLedgerHealthy",
            "m_asyncRequests[count].requestId=requestIdOut",
            "bool              HasAsyncRequest(const ulong requestId)",
            "bool              ReconcileAsyncRequest(const ulong requestId",
            "bool              FindAsyncRequestByOrder(const ulong orderTicket",
            "requestResultReceived",
        ):
            self.assertIn(expression, self.source)

    def test_duplicate_async_request_response_is_idempotent_but_conflicts_fail(self):
        reconcile = self.source.split(
            "bool              ReconcileAsyncRequest(", 1
        )[1].split("bool              FindAsyncRequestByOrder(", 1)[0]
        self.assertIn("return(m_asyncRequests[i].orderTicket==orderTicket", reconcile)
        self.assertIn("m_asyncRequests[i].retcode==retcode", reconcile)
        self.assertIn("return(false)", reconcile)

    def test_trade_transaction_callback_correlates_by_request_id(self):
        ea = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(
            encoding="utf-8"
        )
        callback = ea.split("void OnTradeTransaction(", 1)[1]
        self.assertIn("g_exec.HasAsyncRequest(result.request_id)", callback)
        self.assertIn(
            "g_exec.ReconcileAsyncRequest(result.request_id,result.order,result.retcode)",
            callback,
        )
        self.assertIn("fill remains unconfirmed", callback)

    def test_existing_synchronous_path_is_not_silently_switched(self):
        # The new API is not wired into the current single-symbol controller yet.
        # Keeping the existing path explicit avoids pretending async lifecycle
        # reconciliation is complete before request/deal callbacks are integrated.
        self.assertIn("m_trade.SetAsyncMode(false)", self.source)
        self.assertIn("bool              OpenMarket(", self.source)


if __name__ == "__main__":
    unittest.main()
