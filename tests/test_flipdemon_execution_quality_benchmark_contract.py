from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]
QUALITY = ROOT / "MQL5" / "Include" / "AutopsyX" / "ExecutionQualityJournal.mqh"
DEAL = ROOT / "MQL5" / "Include" / "AutopsyX" / "CampaignDealFillJournal.mqh"
EA = ROOT / "MQL5" / "Experts" / "AutopsyX" / "AutopsyX_FlipDemon_Extreme.mq5"


class ExecutionQualityBenchmarkContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.quality = QUALITY.read_text(encoding="utf-8")
        cls.deal = DEAL.read_text(encoding="utf-8")
        cls.ea = EA.read_text(encoding="utf-8")

    def test_legacy_callback_quote_journal_is_not_replayed(self):
        self.assertIn("AX_EXEC_QUALITY_FIELDS 14", self.quality)
        self.assertIn("AX_ExecutionQuality_v2_", self.quality)
        self.assertIn("benchmark_time_msc", self.quality)
        self.assertIn("!IsNumericToken(fields[13],false)", self.quality)
        self.assertIn("benchmarkTimeMsc>(rawTime*1000+999)", self.quality)

    def test_quality_journal_requires_benchmark_timestamp(self):
        record = self.quality.split("bool Record(", 1)[1].split("bool RestoreRecentSamples", 1)[0]
        self.assertIn("const long benchmarkTimeMsc", record)
        self.assertIn("benchmarkTimeMsc<=0", record)
        self.assertIn("benchmarkTimeMsc", record)

    def test_fill_quality_uses_exact_deal_benchmark_not_post_fill_chart_quote(self):
        self.assertIn("FindByDealTicket(const ulong dealTicket", self.deal)
        fn = self.ea.split("void AxRegisterFillQuality(", 1)[1].split("bool poor =", 1)[0]
        self.assertIn("FindByDealTicket(confirmedDealTicket,confirmedFill)", fn)
        self.assertIn("AxPortfolioSpreadCostIndex(confirmedFill.symbol)>=0", fn)
        self.assertIn("AxObservePortfolioEntryFill(confirmedFill)", fn)
        self.assertIn("confirmedFill.symbol==_Symbol", fn)
        self.assertNotIn("SymbolInfoTick", fn)
        self.assertNotIn("fillObservationTick", fn)
        self.assertIn("confirmedFill.benchmarkBid,confirmedFill.benchmarkAsk", fn)
        self.assertIn("confirmedFill.benchmarkTimeMsc", fn)

    def test_portfolio_execution_calibration_is_symbol_scoped(self):
        self.assertIn("CSpreadCostIntelligence g_portfolioSpreadCostStreams[]", self.ea)
        self.assertIn("AxInitPortfolioSpreadCostRegistry(portfolioSymbols)", self.ea)
        self.assertIn("AxEstimatePortfolioExecutionStress(", self.ea)
        self.assertIn("g_portfolioSpreadCostStreams[index]", self.ea)
        self.assertIn("quote.time_msc<=g_portfolioSpreadLastTickMsc[i]", self.ea)
        self.assertIn("AxObservePortfolioSpreadCosts();", self.ea)

    def test_each_portfolio_symbol_has_durable_entry_exit_journal_and_restore_failure_blocks(self):
        init = self.ea.split("bool AxInitPortfolioExecutionQualityJournals(", 1)[1].split(
            "void AxObservePortfolioSpreadCosts(", 1
        )[0]
        self.assertIn("g_portfolioExecutionQualityJournals[i].Init(symbol,InpMagicNumber)", init)
        self.assertIn("RestoreRecentSamples(", init)
        self.assertIn("g_portfolioExecutionQualityJournalReady[i]=false;", init)
        self.assertIn("if(!g_portfolioExecutionQualityJournalReady[i])", init)
        self.assertIn("allReady=false;", init)
        self.assertIn("AxInitPortfolioExecutionQualityJournals()", self.ea)

    def test_portfolio_exit_benchmark_is_persisted_before_exact_ticket_close(self):
        capture = self.ea.split("bool AxCapturePortfolioExitBenchmark(", 1)[1].split(
            "bool AxRecordPortfolioExitCalibration(", 1
        )[0]
        close = self.ea.split(
            "bool AxCloseHedgingPositionByTicket(const SAxManagedPosition &live)\n  {", 1
        )[1].split("// Enforce each hedging leg", 1)[0]
        self.assertIn("GlobalVariableSet(bidKey,quote.bid)", capture)
        self.assertIn("GlobalVariableSet(askKey,quote.ask)", capture)
        self.assertIn("GlobalVariableSet(pointKey,point)", capture)
        self.assertIn("GlobalVariableSet(timeKey,(double)quote.time_msc)", capture)
        self.assertIn("GlobalVariablesFlush();", capture)
        self.assertLess(close.index("AxCapturePortfolioExitBenchmark(live)"),
                        close.index("g_exec.ClosePositionByTicket("))

    def test_portfolio_exit_calibration_uses_exact_confirmed_final_deal(self):
        resolve = self.ea.split("bool AxRecordPortfolioExitCalibration(", 1)[1].split(
            "bool AxFinalizeHedgingFullClose(", 1
        )[0]
        self.assertIn("HistoryDealSelect(closed.finalDealTicket)", resolve)
        self.assertIn("DEAL_POSITION_ID", resolve)
        self.assertIn("DEAL_SYMBOL", resolve)
        self.assertIn("DEAL_MAGIC", resolve)
        self.assertIn("DEAL_ENTRY_OUT", resolve)
        self.assertIn("DEAL_TYPE", resolve)
        self.assertIn("brokerClosePrice", resolve)
        self.assertIn("AxObservePortfolioExitSlippage(closed.symbol", resolve)
        self.assertIn("AxRecordPortfolioExitCalibration(verified)", self.ea)

    def test_fill_quality_call_uses_broker_confirmed_deal_ticket(self):
        self.assertIn(
            "AxRegisterFillQuality(g_posState.entrySlippagePts,fillLatencyMs,g_posState.entryDealId);",
            self.ea,
        )

    def test_exit_observation_uses_pre_close_tick_timestamp(self):
        self.assertIn(
            "g_spreadCost.ObserveExitSlippage(adverseExitSlippagePts,",
            self.ea,
        )
        self.assertIn("exitBenchmarkTick.time_msc", self.ea)
        self.assertIn("adverseExitSlippagePts,0,exitBenchmarkTick.time_msc", self.ea)


if __name__ == "__main__":
    unittest.main()
