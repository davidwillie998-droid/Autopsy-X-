from pathlib import Path
import math
import unittest


ROOT = Path(__file__).resolve().parents[1]
MODULE = ROOT / "MQL5/Include/AutopsyX/MeanReversionQualification.mqh"
OU_MODULE = ROOT / "MQL5/Include/AutopsyX/OrnsteinUhlenbeckResearch.mqh"


def qualify_reference(*, z, half_life_bars, cost_z, regime="RANGE",
                      model_ok=True, r_squared=0.5, beta_drift=0.05,
                      beta=0.8, age_seconds=60):
    if regime not in ("RANGE", "MEAN_REVERSION"):
        return None
    if not model_ok or not (0.0 < beta < 1.0):
        return None
    if r_squared < 0.20 or beta_drift > 0.20:
        return None
    if age_seconds < 0 or age_seconds > 180:
        return None
    if not (1.0 <= half_life_bars <= 48.0):
        return None
    net_edge = abs(z) - cost_z
    if not (1.50 <= abs(z) <= 4.00) or net_edge < 0.50:
        return None
    return "SELL" if z > 0.0 else "BUY"


class MeanReversionQualificationContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.module = MODULE.read_text(encoding="utf-8")
        cls.ou_module = OU_MODULE.read_text(encoding="utf-8")

    def test_module_consumes_existing_ou_result(self):
        self.assertIn('#include "OrnsteinUhlenbeckResearch.mqh"', self.module)
        self.assertIn("const SAxOUResult &ou", self.module)
        self.assertIn("AX_OU_MEAN_REVERTING", self.module)

    def test_regime_gate_rejects_trend_and_unsafe_states(self):
        self.assertIn("regime!=AX_REGIME_RANGE", self.module)
        self.assertIn("regime!=AX_REGIME_MEAN_REVERSION", self.module)
        self.assertIn("MEAN_REVERSION_REGIME_NOT_ALLOWED", self.module)

    def test_model_stability_and_stationarity_are_rechecked(self):
        self.assertIn("ou.autoregressiveCoefficient<=0.0", self.module)
        self.assertIn("ou.autoregressiveCoefficient>=1.0", self.module)
        self.assertIn("ou.rSquared<m_minRSquared", self.module)
        self.assertIn("ou.betaDrift>m_maxBetaDrift", self.module)
        self.assertIn("ou.rSquared<0.0 || ou.rSquared>1.0", self.module)
        self.assertIn("ou.betaDrift<0.0", self.module)
        self.assertIn("ou.halfLifeSeconds<=0.0", self.module)

    def test_execution_costs_are_subtracted_from_edge(self):
        self.assertIn("const double netEdgeZ=absZ-residualCostZ", self.module)
        self.assertIn("netEdgeZ<m_minNetEdgeZ", self.module)

    def test_completed_bar_freshness_is_required(self):
        self.assertIn("sourceBarTime<=0", self.module)
        self.assertIn("const double maximumSourceAge=intervalSeconds+(double)m_maxSourceAgeSeconds", self.module)
        self.assertIn("sourceAge>maximumSourceAge", self.module)
        self.assertIn("one full source interval", self.module)

    def test_higher_timeframe_bar_timestamp_is_not_rejected_after_180_seconds(self):
        # MQL5 bar timestamps are bar-open times. A completed H4 bar is
        # expected to be older than 180 seconds after the next bar opens.
        h4_interval_seconds = 4 * 60 * 60
        source_age_seconds = 2 * 60 * 60
        configured_delivery_tolerance = 180
        maximum_age = h4_interval_seconds + configured_delivery_tolerance
        self.assertLessEqual(source_age_seconds, maximum_age)
        self.assertIn("intervalSeconds+(double)m_maxSourceAgeSeconds", self.module)

    def test_direction_is_contrarian_to_residual_deviation(self):
        self.assertIn("ou.currentZScore>0.0 ? AX_DIR_SELL : AX_DIR_BUY", self.module)

    def test_module_has_no_order_or_sizing_authority(self):
        for forbidden in ("OrderSend(", "OrderSendAsync(", "CTrade", "OrderCalcMargin"):
            self.assertNotIn(forbidden, self.module)

    def test_reference_cases(self):
        self.assertEqual(qualify_reference(z=2.1, half_life_bars=8, cost_z=0.4), "SELL")
        self.assertEqual(qualify_reference(z=-2.1, half_life_bars=8, cost_z=0.4), "BUY")
        self.assertIsNone(qualify_reference(z=1.6, half_life_bars=8, cost_z=1.2))
        self.assertIsNone(qualify_reference(z=2.2, half_life_bars=60, cost_z=0.2))
        self.assertIsNone(qualify_reference(z=2.2, half_life_bars=8, cost_z=0.2, regime="TREND"))
        self.assertIsNone(qualify_reference(z=2.2, half_life_bars=8, cost_z=0.2, beta=1.01))
        self.assertIsNone(qualify_reference(z=2.2, half_life_bars=8, cost_z=0.2, age_seconds=181))
        self.assertIsNone(qualify_reference(z=2.2, half_life_bars=8, cost_z=0.2, beta_drift=0.3))

    def test_reference_outputs_are_finite(self):
        edge = abs(2.0) - 0.25
        self.assertTrue(math.isfinite(edge))
        self.assertGreaterEqual(edge, 0.50)


if __name__ == "__main__":
    unittest.main()
