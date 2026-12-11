"""Contracts for exact order-ticket attribution on portfolio market entries."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
ENGINE = (ROOT / "MQL5/Include/AutopsyX/ExecutionEngine.mqh").read_text(encoding="utf-8")
ROUTER = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolExecutionRouter.mqh").read_text(encoding="utf-8")


class PortfolioOrderIdentityTests(unittest.TestCase):
    def test_engine_exposes_a_confirmed_entry_order_identity(self):
        self.assertIn("OpenMarketWithOrderTicket", ENGINE)
        method = ENGINE[ENGINE.index("bool              OpenMarketWithOrderTicket"):]
        self.assertIn("OpenMarket(symbol,dir,lots,slPrice,tpPrice,comment,ticketOut,", method)
        self.assertIn("HistorySelectByPosition((long)positionId)", method)
        self.assertIn("DEAL_ENTRY_IN", method)
        self.assertIn("DEAL_POSITION_ID)!=positionId", method)
        self.assertIn("DEAL_ORDER", method)
        self.assertIn("matchedOrder!=dealOrder", method)

    def test_order_identity_is_verified_against_symbol_magic_side_and_requested_volume(self):
        method = ENGINE[ENGINE.index("bool              OpenMarketWithOrderTicket"):]
        for required in (
            "ORDER_SYMBOL)!=symbol",
            "ORDER_MAGIC)!=m_magic",
            "ORDER_TYPE)",
            "ORDER_VOLUME_INITIAL",
            "CONFIRMED_ENTRY_ORDER_METADATA_NOT_VERIFIED",
        ):
            self.assertIn(required, method)

    def test_uncertain_attribution_never_returns_a_confirmed_order_ticket(self):
        method = ENGINE[ENGINE.index("bool              OpenMarketWithOrderTicket"):]
        self.assertIn("outcomeUncertain=true;", method)
        self.assertIn('orderTicketOut=matchedOrder;', method)
        self.assertLess(method.index("CONFIRMED_ENTRY_ORDER_METADATA_NOT_VERIFIED"),
                        method.index("orderTicketOut=matchedOrder;"))

    def test_portfolio_router_exposes_order_and_position_tickets_separately(self):
        self.assertIn("OpenMarketWithOrderTicket", ROUTER)
        method = ROUTER[ROUTER.index("bool OpenMarketWithOrderTicket"):]
        self.assertIn("ulong &orderTicket,ulong &positionTicket", method)
        self.assertIn("m_engines[index].OpenMarketWithOrderTicket(", method)


if __name__ == "__main__":
    unittest.main(verbosity=2)
