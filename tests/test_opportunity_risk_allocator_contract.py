"""Numerical and source contracts for the live opportunity-weighted sizing path.

The Python functions are reference arithmetic only. They do not emulate MT5
OrderCalcProfit, broker volume normalization, margin checks, or prove MQL5 compilation.
"""
from math import isfinite
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA_PATH = ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"
RISK_PATH = ROOT / "MQL5/Include/AutopsyX/RiskEngine.mqh"


def opportunity_multiplier(confidence: float, threshold: float,
                           direction_matches: bool) -> float:
    """Mirror the live bounded confidence-to-sizing multiplier."""
    if not direction_matches or not isfinite(confidence) or not isfinite(threshold):
        return 0.0
    safe_threshold = max(1.0, threshold)
    bounded_confidence = min(100.0, max(0.0, confidence))
    return bounded_confidence / safe_threshold


def risk_budget(equity: float, base_percent: float,
                multiplier: float) -> float:
    """Mirror RiskEngine's percentage-derived budget arithmetic."""
    if not all(isfinite(x) for x in (equity, base_percent, multiplier)):
        return 0.0
    if equity <= 0.0 or base_percent <= 0.0 or multiplier <= 0.0:
        return 0.0
    return equity * (base_percent * multiplier) / 100.0


class OpportunitySizingNumericalTests(unittest.TestCase):
    def test_threshold_score_preserves_baseline(self):
        self.assertAlmostEqual(opportunity_multiplier(65.0, 65.0, True), 1.0)

    def test_stronger_score_increases_sizing_budget(self):
        baseline = risk_budget(10000.0, 1.0,
                               opportunity_multiplier(65.0, 65.0, True))
        stronger = risk_budget(10000.0, 1.0,
                               opportunity_multiplier(85.0, 65.0, True))
        maximum = risk_budget(10000.0, 1.0,
                              opportunity_multiplier(100.0, 65.0, True))
        self.assertAlmostEqual(baseline, 100.0)
        self.assertAlmostEqual(stronger, 130.7692307692)
        self.assertAlmostEqual(maximum, 153.8461538462)
        self.assertGreater(stronger, baseline)
        self.assertGreater(maximum, stronger)

    def test_confidence_is_bounded_to_valid_score_range(self):
        self.assertAlmostEqual(opportunity_multiplier(150.0, 65.0, True),
                               100.0 / 65.0)
        self.assertEqual(opportunity_multiplier(-20.0, 65.0, True), 0.0)

    def test_wrong_direction_cannot_receive_sizing_budget(self):
        self.assertEqual(opportunity_multiplier(95.0, 65.0, False), 0.0)
        self.assertEqual(risk_budget(10000.0, 1.0, 0.0), 0.0)

    def test_invalid_inputs_fail_closed(self):
        for confidence, threshold in ((float("nan"), 65.0),
                                      (80.0, float("nan"))):
            self.assertEqual(opportunity_multiplier(confidence, threshold, True), 0.0)
        for args in ((0.0, 1.0, 1.0), (10000.0, 0.0, 1.0),
                     (10000.0, 1.0, float("inf"))):
            self.assertEqual(risk_budget(*args), 0.0)


class OpportunitySizingSourceContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ea = EA_PATH.read_text(encoding="utf-8")
        cls.risk = RISK_PATH.read_text(encoding="utf-8")

    def test_live_entry_uses_directional_confidence_multiplier(self):
        self.assertIn("double opportunityMultiplier =", self.ea)
        self.assertIn("score.action==dir", self.ea)
        self.assertIn("AxClampD(score.confidence,0.0,100.0)/confidenceThreshold", self.ea)
        self.assertIn("opportunityMultiplier,sizingDecision)", self.ea)

    def test_risk_engine_uses_adaptive_budget_once(self):
        self.assertIn("effectiveRiskPercent=m_riskPercent*opportunityMultiplier", self.risk)
        self.assertIn("riskAmount=equity*(effectiveRiskPercent/100.0)", self.risk)
        self.assertIn("projectedRisk>riskAmount+0.01", self.risk)

    def test_no_second_ea_percentage_veto_or_fixed_two_percent_clamp(self):
        self.assertNotIn("projectedRiskPct > g_risk.RiskPercent()", self.ea)
        self.assertNotIn("AxClampD(riskPercent,0.05,2.0)", self.risk)
        self.assertNotIn("PROPOSED_ORDER_EXCEEDS_PER_ENTRY_RISK_LIMIT", self.risk)


if __name__ == "__main__":
    unittest.main(verbosity=2)
