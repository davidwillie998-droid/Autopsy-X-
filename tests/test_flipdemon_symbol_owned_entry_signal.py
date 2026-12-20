"""Regression contracts for symbol-owned entry signal authority."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
PORTFOLIO = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolPortfolioContext.mqh").read_text(encoding="utf-8")
TREND = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolTrendContext.mqh").read_text(encoding="utf-8")


class SymbolOwnedEntrySignalTests(unittest.TestCase):
    def test_portfolio_exposes_symbol_owned_signal_authority(self):
        method = PORTFOLIO[PORTFOLIO.index("bool SignalAllowsDirection(const string"):PORTFOLIO.index("bool IsSymbolReady(")]
        self.assertIn("FindSymbol(symbol)", method)
        self.assertIn("if(index<0) return(false)", method)
        self.assertIn("m_contexts[index].SignalAllowsDirection(direction)", method)

    def test_symbol_signal_requires_ready_context_trend_action_and_confidence(self):
        method = TREND[TREND.index("bool SignalAllowsDirection(const ENUM_AX_DIR"):TREND.index("string Symbol(")]
        self.assertIn("!m_initialized || !m_signalReady || !AllowsDirection(direction)", method)
        self.assertIn("m_score.action==direction", method)
        self.assertIn("m_score.confidence>=m_minConfidenceToEnter", method)

    def test_entry_funnel_requires_symbol_owned_signal_before_order_preflight(self):
        start = EA.index("bool AxAttemptEntry(")
        end = EA.index("void AxProcessTick(void)", start)
        entry = EA[start:end]
        gate = entry.index("AxFinalDirectionalConfirmation(_Symbol,dir,finalConfirmationReason)")
        order_sizing = entry.index("CalculateLotSizeFromMoney")
        self.assertLess(gate, order_sizing)
        helper_start = EA.index("bool AxFinalDirectionalConfirmation(")
        helper_end = EA.index("\nbool ", helper_start + 1)
        helper = EA[helper_start:helper_end]
        self.assertIn("!g_multiSymbolPortfolio.IsInitialized()", helper)
        self.assertIn("g_multiSymbolPortfolio.SignalAllowsDirection(symbol,direction)", helper)

    def test_no_trend_opposite_direction_or_missing_context_permission(self):
        start = EA.index("bool AxAttemptEntry(")
        end = EA.index("void AxProcessTick(void)", start)
        entry = EA[start:end]
        self.assertIn("if(!AxHtfConfluenceOk(dir))", entry)
        self.assertIn("AxFinalDirectionalConfirmation(_Symbol,dir,finalConfirmationReason)", entry)


if __name__ == "__main__":
    unittest.main(verbosity=2)
