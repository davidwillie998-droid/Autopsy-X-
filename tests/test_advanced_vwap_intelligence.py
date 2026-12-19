"""Static contract checks for the five-engine closed-bar VWAP module."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
HEADER = ROOT / "MQL5" / "Include" / "AutopsyX" / "AdvancedVWAPIntelligence.mqh"
EA = ROOT / "MQL5" / "Experts" / "AutopsyX" / "AutopsyX_FlipDemon_Extreme.mq5"


class AdvancedVWAPIntelligenceTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = HEADER.read_text(encoding="utf-8-sig")
        cls.ea = EA.read_text(encoding="utf-8-sig")

    def test_module_guard_and_signal_only_scope(self):
        self.assertIn("#ifndef AX_ADVANCED_VWAP_INTELLIGENCE_MQH", self.source)
        self.assertIn("#endif // AX_ADVANCED_VWAP_INTELLIGENCE_MQH", self.source)
        self.assertIsNone(re.search(r"\b(OrderSend|PositionOpen|CTrade)\b", self.source))

    def test_all_five_engine_outputs_exist(self):
        required = (
            "dynamicSwingVwap",
            "swingHighAnchoredVwap",
            "swingLowAnchoredVwap",
            "mtfExecutionVwap",
            "mtfConfirmationVwap",
            "mtfMacroVwap",
            "bandUpper1",
            "bandLower1",
            "bandUpper2",
            "bandLower2",
            "movingVwap",
            "ema",
            "bullishCross",
            "bearishCross",
        )
        for field in required:
            with self.subTest(field=field):
                self.assertIn(field, self.source)

    def test_market_data_uses_closed_bars_only(self):
        self.assertIn("CopyRates(m_symbol,m_executionTf,1,required,rates)", self.source)
        self.assertIn("CopyRates(m_symbol,tf,1,m_historyBars,rates)", self.source)
        self.assertIn("iTime(m_symbol,m_executionTf,1)", self.source)
        self.assertNotRegex(self.source, r"CopyRates\([^;]*,\s*0\s*,")

    def test_swings_are_confirmed_before_anchor_selection(self):
        self.assertIn("shift<m_swingRight", self.source)
        self.assertIn("shift+m_swingLeft>=ArraySize(rates)", self.source)
        self.assertIn("for(int i=m_swingRight;i+m_swingLeft<count;i++)", self.source)

    def test_volume_weighting_uses_consistent_real_or_tick_volume(self):
        self.assertIn("positive*2>count", self.source)
        self.assertIn("rates[i].real_volume", self.source)
        self.assertIn("bar.tick_volume", self.source)
        self.assertIn("sumV<=0.0", self.source)

    def test_moving_vwap_cross_uses_prior_closed_bar_values(self):
        self.assertIn("CalculateMovingVWAP(rates,copied,m_movingVwapPeriod,m_historyBars,1)", self.source)
        self.assertIn("priorVwap<=priorMoving", self.source)
        self.assertIn("priorVwap>=priorMoving", self.source)

    def test_portfolio_vwap_registry_owns_closed_bar_context_per_symbol(self):
        engine = (ROOT / "MQL5" / "Include" / "AutopsyX" / "VWAPEngine.mqh").read_text(encoding="utf-8-sig")
        self.assertIn("class CMultiSymbolVWAPRegistry", engine)
        self.assertIn("CVWAPEngine m_engines[];", engine)
        self.assertIn("m_engines[m_count].Configure(mode,rollingBars", engine)
        self.assertIn("iTime(symbol,timeframe,1)", engine)
        self.assertIn("iClose(symbol,timeframe,1)", engine)
        self.assertIn("m_engines[index].GetVWAP(symbol,timeframe)", engine)
        self.assertIn("m_engines[index].ClassifyVWAPTrend(closedClose,value,atrPrice)", engine)
        self.assertIn("m_atrHandles[m_count]=iATR(symbol,m_timeframe,m_atrPeriod)", engine)
        self.assertIn("CopyBuffer(m_atrHandles[index],0,1,1,atrBuffer)", engine)
        self.assertIn("IndicatorRelease(m_atrHandles[i])", engine)
        self.assertIn("m_timeframe=timeframe;", engine)
        self.assertIn("timeframe!=m_timeframe", engine)
        self.assertIn("if(m_barTimes[index]!=barTime)", engine)
        self.assertIn("VWAP_ATR_UNAVAILABLE", engine)
        self.assertIn("VWAP_NEUTRAL_OR_UNAVAILABLE", engine)

    def test_portfolio_pyramid_vwap_gate_uses_symbol_owned_registry(self):
        start = self.ea.index("bool AxEvaluatePortfolioPyramidCampaigns(void)")
        end = self.ea.index("//--- self-tuning:", start)
        pyramid = self.ea[start:end]
        self.assertIn("g_multiSymbolVwap.Read(group.symbol,InpRegimeTimeframe,", pyramid)
        self.assertNotIn("group.symbol!=_Symbol", pyramid)
        self.assertNotIn("g_vwapValue", pyramid)
        self.assertNotIn("g_vwapTrend", pyramid)
        self.assertIn("g_multiSymbolVwap.Init(portfolioSymbols", self.ea)
        self.assertIn("g_multiSymbolVwap.Release();", self.ea)

    def test_ea_wires_module_as_bounded_score_evidence(self):
        self.assertIn("#include <AutopsyX/AdvancedVWAPIntelligence.mqh>", self.ea)
        self.assertIn("class CMultiSymbolAdvancedVWAPRegistry", self.source)
        self.assertIn("g_multiSymbolAdvancedVwap.Init(", self.ea)
        self.assertIn("g_multiSymbolAdvancedVwap.UpdateAll()", self.ea)
        self.assertIn("g_multiSymbolAdvancedVwap.Read(_Symbol,g_advancedVwapSnapshot)", self.ea)
        self.assertIn("g_multiSymbolAdvancedVwap.Release()", self.ea)
        self.assertNotIn("g_advancedVwap.Configure(", self.ea)
        self.assertNotIn("g_advancedVwap.Update(true)", self.ea)
        self.assertIn("void AxApplyAdvancedVWAPScoreBonus(SAxScore &score)", self.ea)
        self.assertIn("AxApplyAdvancedVWAPScoreBonus(score);", self.ea)
        self.assertIn("g_advancedVwapSnapshot.confluenceScore", self.ea)
        self.assertIn("InpAdvancedVWAPScoreWeight", self.ea)
        self.assertIn("g_w1Institutional.AllowsDirection(AX_DIR_BUY)", self.ea)
        self.assertIn("g_d1Institutional.AllowsDirection(AX_DIR_SELL)", self.ea)


if __name__ == "__main__":
    unittest.main()
