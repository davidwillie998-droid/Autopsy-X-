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
        self.assertIn("it is NOT a fill confirmation", self.source)
        self.assertNotIn("ConfirmPosition(", method)
        self.assertNotIn("Sleep(", method)
        self.assertNotIn("m_trade.Buy(", method)
        self.assertNotIn("m_trade.Sell(", method)

    def test_existing_synchronous_path_is_not_silently_switched(self):
        # The new API is not wired into the current single-symbol controller yet.
        # Keeping the existing path explicit avoids pretending async lifecycle
        # reconciliation is complete before request/deal callbacks are integrated.
        self.assertIn("m_trade.SetAsyncMode(false)", self.source)
        self.assertIn("bool              OpenMarket(", self.source)


if __name__ == "__main__":
    unittest.main()
