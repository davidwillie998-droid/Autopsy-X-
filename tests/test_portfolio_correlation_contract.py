"""Source-contract tests for timestamp-aligned portfolio correlations."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
ENGINE_PATH = ROOT / "MQL5/Include/AutopsyX/PortfolioCorrelationEngine.mqh"
ENGINE = ENGINE_PATH.read_text(encoding="utf-8-sig")
RISK_PATH = ROOT / "MQL5/Include/AutopsyX/AccountRiskCalculator.mqh"
RISK = RISK_PATH.read_text(encoding="utf-8-sig")
EA_PATH = ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"
EA = EA_PATH.read_text(encoding="utf-8-sig")


class PortfolioCorrelationContractTests(unittest.TestCase):
    def test_engine_uses_closed_bar_history_for_each_symbol(self):
        self.assertIn("CopyRates(leftSymbol,timeframe,1,lookbackBars+1,leftRates)", ENGINE)
        self.assertIn("CopyRates(rightSymbol,timeframe,1,lookbackBars+1,rightRates)", ENGINE)
        self.assertIn("ArraySetAsSeries(leftRates,false)", ENGINE)
        self.assertIn("ArraySetAsSeries(rightRates,false)", ENGINE)

    def test_returns_are_joined_by_exact_bar_timestamp(self):
        self.assertIn("leftRates[i].time!=rightRates[j].time", ENGINE)
        self.assertIn("commonTimes[commonCount]=leftRates[i].time", ENGINE)
        self.assertIn("commonTimes[k]-commonTimes[k-1]", ENGINE)
        self.assertIn("!= (long)periodSeconds", ENGINE.replace("!=(long)", "!= (long)"))
        self.assertIn("Do not compare returns spanning missing bars", ENGINE)

    def test_insufficient_or_invalid_history_fails_closed(self):
        self.assertIn("leftCopied<minimumSamples+1", ENGINE)
        self.assertIn("rightCopied<minimumSamples+1", ENGINE)
        self.assertIn("sampleCount<minimumSamples", ENGINE)
        self.assertIn("ZERO_OR_INVALID_RETURN_VARIANCE", ENGINE)
        self.assertIn("DUPLICATE_OR_NONCHRONOLOGICAL_COMMON_TIMESTAMP", ENGINE)
        self.assertIn("LATEST_CLOSED_BAR_TIMESTAMP_MISMATCH", ENGINE)

    def test_pairwise_pearson_correlation_is_symmetric_and_bounded(self):
        self.assertIn("double covariance=n*sumXY-sumX*sumY;", ENGINE)
        self.assertIn("double denominator=MathSqrt(varianceX*varianceY);", ENGINE)
        self.assertIn("CORRELATION_DENOMINATOR_INVALID", ENGINE)
        self.assertIn("correlation=covariance/denominator;", ENGINE)
        self.assertIn("MathMax(-1.0,MathMin(1.0,correlation))", ENGINE)
        self.assertIn("correlationMatrix[i*symbolCount+j]=value;", ENGINE)
        self.assertIn("correlationMatrix[j*symbolCount+i]=value;", ENGINE)
        self.assertIn("correlationMatrix[i*symbolCount+i]=1.0;", ENGINE)

    def test_invalid_portfolio_inputs_and_duplicate_symbols_are_rejected(self):
        self.assertIn("INVALID_PORTFOLIO_CORRELATION_CONFIGURATION", ENGINE)
        self.assertIn("DUPLICATE_SYMBOL=", ENGINE)
        self.assertIn("EMPTY_SYMBOL_AT_INDEX_", ENGINE)

    def test_account_risk_scanner_bridges_reconciled_symbols_to_correlation(self):
        self.assertIn('#include <AutopsyX/PortfolioCorrelationEngine.mqh>', RISK)
        self.assertIn('EvaluatePortfolioCorrelation(const SAxSymbolExposure &rows[]', RISK)
        self.assertIn('PORTFOLIO_SYMBOL_METADATA_UNKNOWN', RISK)
        self.assertIn('correlationEngine.Evaluate(symbols,timeframe,lookbackBars,minimumSamples', RISK)
        self.assertIn('ArrayResize(correlationMatrix,0)', RISK)

    def test_joint_return_panel_aligns_every_symbol_on_shared_closed_bars(self):
        self.assertIn("BuildJointReturns(", ENGINE)
        self.assertIn("jointScenarioCount", ENGINE)
        self.assertIn("sourceTimes[offset+rateIndex]==anchorRates[i].time", ENGINE)
        self.assertIn("jointReturns[scenario*symbolCount+column]=value", ENGINE)
        self.assertIn("JOINT_SCENARIO_SAMPLE_SHORTFALL", ENGINE)
        self.assertIn("JOINT_SYMBOL_HISTORY_INSUFFICIENT", ENGINE)
        self.assertIn("JOINT_LATEST_CLOSED_BAR_TIMESTAMP_MISMATCH", ENGINE)
        self.assertIn("Do not compare returns spanning missing bars", ENGINE)
        self.assertIn("snapshot.latestCommonBar=scenarioTimes[snapshot.jointScenarioCount-1]", ENGINE)

    def test_runtime_records_broker_confirmed_portfolio_correlations(self):
        self.assertIn("input ENUM_TIMEFRAMES InpPortfolioCorrelationTimeframe = PERIOD_M15", EA)
        self.assertIn("input int InpPortfolioCorrelationLookback = 64", EA)
        self.assertIn("input int InpPortfolioCorrelationMinimumSamples = 32", EA)
        self.assertIn("void AxObservePortfolioCorrelation(void)", EA)
        self.assertIn("g_accountRisk.ScanPortfolioExposure(exposureRows,currencyRows", EA)
        self.assertIn("g_accountRisk.EvaluatePortfolioCorrelation(", EA)
        self.assertIn("correlationMatrix[matrixIndex]", EA)
        self.assertIn("policy=OBSERVATION_ONLY", EA)
        self.assertIn("if(reportPortfolioScan)\n      AxObservePortfolioCorrelation();", EA)
        # Correlation is logged as evidence only. It must not silently alter
        # the opportunity score or introduce an uncalibrated monetary haircut.
        self.assertNotIn("correlationRiskPenalty", EA)
        self.assertNotIn("correlationMatrix[matrixIndex]*", EA)

    def test_candidate_correlation_uses_signed_stop_risk_by_direction(self):
        self.assertIn("EvaluateCandidateDirectionalCorrelation(", RISK)
        self.assertIn("buyRisk-sellRisk", RISK)
        self.assertIn("candidateSign*netRisk", RISK)
        self.assertIn("grossExistingStopRisk+=grossRisk", RISK)
        self.assertIn("directionalAlignment=weightedAlignment/grossExistingStopRisk", RISK)
        self.assertIn("NO_EXISTING_STOP_RISK_EXPOSURE", RISK)
        self.assertIn("CANDIDATE_CORRELATION_UNKNOWN", RISK)

    def test_candidate_directional_correlation_is_observational_only(self):
        self.assertIn("EvaluateCandidateDirectionalCorrelation(", EA)
        self.assertIn("directionalCorrelationAlignment", EA)
        self.assertIn("correlatedExistingStopRisk", EA)
        self.assertIn("policy=OBSERVATION_ONLY", EA)
        self.assertNotIn("directionalCorrelationAlignment*", EA)
        self.assertNotIn("directionalCorrelationAlignment>", EA)
        self.assertNotIn("directionalCorrelationAlignment<", EA)

    @staticmethod
    def directional_alignment(candidate_direction, rows):
        """Reference calculation for candidate sign times correlated net stop risk."""
        candidate_sign = 1.0 if candidate_direction == "BUY" else -1.0
        gross = sum(buy + sell for _, buy, sell in rows)
        if gross <= 0.0:
            return 0.0, gross
        weighted = sum(correlation * candidate_sign * (buy - sell)
                       for correlation, buy, sell in rows)
        return max(-1.0, min(1.0, weighted / gross)), gross

    def test_candidate_alignment_adds_correlated_same_direction_exposure(self):
        alignment, gross = self.directional_alignment(
            "BUY", [(0.80, 100.0, 0.0), (0.50, 40.0, 0.0)])
        self.assertAlmostEqual(alignment, 100.0 / 140.0)
        self.assertAlmostEqual(gross, 140.0)

    def test_candidate_alignment_recognizes_opposite_direction_offset(self):
        buy_alignment, _ = self.directional_alignment(
            "BUY", [(0.75, 0.0, 100.0)])
        sell_alignment, _ = self.directional_alignment(
            "SELL", [(0.75, 0.0, 100.0)])
        self.assertAlmostEqual(buy_alignment, -0.75)
        self.assertAlmostEqual(sell_alignment, 0.75)

    def test_mixed_long_short_inventory_nets_directional_exposure(self):
        alignment, gross = self.directional_alignment(
            "BUY", [(0.80, 100.0, 0.0), (0.80, 0.0, 100.0)])
        self.assertAlmostEqual(alignment, 0.0)
        self.assertAlmostEqual(gross, 200.0)

    def test_negative_correlation_reverses_directional_relationship(self):
        alignment, _ = self.directional_alignment(
            "BUY", [(-0.90, 100.0, 0.0)])
        self.assertAlmostEqual(alignment, -0.90)

    def test_no_existing_stop_risk_has_neutral_alignment(self):
        alignment, gross = self.directional_alignment("BUY", [])
        self.assertEqual(alignment, 0.0)
        self.assertEqual(gross, 0.0)

    def test_directional_alignment_is_bounded(self):
        alignment, _ = self.directional_alignment(
            "BUY", [(1.0, 200.0, 0.0), (1.0, 100.0, 0.0)])
        self.assertEqual(alignment, 1.0)

    def test_engine_does_not_fabricate_monetary_capacity(self):
        self.assertIn("Observation only: this module does not assign monetary limits.", ENGINE)
        self.assertNotIn("survivalBudgetMoney", ENGINE)
        self.assertNotIn("hardRiskBudgetMoney", ENGINE)
        self.assertNotIn("riskPercent", ENGINE)


if __name__ == "__main__":
    unittest.main(verbosity=2)
