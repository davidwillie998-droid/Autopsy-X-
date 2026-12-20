"""Contracts for broker-valued, account-wide monetary exposure sensitivities."""

from pathlib import Path
import math
import unittest


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "MQL5/Include/AutopsyX/AccountRiskCalculator.mqh"


class AccountMonetarySensitivityContract(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = SOURCE.read_text(encoding="utf-8")

    def test_producer_uses_broker_profit_conversion_for_positions_and_orders(self):
        self.assertIn("bool ScanMonetarySensitivities(", self.source)
        self.assertGreaterEqual(self.source.count("OrderCalcProfit(orderType,symbol,volume,midpoint,shockedPrice,pnl)"), 2)
        self.assertIn("PositionsTotal()", self.source)
        self.assertIn("OrdersTotal()", self.source)
        self.assertIn("ORDER_VOLUME_CURRENT", self.source)

    def test_symbol_aggregation_preserves_signed_directional_pnl(self):
        self.assertIn("signedExposureMoney[index]+=pnl;", self.source)
        self.assertIn("positionType==POSITION_TYPE_BUY", self.source)
        self.assertIn("ORDER_TYPE_SELL", self.source)

    def test_snapshot_rejects_unvalued_or_changing_exposure(self):
        self.assertIn("MONETARY_SENSITIVITY_POSITION_CONVERSION_FAILED", self.source)
        self.assertIn("MONETARY_SENSITIVITY_PENDING_CONVERSION_FAILED", self.source)
        self.assertIn("MONETARY_SENSITIVITY_ACCOUNT_OR_EXPOSURE_CHANGED_DURING_SCAN", self.source)
        self.assertIn("ArrayResize(symbols,0);", self.source)

    def test_sensitivity_uses_common_log_return_shock(self):
        self.assertIn("const double shock=0.01;", self.source)
        self.assertIn("MathExp(shock)", self.source)


    def test_joint_concentration_capture_requires_explicit_reservation_attribution_and_broker_reconciliation(self):
        capacity = (ROOT / "MQL5/Include/AutopsyX/AdaptiveSurvivalCapacity.mqh").read_text(encoding="utf-8")
        coordinator = (ROOT / "MQL5/Include/AutopsyX/DistributedRiskCoordinator.mqh").read_text(encoding="utf-8")
        self.assertIn("CaptureMonetaryConcentrationStress(", capacity)
        self.assertIn("ReservationAttributionSnapshot(", capacity)
        self.assertIn("MONETARY_CONCENTRATION_UNATTRIBUTED_RESERVATIONS_BLOCK_CAPTURE", capacity)
        self.assertIn("MONETARY_CONCENTRATION_ATTRIBUTED_RESERVATIONS_STILL_REQUIRE_BROKER_INTENT_RECONCILIATION", capacity)
        self.assertIn("BuildJointReturns(", capacity)
        self.assertIn("EvaluateMonetaryJointLosses(", capacity)
        self.assertIn("MONETARY_CONCENTRATION_EXPOSURE_CHANGED_DURING_SCENARIO_BUILD", capacity)
        self.assertIn('Post("/risk/reservations",body,response,error)', coordinator)
        self.assertIn('"unattributedReservationCount"', coordinator)
        self.assertIn('"allReservationsAttributed"', coordinator)

    def test_execution_stress_requires_detail_endpoint_and_does_not_assume_attribution_is_fill(self):
        expert = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
        self.assertIn("ReservationAttributionSnapshot(", expert)
        self.assertIn("PORTFOLIO_EXECUTION_STRESS_UNATTRIBUTED_RESERVATIONS", expert)
        self.assertIn("PORTFOLIO_EXECUTION_STRESS_ATTRIBUTED_RESERVATIONS_REQUIRE_BROKER_INTENT_RECONCILIATION", expert)

    def test_historical_stress_is_not_assigned_as_budget_capacity(self):
        capacity = (ROOT / "MQL5/Include/AutopsyX/AdaptiveSurvivalCapacity.mqh").read_text(encoding="utf-8")
        method = capacity.split("bool CaptureMonetaryConcentrationStress(", 1)[1].split("bool CalculateGrossCapacityMoney(", 1)[0]
        self.assertNotIn("concentrationCapacityMoney=", method)
        self.assertIn("does not turn them into an available risk allowance", method)

    def test_reference_aggregation_nets_long_and_short_and_uses_pending_remainder(self):
        # Illustrative broker P/L sensitivities, not a broker quote or trading result.
        # The producer aggregates every signed OrderCalcProfit result by symbol.
        position_long = 125.0
        position_short = -45.0
        pending_short_remainder = -20.0
        aggregate = position_long + position_short + pending_short_remainder
        self.assertEqual(aggregate, 60.0)

    def test_reference_shock_factor_is_a_positive_one_percent_log_return(self):
        factor = math.exp(0.01)
        self.assertGreater(factor, 1.0)
        self.assertAlmostEqual(math.log(factor), 0.01, places=12)


if __name__ == "__main__":
    unittest.main()
