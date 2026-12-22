"""Static source contracts for the candidate execution-stress estimator."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
ESTIMATOR = (ROOT / "MQL5/Include/AutopsyX/ExecutionStressEstimator.mqh").read_text(encoding="utf-8-sig")
SPREAD = (ROOT / "MQL5/Include/AutopsyX/SpreadCostIntelligence.mqh").read_text(encoding="utf-8-sig")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8-sig")
AFE = (ROOT / "MQL5/Include/AutopsyX/AdaptiveFlipEngine.mqh").read_text(encoding="utf-8-sig")
HYBRID = (ROOT / "MQL5/Include/AutopsyX/HybridLotSizeIntelligence.mqh").read_text(encoding="utf-8-sig")


class ExecutionStressEstimatorContractTests(unittest.TestCase):
    def test_execution_observation_stream_is_symbol_bound(self):
        self.assertIn("string            m_symbol;", SPREAD)
        self.assertIn("bool              BindSymbol(const string symbol)", SPREAD)
        self.assertIn("string            BoundSymbol(void) const", SPREAD)
        self.assertIn("spreadCost.BoundSymbol()!=symbol", ESTIMATOR)
        self.assertIn("EXECUTION_OBSERVATION_SYMBOL_MISMATCH_OR_UNBOUND", ESTIMATOR)
        self.assertIn("g_spreadCost.BindSymbol(_Symbol)", EA)

    def test_multi_symbol_live_entry_cannot_bypass_execution_stress(self):
        portfolio = EA[EA.index("bool AxExecutePortfolioOpportunity("):]
        stress_gate = portfolio.index("AxEstimateAccountPortfolioExecutionStress(")
        complete_gate = portfolio.index("CalculateKnownRemainingRiskMoney(", stress_gate)
        account_gate = portfolio.index("g_accountRisk.EvaluateMonetaryWithReservations(", complete_gate)
        dispatch = portfolio.index("g_multiSymbolEntryController.ExecuteAsync(")
        self.assertLess(stress_gate, complete_gate)
        self.assertLess(complete_gate, account_gate)
        self.assertLess(account_gate, dispatch)
        self.assertIn("ACCOUNT_PORTFOLIO_EXECUTION_STRESS:", portfolio)
        self.assertIn("COMPLETE_SURVIVAL_WITH_EXECUTION_RESERVE:", portfolio)
        self.assertIn("candidateStopRisk<=opportunityBudget+0.01", portfolio)
        self.assertIn("PORTFOLIO_STOP_RISK_CANNOT_BE_RESIZED_WITHIN_COMPLETE_ALLOWANCE", portfolio)
        self.assertIn("PORTFOLIO_ALL_IN_RISK_RESIZE_DID_NOT_CONVERGE", portfolio)
        self.assertIn("opportunityBudget=remainingCapacity*opportunityAllocation;", portfolio)
        self.assertNotIn("remainingStopAllowance=opportunityBudget-portfolioExecutionStressMoney", portfolio)
        self.assertIn("CalculateLotSizeFromMoney(", portfolio)
        self.assertIn("adjustedLots>=previousLots", portfolio)
        self.assertIn("FINAL_DISPATCH_EXECUTION_STRESS:", portfolio)
        final_stress = portfolio.index("FINAL_DISPATCH_EXECUTION_STRESS:")
        self.assertLess(final_stress, dispatch)
        self.assertIn("reservationSnapshot.remainingRiskBudgetMoney+0.01", portfolio)


    def test_entry_and_exit_slippage_samples_have_freshness_timestamps(self):
        self.assertIn("m_lastEntrySlippageAt", SPREAD)
        self.assertIn("m_lastExitSlippageAt", SPREAD)
        self.assertIn("LastEntrySlippageAt", SPREAD)
        self.assertIn("LastExitSlippageAt", SPREAD)
        self.assertIn("ObserveFillSlippage(", EA)
        self.assertIn("AxObservePortfolioEntryFill(confirmedFill)", EA)
        self.assertIn("fill.adverseSlippagePoints,observedAt", EA)
        self.assertIn("FindByDealTicket(confirmedDealTicket,confirmedFill)", EA)
        self.assertIn("ObserveExitSlippage(adverseExitSlippagePts,", EA)
        self.assertIn("(datetime)(exitBenchmarkTick.time_msc/1000)", EA)

    def test_estimator_requires_independent_entry_and_exit_sample_sufficiency(self):
        self.assertIn("entryCount<minimumSamples || exitCount<minimumSamples", ESTIMATOR)
        self.assertIn("RecentFillSlippagePercentile(", ESTIMATOR)
        self.assertIn("RecentExitSlippagePercentile(", ESTIMATOR)
        self.assertIn("entryCount<minimumSamples || exitCount<minimumSamples", ESTIMATOR)

    def test_estimator_rejects_stale_or_future_observations(self):
        self.assertIn("entryAt>now || exitAt>now", ESTIMATOR)
        self.assertIn("datetime sampleCutoff=now-maximumSampleAgeSeconds", ESTIMATOR)
        self.assertIn("m_fillSlippageAt", SPREAD)
        self.assertIn("m_exitSlippageAt", SPREAD)
        self.assertIn("stamp<cutoff || stamp>asOf", SPREAD)
        self.assertIn("INSUFFICIENT_FRESH_CONFIRMED_ENTRY_OR_EXIT_SLIPPAGE_SAMPLES", ESTIMATOR)

    def test_execution_calibration_recovers_only_fresh_matching_journal_rows(self):
        journal = (ROOT / "MQL5/Include/AutopsyX/ExecutionQualityJournal.mqh").read_text(encoding="utf-8-sig")
        self.assertIn('RestoreRecentSamples(CSpreadCostIntelligence &target', journal)
        self.assertIn('stamp<cutoff || stamp>asOf', journal)
        self.assertIn('fields[1]!=SafeSymbol(m_symbol)', journal)
        self.assertIn('fieldCount!=AX_EXEC_QUALITY_FIELDS', journal)
        self.assertIn('IsNumericToken(fields[11],true)', journal)
        self.assertIn('IsNumericToken(fields[0],false)', journal)
        self.assertIn('fields[2]!=StringFormat("%I64u",m_magic)', journal)
        self.assertIn('StringReplace(value,",","_")', journal)
        self.assertIn('target.ObserveFillSlippage(entryValues[index],entryTimes[index])', journal)
        self.assertIn('target.ObserveExitSlippage(exitValues[index],exitTimes[index])', journal)
        self.assertIn('InpExecutionStressMaxSampleAgeSeconds', EA)
        self.assertIn('g_executionQualityJournal.RestoreRecentSamples(', EA)

    def test_account_currency_conversion_uses_broker_profit_calculator(self):
        self.assertIn("OrderCalcProfit(orderType,symbol,volume,adverseEntry,baseEntry,entryProfit)", ESTIMATOR)
        self.assertIn("OrderCalcProfit(orderType,symbol,volume,baseEntry,adverseExit,exitProfit)", ESTIMATOR)
        self.assertIn("ACCOUNT_CURRENCY", ESTIMATOR)

    def test_estimator_is_candidate_cost_only_and_has_no_execution_authority(self):
        self.assertIn("NOT a survival-capacity limit", ESTIMATOR)
        self.assertNotIn("OrderSend(", ESTIMATOR)
        self.assertNotIn("PositionOpen(", ESTIMATOR)
        self.assertNotIn("EvaluateMonetary(", ESTIMATOR)
        self.assertNotIn("0.02", ESTIMATOR)

    def test_entry_pipeline_passes_measured_stress_into_both_ev_checks(self):
        self.assertIn('#include <AutopsyX/ExecutionStressEstimator.mqh>', EA)
        self.assertIn("g_executionStressEstimator.EstimateCandidate(", EA)
        self.assertIn("InpExecutionStressMaxSampleAgeSeconds", EA)
        self.assertIn("afeRiskMultiplier,afeReason,entryExecutionStressCostMoney", EA)
        self.assertIn("finalExecutionStressCostMoney))", EA)

    def test_measured_stress_replaces_fallback_slippage_without_double_counting(self):
        self.assertIn("double slippageCost = m_slippageToleranceBufferPts*ptsToCurrency;", AFE)
        self.assertIn("if(executionStressCostMoney!=EMPTY_VALUE)", AFE)
        self.assertIn("slippageCost=executionStressCostMoney;", AFE)
        self.assertIn("executionStressCostMoney=EMPTY_VALUE", AFE)

    def test_hybrid_allocator_deducts_execution_stress_from_net_reward(self):
        self.assertIn("executionStressCostPerLotMoney", HYBRID)
        self.assertIn("request.executionStressCostPerLotMoney<0.0", HYBRID)
        self.assertIn("request.allInCostPerLotMoney-\n                             request.executionStressCostPerLotMoney", HYBRID)
        self.assertIn("decision.projectedExecutionStressMoney", HYBRID)
        self.assertIn("decision.oneLotAllInRiskMoney=decision.oneLotStopLossMoney+", HYBRID)
        self.assertIn("decision.projectedAllInRiskMoney=decision.projectedStopRiskMoney+", HYBRID)
        self.assertIn("decision.projectedNetRewardRisk=decision.projectedNetRewardMoney/\n                                      decision.projectedAllInRiskMoney;", HYBRID)

    def test_final_volume_stress_is_rechecked_against_the_exact_approved_budget(self):
        self.assertIn("double finalAllInRiskMoney=MathAbs(hybridStopPnl)+", EA)
        self.assertIn("finalTradingCostMoney+", EA)
        self.assertIn("hybridStressCostMoney;", EA)
        self.assertIn("finalAllInRiskMoney>opportunityRiskBudgetMoney+0.01", EA)
        self.assertIn("sizingDecision.projectedRiskMoney=finalAllInRiskMoney;", EA)
        self.assertIn("finalNetRewardMoney/finalAllInRiskMoney", EA)

    def test_estimator_rejects_missing_quotes_and_invalid_adverse_prices(self):
        self.assertIn("CURRENT_BROKER_QUOTE_INVALID", ESTIMATOR)
        self.assertIn("ADVERSE_EXECUTION_PRICE_INVALID", ESTIMATOR)
        self.assertIn("EXECUTION_STRESS_CONVERSION_NONFINITE", ESTIMATOR)

    def test_existing_positions_require_only_fresh_exit_slippage_samples(self):
        self.assertIn("EstimateOpenPositionExit(", ESTIMATOR)
        method = ESTIMATOR[ESTIMATOR.index("bool EstimateOpenPositionExit("):]
        self.assertIn("RecentExitSlippagePercentile(", method)
        self.assertIn("INSUFFICIENT_FRESH_CONFIRMED_EXIT_SLIPPAGE_SAMPLES", method)
        self.assertNotIn("RecentFillSlippagePercentile(", method)
        self.assertIn("AxEstimatePortfolioExitStress(symbol,side,volume,", EA)
        self.assertIn("EstimateOpenPositionExit(", EA)



if __name__ == "__main__":
    unittest.main(verbosity=2)
