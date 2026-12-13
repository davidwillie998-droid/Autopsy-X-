"""Deterministic reference and source-contract tests for reflexive metrics.

These tests do not execute MQL5 or establish trading performance.
"""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
MODULE = ROOT / "MQL5/Include/AutopsyX/ReflexiveMetrics.mqh"
EA = ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"
HARNESS = ROOT / "MQL5/Scripts/AutopsyX/ReflexiveMetricsHarness.mq5"


def classify_reference(*, efficiency, atr_acceleration, velocity,
                       persistence, imbalance, coverage, spread_to_atr,
                       regime_allowed=True):
    if (efficiency <= 0.20 and atr_acceleration < 1.05
            and abs(imbalance) < 0.20):
        return "EQUILIBRIUM"
    aligned = velocity * imbalance > 0.0
    confirmed = (
        regime_allowed
        and efficiency >= 0.35
        and atr_acceleration >= 1.20
        and abs(velocity) >= 0.01
        and persistence >= 70.0
        and abs(imbalance) >= 0.20
        and coverage >= 50.0
        and spread_to_atr <= 0.15
        and aligned
    )
    return "EXPANSION" if confirmed else "RESTRICTED"


class ReflexiveMetricsTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.module = MODULE.read_text()
        cls.ea = EA.read_text()

    def test_module_reuses_existing_regime_and_orderflow_engines(self):
        self.assertIn('#include "OrderFlow.mqh"', self.module)
        self.assertIn('#include "Regime.mqh"', self.module)
        self.assertIn("flow.PricePathEfficiency()", self.module)
        self.assertIn("flow.FlowPersistence()", self.module)
        self.assertIn("flow.ImbalanceRatio()", self.module)
        self.assertIn("flow.DirectionalCoveragePct()", self.module)
        self.assertIn("out.atrAcceleration=atr/averageAtr", self.module)

    def test_tick_velocity_requires_a_valid_older_reference_sample(self):
        self.assertIn("md.Count()<6", self.module)
        self.assertIn("candidate.timeMsc>=newest.timeMsc", self.module)
        self.assertIn("newest.timeMsc-candidate.timeMsc>=m_velocityWindowMs", self.module)
        self.assertIn("elapsedMsc<=0", self.module)
        self.assertIn("INSUFFICIENT_OR_STALE_TICK_WINDOW", self.module)

    def test_equilibrium_state_is_restricted(self):
        result = classify_reference(
            efficiency=0.12, atr_acceleration=0.92, velocity=0.001,
            persistence=45, imbalance=0.08, coverage=40,
            spread_to_atr=0.08,
        )
        self.assertEqual(result, "EQUILIBRIUM")

    def test_expansion_requires_directional_alignment_and_all_confirmations(self):
        good = classify_reference(
            efficiency=0.48, atr_acceleration=1.35, velocity=0.025,
            persistence=82, imbalance=0.31, coverage=68,
            spread_to_atr=0.09,
        )
        misaligned = classify_reference(
            efficiency=0.48, atr_acceleration=1.35, velocity=0.025,
            persistence=82, imbalance=-0.31, coverage=68,
            spread_to_atr=0.09,
        )
        self.assertEqual(good, "EXPANSION")
        self.assertEqual(misaligned, "RESTRICTED")

    def test_wide_spread_or_unsafe_regime_blocks_expansion_state(self):
        wide_spread = classify_reference(
            efficiency=0.48, atr_acceleration=1.35, velocity=0.025,
            persistence=82, imbalance=0.31, coverage=68,
            spread_to_atr=0.21,
        )
        unsafe_regime = classify_reference(
            efficiency=0.48, atr_acceleration=1.35, velocity=0.025,
            persistence=82, imbalance=0.31, coverage=68,
            spread_to_atr=0.09, regime_allowed=False,
        )
        self.assertEqual(wide_spread, "RESTRICTED")
        self.assertEqual(unsafe_regime, "RESTRICTED")

    def test_snapshot_is_bounded_score_evidence_without_execution_authority(self):
        self.assertNotIn("CTrade", self.module)
        self.assertNotIn("OrderSend", self.module)
        self.assertNotIn("PositionClose", self.module)
        self.assertNotIn("PositionModify", self.module)
        self.assertIn("g_reflexiveMetrics.Evaluate(g_md,g_orderFlow,g_regime,g_reflexiveRates,", self.ea)
        self.assertIn("AxApplyReflexiveBrokenPegScoreBonus(score)", self.ea)
        self.assertIn("g_reflexiveSnapshot.directionalAlignment", self.ea)
        self.assertIn("g_reflexiveSnapshot.state==AX_REFLEX_EXPANSION", self.ea)
        self.assertIn("InpEnablePyramidExecution    = false", self.ea)


    def test_spread_adjusted_closed_bar_expansion_uses_median_prior_bars(self):
        self.assertIn("ArrayGetAsSeries(rates)", self.module)
        self.assertIn("currentHigh-currentLow", self.module)
        self.assertIn("MathAbs(currentHigh-priorClose)", self.module)
        self.assertIn("MathAbs(currentLow-priorClose)", self.module)
        self.assertIn("(double)rates[1].spread*point", self.module)
        self.assertIn("count<lookback+3", self.module)
        self.assertIn("index=i+2", self.module)
        self.assertIn("Gap-inclusive true range expansion", (ROOT / "MQL5/Scripts/AutopsyX/ReflexiveMetricsHarness.mq5").read_text())
        self.assertIn("baseline[lookback/2]", self.module)
        self.assertIn("rangeLookback<5", self.module)
        self.assertIn("out.spreadAdjustedRangeExpansion>=m_minRangeExpansion", self.module)
        self.assertIn("out.rangeExpansionAvailable ?", self.module)
        self.assertIn("0.15*rangeScore", self.module)

    def test_missing_range_snapshot_cannot_confirm_reflexive_expansion(self):
        self.assertIn("out.rangeExpansionAvailable", self.module)
        self.assertIn("out.rangeExpansionAvailable &&", self.module)
        self.assertIn("bool ClassifyEvidence(SAxReflexiveSnapshot &out) const", self.module)
        self.assertIn("if(!ClassifyEvidence(out))", self.module)
        self.assertIn("InpReflexiveRangeLookback = 10", self.ea)
        self.assertIn("InpReflexiveMinRangeExpansion = 1.35", self.ea)
        self.assertIn("CopyRates(_Symbol,InpRegimeTimeframe,0", self.ea)
        self.assertIn("int reflexiveRequiredBars=InpReflexiveRangeLookback+3", self.ea)
        self.assertIn("reflexiveBarsCopied>=reflexiveRequiredBars", self.ea)
        self.assertIn("int reflexiveRateCount=(g_reflexiveRatesReady ?", self.ea)
        self.assertIn("reflexiveRateCount,g_reflexiveSnapshot", self.ea)

    def test_native_harness_covers_valid_and_invalid_fixtures(self):
        harness = HARNESS.read_text()
        for fixture in (
            "Expansion above median baseline",
            "No expansion at baseline",
            "Spread-adjusted current and baseline ranges",
            "Chronological array rejected",
            "Insufficient lookback rejected",
            "Spread-consumed range rejected",
            "Bullish reflexive expansion fixture",
            "Bearish reflexive expansion fixture",
            "Low-efficiency equilibrium fixture",
            "Conflicting velocity and order-flow fixture",
            "Wide-spread restriction fixture",
            "Missing completed-bar range evidence fixture",
            "Invalid evidence returns unavailable fixture",
        ):
            self.assertIn(fixture, harness)
        self.assertNotIn("CTrade", harness)
        self.assertNotIn("OrderSend", harness)

    def test_invalid_configuration_is_rejected(self):
        for token in (
            "velocityWindowMs<1000", "velocityWindowMs>60000",
            "minEfficiency<=0.0", "equilibriumEfficiency>=minEfficiency",
            "minFlowPersistencePct>100.0", "maxSpreadToAtr>1.0",
        ):
            self.assertIn(token, self.module)


if __name__ == "__main__":
    unittest.main()
