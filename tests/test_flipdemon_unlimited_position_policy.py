"""Contract tests: position count is observable, never an EA-imposed admission ceiling."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(
    encoding="utf-8"
)
RISK = (ROOT / "MQL5/Include/AutopsyX/RiskEngine.mqh").read_text(
    encoding="utf-8"
)
ACCOUNT_RISK = (ROOT / "MQL5/Include/AutopsyX/AccountRiskCalculator.mqh").read_text(
    encoding="utf-8"
)
ELIGIBILITY = (ROOT / "MQL5/Include/AutopsyX/ExecutionEligibility.mqh").read_text(
    encoding="utf-8"
)
POSITION_STATE = (ROOT / "MQL5/Include/AutopsyX/PositionStateRegistry.mqh").read_text(
    encoding="utf-8"
)


class UnlimitedPositionPolicyTests(unittest.TestCase):
    def test_ea_has_no_position_count_limit_inputs(self):
        self.assertNotIn("InpMaxOpenPositions", EA)
        self.assertNotIn("InpMaxPositionsPerSymbol", EA)
        self.assertNotIn("InpPyramidMaxTiers", EA)

    def test_position_state_registry_has_no_fixed_record_ceiling(self):
        self.assertNotIn("AX_POSITION_STATE_MAX_RECORDS", POSITION_STATE)
        self.assertNotIn("POSITION_STATE_CAPACITY_REACHED", POSITION_STATE)
        self.assertIn("ArrayResize(m_records,m_count+1)", POSITION_STATE)

    def test_risk_engine_has_no_position_count_ceiling_state_or_gate(self):
        for token in (
            "m_maxOpenPositions",
            "m_maxPositionsPerSymbol",
            "Max open positions reached",
            "Max positions for this symbol reached",
        ):
            self.assertNotIn(token, RISK)

    def test_pretrade_and_eligibility_gates_do_not_accept_position_counts(self):
        self.assertIn(
            "PreTradeAllowed(const double spreadPts,string &reason)", RISK
        )
        self.assertIn(
            "risk.PreTradeAllowed(spreadPts,riskReason)", ELIGIBILITY
        )
        self.assertIn(
            "g_risk.PreTradeAllowed(g_md.CurrentSpreadPts(),gateReason)", EA
        )

    def test_broker_position_counts_remain_observable_for_risk_reconciliation(self):
        self.assertIn("snapshot.positionCount++", ACCOUNT_RISK)
        self.assertIn("decision.positionCount=snapshot.positionCount", ACCOUNT_RISK)

    def test_exposure_margin_and_stop_risk_authorities_remain(self):
        self.assertIn("CalculateStopRisk", ACCOUNT_RISK)
        self.assertIn("OrderCalcMargin", EA)
        self.assertIn("AxBrokerMarginPreflight", EA)
        self.assertIn("EvaluateMonetary", ACCOUNT_RISK)


if __name__ == "__main__":
    unittest.main(verbosity=2)
