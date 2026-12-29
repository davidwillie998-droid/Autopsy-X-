import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
ENGINE = (ROOT / "MQL5/Include/AutopsyX/StructuralMomentumIntelligence.mqh").read_text(encoding="utf-8")


class StructuralMomentumIntegrationTests(unittest.TestCase):
    def test_engine_is_included_and_portfolio_owned(self):
        self.assertIn('#include <AutopsyX/StructuralMomentumIntelligence.mqh>', EA)
        self.assertIn('CStructuralMomentumPortfolioRegistry g_structuralMomentum;', EA)
        self.assertIn('g_structuralMomentum.Init(portfolioSymbols,InpStructuralMomentumTimeframe', EA)

    def test_every_symbol_is_updated_from_tick_and_timer_paths(self):
        self.assertGreaterEqual(EA.count('g_structuralMomentum.UpdateAll(InpEnableStructuralMomentumAlerts,InpVerboseLogging);'), 2)
        self.assertIn('void OnTimer(void)', EA)

    def test_chart_and_portfolio_entry_funnels_require_symbol_owned_context(self):
        self.assertIn('g_structuralMomentum.AllowsEntry(_Symbol,dir,structuralMaxAge,gateReason)', EA)
        self.assertIn('g_structuralMomentum.AllowsEntry(symbol,direction,structuralMaxAge,structuralReason)', EA)

    def test_engine_uses_closed_bars_and_checked_indicator_buffers(self):
        self.assertIn('CopyRates(m_symbol,m_timeframe,1,needed,rates)', ENGINE)
        self.assertIn('CopyBuffer(m_rsiHandle,0,1,needed,rsi)', ENGINE)
        self.assertIn('CopyBuffer(m_atrHandle,0,1,2,atr)', ENGINE)
        self.assertIn('if(closedBar==m_lastBarTime) return(false);', ENGINE)

    def test_filtered_trendline_and_volume_requirements_exist(self):
        self.assertIn('CountTouches(', ENGINE)
        self.assertIn('m_resistanceTouches>=3', ENGINE)
        self.assertIn('m_supportTouches>=3', ENGINE)
        self.assertIn('WasBrokenBeforeSignal(', ENGINE)
        self.assertIn('m_volumeRatio>=m_minVolumeRatio', ENGINE)

    def test_rsi_divergence_and_trendline_breaks_are_reported(self):
        self.assertIn('bullishDivergence', ENGINE)
        self.assertIn('bearishDivergence', ENGINE)
        self.assertIn('bullishRsiBreak', ENGINE)
        self.assertIn('bearishRsiBreak', ENGINE)

    def test_signal_engine_has_no_execution_authority(self):
        for forbidden in ('OrderSend(', 'OrderSendAsync(', 'CTrade', '.Buy(', '.Sell('):
            self.assertNotIn(forbidden, ENGINE)

    def test_indicator_handles_are_released(self):
        self.assertIn('IndicatorRelease(m_rsiHandle)', ENGINE)
        self.assertIn('IndicatorRelease(m_atrHandle)', ENGINE)
        self.assertIn('g_structuralMomentum.Release();', EA)


if __name__ == "__main__":
    unittest.main()
