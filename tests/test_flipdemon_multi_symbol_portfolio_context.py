"""Source contracts for the dynamic one-chart multi-symbol context owner."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
PORTFOLIO = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolPortfolioContext.mqh").read_text(encoding="utf-8")


class MultiSymbolPortfolioContextTests(unittest.TestCase):
    def test_symbol_universe_is_dynamic_and_csv_configurable(self):
        self.assertIn("StringSplit(csvSymbols", PORTFOLIO)
        self.assertIn("ArrayResize(m_contexts,next)", PORTFOLIO)
        self.assertIn("ArrayResize(m_symbols,next)", PORTFOLIO)
        self.assertNotIn("MAX_SYMBOL", PORTFOLIO)

    def test_duplicate_and_empty_symbols_are_ignored(self):
        self.assertIn("StringTrimLeft(symbol)", PORTFOLIO)
        self.assertIn("StringTrimRight(symbol)", PORTFOLIO)
        self.assertIn("FindSymbol(symbol)>=0", PORTFOLIO)

    def test_each_symbol_owns_a_separate_trend_context(self):
        self.assertIn("CMultiSymbolTrendContext m_contexts[]", PORTFOLIO)
        self.assertIn("m_contexts[m_count].Init(symbol", PORTFOLIO)
        self.assertIn("m_contexts[i].Update(force)", PORTFOLIO)

    def test_direction_queries_are_symbol_scoped_and_fail_closed(self):
        gate = PORTFOLIO[PORTFOLIO.index("bool AllowsDirection("):PORTFOLIO.index("bool IsSymbolReady(")]
        self.assertIn("FindSymbol(symbol)", gate)
        self.assertIn("if(index<0) return(false)", gate)
        self.assertIn("m_contexts[index].AllowsDirection(symbol", gate) if False else None
        self.assertIn("m_contexts[index].AllowsDirection(direction)", gate)

    def test_one_unavailable_symbol_does_not_disable_other_contexts(self):
        init = PORTFOLIO[PORTFOLIO.index("bool Init("):PORTFOLIO.index("int UpdateAll(")]
        self.assertIn("if(!ready)", init)
        self.assertIn("m_count++", init)
        self.assertNotIn("if(!ready)\n            return(false)", init)

    def test_failed_context_initialization_is_excluded_from_active_count(self):
        init = PORTFOLIO[PORTFOLIO.index("bool Init("):PORTFOLIO.index("int UpdateAll(")]
        self.assertIn("bool contextInitialized=m_contexts[m_count].IsInitialized()", init)
        self.assertIn("if(!contextInitialized)", init)
        self.assertIn("m_contexts[m_count].Release()", init)
        self.assertIn("m_symbols[m_count]=\"\"", init)
        self.assertIn("continue;", init)
        self.assertIn("m_count++", init)

    def test_symbol_snapshot_exposes_independent_direction_and_quote_state(self):
        self.assertIn("struct SAxPortfolioSymbolSnapshot", PORTFOLIO)
        self.assertIn("bool GetSnapshotAt(", PORTFOLIO)
        self.assertIn("ZeroMemory(snapshot.score)", PORTFOLIO)
        self.assertNotIn("ZeroMemory(snapshot);", PORTFOLIO)
        snapshot = PORTFOLIO[PORTFOLIO.index("bool GetSnapshotAt("):PORTFOLIO.index("int SymbolCount(")]
        self.assertIn("snapshot.trendAllowsBuy=m_contexts[index].AllowsDirection(AX_DIR_BUY)", snapshot)
        self.assertIn("snapshot.trendAllowsSell=m_contexts[index].AllowsDirection(AX_DIR_SELL)", snapshot)
        self.assertIn("snapshot.allowsBuy=m_contexts[index].SignalAllowsDirection(AX_DIR_BUY)", snapshot)
        self.assertIn("snapshot.allowsSell=m_contexts[index].SignalAllowsDirection(AX_DIR_SELL)", snapshot)
        self.assertIn("snapshot.signalReady=m_contexts[index].GetSignal(snapshot.score)", snapshot)
        self.assertIn("snapshot.bid=m_contexts[index].Bid()", snapshot)
        self.assertIn("snapshot.ask=m_contexts[index].Ask()", snapshot)
        self.assertIn("snapshot.spreadPoints=m_contexts[index].SpreadPoints()", snapshot)
        self.assertIn("if(index<0 || index>=m_count) return(false)", snapshot)

    def test_release_releases_every_owned_context(self):
        release = PORTFOLIO[PORTFOLIO.index("void Release("):PORTFOLIO.index("bool Init(")]
        self.assertIn("m_contexts[i].Release()", release)
        self.assertIn("ArrayResize(m_contexts,0)", release)


if __name__ == "__main__":
    unittest.main(verbosity=2)
