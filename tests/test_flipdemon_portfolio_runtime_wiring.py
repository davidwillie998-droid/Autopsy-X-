"""Source contracts for one-chart portfolio context lifecycle wiring."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


class PortfolioRuntimeWiringTests(unittest.TestCase):
    def test_portfolio_context_is_included_and_owned_by_ea(self):
        self.assertIn('#include <AutopsyX/MultiSymbolPortfolioContext.mqh>', EA)
        self.assertIn('CMultiSymbolPortfolioContext g_multiSymbolPortfolio;', EA)

    def test_configurable_symbol_universe_defaults_to_chart_symbol(self):
        self.assertIn('input string InpPortfolioSymbols', EA)
        self.assertIn('if(StringLen(portfolioSymbols)==0) portfolioSymbols=_Symbol;', EA)

    def test_contexts_initialize_with_precision_configuration(self):
        self.assertIn('g_multiSymbolPortfolio.Init(portfolioSymbols,InpPrecisionTimeframe,', EA)
        self.assertIn('g_multiSymbolPortfolio.ReadyCount()', EA)

    def test_all_symbol_contexts_update_from_tick_and_timer(self):
        self.assertGreaterEqual(EA.count('g_multiSymbolPortfolio.UpdateAll(false);'), 2)

    def test_context_resources_release_on_deinit(self):
        deinit = EA[EA.index('void OnDeinit(const int reason)'):]
        self.assertIn('g_multiSymbolPortfolio.Release();', deinit)

    def test_timer_reports_each_symbol_score_and_direction_qualification(self):
        timer = EA[EA.index("void OnTimer(void)"):]
        self.assertIn("g_multiSymbolPortfolio.GetSnapshotAt(symbolIndex,symbolSnapshot)", timer)
        self.assertIn("symbolSnapshot.score.buyScore", timer)
        self.assertIn("symbolSnapshot.score.sellScore", timer)
        self.assertIn("symbolSnapshot.allowsBuy", timer)
        self.assertIn("symbolSnapshot.allowsSell", timer)
        self.assertIn("FLIPDEMON PORTFOLIO SCAN", timer)
        self.assertIn("portfolioNow-g_multiSymbolLastScanReport>=60", timer)

    def test_runtime_does_not_claim_cross_symbol_execution(self):
        self.assertIn('cross-symbol order routing is not enabled.', EA)


if __name__ == "__main__":
    unittest.main(verbosity=2)
