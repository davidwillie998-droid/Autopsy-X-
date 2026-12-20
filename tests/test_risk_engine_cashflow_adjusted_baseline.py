import pathlib,unittest
R=pathlib.Path(__file__).resolve().parents[1]
risk=(R/"MQL5/Include/AutopsyX/RiskEngine.mqh").read_text()
reg=(R/"MQL5/Include/AutopsyX/MultiSymbolRiskRegistry.mqh").read_text()
led=(R/"MQL5/Include/AutopsyX/AccountFlipCapitalLedger.mqh").read_text()
ea=(R/"MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text()
class CashFlowBaselineContract(unittest.TestCase):

    def test_invalid_server_time_invalidates_previous_cashflow_snapshot(self):
        start = self.ea.index("bool AxRefreshPeriodCashFlowBaselines(void)")
        end = self.ea.index("\nint OnInit(void)", start)
        refresh = self.ea[start:end]
        self.assertIn("if(now<=0)", refresh)
        self.assertIn("g_risk.SetPeriodCashFlows(0,0.0,0,0.0,false);", refresh)
        self.assertIn("g_multiSymbolRiskRegistry.SetPeriodCashFlows(0,0.0,0,0.0,false);", refresh)

 def test_ledger_period_flow_api(self):
  self.assertIn("NetBalanceCashFlowsSince(const datetime periodStart",led)
 def test_period_matched_flow_gate(self):
  self.assertIn("m_cashFlowDayStart==dayStart",risk);self.assertIn("m_cashFlowWeekStart==weekStart",risk)
 def test_adjusted_daily_weekly_baselines(self):
  self.assertIn("m_dayStartEquity+m_dayCashFlows",risk);self.assertIn("m_weekStartEquity+m_weekCashFlows",risk)
 def test_capacity_uses_adjusted_baselines(self):
  self.assertIn("baseline=AdjustedDailyBaseline()",risk);self.assertIn("baseline=AdjustedWeeklyBaseline()",risk)
 def test_registry_broadcasts_account_flows(self):
  self.assertIn("m_engines[i].SetPeriodCashFlows(dayStart,dayFlows,weekStart,weekFlows,ready)",reg)
 def test_ea_refreshes_broker_ledger(self):
  self.assertIn("NetBalanceCashFlowsSince(dayStart,dayFlows)",ea);self.assertIn("NetBalanceCashFlowsSince(weekStart,weekFlows)",ea)
if __name__=="__main__":unittest.main()
