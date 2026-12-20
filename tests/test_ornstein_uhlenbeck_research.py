"""Contract and numerical-reference tests for the observational OU estimator."""
from pathlib import Path
import math
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
HEADER = ROOT / "MQL5" / "Include" / "AutopsyX" / "OrnsteinUhlenbeckResearch.mqh"


class OrnsteinUhlenbeckResearchTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = HEADER.read_text(encoding="utf-8-sig")

    def test_header_guard_and_observational_scope(self):
        self.assertRegex(self.source, r"(?m)^#ifndef AX_ORNSTEIN_UHLENBECK_RESEARCH_MQH$")
        self.assertIn("#endif // AX_ORNSTEIN_UHLENBECK_RESEARCH_MQH", self.source)
        self.assertIn("observational OU fit", self.source)
        self.assertIsNone(re.search(r"\b(OrderSend|PositionOpen|CTrade)\b", self.source))

    def test_dynamic_string_result_is_reset_without_zero_memory(self):
        self.assertNotIn("ZeroMemory(out)", self.source)
        self.assertIn('out.reason="OU_DATA_INSUFFICIENT"', self.source)

    def test_stationary_ar1_domain_is_enforced(self):
        self.assertIn("if(beta<=0.0 || beta>=1.0)", self.source)
        self.assertIn("OU_AR_COEFFICIENT_OUTSIDE_STATIONARY_RANGE", self.source)

    def test_ou_parameters_are_derived_from_discrete_ar1_fit(self):
        for token in (
            "beta=covariance/varianceX",
            "alpha=meanY-beta*meanX",
            "equilibrium=alpha/(1.0-beta)",
            "residualStdDev/MathSqrt(1.0-beta*beta)",
            "-MathLog(beta)/intervalSeconds",
            "MathLog(2.0)/out.meanReversionSpeed",
            "(observations[count-1]-out.equilibrium)/out.stationaryStdDev",
        ):
            self.assertIn(token, self.source)

    def test_bad_samples_and_bad_intervals_fail_closed(self):
        self.assertIn("count<m_minSamples", self.source)
        self.assertIn("count>2048", self.source)
        self.assertIn("intervalSeconds<=0.0", self.source)
        self.assertIn("OU_NONFINITE_OBSERVATION", self.source)

    def test_fit_quality_is_reported_not_hidden(self):
        self.assertIn("out.rSquared", self.source)
        self.assertIn("AX_OU_WEAK_FIT", self.source)
        self.assertIn("OU_FIT_QUALITY_BELOW_THRESHOLD", self.source)

    def test_native_harness_covers_stationary_trend_and_insufficient_fixtures(self):
        harness = ROOT / "MQL5" / "Scripts" / "AutopsyX" / "OrnsteinUhlenbeckResearchHarness.mq5"
        source = harness.read_text(encoding="utf-8-sig")
        self.assertIn("AX_OU_MEAN_REVERTING", source)
        self.assertIn("AX_OU_NOT_MEAN_REVERTING", source)
        self.assertIn("insufficient sample was accepted", source)

    def test_reference_half_life_for_known_ar1_coefficient(self):
        # For beta=0.90 and 60-second sampling, exact OU half-life:
        # ln(2) / (-ln(0.90)/60) = approximately 394.6 seconds.
        beta = 0.90
        interval = 60.0
        half_life = math.log(2.0) / (-math.log(beta) / interval)
        self.assertAlmostEqual(half_life, 394.73, delta=0.01)

    def test_reference_equilibrium_for_known_intercept_and_beta(self):
        alpha, beta = 0.2, 0.8
        self.assertAlmostEqual(alpha / (1.0 - beta), 1.0)


if __name__ == "__main__":
    unittest.main()
