"""Contracts for account-wide calibrated execution-cost aggregation."""

from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]
EA = ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"


class PortfolioExecutionStressAggregationContract(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = EA.read_text(encoding="utf-8")

    def test_aggregator_covers_positions_pending_remainders_and_candidate(self):
        self.assertIn("bool AxEstimateAccountPortfolioExecutionStress(", self.source)
        self.assertIn("const int initialPositions=PositionsTotal();", self.source)
        self.assertIn("const int initialOrders=OrdersTotal();", self.source)
        self.assertIn("PositionGetDouble(POSITION_VOLUME)", self.source)
        self.assertIn("OrderGetDouble(ORDER_VOLUME_CURRENT)", self.source)
        self.assertIn("candidateEstimate.totalStressMoney", self.source)

    def test_every_exposure_uses_symbol_bound_calibration(self):
        self.assertGreaterEqual(
            self.source.count("AxEstimatePortfolioExecutionStress(symbol,side,volume,"),
            2,
        )
        self.assertIn("SYMBOL_EXECUTION_CALIBRATION_NOT_REGISTERED", self.source)
        self.assertIn("EXECUTION_OBSERVATION_SYMBOL_MISMATCH_OR_UNBOUND", self.source)

    def test_live_capture_fails_closed_on_unknown_reservations_or_calibration(self):
        self.assertIn("PORTFOLIO_EXECUTION_STRESS_UNRESOLVED_RESERVATIONS", self.source)
        self.assertIn("PORTFOLIO_EXECUTION_STRESS_POSITION_UNAVAILABLE", self.source)
        self.assertIn("PORTFOLIO_EXECUTION_STRESS_PENDING_UNAVAILABLE", self.source)
        self.assertIn("if(!portfolioExecutionStressKnown && InpExecutionMode==AX_EXEC_LIVE)", self.source)

    def test_account_change_invalidates_aggregate(self):
        self.assertIn("PORTFOLIO_EXECUTION_STRESS_ACCOUNT_OR_EXPOSURE_CHANGED_DURING_CAPTURE", self.source)
        self.assertIn("PositionsTotal()!=initialPositions || OrdersTotal()!=initialOrders", self.source)

    def test_measured_cost_is_not_mislabeled_as_capacity(self):
        self.assertIn("Measured cost only, not capacity.", self.source)
        self.assertIn("accountPortfolioExecutionStressMoney", self.source)


if __name__ == "__main__":
    unittest.main()
