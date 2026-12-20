"""Regression contracts for requested trend-indicator integration."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8-sig")
TREND = (ROOT / "MQL5/Include/AutopsyX/AdvancedTrendSuite.mqh").read_text(encoding="utf-8-sig")
PORTFOLIO_TREND = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolTrendContext.mqh").read_text(encoding="utf-8-sig")
MTF = (ROOT / "MQL5/Include/AutopsyX/MultiTimeframeMAEngine.mqh").read_text(encoding="utf-8-sig")
DEFS = (ROOT / "MQL5/Include/AutopsyX/Defs.mqh").read_text(encoding="utf-8-sig")
RISK = (ROOT / "MQL5/Include/AutopsyX/RiskEngine.mqh").read_text(encoding="utf-8-sig")


class RequestedTrendIndicatorWiringTests(unittest.TestCase):
    def test_ten_method_multi_timeframe_ma_is_closed_bar_and_detects_reversal(self):
        for method in ("BuildEMA", "BuildWMA", "BuildMA", "EvaluateTimeframe"):
            self.assertIn(method, MTF)
        self.assertIn("0=SMA, 1=EMA, 2=DEMA, 3=TEMA, 4=WMA", MTF)
        self.assertIn("5=VWMA, 6=HMA, 7=LSMA, 8=ALMA, 9=T3", MTF)
        self.assertIn("if(method==0 || method==4 || method==5)", MTF)
        self.assertIn("if(method==2 || method==3)", MTF)
        for method in (1, 6, 7, 8, 9):
            self.assertIn(f"if(method=={method})", MTF)
        self.assertIn("for(int method=0;method<10;method++)", MTF)
        self.assertIn("reversalDirection", MTF)
        self.assertIn("m_lastExecutionBar", MTF)
        self.assertIn("CopyRates(m_symbol,tf,1,m_historyBars,rates)", MTF)

    def test_ultimate_ma_mfi_alerts_are_connected_to_live_score(self):
        self.assertIn("CrossedBelow(const double threshold)", TREND)
        self.assertIn("InpUltimateMFIBuyThreshold", EA)
        self.assertIn("InpUltimateMFIOverboughtThreshold", EA)
        self.assertIn("AxApplyUltimateMAMFIScoreBonus(score,maRead,mfiRead)", EA)
        self.assertIn("ma.reversalDirection==AX_DIR_BUY", EA)
        self.assertIn("g_mfi.CrossedBelow(InpUltimateMFIOverboughtThreshold)", EA)

    def test_alpha_mfi_slingshot_shadow_and_mtf_ma_feed_the_live_score(self):
        self.assertIn("AxApplyAdvancedTrendScoreBonus(score,trendAlpha)", EA)
        self.assertIn("AxApplyMultiTimeframeMAScoreBonus(score,maRead)", EA)
        self.assertIn("g_shadowRiver.Direction()", EA)
        self.assertIn("InpSlingshotFastEMA = 38", EA)
        self.assertIn("InpSlingshotSlowEMA = 62", EA)

    def test_moneros_open_close_cross_is_computed_and_scored(self):
        self.assertIn("class COpenCloseCrossEngine", TREND)
        self.assertIn("currentDiff", TREND)
        self.assertIn("previousDiff", TREND)
        self.assertIn("InpOpenCloseCrossTimeframe = PERIOD_H2", EA)
        self.assertIn("InpOpenCloseCrossPeriod = 14", EA)
        self.assertIn("g_openCloseCross.Update()", EA)
        self.assertIn("AxApplyOpenCloseCrossScoreBonus(score,openCloseRead)", EA)

    def test_hybrid_lot_engine_uses_survival_budget_and_final_costs(self):
        self.assertIn("#include <AutopsyX/HybridLotSizeIntelligence.mqh>", EA)
        self.assertIn("CHybridLotSizeIntelligence g_hybridLotSizer", EA)
        self.assertIn("g_hybridLotSizer.Calculate(hybridRequest,hybridDecision)", EA)
        self.assertIn("double hybridSurvivalBudget=opportunityRiskBudgetMoney;", EA)
        self.assertNotIn("hybridOpportunityFactor", EA)
        self.assertIn("finalAllInRiskMoney>opportunityRiskBudgetMoney+0.01", EA)
        self.assertIn("sizingDecision.projectedRiskMoney=finalAllInRiskMoney;", EA)
        self.assertIn("hybridRequest.grossRewardPerLotMoney", EA)
        self.assertIn("hybridRequest.allInCostPerLotMoney", EA)
        self.assertIn("hybridRequest.executionStressCostPerLotMoney", EA)
        self.assertIn("hybridRequest.minimumNetRewardRisk=1.5", EA)
        self.assertIn("CandidateExpectedValueR(_Symbol,dir,hybridLots", EA)
        self.assertIn("finalNetRewardRisk<1.5", EA)
        self.assertNotIn("InpMaxRiskPercentPerBasket", EA)
        self.assertNotIn("InpMaxPositions", EA)

    def test_no_fixed_two_percent_ceiling_or_position_count_cap(self):
        self.assertNotIn("AxClampD(riskPercent,0.05,2.0)", RISK)
        self.assertNotIn("m_maxOpenPositions", RISK)
        self.assertNotIn("m_maxPositionsPerSymbol", RISK)
        self.assertNotIn("m_maxExposureLots", RISK)
        self.assertNotIn("m_maxDirectionalExposureLots", RISK)
        self.assertIn("m_maxFlipsPerDay=0", RISK)
        self.assertIn("m_maxTradesPerRollingPeriod=0", RISK)
        self.assertIn("LEGACY_PERCENT_SIZING_DISABLED_USE_MONETARY_ALLOWANCE", RISK)
        self.assertNotIn("m_riskPercent", RISK)
        self.assertNotIn("RiskPercent(void)", RISK)
        self.assertNotIn("riskPercent,const double dailyLossLimitPercent", RISK)

    def test_reflexive_and_broken_peg_evidence_feed_bounded_live_score(self):
        self.assertIn("InpReflexiveScoreWeight", EA)
        self.assertIn("InpBrokenPegScoreWeight", EA)
        self.assertIn("AxApplyReflexiveBrokenPegScoreBonus(score)", EA)
        self.assertIn("g_reflexiveSnapshot.state==AX_REFLEX_EXPANSION", EA)
        self.assertIn("g_reflexiveSnapshot.directionalAlignment", EA)
        self.assertIn("g_brokenPegSnapshot.state==AX_BROKEN_PEG_BULLISH", EA)
        self.assertIn("g_brokenPegSnapshot.state==AX_BROKEN_PEG_BEARISH", EA)

    def test_mtf_ma_configuration_is_persistent_and_updated_outside_optional_suite(self):
        self.assertIn("bool g_multiTimeframeMAConfigured=false;", EA)
        self.assertIn("g_multiTimeframeMAConfigured=g_multiTimeframeMA.Configure(", EA)
        self.assertIn("if(InpEnableMultiTimeframeMA && g_multiTimeframeMAConfigured)\n      g_multiTimeframeMA.Update();", EA)
        self.assertNotIn("mtfMaReady", EA)

    def test_enabled_directional_indicators_are_hard_confirmations_before_entry(self):
        helper_start = EA.index("bool AxFinalDirectionalConfirmation(")
        helper_end = EA.index("\nbool ", helper_start + 1)
        helper = EA[helper_start:helper_end]
        self.assertIn("AxRequiredIndicatorConfirmations(direction,indicatorConfirmationReason)", helper)
        indicator_start = EA.index("bool AxRequiredIndicatorConfirmations(")
        indicator_end = EA.index("\nbool ", indicator_start + 1)
        indicators = EA[indicator_start:indicator_end]
        self.assertIn("alpha.direction!=dir || mfi.direction!=dir || slingshot.direction!=dir", indicators)
        self.assertIn("ma.methodsEvaluated<30", indicators)
        self.assertIn("ma.bullishVotes>=30 && ma.bearishVotes==0", indicators)
        self.assertIn("ma.bearishVotes>=30 && ma.bullishVotes==0", indicators)

    def test_portfolio_symbol_context_requires_all_advanced_and_mtf_confirmations(self):
        self.assertIn("CMultiTimeframeMAEngine         m_multiTimeframeMA;", PORTFOLIO_TREND)
        self.assertIn("m_multiTimeframeMA.Configure(m_symbol,PERIOD_M15,PERIOD_H1,PERIOD_H4,20,160)", PORTFOLIO_TREND)
        self.assertIn("alpha.direction!=direction || mfi.direction!=direction", PORTFOLIO_TREND)
        self.assertIn("mtf.methodsEvaluated<30", PORTFOLIO_TREND)
        self.assertIn("mtf.bullishVotes<30 || mtf.bearishVotes!=0", PORTFOLIO_TREND)
        self.assertIn("mtf.bearishVotes<30 || mtf.bullishVotes!=0", PORTFOLIO_TREND)

    def test_enabled_premium_discount_is_symbol_owned_and_h4_h1_aligned(self):
        self.assertIn('#include "PremiumDiscountEngine.mqh"', PORTFOLIO_TREND)
        self.assertIn("CPremiumDiscountEngine          m_premiumDiscount;", PORTFOLIO_TREND)
        self.assertIn("m_premiumDiscount.Init(m_symbol,180,2)", PORTFOLIO_TREND)
        self.assertIn("m_premiumDiscount.Update()", PORTFOLIO_TREND)
        self.assertIn("pdH4.lastClosedBarTime!=h4Closed", PORTFOLIO_TREND)
        self.assertIn("pdH1.lastClosedBarTime!=h1Closed", PORTFOLIO_TREND)
        self.assertIn("pdH4.zone!=AX_PD_DISCOUNT || pdH1.zone!=AX_PD_DISCOUNT", PORTFOLIO_TREND)
        self.assertIn("pdH4.zone!=AX_PD_PREMIUM || pdH1.zone!=AX_PD_PREMIUM", PORTFOLIO_TREND)
        self.assertIn("InpUsePremiumDiscountEngine,", EA)
        self.assertIn("(InpUseFvgRetestEngine && InpFvgScoreWeight>0.0)", EA)

    def test_enabled_fvg_requires_symbol_owned_fresh_retest_before_portfolio_entry(self):
        self.assertIn('#include "FairValueGapEngine.mqh"', PORTFOLIO_TREND)
        self.assertIn("CFairValueGapEngine              m_fvg;", PORTFOLIO_TREND)
        self.assertIn("m_fvg.Init(m_symbol,fvgTimeframe", PORTFOLIO_TREND)
        self.assertIn("m_fvg.Update(m_market.CurrentMid())", PORTFOLIO_TREND)
        self.assertIn("!fvg.touched || !fvg.priceInside", PORTFOLIO_TREND)
        self.assertIn("fvg.direction!=direction", PORTFOLIO_TREND)
        self.assertIn("fvg.ageBars>m_fvgMaxAgeBars", PORTFOLIO_TREND)
        self.assertIn("(InpUseFvgRetestEngine && InpFvgScoreWeight>0.0)", EA)

    def test_enabled_order_block_requires_symbol_owned_structure_event_and_retest(self):
        self.assertIn('#include "OrderBlockEngine.mqh"', PORTFOLIO_TREND)
        self.assertIn('#include "StructureEngine.mqh"', PORTFOLIO_TREND)
        self.assertIn("COrderBlockEngine                m_orderBlock;", PORTFOLIO_TREND)
        self.assertIn("CStructureEngine                 m_orderBlockStructure;", PORTFOLIO_TREND)
        self.assertIn("m_orderBlockStructure.Init(m_symbol,m_orderBlockTimeframe", PORTFOLIO_TREND)
        self.assertIn("m_orderBlockStructure.Update()", PORTFOLIO_TREND)
        self.assertIn("m_orderBlock.Update(", PORTFOLIO_TREND)
        self.assertIn("m_orderBlockStructure.LastEvent()", PORTFOLIO_TREND)
        self.assertIn("!orderBlock.priceInside || !orderBlock.retested", PORTFOLIO_TREND)
        self.assertIn("orderBlock.direction!=direction", PORTFOLIO_TREND)
        self.assertIn("(InpUseOrderBlockEngine && InpOrderBlockScoreWeight>0.0)", EA)

    def test_symbol_owned_volume_profile_requires_fresh_completed_bar_and_directional_value_break(self):
        self.assertIn('#include "VolumeProfile.mqh"', PORTFOLIO_TREND)
        self.assertIn("CVolumeProfileEngine              m_volumeProfile;", PORTFOLIO_TREND)
        self.assertIn("m_volumeProfile.Init(m_symbol,volumeProfileBars", PORTFOLIO_TREND)
        self.assertIn("m_volumeProfile.Refresh();", PORTFOLIO_TREND)
        self.assertIn("m_volumeProfile.LastProfileBarTime()==completedProfileBar", PORTFOLIO_TREND)
        self.assertIn("m_volumeProfile.Position(profilePrice)", PORTFOLIO_TREND)
        self.assertIn("profilePosition!=1", PORTFOLIO_TREND)
        self.assertIn("profilePosition!=-1", PORTFOLIO_TREND)
        self.assertIn("InpVolumeProfileBars,InpVolumeProfileBinPoints,PERIOD_M15", EA)

    def test_symbol_owned_orderflow_and_footprint_require_fresh_directional_evidence(self):
        self.assertIn('#include "OrderFlow.mqh"', PORTFOLIO_TREND)
        self.assertIn('#include "Footprint.mqh"', PORTFOLIO_TREND)
        self.assertIn("COrderFlowEngine                  m_orderFlow;", PORTFOLIO_TREND)
        self.assertIn("CFootprintEngine                  m_footprint;", PORTFOLIO_TREND)
        self.assertIn("m_orderFlow.Update(m_market);", PORTFOLIO_TREND)
        self.assertIn("m_footprint.OnTick(footprintBar", PORTFOLIO_TREND)
        self.assertIn("m_footprint.LastCompletedBarTime()==completedFootprintBar", PORTFOLIO_TREND)
        self.assertIn("flowBull<=flowBear", PORTFOLIO_TREND)
        self.assertIn("footprintBull<=footprintBear", PORTFOLIO_TREND)
        self.assertIn("InpFootprintStackedLevels,InpFootprintTimeframe", EA)

    def test_all_exposure_routes_use_shared_symbol_directional_confirmation(self):
        self.assertIn("bool AxFinalDirectionalConfirmation(const string symbol", EA)
        self.assertIn("g_multiSymbolPortfolio.SignalAllowsDirection(symbol,direction)", EA)
        self.assertIn("g_multiSymbolVwap.Read(symbol,InpRegimeTimeframe", EA)
        self.assertIn("g_multiSymbolAdvancedVwap.Read(symbol,advanced)", EA)
        self.assertIn("AxFinalDirectionalConfirmation(_Symbol,dir,finalConfirmationReason)", EA)
        self.assertIn("AxFinalDirectionalConfirmation(symbol,direction,finalConfirmationReason)", EA)
        self.assertIn("AxFinalDirectionalConfirmation(campaign.symbol,campaign.dir,finalConfirmationReason)", EA)

    def test_chandelier_is_observational_and_not_a_campaign_exit(self):
        self.assertIn("g_chandelier.Stop(", EA)
        self.assertNotIn("AX_EXIT_CHANDELIER_EXIT", EA)
        self.assertNotIn("decision.reason=AX_EXIT_CHANDELIER_EXIT", EA)
        self.assertNotIn("dec.reason=AX_EXIT_CHANDELIER_EXIT", EA)
        self.assertIn("AxHoldingThesisInvalidated(g_posState.dir)", EA)
        self.assertIn("AxHoldingThesisInvalidated(live.direction)", EA)
        self.assertIn("AxCloseAndRecord(dec.reason)", EA)
        self.assertIn("AxCloseHedgingPositionByTicket(live)", EA)
        self.assertNotIn("g_exit.CheckTrailing(", EA)
        self.assertNotIn("AxManageHedgingTrailingTickets(", EA)


if __name__ == "__main__":
    unittest.main(verbosity=2)
