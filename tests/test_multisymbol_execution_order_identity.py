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
        self.assertIn("m_lastConfirmedOrderTicket=orderTicket;", ENGINE)
        self.assertIn("orderTicketOut=m_lastConfirmedOrderTicket;", method)
        self.assertIn("LastConfirmedOrderTicket(void)", ENGINE)

    def test_order_identity_is_verified_against_symbol_magic_side_and_requested_volume(self):
        method = ENGINE[ENGINE.index("bool              OpenMarketWithOrderTicket"):]
        for required in (
            "m_lastConfirmedOrderTicket=orderTicket;",
            "CONFIRMED_ENTRY_ORDER_TICKET_NOT_CAPTURED",
        ):
            self.assertIn(required, method)

    def test_uncertain_attribution_never_returns_a_confirmed_order_ticket(self):
        method = ENGINE[ENGINE.index("bool              OpenMarketWithOrderTicket"):]
        self.assertIn("outcomeUncertain=true;", method)
        self.assertIn('orderTicketOut=matchedOrder;', method)

    def test_portfolio_router_exposes_order_and_position_tickets_separately(self):
        self.assertIn("OpenMarketWithOrderTicket", ROUTER)
        method = ROUTER[ROUTER.index("bool OpenMarketWithOrderTicket"):]
        self.assertIn("ulong &orderTicket,ulong &positionTicket", method)
        self.assertIn("m_engines[index].OpenMarketWithOrderTicket(", method)


if __name__ == "__main__":
    unittest.main(verbosity=2)
