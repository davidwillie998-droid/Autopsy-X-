"""Contracts for exact order-ticket attribution on portfolio market entries."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
ENGINE = (ROOT / "MQL5/Include/AutopsyX/ExecutionEngine.mqh").read_text(encoding="utf-8")
ROUTER = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolExecutionRouter.mqh").read_text(encoding="utf-8")


class PortfolioOrderIdentityTests(unittest.TestCase):
    def test_engine_returns_order_ticket_from_the_same_confirmed_request(self):
        method = ENGINE[ENGINE.index("bool              OpenMarketWithOrderTicket"): ]
        self.assertIn("m_lastConfirmedOrderTicket=orderTicket;", ENGINE)
        self.assertIn("orderTicketOut=m_lastConfirmedOrderTicket;", method)
        self.assertIn("LastConfirmedOrderTicket(void)", ENGINE)
        self.assertIn("ulong orderTicket=m_trade.ResultOrder();", ENGINE)

    def test_ticket_is_captured_only_after_fill_and_protection_confirmation(self):
        open_market = ENGINE[ENGINE.index("bool              OpenMarket("):ENGINE.index("bool              OpenMarketWithOrderTicket")]
        confirmed = open_market.index("return(true); // confirmed fill and broker-retained protection")
        captured = open_market.index("m_lastConfirmedOrderTicket=orderTicket;")
        protected = open_market.index("EnsurePostFillProtection(")
        self.assertLess(protected, captured)
        self.assertLess(captured, confirmed)

    def test_uncertain_or_failed_requests_do_not_publish_a_confirmed_order_ticket(self):
        method = ENGINE[ENGINE.index("bool              OpenMarket("):ENGINE.index("bool              OpenMarketWithOrderTicket")]
        self.assertIn("m_lastConfirmedOrderTicket=0;", method)
        self.assertIn("outcomeUncertain=true;", method)

    def test_portfolio_router_exposes_order_and_position_tickets_separately(self):
        self.assertIn("OpenMarketWithOrderTicket", ROUTER)
        method = ROUTER[ROUTER.index("bool OpenMarketWithOrderTicket"): ]
        self.assertIn("ulong &orderTicket,ulong &positionTicket", method)
        self.assertIn("m_engines[index].OpenMarketWithOrderTicket(", method)


if __name__ == "__main__":
    unittest.main(verbosity=2)
