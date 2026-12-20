from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]
VWAP = (ROOT / "MQL5/Include/AutopsyX/VWAPEngine.mqh").read_text(encoding="utf-8")
ADVANCED = (ROOT / "MQL5/Include/AutopsyX/AdvancedVWAPIntelligence.mqh").read_text(encoding="utf-8")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


class AdvancedVWAPContractTests(unittest.TestCase):
    def test_base_vwap_uses_only_closed_bars_and_rejects_incomplete_windows(self):
        self.assertIn("CopyRates(symbol,tf,1,m_rollingBars,rates)", VWAP)
        self.assertIn("if(copied<m_rollingBars) return(-1);", VWAP)
        self.assertIn("realVolBarCount*2>count", VWAP)

    def test_base_vwap_rejects_invalid_prices_and_volume(self):
        self.assertIn("!MathIsValidNumber(rates[i].high)", VWAP)
        self.assertIn("!MathIsValidNumber(rates[i].low)", VWAP)
        self.assertIn("!MathIsValidNumber(rates[i].close)", VWAP)
        self.assertIn("!MathIsValidNumber(vol) || vol<0.0", VWAP)
        self.assertIn("rates[i].high<rates[i].low", VWAP)

    def test_advanced_vwap_exposes_distinct_directional_and_extension_evidence(self):
        for field in (
            "vwapSlopeAtr",
            "priceDistanceAtr",
            "aboveVwapBars",
            "belowVwapBars",
            "acceptanceRatio",
            "bullishReclaim",
            "bearishRejection",
            "regime",
        ):
            self.assertIn(field, ADVANCED)

    def test_slope_and_atr_are_derived_from_closed_ohlc(self):
        self.assertIn("CalculateATRFromRates", ADVANCED)
        self.assertIn("WindowVWAP(rates,5,m_historyBars)", ADVANCED)
        self.assertIn("m_read.vwapSlopeAtr=(m_read.bandVwap-olderVwap)/atr", ADVANCED)
        self.assertIn("CopyRates(m_symbol,m_executionTf,1,required,rates)", ADVANCED)

    def test_acceptance_uses_multiple_historical_vwap_observations(self):
        self.assertIn("const int window=8;", ADVANCED)
        self.assertIn("WindowVWAP(rates,i,m_historyBars)", ADVANCED)
        self.assertIn("m_read.acceptanceRatio=(double)MathMax(above,below)/(double)window", ADVANCED)

    def test_extension_is_not_rewarded_as_continuation(self):
        self.assertIn('m_read.regime="EXTENDED"', ADVANCED)
        self.assertIn("MathAbs(m_read.priceDistanceAtr)>=2.5", ADVANCED)
        self.assertIn("score=(int)MathRound((double)score*0.5)", ADVANCED)

    def test_advanced_vwap_engines_are_independent_for_every_portfolio_symbol(self):
        self.assertIn("class CMultiSymbolAdvancedVWAPRegistry", ADVANCED)
        self.assertIn("CAdvancedVWAPIntelligence m_engines[]", ADVANCED)
        self.assertIn("m_engines[m_count].Configure(symbol", ADVANCED)
        self.assertIn("m_engines[i].Update(false)", ADVANCED)
        self.assertIn("snapshot=m_engines[index].Read()", ADVANCED)
        self.assertIn("g_multiSymbolAdvancedVwap.Init(", EA)
        self.assertIn("g_multiSymbolAdvancedVwap.UpdateAll()", EA)
        self.assertIn("g_multiSymbolAdvancedVwap.Read(_Symbol,g_advancedVwapSnapshot)", EA)
        self.assertIn("g_multiSymbolAdvancedVwap.Release()", EA)

    def test_advanced_score_requires_complete_multitimeframe_and_volatility_context(self):
        self.assertIn("m_read.mtfExecutionVwap>0.0", ADVANCED)
        self.assertIn("m_read.mtfConfirmationVwap>0.0", ADVANCED)
        self.assertIn("m_read.mtfMacroVwap>0.0", ADVANCED)
        self.assertIn("atr>0.0 && m_read.movingVwap>0.0 && m_read.ema>0.0", ADVANCED)
        self.assertIn("ADVANCED_VWAP_REQUIRED_CONTEXT_MISSING", ADVANCED)

    def test_live_diagnostics_expose_symbol_regime_slope_acceptance_and_extension(self):
        for field in (
            "g_advancedVwapSnapshot.regime",
            "g_advancedVwapSnapshot.vwapSlopeAtr",
            "g_advancedVwapSnapshot.priceDistanceAtr",
            "g_advancedVwapSnapshot.acceptanceRatio",
            "g_advancedVwapSnapshot.bullishReclaim",
            "g_advancedVwapSnapshot.bearishRejection",
        ):
            self.assertIn(field, EA)

    def test_live_portfolio_entries_use_fresh_symbol_owned_base_and_advanced_vwap(self):
        entry = EA.split("bool AxExecutePortfolioOpportunity(", 1)[1].split(
            "void OnTimer(void)", 1
        )[0]
        self.assertIn("g_multiSymbolVwap.Read(symbol,InpRegimeTimeframe", entry)
        self.assertIn("g_multiSymbolAdvancedVwap.Read(symbol,symbolAdvancedVwap)", entry)
        self.assertIn("symbolAdvancedVwap.barTime!=vwapBarTime", entry)
        self.assertIn('symbolAdvancedVwap.regime=="EXTENDED"', entry)
        self.assertIn("strongVwapConflict", entry)
        self.assertIn("vwapConfluenceAligned", entry)
        self.assertIn("g_opportunityRiskAllocator.Calculate(allocationScore", entry)

    def test_portfolio_advanced_vwap_refreshes_from_timer_without_chart_ticks(self):
        timer = EA.split("void OnTimer(void)", 1)[1].split(
            "void OnTradeTransaction(", 1
        )[0]
        self.assertIn("g_multiSymbolAdvancedVwap.UpdateAll()", timer)

    def test_score_contribution_remains_bounded_and_macro_direction_gated(self):
        self.assertIn("AxClampD(InpAdvancedVWAPScoreWeight,0.0,8.0)", EA)
        self.assertIn("MathAbs((double)signedConfluence)/10.0", EA)
        score_gate = EA.split("void AxApplyAdvancedVWAPScoreBonus(", 1)[1].split(
            "void AxApplyOpenCloseCrossScoreBonus(", 1
        )[0]
        self.assertIn('g_advancedVwapSnapshot.regime=="EXTENDED"', score_gate)
        self.assertIn("g_w1Institutional.AllowsDirection(AX_DIR_BUY)", EA)
        self.assertIn("g_d1Institutional.AllowsDirection(AX_DIR_BUY)", EA)
        self.assertIn("g_w1Institutional.AllowsDirection(AX_DIR_SELL)", EA)
        self.assertIn("g_d1Institutional.AllowsDirection(AX_DIR_SELL)", EA)


if __name__ == "__main__":
    unittest.main(verbosity=2)
