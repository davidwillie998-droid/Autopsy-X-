"""Static contracts for synchronized account-currency portfolio stress measurement."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
ENGINE = (ROOT / "MQL5/Include/AutopsyX/PortfolioCorrelationEngine.mqh").read_text(encoding="utf-8-sig")
CAPACITY = (ROOT / "MQL5/Include/AutopsyX/AdaptiveSurvivalCapacity.mqh").read_text(encoding="utf-8-sig")
BUDGET = (ROOT / "MQL5/Include/AutopsyX/AccountSurvivalBudget.mqh").read_text(encoding="utf-8-sig")


class JointMonetaryPortfolioStressContractTests(unittest.TestCase):
    def test_joint_loss_measure_uses_synchronized_scenario_panel(self):
        self.assertIn("bool EvaluateMonetaryJointLosses(", ENGINE)
        self.assertIn("ArraySize(jointReturns)!=scenarios*symbolCount", ENGINE)
        self.assertIn("scenarioTimes[scenario]<=scenarioTimes[scenario-1]", ENGINE)
        self.assertIn("signedExposureMoney[symbolIndex]*value", ENGINE)

    def test_pending_and_unresolved_exposure_must_be_explicitly_covered(self):
        self.assertIn("const bool pendingExposureIncluded", ENGINE)
        self.assertIn("if(!pendingExposureIncluded)", ENGINE)
        self.assertIn("PENDING_ORDER_AND_UNRESOLVED_EXPOSURE_COVERAGE_REQUIRED", ENGINE)

    def test_outputs_are_account_currency_historical_loss_statistics(self):
        self.assertIn("worstHistoricalLossMoney", ENGINE)
        self.assertIn("p95HistoricalLossMoney", ENGINE)
        self.assertIn("MathMax(0.0,-portfolioPnl)", ENGINE)
        self.assertIn("MathCeil(0.95*(double)scenarios)-1", ENGINE)

    def test_invalid_dimensions_duplicate_symbols_and_nonfinite_data_fail_closed(self):
        self.assertIn("symbolCount>2147483647/scenarios", ENGINE)
        self.assertIn("JOINT_MONETARY_DUPLICATE_SYMBOL", ENGINE)
        self.assertIn("JOINT_MONETARY_RETURN_NONFINITE", ENGINE)
        self.assertIn("JOINT_MONETARY_PORTFOLIO_PNL_OVERFLOW", ENGINE)

    def test_measured_historical_stress_is_not_mislabeled_as_capacity(self):
        self.assertIn("deliberately remain unknown", CAPACITY)
        self.assertIn("input.concentrationCapacityKnown=false", CAPACITY)
        self.assertIn("input.stressedExecutionCapacityKnown=false", CAPACITY)
        self.assertIn("!input.concentrationCapacityKnown", BUDGET)


if __name__ == "__main__":
    unittest.main()
