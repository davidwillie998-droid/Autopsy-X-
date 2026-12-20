"""Regression contracts for percentage-free monetary lot sizing."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
RISK = (ROOT / "MQL5/Include/AutopsyX/RiskEngine.mqh").read_text(encoding="utf-8-sig")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8-sig")
AFE = (ROOT / "MQL5/Include/AutopsyX/AdaptiveFlipEngine.mqh").read_text(encoding="utf-8-sig")
HYBRID = (ROOT / "MQL5/Include/AutopsyX/HybridLotSizeIntelligence.mqh").read_text(encoding="utf-8-sig")


def monetary_method():
    start = RISK.index("CalculateLotSizeFromMoney(")
    end = RISK.index("//--- daily loss limit", start)
    return RISK[start:end]


class AdaptiveMonetaryLotSizingTests(unittest.TestCase):
    def test_afe_risk_of_ruin_uses_the_current_approved_monetary_fraction(self):
        self.assertIn("m_configuredRiskFrac=0.0;", AFE)
        self.assertIn("SetAdaptiveRiskFraction", AFE)
        self.assertIn("approvedRiskMoney/accountEquity", AFE)
        self.assertNotIn("configuredRiskPercent", AFE)
        self.assertIn("g_afe.SetAdaptiveRiskFraction(sizingDecision.projectedRiskMoney", EA)

    def test_method_accepts_account_currency_allowance_not_percentage(self):
        method = monetary_method()
        self.assertIn("const double availableRiskMoney", method)
        self.assertNotIn("m_riskPercent", method)
        self.assertNotIn("riskPercent", method)
        self.assertIn('decision.baseRiskPercent=0.0;', method)

    def test_legacy_percentage_sizing_is_disabled_everywhere_in_risk_engine(self):
        legacy = RISK[RISK.index("CalculateLotSize(const CMarketData"):RISK.index("CalculateLotSizeFromMoney(")]
        self.assertIn("LEGACY_PERCENT_SIZING_DISABLED_USE_MONETARY_ALLOWANCE", legacy)
        self.assertNotIn("m_riskPercent", RISK)
        self.assertNotIn("AxRiskPercentForMode", EA)
        self.assertNotIn("InpExtremeRiskPercent", EA)
        self.assertIn("g_risk.Configure(InpDailyLossLimitPercent", EA)
        self.assertRegex(EA, r"g_multiSymbolRiskRegistry\.Init\(portfolioSymbols,\s*InpDailyLossLimitPercent")

    def test_hybrid_sizer_uses_the_final_allocator_budget_without_double_discount(self):
        self.assertIn("decision.opportunityAllocationFactor=1.0;", HYBRID)
        self.assertIn("double allocatedRiskMoney=request.survivalRiskBudgetMoney;", HYBRID)
        self.assertNotIn("(request.opportunityScore/100.0)*(request.confidenceScore/100.0)", HYBRID)
        self.assertIn("double hybridSurvivalBudget=opportunityRiskBudgetMoney;", EA)
        self.assertNotIn("hybridOpportunityFactor", EA)
        self.assertIn("sizingDecision.riskBudgetMoney=hybridDecision.survivalRiskBudgetMoney;", EA)
        self.assertIn("decision.oneLotAllInRiskMoney=decision.oneLotStopLossMoney+", HYBRID)
        self.assertIn("request.allInCostPerLotMoney+", HYBRID)
        self.assertIn("request.executionStressCostPerLotMoney;", HYBRID)
        self.assertIn("decision.rawLots=allocatedRiskMoney/decision.oneLotAllInRiskMoney;", HYBRID)
        self.assertIn("decision.projectedAllInRiskMoney>allocatedRiskMoney+0.01", HYBRID)
        self.assertIn("finalAllInRiskMoney>opportunityRiskBudgetMoney+0.01", EA)
        self.assertIn("sizingDecision.projectedRiskMoney=finalAllInRiskMoney;", EA)

    def test_volume_is_derived_from_real_stop_loss_money(self):
        method = monetary_method()
        self.assertIn("OrderCalcProfit(orderType,md.Symbol(),1.0,entryPrice,stopPrice,oneLotProfit)", method)
        self.assertIn("availableRiskMoney/decision.oneLotStopLossMoney", method)
        self.assertIn("md.NormalizeVolume(decision.rawLots)", method)
        self.assertIn("OrderCalcProfit(orderType,md.Symbol(),lots,entryPrice,stopPrice,sizedProfit)", method)

    def test_invalid_allowance_and_oversized_broker_minimum_are_rejected(self):
        method = monetary_method()
        self.assertIn('INVALID_MONETARY_SURVIVAL_ALLOWANCE', method)
        self.assertIn('MIN_LOT_EXCEEDS_MONETARY_ALLOWANCE_OR_INVALID_VOLUME', method)
        self.assertIn('NORMALIZED_VOLUME_EXCEEDS_MONETARY_ALLOWANCE', method)

    def test_method_does_not_add_position_or_gross_lot_limits(self):
        method = monetary_method()
        self.assertNotIn("positionCount", method)
        self.assertNotIn("maxPositions", method)
        self.assertNotIn("grossLot", method)
        self.assertIn("ADAPTIVE_MONETARY_SIZE_APPROVED", method)

    def test_initial_and_pyramid_routes_use_symbol_scoped_monetary_sizing_and_approval(self):
        self.assertEqual(4, EA.count("g_multiSymbolRiskRegistry.CalculateLotSizeFromMoney("))
        self.assertEqual(0, EA.count("g_risk.CalculateLotSizeFromMoney("))
        self.assertEqual(7, EA.count("g_accountRisk.EvaluateMonetaryWithReservations("))
        self.assertNotIn("g_accountRisk.Evaluate(", EA)
        self.assertIn("approvedLots=MathMin(requestedLots,survivalAllowedLots);", EA)
        self.assertIn("g_accountRisk.EvaluateMonetaryWithReservations(\n            symbol,direction,lots,stopLoss,deviationPoints,grossCapacity,", EA)
        self.assertIn("campaign.positionIdentifier,approvedLots,InpMagicNumber,", EA)
        self.assertIn("symbolSizingReady", EA)
        self.assertIn("else if(!symbolSizingReady)", EA)
        pyramid = EA[EA.index("bool AxEvaluatePortfolioPyramidCampaigns(void)"):EA.index("//--- self-tuning:", EA.index("bool AxEvaluatePortfolioPyramidCampaigns(void)"))]
        self.assertIn("group.floatingPnl<InpPyramidMinProfitMoney", pyramid)
        self.assertIn("(TimeCurrent()-snapshot.score.time)>120", pyramid)
        self.assertIn("(quoteClock-quote.time)>5", pyramid)



if __name__ == "__main__":
    unittest.main(verbosity=2)
