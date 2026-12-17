"""Source-contract tests for the authoritative FlipDemon model wiring."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from generate_flipdemon_wiring_graph import build_graph, extract_function  # noqa: E402
from analyze_flipdemon_call_graph import build_function_call_graph  # noqa: E402

EA_PATH = ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"
RISK_PATH = ROOT / "MQL5/Include/AutopsyX/AccountRiskCalculator.mqh"


class FlipDemonModelWiringContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ea = EA_PATH.read_text(encoding="utf-8-sig")
        cls.graph = build_graph(ROOT)
        cls.call_graph = build_function_call_graph(ROOT)

    def test_direct_include_graph_contains_required_portfolio_dependencies(self):
        self.assertGreaterEqual(self.graph["direct_autopsyx_include_count"], 100)
        self.assertIn("SignalScore.mqh", self.graph["direct_autopsyx_includes"])
        self.assertIn("DistributedRiskCoordinator.mqh", self.graph["direct_autopsyx_includes"])
        dependencies = self.graph["transitive_include_graph"]
        self.assertGreaterEqual(dependencies["node_count"], 106)
        self.assertIn("MQL5/Include/AutopsyX/MultiSymbolAIOpportunitySelector.mqh", dependencies["nodes"])
        self.assertGreater(dependencies["edge_count"], 0)
        self.assertIn("Trade/Trade.mqh", dependencies["platform_dependencies"])
        self.assertEqual([], dependencies["unresolved_dependencies"])

    def test_portfolio_exposure_scanner_carries_broker_symbol_relationship_metadata(self):
        scanner = self.risk if hasattr(self, "risk") else RISK_PATH.read_text(encoding="utf-8-sig")
        self.assertIn("SYMBOL_CURRENCY_BASE", scanner)
        self.assertIn("SYMBOL_CURRENCY_PROFIT", scanner)
        self.assertIn("SYMBOL_CURRENCY_MARGIN", scanner)
        self.assertIn("SYMBOL_TRADE_CALC_MODE", scanner)
        self.assertIn("SYMBOL_TRADE_CONTRACT_SIZE", scanner)
        self.assertIn("SYMBOL_PATH", scanner)
        self.assertIn("SYMBOL_RELATIONSHIP_METADATA_UNKNOWN", scanner)
        self.assertIn("Blank currency fields are retained as unknown", scanner)
        self.assertNotIn("StringFind(symbol,\"BTC\")", scanner)

    def test_shared_forex_currency_exposure_is_signed_and_keeps_gross_sides(self):
        scanner = RISK_PATH.read_text(encoding="utf-8-sig")
        self.assertIn("SYMBOL_CALC_MODE_FOREX", scanner)
        self.assertIn("SYMBOL_CALC_MODE_FOREX_NO_LEVERAGE", scanner)
        self.assertIn("double baseUnits=volume*rows[index].contractSize;", scanner)
        self.assertIn("double profitUnits=baseUnits*entryPrice;", scanner)
        self.assertIn("(direction==AX_DIR_BUY)?baseUnits:-baseUnits", scanner)
        self.assertIn("(direction==AX_DIR_BUY)?-profitUnits:profitUnits", scanner)
        self.assertIn("grossLongUnits+=signedUnits", scanner)
        self.assertIn("grossShortUnits+=MathAbs(signedUnits)", scanner)
        self.assertIn("currencyMappingComplete=false", scanner)
        self.assertIn("SAxCurrencyExposure &currencyRows[]", scanner)

    def test_tick_event_delegates_to_single_strategy_pipeline(self):
        on_tick = extract_function(self.ea, "OnTick")
        self.assertIn("AxProcessTick();", on_tick)
        self.assertTrue(self.graph["events"]["AxProcessTick"]["present"])

    def test_monetary_lot_sizing_uses_the_supplied_symbol_market_context(self):
        risk = (ROOT / "MQL5/Include/AutopsyX/RiskEngine.mqh").read_text(encoding="utf-8-sig")
        market = (ROOT / "MQL5/Include/AutopsyX/MarketData.mqh").read_text(encoding="utf-8-sig")
        self.assertIn("string            Symbol(void)          const { return(m_symbol); }", market)
        self.assertEqual(risk.count("OrderCalcProfit(orderType,md.Symbol()"), 2)
        self.assertNotIn("OrderCalcProfit(orderType,_Symbol", risk)

    def test_portfolio_context_exposes_symbol_keyed_decision_snapshots(self):
        portfolio = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolPortfolioContext.mqh").read_text(encoding="utf-8-sig")
        self.assertIn("bool GetSnapshot(const string symbol,SAxPortfolioSymbolSnapshot &snapshot) const", portfolio)
        self.assertIn("int index=FindSymbol(symbol);", portfolio)
        self.assertIn("return(GetSnapshotAt(index,snapshot));", portfolio)
        self.assertIn("SYMBOL_NOT_IN_CONFIGURED_PORTFOLIO", portfolio)

    def test_multi_symbol_risk_registry_owns_and_routes_symbol_sizing(self):
        registry = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolRiskRegistry.mqh").read_text(encoding="utf-8-sig")
        self.assertIn("CRiskEngine m_engines[];", registry)
        self.assertIn("m_engines[m_count].Configure(", registry)
        self.assertIn("market.Symbol()!=symbol", registry)
        self.assertIn("m_engines[index].CalculateLotSizeFromMoney(", registry)
        self.assertIn("g_multiSymbolRiskRegistry.Init(portfolioSymbols", self.ea)
        self.assertIn("g_multiSymbolRiskRegistry.OnTickHousekeepingAll();", self.ea)
        self.assertEqual(0, self.ea.count("g_risk.CalculateLotSizeFromMoney("))
        self.assertEqual(4, self.ea.count("g_multiSymbolRiskRegistry.CalculateLotSizeFromMoney("))
        self.assertIn("g_multiSymbolPortfolio.CalculateLotSizeFromMoney(", self.ea)
        pyramid = extract_function(self.ea, "AxEvaluatePortfolioPyramidCampaigns")
        self.assertIn("g_multiSymbolRiskRegistry.CalculateLotSizeFromMoney(", pyramid)
        self.assertIn("group.symbol,price,stop,group.direction,pyramidRiskBudget", pyramid)
        self.assertIn("g_multiSymbolVwap.Read(group.symbol,InpRegimeTimeframe,", pyramid)
        self.assertNotIn("group.symbol!=_Symbol", pyramid)
        portfolio = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolPortfolioContext.mqh").read_text(encoding="utf-8-sig")
        trend = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolTrendContext.mqh").read_text(encoding="utf-8-sig")
        self.assertIn("m_contexts[index].CalculateLotSizeFromMoney(", portfolio)
        self.assertIn("riskRegistry.CalculateLotSizeFromMoney(m_symbol,m_market,", trend)

    def test_primary_scorer_uses_canonical_four_engine_contract(self):
        tick = extract_function(self.ea, "AxProcessTick")
        self.assertIn(
            "g_scorer.Evaluate(g_md,g_mom,g_micro,g_liq,g_regime)",
            tick,
        )
        self.assertNotIn(
            "g_evidenceArbitrator.Resolve(TimeCurrent()).direction",
            tick,
        )

    def test_institutional_evidence_arbitration_remains_shadow_only(self):
        tick = extract_function(self.ea, "AxProcessTick")
        start = tick.find("g_evidenceArbitrator.Clear();")
        end = tick.find("//--- SCORE ---", start)
        self.assertGreaterEqual(start, 0)
        self.assertGreater(end, start)
        shadow_block = tick[start:end]
        self.assertIn("SAxArbitrationResult shadowResult=", shadow_block)
        self.assertIn("AUTOPSY X EVIDENCE SHADOW", shadow_block)
        self.assertNotIn("g_scorer.", shadow_block)
        self.assertNotIn("score.action=", shadow_block)

    def test_primary_entry_path_passes_composite_eligibility_and_account_risk(self):
        attempt = extract_function(self.ea, "AxAttemptEntry")
        self.assertIn("g_compositeDirection.Evaluate(", attempt)
        self.assertIn("g_executionEligibility.Check(", attempt)
        self.assertIn("g_accountRisk.EvaluateMonetaryWithReservations(", attempt)
        self.assertIn("g_exec.OpenMarket(", attempt)
        self.assertIn("g_tradeLifecycle.Begin(", attempt)

    def test_dashboard_extended_engine_status_matches_live_wiring(self):
        attempt = extract_function(self.ea, "AxAttemptEntry")
        self.assertIn("g_compositeDirection.Evaluate(", attempt)
        self.assertIn("g_executionEligibility.Check(", attempt)
        self.assertRegex(self.ea, r"extras\.extendedEnginesIntegrated\s*=\s*true")

    def test_trade_transaction_handler_remains_present_and_marks_risk_dirty(self):
        tx = extract_function(self.ea, "OnTradeTransaction")
        self.assertTrue(tx)
        self.assertIn("g_accountRiskReconciliationPending=true;", tx)
        self.assertIn("TRADE_TRANSACTION_DEAL_ADD", tx)
        self.assertIn("TRADE_TRANSACTION_HISTORY_ADD", tx)

    def test_final_trade_journal_failure_retains_durable_recovery_records(self):
        finalize = extract_function(self.ea, "AxFinalizeTrade")
        journal_guard = finalize.find("if(!g_autopsy.IsPersisting()")
        campaign_aggregation = finalize.find("AxGetCampaignNetProfit(")
        self.assertGreaterEqual(journal_guard, 0)
        self.assertGreater(campaign_aggregation, journal_guard)
        guard = finalize[journal_guard:campaign_aggregation]
        self.assertIn("g_virtualExitReady=false;", guard)
        self.assertIn("g_hedgingLifecycleLock=true;", guard)
        self.assertIn("return;", guard)
        self.assertNotIn("g_restartRecovery.RemoveOpenSetup", guard)

    def test_lifecycle_transition_failure_retains_durable_recovery_records(self):
        finalize = extract_function(self.ea, "AxFinalizeTrade")
        lifecycle_guard = finalize.find("if(!lifecycleClosed)")
        campaign_aggregation = finalize.find("AxGetCampaignNetProfit(")
        self.assertGreaterEqual(lifecycle_guard, 0)
        self.assertGreater(campaign_aggregation, lifecycle_guard)
        guard = finalize[lifecycle_guard:campaign_aggregation]
        self.assertIn("g_hedgingLifecycleLock=true;", guard)
        self.assertIn("return;", guard)
        self.assertNotIn("g_virtualExitRegistry.Remove", guard)

    def test_legacy_partial_close_retry_is_absent_and_locked_recovery_fails_closed(self):
        self.assertNotIn("AxRetryPendingPartialClose", self.ea)
        recovery = extract_function(self.ea, "AxRecoverLockedPartialCloseActions")
        self.assertTrue(recovery)
        self.assertIn("AxRecoverHedgingPartialCloseAction(hedged)", recovery)
        self.assertIn("g_virtualExitReady=false;", recovery)
        self.assertIn("g_hedgingLifecycleLock=true;", recovery)
        self.assertIn("g_recoveryReady=false;", recovery)
        self.assertNotIn("OrderSend(", recovery)
        self.assertNotIn("g_exec.ClosePartial(", recovery)

    def test_hedging_partial_recovery_is_idempotent_after_registry_cursor_commit(self):
        recovery = extract_function(self.ea, "AxRecoverHedgingPartialCloseAction")
        cursor_branch = recovery.find("if(saved.partialLastDealTicket<ledgerHighWater)")
        history_fetch = recovery.find("AxFetchCloseFinancialsByIdentifier(")
        cursor_advance = recovery.find("g_virtualExitRegistry.RecordPartialClose(")
        action_release = recovery.find("g_virtualExitRegistry.ResolveAction(saved.positionIdentifier,3)")
        self.assertGreaterEqual(cursor_branch, 0)
        self.assertGreater(history_fetch, cursor_branch)
        self.assertGreater(cursor_advance, history_fetch)
        self.assertGreater(action_release, cursor_branch)
        self.assertIn("accounted.closedVolume-expectedReduction", recovery)
        self.assertIn("ledgerHighWater<saved.partialLastDealTicket", recovery)

    def test_hedging_partial_close_persists_and_reconciles_deal_fees(self):
        recovery = extract_function(self.ea, "AxRecoverHedgingPartialCloseAction")
        history = extract_function(self.ea, "AxFetchCloseFinancialsByIdentifier")
        record = extract_function(self.ea, "AxRecordHedgingPartialCloseLedger")
        ledger = (ROOT / "MQL5/Include/AutopsyX/HedgingPartialCloseLedger.mqh").read_text(encoding="utf-8-sig")
        self.assertIn("HistoryDealGetDouble(dealTicket,DEAL_FEE)", history)
        self.assertIn("fees+=dealFees;", history)
        self.assertIn("historyFees-accounted.fees", recovery)
        self.assertIn("record.fees=fees;", record)
        self.assertIn("double fees;", ledger)
        self.assertIn("r.fees", ledger)
        self.assertIn("old.fees-record.fees", ledger)
        self.assertIn("AX_PARTIAL_LEDGER_LEGACY_FIELD_COUNT 14", ledger)
        self.assertIn("fieldCount==AX_PARTIAL_LEDGER_FIELD_COUNT", ledger)

    def test_full_close_reconciles_every_partial_close_ledger_row(self):
        recovery = extract_function(self.ea, "AxBuildHedgingFullCloseRecord")
        ledger = (ROOT / "MQL5/Include/AutopsyX/HedgingPartialCloseLedger.mqh").read_text(encoding="utf-8-sig")
        self.assertIn("bool GetAt(const int index,SAxPartialCloseLedgerRecord &recordOut) const", ledger)
        self.assertIn("g_hedgingPartialCloseLedger.Count()", recovery)
        self.assertIn("g_hedgingPartialCloseLedger.GetAt(ledgerIndex,partial)", recovery)
        self.assertIn("ledgerPartialCount!=saved.partialCloseCount", recovery)
        self.assertIn("ledgerLastDeal!=saved.partialLastDealTicket", recovery)
        self.assertIn("ledgerPartialVolume-saved.partialClosedVolume", recovery)
        self.assertNotIn("saved.partialCloseCount!=1", recovery)

    def test_one_hedging_leg_exit_liquidates_entire_campaign(self):
        manager = extract_function(self.ea, "AxManageHedgingSignalExitTickets")
        self.assertIn("bool campaignExitTriggered=false;", manager)
        self.assertIn("while(true)", manager)
        self.assertIn("AxCloseHedgingPositionByTicket(live)", manager)
        self.assertIn("g_hedgingPositionManager.RefreshAll(InpMagicNumber)", manager)
        self.assertIn("that campaign only", manager)
        self.assertIn("candidate.symbol!=exitSymbol", manager)
        self.assertIn("candidateState.state.campaignId!=exitCampaignId", manager)
        self.assertIn("other campaigns were not touched", manager)
        self.assertIn("live.symbol==\"\"", extract_function(self.ea, "AxCloseHedgingPositionByTicket"))
        self.assertIn("opposite entries blocked", manager)
    def test_directional_campaigns_have_no_partial_close_execution(self):
        self.assertNotIn("#define AX_ENABLE_PARTIAL_PROFIT_EXITS", self.ea)
        self.assertNotIn("InpEnablePartialTP", self.ea)
        self.assertNotIn("void AxExecutePartialClose(", self.ea)
        self.assertNotIn("bool AxManageHedgingPartialCloseTickets(", self.ea)
        self.assertNotIn("g_exec.ClosePartial(", self.ea)
        self.assertNotIn("AxRetryPendingPartialClose();", self.ea)
        self.assertIn("AxRecoverLockedPartialCloseActions()", self.ea)
        self.assertIn("AxRecoverHedgingPartialCloseAction(hedged)", self.ea)
        self.assertIn("g_virtualExitReady=false", self.ea)
        self.assertIn("g_hedgingLifecycleLock=true", self.ea)
        self.assertIn("g_recoveryReady=false", self.ea)
        self.assertNotIn("InpPartialTriggerRR", self.ea)
        self.assertNotIn("InpPartialClosePercent", self.ea)

    def test_execution_mode_remains_analysis_only_by_default(self):
        self.assertRegex(
            self.ea,
            r"InpExecutionMode\s*=\s*AX_EXEC_ANALYSIS_ONLY",
        )

    def test_account_risk_scanner_is_observation_only_and_has_monetary_approval_api(self):
        risk = RISK_PATH.read_text(encoding="utf-8-sig")
        self.assertNotIn("#define AX_IMMUTABLE_ACCOUNT_STOP_RISK_PERCENT", risk)
        self.assertIn("return(ScanExposure(snapshot));", risk)
        self.assertIn("EvaluateMonetary(", risk)
        self.assertIn("EvaluatePendingMonetary(", risk)
        self.assertNotIn("snapshot.equity*0.02", risk)
        self.assertNotRegex(
            self.ea,
            r"input\s+double\s+\w*(?:Account|Portfolio)\w*Risk\w*\s*=",
        )

    def test_helper_call_graph_resolves_entry_funnel_helpers(self):
        functions = {item["name"] for item in self.call_graph["functions"]}
        self.assertIn("AxAttemptEntry", functions)
        self.assertIn("AxHasForeignPositionOnSymbol", functions)
        self.assertNotIn("AxCountRealPositions", functions)
        self.assertNotIn("AxCountAccountExposure", functions)
        entry = next(
            item for item in self.call_graph["functions"]
            if item["name"] == "AxAttemptEntry"
            and item["path"].endswith("AutopsyX_FlipDemon_Extreme.mq5")
        )
        targets = {
            edge["call_name"] for edge in self.call_graph["edges"]
            if edge["source"] == entry["id"]
        }
        self.assertTrue({
            "AxHasForeignPositionOnSymbol",
            "AxHtfConfluenceOk",
        }.issubset(targets))
        self.assertFalse({
            "AxCountRealPositions",
            "AxCountAccountExposure",
        }.intersection(targets))

    def test_helper_call_graph_discloses_name_resolution_limits(self):
        self.assertGreater(self.call_graph["definition_count"], 100)
        self.assertGreater(self.call_graph["edge_count"], 100)
        self.assertTrue(any("receiver types" in item for item in self.call_graph["limitations"]))

    def test_graph_discloses_its_static_analysis_limits(self):
        self.assertEqual(
            "direct EA event-function calls plus recursive local include dependency closure",
            self.graph["scope"],
        )
        self.assertTrue(self.graph["limitations"])
        self.assertIn("OnTradeTransaction", self.graph["events"])
        self.assertTrue(any("transitive function calls" in item for item in self.graph["limitations"]))


if __name__ == "__main__":
    unittest.main(verbosity=2)
