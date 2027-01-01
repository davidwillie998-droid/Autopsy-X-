"""Source-contract tests for closed-bar structural momentum integration.

These checks verify MQL5 wiring and safety boundaries. They do not replace
MetaEditor compilation, Strategy Tester replay, or broker-forward validation.
"""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
MODULE = ROOT / "MQL5/Include/AutopsyX/StructuralMomentumIntelligence.mqh"
CONTEXT = ROOT / "MQL5/Include/AutopsyX/MultiSymbolTrendContext.mqh"
EA = ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"


class StructuralMomentumSourceTests(unittest.TestCase):
    def test_failed_snapshot_resets_bar_cache_so_same_bar_can_retry(self):
        source = MODULE.read_text(encoding="utf-8")
        reset_start = source.index("void ResetSnapshot(const string status)")
        reset_end = source.index("void EmitAlerts(void)", reset_start)
        reset = source[reset_start:reset_end]
        self.assertIn("m_lastBarTime=0", reset)
        self.assertIn("latestClosedBar==m_lastBarTime", source)
        self.assertIn("ResetSnapshot(\"INDICATOR_HISTORY_UNAVAILABLE\")", source)

    def test_module_uses_completed_bars_and_confirmed_pivots(self):
        source = MODULE.read_text(encoding="utf-8")
        self.assertIn("iTime(m_symbol,m_timeframe,1)", source)
        self.assertIn("CopyRates(m_symbol,m_timeframe,1,", source)
        self.assertIn("CopyBuffer(m_rsiHandle,0,1,", source)
        self.assertIn("CopyBuffer(m_atrHandle,0,1,", source)
        self.assertIn("AX_SMI_DEFAULT_PIVOT_RIGHT", source)
        self.assertIn("rates[0].time", source)
        self.assertIn("m_lastBarTime=latestClosedBar", source)
        self.assertIn("bool IsCurrent(void) const", source)
        self.assertIn("latestClosedBar==m_snapshot.barTime", source)

    def test_filtered_trendlines_require_validity_and_three_touches(self):
        source = MODULE.read_text(encoding="utf-8")
        self.assertIn("AX_SMI_DEFAULT_MIN_TOUCHES    3", source)
        self.assertIn("violationBand=0.5*atr", source)
        self.assertIn("touchBand=0.5*atr", source)
        self.assertIn("touches<AX_SMI_DEFAULT_MIN_TOUCHES", source)
        self.assertIn("m_snapshot.filteredBullBreak", source)
        self.assertIn("m_snapshot.filteredBearBreak", source)

    def test_dynamic_breakouts_require_above_average_tick_volume(self):
        source = MODULE.read_text(encoding="utf-8")
        self.assertIn("rates[i].tick_volume", source)
        self.assertIn("m_snapshot.volumeRatio", source)
        self.assertIn("m_snapshot.volumeRatio>=1.20", source)
        self.assertIn("m_snapshot.dynamicBullBreak", source)
        self.assertIn("m_snapshot.dynamicBearBreak", source)
        self.assertIn("BuildDynamicLine(rates,copied,lowPivots,true", source)
        self.assertIn("BuildDynamicLine(rates,copied,highPivots,false", source)

    def test_dynamic_lines_are_age_span_and_invalidation_filtered(self):
        source = MODULE.read_text(encoding="utf-8")
        self.assertIn("older-newer<AX_SMI_DEFAULT_MIN_LINE_BARS", source)
        self.assertIn("newer>AX_SMI_DEFAULT_MAX_LINE_AGE", source)
        self.assertIn("Bar zero is deliberately excluded", source)
        self.assertIn("rates[bar].close<projected-violationBand", source)
        self.assertIn("rates[bar].close>projected+violationBand", source)

    def test_breakout_volume_and_rsi_line_breaks_require_stronger_confirmation(self):
        source = MODULE.read_text(encoding="utf-8")
        self.assertIn("m_snapshot.volumeRatio>=1.20", source)
        self.assertIn("currentRsi>projected+2.0", source)
        self.assertIn("currentRsi<projected-2.0", source)
        self.assertIn("older-newer>=AX_SMI_DEFAULT_MIN_LINE_BARS", source)

    def test_pivot_divergence_requires_material_price_rsi_and_time_separation(self):
        source = MODULE.read_text(encoding="utf-8")
        self.assertIn("AX_SMI_DEFAULT_MIN_DIV_BARS   8", source)
        self.assertIn("AX_SMI_DEFAULT_MIN_DIV_ATR    0.25", source)
        self.assertIn("AX_SMI_DEFAULT_MIN_DIV_RSI    3.0", source)
        self.assertIn("pivotSeparation>=AX_SMI_DEFAULT_MIN_DIV_BARS", source)
        self.assertIn("priceDisplacement>=AX_SMI_DEFAULT_MIN_DIV_ATR*currentAtr", source)
        self.assertIn("rsiDisplacement>=AX_SMI_DEFAULT_MIN_DIV_RSI", source)

    def test_rsi_pivot_and_regression_divergence_are_separate_engines(self):
        source = MODULE.read_text(encoding="utf-8")
        self.assertIn("m_snapshot.rsiBullBreak", source)
        self.assertIn("m_snapshot.rsiBearBreak", source)
        self.assertIn("m_snapshot.pivotBullDivergence", source)
        self.assertIn("m_snapshot.pivotBearDivergence", source)
        self.assertIn("RegressionSlope(rsi,copied", source)
        self.assertIn("m_snapshot.regressionBullDivergence", source)
        self.assertIn("m_snapshot.regressionBearDivergence", source)

    def test_module_has_no_order_or_position_authority(self):
        source = MODULE.read_text(encoding="utf-8")
        for forbidden in ("CTrade", "OrderSend(", "OrderSendAsync(", "PositionOpen(", "PositionClose("):
            self.assertNotIn(forbidden, source)

    def test_multi_symbol_context_owns_and_releases_its_own_engine(self):
        source = CONTEXT.read_text(encoding="utf-8")
        self.assertIn('#include "StructuralMomentumIntelligence.mqh"', source)
        self.assertIn("CStructuralMomentumIntelligence m_structuralMomentum;", source)
        self.assertIn("m_structuralMomentum.Init(m_symbol,structuralMomentumTimeframe,false)", source)
        self.assertIn("if(m_structuralReady) m_structuralMomentum.Update()", source)
        self.assertIn("structuralMomentumTimeframe", source)
        self.assertIn("m_structuralMomentum.Update()", source)
        self.assertNotIn("m_structuralMomentum.Update(true)", source)
        self.assertIn("m_structuralMomentum.ApplyConfirmation(m_score,m_structuralMomentumScoreWeight)", source)
        self.assertIn("structuralMomentumScoreWeight=6.0", source)
        self.assertIn("m_structuralMomentum.Release()", source)
        self.assertIn("enableStructuralMomentum=true", source)
        self.assertIn("m_structuralReady=(enableStructuralMomentum &&", source)
        self.assertIn("m_structuralRequired=enableStructuralMomentum", source)
        self.assertIn("!m_structuralMomentum.IsCurrent()", source)
        self.assertIn("STRUCTURAL_MOMENTUM_SNAPSHOT_UNAVAILABLE_OR_STALE", source)

    def test_main_ea_initializes_updates_fuses_and_releases_engine(self):
        source = EA.read_text(encoding="utf-8")
        self.assertIn("#include <AutopsyX/StructuralMomentumIntelligence.mqh>", source)
        self.assertIn("g_structuralMomentum.Init(_Symbol,InpStructuralMomentumTimeframe,InpStructuralMomentumAlerts)", source)
        self.assertIn("InpStructuralMomentumTimeframe = PERIOD_M15", source)
        self.assertIn("if(g_structuralMomentumReady) g_structuralMomentum.Update()", source)
        self.assertIn("g_structuralMomentum.Update(true)", source)
        self.assertIn("g_structuralMomentum.ApplyConfirmation(score,InpStructuralMomentumScoreWeight)", source)
        self.assertIn("g_structuralMomentum.Release()", source)
        self.assertIn("InpEnableStructuralMomentumIntelligence", source)
        self.assertIn("!g_structuralMomentum.IsCurrent()", source)
        self.assertIn("structural momentum evidence is unavailable or stale", source)
        portfolio = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolPortfolioContext.mqh").read_text(encoding="utf-8")
        self.assertIn("enableStructuralMomentum=true", portfolio)
        self.assertIn("regimeTimeframe,structuralMomentumTimeframe,", portfolio)
        self.assertIn("precisionCloseLocation,captureFastTicks,captureMagic,", portfolio)
        self.assertIn("structuralMomentumScoreWeight=6.0", portfolio)

    def test_conflicting_structure_reduces_confirmation_and_divergence_is_not_double_counted(self):
        source = MODULE.read_text(encoding="utf-8")
        self.assertIn("double opposingEvidence=0.0", source)
        self.assertIn("alignedEvidence+alignedDivergence-", source)
        self.assertIn("opposingEvidence-opposingDivergence", source)
        self.assertIn("MathMax(alignedDivergence,0.75)", source)
        self.assertIn("MathMax(opposingDivergence,0.75)", source)
        self.assertIn("-maximumWeight,maximumWeight", source)

    def test_confirmation_cannot_create_a_direction_from_no_base_signal(self):
        source = MODULE.read_text(encoding="utf-8")
        self.assertIn("score.action==AX_DIR_NONE", source)
        self.assertIn("Confirmation only: never manufactures a direction", source)

    def test_structural_confirmation_cannot_reverse_the_base_signal(self):
        source = MODULE.read_text(encoding="utf-8")
        self.assertIn("const ENUM_AX_DIR baseDirection=score.action", source)
        self.assertIn("score.action!=AX_DIR_NONE && score.action!=baseDirection", source)
        self.assertIn("score.action=AX_DIR_NONE", source)
        self.assertIn("A reverse trade needs a fresh base signal", source)


if __name__ == "__main__":
    unittest.main(verbosity=2)
