"""Source-contract tests for the observational OU stability diagnostics."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
OU_SOURCE = (ROOT / "MQL5/Include/AutopsyX/OrnsteinUhlenbeckResearch.mqh").read_text(
    encoding="utf-8"
)
EA_SOURCE = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(
    encoding="utf-8"
)


class OrnsteinUhlenbeckResearchContractTests(unittest.TestCase):
    def test_split_window_estimates_are_reported(self):
        self.assertIn("firstHalfBeta", OU_SOURCE)
        self.assertIn("secondHalfBeta", OU_SOURCE)
        self.assertIn("betaDrift", OU_SOURCE)
        self.assertIn("EstimateBeta(observations,0,firstHalfPairs", OU_SOURCE)
        self.assertIn("EstimateBeta(observations,firstHalfPairs,secondHalfPairs", OU_SOURCE)

    def test_parameter_instability_downgrades_fit(self):
        self.assertIn("out.betaDrift>m_maxBetaDrift", OU_SOURCE)
        self.assertIn("OU_PARAMETER_INSTABILITY_ACROSS_SAMPLE_HALVES", OU_SOURCE)

    def test_stability_tolerance_is_configurable_and_validated(self):
        self.assertIn("m_maxBetaDrift=0.20", OU_SOURCE)
        self.assertIn("maxBetaDrift<=0.0 || maxBetaDrift>1.0", OU_SOURCE)
        self.assertIn("InpSwingOUMaxBetaDrift", EA_SOURCE)
        self.assertIn("g_ouResearch.Configure(30,0.20,InpSwingOUMaxBetaDrift)", EA_SOURCE)

    def test_ou_remains_observational(self):
        self.assertIn("OBSERVATIONAL ONLY", EA_SOURCE)
        self.assertIn("g_ouResearchResult.currentZScore", EA_SOURCE)
        self.assertNotIn("g_ouResearchResult.currentZScore,", EA_SOURCE[EA_SOURCE.find("g_signalScore"):])

if __name__ == "__main__":
    unittest.main()
