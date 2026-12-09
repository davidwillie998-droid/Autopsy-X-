"""Contracts for isolated per-symbol market and trend contexts."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
CONTEXT = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolTrendContext.mqh").read_text(encoding="utf-8")


class MultiSymbolTrendContextTests(unittest.TestCase):
    def test_context_owns_symbol_specific_market_and_direction_engines(self):
        for engine in (
            "CMarketData                  m_market",
            "CW1InstitutionalDirection    m_w1",
            "CD1InstitutionalLevels       m_d1",
            "CH4TrendBreakoutEngine       m_h4",
            "CPrecisionEntryEngine        m_precision",
        ):
            self.assertIn(engine, CONTEXT)

    def test_context_initializes_every_engine_with_its_own_symbol(self):
        init = CONTEXT[CONTEXT.index("bool Init("):CONTEXT.index("void Release(")]
        self.assertIn("m_market.Init(m_symbol)", init)
        self.assertIn("m_w1.Init(m_symbol", init)
        self.assertIn("m_d1.Init(m_symbol", init)
        self.assertIn("m_h4.Init(m_symbol", init)
        self.assertIn("m_precision.Init(m_symbol", init)

    def test_direction_gate_fails_closed_when_any_symbol_context_is_unavailable(self):
        gate = CONTEXT[CONTEXT.index("bool AllowsDirection("):CONTEXT.index("string Symbol(")]
        self.assertIn("!m_w1Ready", gate)
        self.assertIn("!m_d1Ready", gate)
        self.assertIn("!m_h4Ready", gate)
        self.assertIn("!m_precisionReady", gate)
        self.assertIn("m_w1.AllowsDirection(direction)", gate)
        self.assertIn("m_d1.AllowsDirection(direction)", gate)
        self.assertIn("m_h4.AllowsDirection(direction)", gate)
        self.assertIn("m_precision.AllowsDirection(direction)", gate)

    def test_context_never_falls_back_to_chart_symbol(self):
        self.assertNotIn("_Symbol", CONTEXT)
        self.assertIn("SymbolSelect(symbol,true)", CONTEXT)
        self.assertIn("m_market.CurrentBid()", CONTEXT)
        self.assertIn("m_market.CurrentAsk()", CONTEXT)

    def test_signal_engines_are_owned_and_initialized_per_symbol(self):
        for engine in (
            "CMomentumEngine              m_momentum",
            "CMicrostructureEngine         m_microstructure",
            "CLiquidityEngine              m_liquidity",
            "CRegimeEngine                 m_regime",
            "CSignalScorer                 m_scorer",
        ):
            self.assertIn(engine, CONTEXT)
        self.assertIn("m_regime.Init(m_symbol,regimeTimeframe)", CONTEXT)
        self.assertIn("m_liquidity.Init(m_symbol,regimeTimeframe)", CONTEXT)
        self.assertIn("m_scorer.Configure(minScoreToAct,minGapToAct)", CONTEXT)
        self.assertIn("m_score.confidence>=m_minConfidenceToEnter", CONTEXT)
        self.assertIn("m_scorer.Evaluate(m_market,m_momentum,m_microstructure,m_liquidity,m_regime)", CONTEXT)

    def test_signal_direction_requires_both_local_score_and_htf_authority(self):
        gate = CONTEXT[CONTEXT.index("bool SignalAllowsDirection("):CONTEXT.index("string Symbol(")]
        self.assertIn("!m_signalReady", gate)
        self.assertIn("!AllowsDirection(direction)", gate)
        self.assertIn("m_score.action==direction", gate)

    def test_context_releases_symbol_bound_indicator_handles(self):
        release = CONTEXT[CONTEXT.index("void Release("):CONTEXT.index("bool Update(")]
        self.assertIn("m_h4.Release()", release)
        self.assertIn("m_precision.Release()", release)


if __name__ == "__main__":
    unittest.main(verbosity=2)
