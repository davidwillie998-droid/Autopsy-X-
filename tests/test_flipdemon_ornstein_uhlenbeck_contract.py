"""Regression contracts for the observational Ornstein-Uhlenbeck research model."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
OU = (ROOT / "MQL5/Include/AutopsyX/OrnsteinUhlenbeckResearch.mqh").read_text(
    encoding="utf-8"
)
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(
    encoding="utf-8"
)


class OrnsteinUhlenbeckResearchContractTests(unittest.TestCase):
    def test_split_window_coefficients_are_calculated_and_reported(self):
        for field in ("firstHalfBeta", "secondHalfBeta", "betaDrift"):
            self.assertIn(field, OU)
        self.assertIn("EstimateBeta(observations,0,firstHalfPairs", OU)
        self.assertIn("EstimateBeta(observations,firstHalfPairs,secondHalfPairs", OU)

    def test_unstable_halves_downgrade_the_pooled_fit(self):
        self.assertIn("out.betaDrift>m_maxBetaDrift", OU)
        self.assertIn("OU_PARAMETER_INSTABILITY_ACROSS_SAMPLE_HALVES", OU)
        self.assertIn("AX_OU_WEAK_FIT", OU)

    def test_drift_tolerance_is_exposed_and_validated(self):
        self.assertIn("m_maxBetaDrift=0.20", OU)
        self.assertIn("maxBetaDrift<=0.0 || maxBetaDrift>1.0", OU)
        self.assertIn("InpSwingOUMaxBetaDrift", EA)
        self.assertIn("g_ouResearch.Configure(30,0.20,InpSwingOUMaxBetaDrift)", EA)

    def test_ou_output_remains_diagnostic_only(self):
        self.assertIn("OBSERVATIONAL ONLY", EA)
        self.assertIn("g_ouResearchResult.currentZScore", EA)
        self.assertNotIn("g_ouResearchResult.currentZScore", EA[EA.find("g_signalScore"):])

if __name__ == "__main__":
    unittest.main()
