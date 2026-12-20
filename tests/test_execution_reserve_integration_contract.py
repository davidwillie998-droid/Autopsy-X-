"""Executable source contracts for final-volume execution reserve approval."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8-sig")
CAPACITY = (ROOT / "MQL5/Include/AutopsyX/AdaptiveSurvivalCapacity.mqh").read_text(encoding="utf-8-sig")
BUDGET = (ROOT / "MQL5/Include/AutopsyX/AccountSurvivalBudget.mqh").read_text(encoding="utf-8-sig")


class ExecutionReserveIntegrationContractTests(unittest.TestCase):
    def test_candidate_execution_reserve_is_currency_bound_and_fail_closed(self):
        start = CAPACITY.index("bool CalculateKnownRemainingRiskMoney(")
        end = CAPACITY.index("  };", start)
        method = CAPACITY[start:end]
        self.assertIn("const bool executionReserveKnown=false", method)
        self.assertIn("executionReserveCurrency!=input.accountCurrency", method)
        self.assertIn("input.stressedExecutionReserveMoney=executionReserveMoney;", method)
        self.assertIn("input.stressedExecutionReserveKnown=true;", method)
        self.assertIn("input.stressedExecutionReserveKnown=false;", method)

    def test_account_wide_execution_cost_is_reserved_once(self):
        self.assertIn("input.stressedExecutionReserveMoney+", BUDGET)
        self.assertIn("input.concentrationReserveMoney;", BUDGET)
        self.assertEqual(BUDGET.count("input.stressedExecutionReserveMoney"), 2)

    def test_final_candidate_volume_is_measured_before_complete_allowance(self):
        marker = 'failureReason="ACCOUNT_PORTFOLIO_EXECUTION_STRESS:"'
        failure = EA.index(marker)
        estimate = EA.rfind("AxEstimateAccountPortfolioExecutionStress(", 0, failure)
        end = EA.index('string directionText=(direction==AX_DIR_BUY)', failure)
        entry = EA[estimate:end]
        complete = entry.index("CalculateKnownRemainingRiskMoney(")
        allowance = entry.index("opportunityBudget=remainingCapacity*opportunityAllocation;", complete)
        self.assertGreaterEqual(estimate, 0)
        self.assertLess(estimate, failure)
        self.assertLess(complete, allowance)
        self.assertIn("portfolioExecutionStressMoney,stressCurrency)", entry)
        self.assertIn("candidateStopRisk<=opportunityBudget+0.01", entry)

    def test_dispatch_remeasures_identical_lots_before_reservation(self):
        start = EA.index("double reservationExecutionStressMoney=0.0;")
        end = EA.index('failureReason="DISTRIBUTED_RISK_RESERVATION_FAILED:', start)
        dispatch = EA[start:end]
        self.assertIn("symbol,reservationStressType,lots", dispatch)
        self.assertIn("AxStampAdaptiveSurvivalBudget(reservationSnapshot,reservationError,true,", dispatch)
        self.assertIn("reservationExecutionStressMoney,reservationStressCurrency", dispatch)
        self.assertIn("g_distributedRiskCoordinator.Reserve(", dispatch)
        self.assertIn("accountDecision.proposedRiskMoney>\n            reservationSnapshot.remainingRiskBudgetMoney+0.01", dispatch)

    def test_preliminary_capacity_is_not_mistaken_for_complete_live_approval(self):
        marker = 'failureReason="MONETARY_SURVIVAL_CAPACITY:"'
        start = EA.index(marker)
        call_start = EA.rindex("CalculateKnownRemainingRiskMoney(", 0, start)
        call_end = EA.index("))", call_start)
        preliminary = EA[call_start:call_end]
        self.assertIn("false,InpPortfolioCorrelationTimeframe", preliminary)
        self.assertNotIn("executionReserveKnown", preliminary)


if __name__ == "__main__":
    unittest.main(verbosity=2)
