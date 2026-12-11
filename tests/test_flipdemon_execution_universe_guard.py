"""Regression contracts for configured-universe versus chart-symbol execution safety."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
PORTFOLIO = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolPortfolioContext.mqh").read_text(encoding="utf-8")


class ExecutionUniverseGuardTests(unittest.TestCase):
    def test_portfolio_exposes_exact_symbol_membership(self):
        self.assertIn("bool ContainsSymbol(const string symbol) const", PORTFOLIO)
        self.assertIn("FindSymbol(symbol)>=0", PORTFOLIO)

    def test_non_analysis_execution_requires_chart_symbol_in_universe(self):
        guard = EA[EA.index("A single configured symbol that differs from the chart symbol"):
                   EA.index("// Prepare an isolated broker adapter for every configured symbol.")]
        self.assertIn("InpExecutionMode!=AX_EXEC_ANALYSIS_ONLY", guard)
        self.assertIn("!g_multiSymbolPortfolio.ContainsSymbol(_Symbol)", guard)
        self.assertIn("return(INIT_FAILED)", guard)

    def test_off_chart_scan_remains_available_in_analysis_only(self):
        guard = EA[EA.index("A single configured symbol that differs from the chart symbol"):
                   EA.index("Broker adapters are now isolated by symbol")]
        self.assertIn("InpExecutionMode!=AX_EXEC_ANALYSIS_ONLY", guard)
        self.assertIn("ANALYSIS_ONLY for off-chart scanning", guard)

    def test_entry_requires_symbol_owned_direction_authority(self):
        start = EA.index("bool AxAttemptEntry(")
        end = EA.index("void AxProcessTick(void)", start)
        entry = EA[start:end]
        self.assertIn("g_multiSymbolPortfolio.IsInitialized()", entry)
        self.assertIn("g_multiSymbolPortfolio.SignalAllowsDirection(_Symbol,dir)", entry)
        self.assertIn("FLIPDEMON PORTFOLIO SIGNAL BLOCK", entry)

    def test_live_portfolio_execution_is_enabled_but_paper_remains_fail_closed(self):
        self.assertIn(
            "if(g_multiSymbolPortfolio.SymbolCount()>1 && InpExecutionMode==AX_EXEC_PAPER)",
            EA,
        )
        self.assertIn(
            "if(g_multiSymbolPortfolio.SymbolCount()>1 && InpExecutionMode==AX_EXEC_LIVE &&",
            EA,
        )
        self.assertIn("if(InpExecutionMode!=AX_EXEC_LIVE) return(false);", EA)
        self.assertIn("AxExecutePortfolioOpportunity(selectedOpportunity);", EA)
        self.assertNotIn(
            "independent per-symbol decision, risk, campaign and exit routing is not yet integrated",
            EA,
        )


if __name__ == "__main__":
    unittest.main(verbosity=2)
