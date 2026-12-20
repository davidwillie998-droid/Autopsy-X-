"""Source-contract checks for the chronological, closed-bar VWAP residual sampler."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
HEADER = ROOT / "MQL5" / "Include" / "AutopsyX" / "VWAPResidualSampler.mqh"


class VWAPResidualSamplerTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = HEADER.read_text(encoding="utf-8-sig")

    def test_guard_and_observational_scope(self):
        self.assertIn("#ifndef AX_VWAP_RESIDUAL_SAMPLER_MQH", self.source)
        self.assertIn("#endif // AX_VWAP_RESIDUAL_SAMPLER_MQH", self.source)
        self.assertIsNone(re.search(r"\b(OrderSend|PositionOpen|CTrade)\b", self.source))

    def test_only_valid_closed_bar_values_are_sampled(self):
        self.assertIn("closedBarTime<=0", self.source)
        self.assertIn("closedBarClose<=0.0", self.source)
        self.assertIn("existingVwap<=0.0", self.source)
        self.assertIn("closedBarClose-existingVwap", self.source)

    def test_duplicate_or_out_of_order_bars_are_rejected(self):
        self.assertIn("closedBarTime<=m_lastBarTime", self.source)

    def test_irregular_intervals_reset_instead_of_fabricating_equal_spacing(self):
        self.assertIn("delta!=m_expectedIntervalSeconds", self.source)
        self.assertIn("ClearHistory();", self.source)
        self.assertIn("m_actualIntervalSeconds=m_expectedIntervalSeconds", self.source)

    def test_window_is_bounded_and_chronological(self):
        self.assertIn("capacity<30 || capacity>2048", self.source)
        self.assertIn("if(m_count>=m_capacity)", self.source)
        self.assertIn("m_values[i-1]=m_values[i]", self.source)
        self.assertIn("out[i]=m_values[i]", self.source)

    def test_live_ea_uses_existing_vwap_and_closed_bar_timestamp(self):
        ea = (ROOT / "MQL5" / "Experts" / "AutopsyX" / "AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8-sig")
        self.assertIn("g_vwapResidualSampler.Push(ouClosedBarTime,g_lastClosedBarClose,g_vwapValue)", ea)
        self.assertIn("g_ouResearch.Evaluate(ouResiduals", ea)
        self.assertIn("OBSERVATIONAL ONLY.", ea)
        self.assertIn("InpEnableSwingOUResearch = true", ea)


if __name__ == "__main__":
    unittest.main()
