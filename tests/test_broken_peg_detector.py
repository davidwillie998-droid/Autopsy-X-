"""Source-contract and reference tests for the observational broken-peg detector."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
MODULE = ROOT / "MQL5/Include/AutopsyX/BrokenPegDetector.mqh"


class BrokenPegDetectorTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = MODULE.read_text()

    def test_detector_reuses_existing_liquidity_and_reflexive_snapshots(self):
        self.assertIn('#include "Liquidity.mqh"', self.source)
        self.assertIn('#include "ReflexiveMetrics.mqh"', self.source)
        self.assertIn("const CLiquidityEngine &liquidity", self.source)
        self.assertIn("const SAxReflexiveSnapshot &reflexive", self.source)
        self.assertIn("HasEqualBoundary(liquidity", self.source)

    def test_compression_uses_prior_closed_bars_only(self):
        self.assertIn("rates[i].high", self.source)
        self.assertIn("rates[i].low", self.source)
        self.assertIn("for(int i=2;i<m_compressionBars+2;i++)", self.source)
        self.assertIn("!ArrayGetAsSeries(rates)", self.source)
        self.assertIn("rates[1].time", self.source)

    def test_requires_compression_and_repeated_boundary_tests(self):
        self.assertIn("out.compressionAtr>m_maxCompressionAtr", self.source)
        self.assertIn("upperTouches<2 || lowerTouches<2", self.source)
        self.assertIn("AX_BROKEN_PEG_COMPRESSED", self.source)

    def test_requires_existing_equal_level_and_reflexive_confirmation(self):
        self.assertIn("liquidity.IsEqualLevel(i)", self.source)
        self.assertIn("reflexive.state!=AX_REFLEX_EXPANSION", self.source)
        self.assertIn("reflexive.directionalAlignment", self.source)
        self.assertIn("reflexive.rangeExpansionAvailable", self.source)

    def test_requires_volume_surge_body_and_spread_adjusted_break(self):
        self.assertIn("tick_volume", self.source)
        self.assertIn("Median(volumeBaseline,20)", self.source)
        self.assertIn("m_minTickVolumeRatio", self.source)
        self.assertIn("m_minBodyRatio", self.source)
        self.assertIn("MathMax(1.5*spreadPrice,m_breakoutBufferAtr*atr)", self.source)
        self.assertIn("signalClose>boxHigh+out.breakoutBuffer", self.source)
        self.assertIn("signalClose<boxLow-out.breakoutBuffer", self.source)

    def test_signal_ohlc_and_reflexive_numeric_evidence_fail_closed(self):
        self.assertIn("INVALID_SIGNAL_BAR_OHLC", self.source)
        self.assertIn("signalOpen<signalLow", self.source)
        self.assertIn("signalClose>signalHigh", self.source)
        self.assertIn("MathIsValidNumber(reflexive.spreadToAtr)", self.source)
        self.assertIn("MathIsValidNumber(reflexive.spreadAdjustedRangeExpansion)", self.source)
        self.assertIn("reflexive.spreadToAtr<0.0 || reflexive.spreadToAtr>0.15", self.source)
        self.assertIn("(reflexive.direction!=1 && reflexive.direction!=-1)", self.source)

    def test_duplicate_or_out_of_order_bars_are_rejected(self):
        self.assertIn("signalTime<=m_lastSignalBar", self.source)
        self.assertIn("m_lastSignalBar=signalTime", self.source)

    def test_history_depth_is_minimal_for_compression_and_volume_window(self):
        self.assertIn("int required=(int)MathMax(m_compressionBars+2,22)", self.source)

    def test_unavailable_reflexive_snapshot_does_not_consume_signal_bar(self):
        branch = self.source.split('if(!reflexive.valid || reflexive.state!=AX_REFLEX_EXPANSION', 1)[1].split(
            'bool bullish=', 1
        )[0]
        self.assertIn('out.reason="REFLEXIVE_CONFIRMATION_UNAVAILABLE"', branch)
        self.assertIn("return(false)", branch)
        self.assertNotIn("m_lastSignalBar=signalTime", branch)

    def test_observational_only_no_order_or_permission_authority(self):
        for forbidden in ("CTrade", "OrderSend(", "PositionOpen(", "OrderCheck("):
            self.assertNotIn(forbidden, self.source)

    @staticmethod
    def classify(compressed, equal_level, reflexive, direction, close, boundary,
                 buffer, volume_ratio, body_ratio, min_volume=1.8, min_body=0.65):
        if not compressed or not equal_level:
            return "NONE"
        if not reflexive or volume_ratio < min_volume or body_ratio < min_body:
            return "RESTRICTED"
        if direction > 0 and close > boundary + buffer:
            return "BULLISH"
        if direction < 0 and close < boundary - buffer:
            return "BEARISH"
        return "COMPRESSED"

    def test_native_harness_covers_fail_closed_fixtures(self):
        harness = (ROOT / "MQL5/Scripts/AutopsyX/BrokenPegDetectorHarness.mq5").read_text()
        self.assertIn("#include <AutopsyX/BrokenPegDetector.mqh>", harness)
        self.assertIn("Compression without tracked equal liquidity", harness)
        self.assertIn("Wide range is rejected as non-compression", harness)
        self.assertIn("Insufficient bar history fails closed", harness)
        self.assertIn("Chronological rates array rejected", harness)
        self.assertIn("Unavailable reflexive snapshot does not create signal", harness)
        self.assertIn("Bullish equal-high peg breakout confirmed", harness)
        self.assertIn("Bearish equal-low peg breakout confirmed", harness)
        for forbidden in ("CTrade", "OrderSend(", "PositionOpen("):
            self.assertNotIn(forbidden, harness)

    def test_native_harness_has_positive_bullish_and_bearish_fixtures(self):
        harness = (ROOT / "MQL5/Scripts/AutopsyX/BrokenPegDetectorHarness.mq5").read_text()
        liquidity = (ROOT / "MQL5/Include/AutopsyX/Liquidity.mqh").read_text()
        self.assertIn("#define AX_TEST_HARNESS", harness)
        self.assertIn("SetTestEqualLevels(101.0,99.0)", harness)
        self.assertIn("Bullish equal-high peg breakout confirmed", harness)
        self.assertIn("Bearish equal-low peg breakout confirmed", harness)
        self.assertIn("Duplicate bullish signal bar rejected", harness)
        self.assertIn("#ifdef AX_TEST_HARNESS", liquidity)
        self.assertIn("void              SetTestEqualLevels", liquidity)
        self.assertIn("#endif", liquidity)
        self.assertIn("m_levels[0].touches=2", liquidity)
        self.assertIn("m_levels[1].touches=2", liquidity)

    def test_ea_integration_is_bounded_score_evidence(self):
        ea = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text()
        self.assertIn('#include <AutopsyX/BrokenPegDetector.mqh>', ea)
        self.assertIn("InpEnableBrokenPegAnalysis", ea)
        self.assertIn("g_brokenPegDetector.Configure", ea)
        self.assertIn("g_brokenPegDetector.EvaluateClosedBar", ea)
        self.assertIn("g_liq,g_reflexiveSnapshot", ea)
        self.assertIn("g_regime.CurrentAtr()", ea)
        self.assertIn("AxApplyReflexiveBrokenPegScoreBonus(score)", ea)
        self.assertIn("g_brokenPegSnapshot.state==AX_BROKEN_PEG_BULLISH", ea)
        self.assertIn("g_brokenPegSnapshot.state==AX_BROKEN_PEG_BEARISH", ea)
        self.assertIn("Only its bounded score evidence is consumed", ea)
        self.assertIn("g_brokenPegRatesReady=(brokenPegBarsCopied>=brokenPegRequiredBars)", ea)
        for forbidden in ("g_pendingScore.buyScore", "g_pendingScore.sellScore",
                          "g_entryEngine.Configure", "g_risk.SetRisk"):
            detector_block = ea.split("// Broken Peg consumes the same closed-bar clock", 1)[1].split(
                "datetime orbServerTime", 1
            )[0]
            self.assertNotIn(forbidden, detector_block)

    def test_reference_scenarios(self):
        self.assertEqual(self.classify(True, True, True, 1, 102, 100, 1, 2.0, .8), "BULLISH")
        self.assertEqual(self.classify(True, True, True, -1, 98, 100, 1, 2.0, .8), "BEARISH")
        self.assertEqual(self.classify(True, True, False, 1, 102, 100, 1, 2.0, .8), "RESTRICTED")
        self.assertEqual(self.classify(True, False, True, 1, 102, 100, 1, 2.0, .8), "NONE")
        self.assertEqual(self.classify(True, True, True, 1, 100.5, 100, 1, 2.0, .8), "COMPRESSED")
        self.assertEqual(self.classify(True, True, True, 1, 102, 100, 1, 1.2, .8), "RESTRICTED")


if __name__ == "__main__":
    unittest.main()
