from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]
EA = ROOT / "MQL5" / "Experts" / "AutopsyX" / "AutopsyX_FlipDemon_Extreme.mq5"
MONITOR = ROOT / "MQL5" / "Include" / "AutopsyX" / "ExecutionAnomalyMonitor.mqh"
PROFILER = ROOT / "MQL5" / "Include" / "AutopsyX" / "ExecutionLatencyProfiler.mqh"


class HftExecutionGuardContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ea = EA.read_text(encoding="utf-8")
        cls.monitor = MONITOR.read_text(encoding="utf-8")
        cls.profiler = PROFILER.read_text(encoding="utf-8")

    def test_transport_guard_is_configurable_and_time_bounded(self):
        self.assertIn("bool Configure(const bool enabled,const int threshold,const int windowSeconds)", self.monitor)
        self.assertIn("m_quarantineThreshold=threshold;", self.monitor)
        self.assertIn("m_windowSeconds=windowSeconds;", self.monitor)
        self.assertIn("now-eventTime<=m_windowSeconds", self.monitor)
        self.assertIn("return(m_enabled && CriticalEventsInWindow(now)>=m_quarantineThreshold);", self.monitor)
        self.assertIn("retcode==0 ||", self.monitor)
        self.assertIn("retcode==0 ||", self.monitor)
        for retcode in (
            "TRADE_RETCODE_TIMEOUT",
            "TRADE_RETCODE_CONNECTION",
            "TRADE_RETCODE_TOO_MANY_REQUESTS",
            "TRADE_RETCODE_LOCKED",
        ):
            self.assertIn(retcode, self.monitor)

    def test_transport_events_cover_chart_and_portfolio_symbols(self):
        self.assertIn("bool ownedExecutionRequest=(magic==InpMagicNumber &&", self.ea)
        self.assertIn("(symbol==_Symbol || g_multiSymbolPortfolio.ContainsSymbol(symbol))", self.ea)
        self.assertIn("g_executionAnomalyMonitor.ObserveRequest(", self.ea)

    def test_guard_blocks_new_chart_portfolio_and_pyramid_orders(self):
        self.assertGreaterEqual(self.ea.count("AxHftExecutionCanSubmit("), 4)
        chart = self.ea[self.ea.index("bool AxAttemptEntry("):self.ea.index("void AxProcessTick(")]
        portfolio = self.ea[self.ea.index("bool AxExecutePortfolioOpportunity("):self.ea.index("void AxReconcileAccountRiskOnTimer(")]
        pyramid = self.ea[self.ea.index("bool AxAttemptPyramidNettingAdd("):self.ea.index("bool AxExecutePortfolioPaperOpportunity(")]
        self.assertIn("AxHftExecutionCanSubmit(", chart)
        self.assertIn("AxHftExecutionCanSubmit(", portfolio)
        self.assertIn("AxHftExecutionCanSubmit(", pyramid)

    def test_guard_does_not_disable_existing_campaign_management(self):
        self.assertIn("Entry-only circuit breaker", self.monitor)
        self.assertIn("Existing positions and protective exits are", self.monitor)
        tick_management = self.ea[self.ea.index("void AxProcessTick("):self.ea.index("void OnTick(")]
        self.assertNotIn("g_executionAnomalyMonitor.CanSubmitNewEntry(", tick_management)

    def test_latency_and_confirmed_fill_quality_telemetry_remain_wired(self):
        self.assertIn("bool IsOrderLatencyDegraded(", self.profiler)
        self.assertIn("recoveryProbeSeconds", self.profiler)
        self.assertIn("m_orderLastElapsedUs", self.profiler)
        self.assertIn("g_executionLatency.IsOrderLatencyDegraded(", self.ea)
        self.assertIn("g_executionLatency.RecordTick(", self.ea)
        self.assertIn("g_executionLatency.RecordOrderCall(", self.ea)
        self.assertIn("FindByDealTicket(confirmedDealTicket,confirmedFill)", self.ea)
        self.assertIn("confirmedFill.benchmarkBid,confirmedFill.benchmarkAsk", self.ea)
        self.assertIn("confirmedFill.benchmarkTimeMsc", self.ea)
        self.assertIn('g_executionQualityJournal.Record((datetime)(exitBenchmarkTick.time_msc/1000),"EXIT"', self.ea)
        self.assertIn("adverseExitSlippagePts,0,exitBenchmarkTick.time_msc", self.ea)


if __name__ == "__main__":
    unittest.main()
