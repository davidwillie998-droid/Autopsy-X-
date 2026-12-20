import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
RISK = (ROOT / "MQL5/Include/AutopsyX/RiskEngine.mqh").read_text(encoding="utf-8-sig")
REGISTRY = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolRiskRegistry.mqh").read_text(encoding="utf-8-sig")
LEDGER = (ROOT / "MQL5/Include/AutopsyX/AccountFlipCapitalLedger.mqh").read_text(encoding="utf-8-sig")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8-sig")


class CashFlowBaselineContract(unittest.TestCase):
    def test_ledger_period_flow_api(self):
        self.assertIn("NetBalanceCashFlowsSince(const datetime periodStart", LEDGER)

    def test_capture_timestamp_is_persisted_with_period_baseline(self):
        self.assertIn('PeriodStateKey(period,start,"TS")', RISK)
        self.assertIn("GlobalVariableSet(captureKey,(double)TimeCurrent())", RISK)
        self.assertIn("capturedAt=(datetime)GlobalVariableGet(captureKey)", RISK)

    def test_missing_capture_timestamp_fails_closed(self):
        self.assertIn("if(!GlobalVariableCheck(captureKey)) return(false);", RISK)
        self.assertIn("m_cashFlowDayStart==dayStart", RISK)
        self.assertIn("m_cashFlowWeekStart==weekStart", RISK)

    def test_daily_and_weekly_normalization_uses_post_capture_flows(self):
        self.assertIn("DayBaselineCapturedAt()", EA)
        self.assertIn("WeekBaselineCapturedAt()", EA)
        self.assertIn("NetBalanceCashFlowsSince(dayCapturedAt+1,dayFlows)", EA)
        self.assertIn("NetBalanceCashFlowsSince(weekCapturedAt+1,weekFlows)", EA)
        self.assertIn("m_dayStartEquity+m_dayCashFlows", RISK)
        self.assertIn("m_weekStartEquity+m_weekCashFlows", RISK)

    def test_monetary_capacity_uses_adjusted_baselines(self):
        self.assertIn("baseline=AdjustedDailyBaseline()", RISK)
        self.assertIn("baseline=AdjustedWeeklyBaseline()", RISK)

    def test_capture_times_are_broadcast_to_all_symbol_engines(self):
        self.assertIn("m_engines[i].SetPeriodCashFlows(dayPeriodStart,dayCapturedAt,dayFlows", REGISTRY)
        self.assertIn("weekPeriodStart,weekCapturedAt,weekFlows,ready)", REGISTRY)

    def test_invalid_server_time_invalidates_previous_cashflow_snapshot(self):
        start = EA.index("bool AxRefreshPeriodCashFlowBaselines(void)")
        end = EA.index("\nint OnInit(void)", start)
        refresh = EA[start:end]
        self.assertIn("if(now<=0)", refresh)
        self.assertIn("g_risk.SetPeriodCashFlows(0,0,0.0,0,0,0.0,false);", refresh)
        self.assertIn("g_multiSymbolRiskRegistry.SetPeriodCashFlows(0,0,0.0,0,0,0.0,false);", refresh)


if __name__ == "__main__":
    unittest.main()
