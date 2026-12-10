"""Regression contracts for symbol-owned adaptive monetary sizing."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
RISK_REGISTRY = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolRiskRegistry.mqh").read_text(encoding="utf-8")


class SymbolOwnedRiskSizingTests(unittest.TestCase):
    def test_portfolio_sizing_can_resolve_market_data_from_candidate_symbol(self):
        start = RISK_REGISTRY.index(
            "bool CalculateLotSizeFromMoney(const string symbol,const double entryPrice"
        )
        end = RISK_REGISTRY.index("bool PreTradeAllowed(", start)
        method = RISK_REGISTRY[start:end]
        self.assertIn("CMarketData symbolMarket;", method)
        self.assertIn("symbolMarket.Init(symbol)", method)
        self.assertIn("symbolMarket.Symbol()!=symbol", method)
        self.assertIn("m_engines[index].CalculateLotSizeFromMoney(", method)
        self.assertIn("symbolMarket,entryPrice,stopPrice,direction,allowanceMoney", method)

    def test_symbol_sizing_fails_closed_for_unregistered_or_unavailable_symbol(self):
        start = RISK_REGISTRY.index(
            "bool CalculateLotSizeFromMoney(const string symbol,const double entryPrice"
        )
        end = RISK_REGISTRY.index("bool PreTradeAllowed(", start)
        method = RISK_REGISTRY[start:end]
        self.assertIn("if(!m_ready || index<0 || StringLen(symbol)==0)", method)
        self.assertIn('decision.rejectionReason="SYMBOL_RISK_CONTEXT_MISMATCH_OR_NOT_READY";', method)
        self.assertIn('decision.rejectionReason="SYMBOL_MARKET_DATA_NOT_INITIALIZED";', method)


if __name__ == "__main__":
    unittest.main(verbosity=2)
