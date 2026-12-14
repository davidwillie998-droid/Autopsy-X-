"""Source contracts for the partial adaptive survival-capacity collector."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
CAPACITY = (ROOT / "MQL5/Include/AutopsyX/AdaptiveSurvivalCapacity.mqh").read_text(encoding="utf-8-sig")
BUDGET = (ROOT / "MQL5/Include/AutopsyX/AccountSurvivalBudget.mqh").read_text(encoding="utf-8-sig")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8-sig")


class AdaptiveSurvivalCapacityContractTests(unittest.TestCase):
    def test_collector_uses_existing_daily_weekly_and_peak_cash_sources(self):
        self.assertIn("risk.RemainingDailyLossCapacityMoney(daily)", CAPACITY)
        self.assertIn("risk.RemainingWeeklyLossCapacityMoney(weekly)", CAPACITY)
        self.assertIn("afe.RemainingDrawdownCapacityMoney(drawdown)", CAPACITY)

    def test_open_and_pending_exposure_are_broker_scanned(self):
        self.assertIn("accountRisk.ScanExposure(exposure)", CAPACITY)
        self.assertIn("exposure.openStopRiskMoney", CAPACITY)
        self.assertIn("exposure.pendingStopRiskMoney", CAPACITY)
        self.assertIn("input.openStopRiskKnown=true;", CAPACITY)
        self.assertIn("input.pendingStopRiskKnown=true;", CAPACITY)

    def test_reservation_total_is_used_once_not_remaining_capacity(self):
        self.assertIn('coordinator.ReservationSnapshot(reserved,remaining,reservationCount,reservationError)', CAPACITY)
        self.assertIn("input.reservedStopRiskMoney=reserved;", CAPACITY)
        self.assertIn("Do not subtract the server's", CAPACITY)
        self.assertNotIn("input.reservedStopRiskMoney=remaining;", CAPACITY)

    def test_missing_stress_and_concentration_remain_unknown(self):
        self.assertIn("input.stressedExecutionCapacityKnown=false;", CAPACITY)
        self.assertIn("input.concentrationCapacityKnown=false;", CAPACITY)
        self.assertIn("PARTIAL_SURVIVAL_INPUTS_CAPTURED_STRESS_AND_CONCENTRATION_UNAVAILABLE", CAPACITY)
        self.assertIn("!input.stressedExecutionCapacityKnown", BUDGET)
        self.assertIn("!input.concentrationCapacityKnown", BUDGET)

    def test_snapshot_revalidates_account_and_policy_state_after_collection(self):
        self.assertIn('string finalCurrency=AccountInfoString(ACCOUNT_CURRENCY);', CAPACITY)
        self.assertIn('double finalEquity=AccountInfoDouble(ACCOUNT_EQUITY);', CAPACITY)
        self.assertIn('finalCaptured-captured>maximumAgeSeconds', CAPACITY)
        self.assertIn('risk.RemainingDailyLossCapacityMoney(finalDaily)', CAPACITY)
        self.assertIn('risk.RemainingWeeklyLossCapacityMoney(finalWeekly)', CAPACITY)
        self.assertIn('afe.RemainingDrawdownCapacityMoney(finalDrawdown)', CAPACITY)
        self.assertIn('ACCOUNT_POLICY_EXPOSURE_OR_RESERVATION_CHANGED_DURING_SURVIVAL_CAPTURE', CAPACITY)
        self.assertIn('accountRisk.ScanExposure(finalExposure)', CAPACITY)
        self.assertIn('finalExposure.positionCount!=exposure.positionCount', CAPACITY)
        self.assertIn('finalExposure.pendingOrderCount!=exposure.pendingOrderCount', CAPACITY)
        self.assertIn('finalExposure.openStopRiskMoney-exposure.openStopRiskMoney', CAPACITY)
        self.assertIn('coordinator.ReservationSnapshot(', CAPACITY)
        self.assertIn('finalReservationCount!=reservationCount', CAPACITY)
        self.assertIn('finalReserved-reserved', CAPACITY)
        self.assertIn('finalRemaining-remaining', CAPACITY)
        self.assertIn('Reset(input);', CAPACITY)

    def test_failed_initial_exposure_scan_invalidates_snapshot_before_comparison(self):
        self.assertIn("bool initialExposureRead=accountRisk.ScanExposure(exposure)", CAPACITY)
        self.assertIn("!initialExposureRead || !finalExposureRead", CAPACITY)
        guard = CAPACITY.index("!initialExposureRead || !finalExposureRead")
        comparison = CAPACITY.index("finalExposure.openStopRiskMoney-exposure.openStopRiskMoney")
        self.assertLess(guard, comparison)
    def test_collector_does_not_authorize_orders_or_invent_risk_percentages(self):
        self.assertNotIn("OrderSend(", CAPACITY)
        self.assertNotIn("EvaluateMonetary(", CAPACITY)
        self.assertNotIn("0.02", CAPACITY)
        self.assertRegex(EA, r"InpExecutionMode\s*=\s*AX_EXEC_ANALYSIS_ONLY")

    def test_gross_budget_collector_remains_available_for_post_fill_reconciliation(self):
        start = CAPACITY.index("bool CalculateGrossCapacityMoney(")
        end = CAPACITY.index("// Uses only independently measured", start)
        gross_collector = CAPACITY[start:end]
        self.assertNotIn("requireCompletePolicy", gross_collector)
        self.assertNotIn("remainingNewRiskMoney", gross_collector)
        self.assertNotIn("reservedRiskMoney", gross_collector)
        self.assertIn("grossCapacityMoney=MathMin(input.dailyLossCapacityMoney,", gross_collector)

    def test_live_new_exposure_requires_the_complete_survival_policy(self):
        start = CAPACITY.index("bool CalculateKnownRemainingRiskMoney(")
        end = CAPACITY.index("\n  };", start)
        live_sizer = CAPACITY[start:end]
        self.assertIn("const bool requireCompletePolicy=false", live_sizer)
        self.assertIn("if(requireCompletePolicy)", live_sizer)
        self.assertIn("completeBudget.Calculate(input,completeDecision)", live_sizer)
        self.assertIn("(InpExecutionMode==AX_EXEC_LIVE)", EA)

    def test_gross_budget_is_stamped_into_distributed_exposure_snapshots(self):
        self.assertIn("bool CalculateGrossCapacityMoney(", CAPACITY)
        self.assertIn("grossCapacityMoney=MathMin(input.dailyLossCapacityMoney,", CAPACITY)
        self.assertIn("snapshot.hardRiskBudgetMoney=grossCapacityMoney;", EA)
        self.assertIn("AxStampAdaptiveSurvivalBudget(reservationSnapshot,reservationError)", EA)
        self.assertIn("AxStampAdaptiveSurvivalBudget(postFillRisk,settlementError)", EA)
        self.assertIn("AxStampAdaptiveSurvivalBudget(startupRisk,coordinatorInitError)", EA)
        self.assertNotIn("existingRiskMoney>postFillRisk.hardRiskBudgetMoney", EA)
        self.assertNotIn("existingRiskMoney>transactionRisk.hardRiskBudgetMoney", EA)

    def test_existing_exposure_over_capacity_fails_closed(self):
        self.assertIn("committedRisk>grossCapacityMoney+0.01", CAPACITY)
        self.assertIn("EXISTING_EXPOSURE_EXCEEDS_ADAPTIVE_MONETARY_SURVIVAL_CAPACITY", CAPACITY)



if __name__ == "__main__":
    unittest.main(verbosity=2)
