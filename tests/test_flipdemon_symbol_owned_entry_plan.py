"""Regression contracts for symbol-owned entry plans."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
TREND = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolTrendContext.mqh").read_text(encoding="utf-8")
PORTFOLIO = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolPortfolioContext.mqh").read_text(encoding="utf-8")


class SymbolOwnedEntryPlanTests(unittest.TestCase):
    def test_trend_context_builds_plan_from_its_own_market_and_atr(self):
        start = TREND.index("bool BuildEntryPlan(")
        end = TREND.index("string Symbol(void)", start)
        method = TREND[start:end]
        self.assertIn("SignalAllowsDirection(direction)", method)
        self.assertIn("m_market.CurrentBid()", method)
        self.assertIn("m_market.CurrentAsk()", method)
        self.assertIn("m_market.Point()", method)
        self.assertIn("m_regime.CurrentAtr()", method)
        self.assertIn("exitEngine.ComputeInitialStops(m_market", method)
        self.assertIn("stopLoss>=entryPrice", method)
        self.assertIn("stopLoss<=entryPrice", method)

    def test_portfolio_routes_entry_plan_to_matching_symbol_context(self):
        start = PORTFOLIO.index("bool BuildEntryPlan(")
        end = PORTFOLIO.index("bool IsSymbolReady(", start)
        method = PORTFOLIO[start:end]
        self.assertIn("FindSymbol(symbol)", method)
        self.assertIn("m_contexts[index].BuildEntryPlan(direction,exitEngine", method)
        self.assertNotIn("_Symbol", method)


if __name__ == "__main__":
    unittest.main(verbosity=2)
