from pathlib import Path
import math
import unittest


ROOT = Path(__file__).resolve().parents[1]
MODULE = ROOT / "MQL5/Include/AutopsyX/TimeSeriesMomentum.mqh"
CONTEXT = ROOT / "MQL5/Include/AutopsyX/MultiSymbolTrendContext.mqh"
PORTFOLIO = ROOT / "MQL5/Include/AutopsyX/MultiSymbolPortfolioContext.mqh"


def normalized_log_momentum(closes_newest_first, horizon):
    returns = [
        math.log(closes_newest_first[i] / closes_newest_first[i + 1])
        for i in range(60)
    ]
    mean = sum(returns) / len(returns)
    variance = sum((value - mean) ** 2 for value in returns) / (len(returns) - 1)
    sigma = math.sqrt(variance)
    return math.log(
        closes_newest_first[0] / closes_newest_first[horizon]
    ) / (sigma * math.sqrt(horizon))


def consensus(scores, threshold=0.20):
    bullish = sum(value >= threshold for value in scores)
    bearish = sum(value <= -threshold for value in scores)
    if bullish >= 2 and bullish > bearish:
        return "BUY"
    if bearish >= 2 and bearish > bullish:
        return "SELL"
    return "NONE"


class Day23MomentumContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.module = MODULE.read_text(encoding="utf-8")
        cls.context = CONTEXT.read_text(encoding="utf-8")
        cls.portfolio = PORTFOLIO.read_text(encoding="utf-8")

    def test_completed_bar_copy_excludes_forming_bar(self):
        self.assertIn("CopyClose(m_symbol,m_timeframe,1,61,closes)", self.module)
        self.assertIn("iTime(m_symbol,m_timeframe,1)", self.module)

    def test_three_horizons_are_volatility_normalized(self):
        self.assertIn("NormalizedReturn(closes,5,sigma)", self.module)
        self.assertIn("NormalizedReturn(closes,20,sigma)", self.module)
        self.assertIn("NormalizedReturn(closes,60,sigma)", self.module)
        self.assertIn("sigma*MathSqrt((double)horizon)", self.module)
        self.assertIn("ReturnVolatility(closes,60)", self.module)

    def test_two_of_three_consensus_is_directional_and_fail_closed(self):
        self.assertIn("bullish>=2 && bullish>bearish", self.module)
        self.assertIn("bearish>=2 && bearish>bullish", self.module)
        self.assertIn("m_direction==direction", self.module)
        self.assertIn("INSUFFICIENT_COMPLETED_CLOSE_HISTORY", self.module)
        self.assertIn("ZERO_OR_INVALID_RETURN_VOLATILITY", self.module)

    def test_momentum_decay_is_exposed_as_diagnostic(self):
        self.assertIn("MathAbs(shortZ)-MathAbs(longZ)", self.module)
        self.assertIn("MomentumDecay(void)", self.module)
        self.assertIn("TimeSeriesMomentumDecay", self.context)
        self.assertIn("timeSeriesMomentumDecay", self.portfolio)

    def test_engine_is_owned_and_updated_per_symbol_context(self):
        self.assertIn("CTimeSeriesMomentumEngine    m_timeSeriesMomentum", self.context)
        self.assertIn("m_timeSeriesMomentum.Init(m_symbol,regimeTimeframe,0.20)", self.context)
        self.assertIn("m_timeSeriesMomentum.Update(force)", self.context)
        self.assertIn("m_timeSeriesMomentum.AllowsDirection(direction)", self.context)

    def test_portfolio_snapshot_exposes_symbol_specific_diagnostics(self):
        for field in (
            "timeSeriesMomentumShortZ",
            "timeSeriesMomentumMediumZ",
            "timeSeriesMomentumLongZ",
            "timeSeriesMomentumConsistency",
            "timeSeriesMomentumReason",
        ):
            self.assertIn(field, self.portfolio)

    def test_research_module_has_no_order_submission_or_sizing_authority(self):
        for forbidden in ("OrderSend(", "OrderSendAsync(", "CTrade", "OrderCalcMargin"):
            self.assertNotIn(forbidden, self.module)

    def test_consensus_reference_cases(self):
        self.assertEqual(consensus([0.8, 0.3, -0.1]), "BUY")
        self.assertEqual(consensus([-0.8, -0.3, 0.1]), "SELL")
        self.assertEqual(consensus([0.8, -0.8, 0.1]), "NONE")
        self.assertEqual(consensus([0.1, 0.1, 0.1]), "NONE")

    def test_normalized_momentum_reference_is_finite(self):
        # Deterministic geometric price path with a mild positive drift.
        closes = [100.0 * math.exp(-0.0004 * i + 0.0002 * math.sin(i)) for i in range(61)]
        score = normalized_log_momentum(closes, 20)
        self.assertTrue(math.isfinite(score))
        self.assertGreater(score, 0.0)


if __name__ == "__main__":
    unittest.main()
