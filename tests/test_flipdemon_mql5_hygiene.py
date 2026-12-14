"""MQL5 source hygiene checks for include resolution and indicator lifecycle.

These checks are static repository checks. They do not replace MetaEditor compilation
or MT5 runtime/Strategy Tester validation.
"""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
MQL_ROOT = ROOT / "MQL5"
INCLUDE_ROOT = MQL_ROOT / "Include"


class Mql5SourceHygieneTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.sources = sorted(
            p for p in MQL_ROOT.rglob("*")
            if p.is_file() and p.suffix.lower() in {".mq5", ".mqh"}
        )
        cls.text = {
            path: path.read_text(encoding="utf-8-sig")
            for path in cls.sources
        }

    def test_restart_recovery_writes_real_record_line_endings(self):
        source = self.text[
            MQL_ROOT / "Include" / "AutopsyX" / "RestartRecovery.mqh"
        ]
        self.assertIn('string payload=line+"\\r\\n";', source)
        self.assertNotIn('string payload=line+"\\\\r\\\\n";', source)

    def test_every_project_header_has_a_matching_include_guard(self):
        headers = [p for p in self.sources if p.suffix.lower() == ".mqh"]
        self.assertGreater(len(headers), 0, "No MQL5 headers discovered")
        macros = {}
        for path in headers:
            source = self.text[path]
            match = re.search(
                r"^\s*#ifndef\s+([A-Za-z_]\w*)\s*$[\s\S]*?"
                r"^\s*#define\s+([A-Za-z_]\w*)\s*$",
                source, re.MULTILINE
            )
            self.assertIsNotNone(match, f"{path.relative_to(ROOT)} has no conventional include guard")
            self.assertEqual(
                match.group(1), match.group(2),
                f"{path.relative_to(ROOT)} guard macro differs between #ifndef and #define"
            )
            macro = match.group(1)
            self.assertNotIn(
                macro, macros,
                f"Duplicate include guard {macro}: {macros.get(macro)} and {path.relative_to(ROOT)}"
            )
            macros[macro] = path.relative_to(ROOT)

    def test_every_include_resolves_using_mql5_search_rules(self):
        include_pattern = re.compile(
            r'^\s*#include\s*([<"])([^>"]+)[>"]', re.MULTILINE
        )
        unresolved = []
        for source_path, source in self.text.items():
            for match in include_pattern.finditer(source):
                delimiter, target = match.groups()
                target_path = Path(target.replace("\\", "/"))
                candidates = (
                    [source_path.parent / target_path, INCLUDE_ROOT / target_path]
                    if delimiter == '"'
                    else [INCLUDE_ROOT / target_path]
                )
                # MetaTrader ships standard-library headers with the terminal.
                # They are intentionally not vendored into this repository.
                platform_headers = {"Trade/Trade.mqh"}
                if (
                    not any(candidate.is_file() for candidate in candidates)
                    and target_path.as_posix() not in platform_headers
                ):
                    unresolved.append(
                        f"{source_path.relative_to(ROOT)}: {match.group(0).strip()}"
                    )
        self.assertEqual([], unresolved, "Unresolved MQL5 include(s):\n" + "\n".join(unresolved))

    def test_indicator_handle_owners_have_checked_reads_and_release_paths(self):
        indicator_factories = re.compile(r"\b(iMA|iATR|iRSI|iADX|iBands|iMACD|iStochastic)\s*\(")
        failures = []
        owners = 0
        for path, source in self.text.items():
            if not indicator_factories.search(source):
                continue
            owners += 1
            rel = path.relative_to(ROOT)
            if "INVALID_HANDLE" not in source:
                failures.append(f"{rel}: indicator handle is not checked against INVALID_HANDLE")
            if "CopyBuffer(" not in source:
                failures.append(f"{rel}: indicator factory exists without CopyBuffer")
            if "IndicatorRelease(" not in source:
                failures.append(f"{rel}: indicator handle has no IndicatorRelease call")
        self.assertGreater(owners, 0, "No indicator handle owners discovered")
        self.assertEqual([], failures, "Indicator lifecycle issue(s):\n" + "\n".join(failures))

    def test_partial_take_profit_decision_path_is_removed(self):
        source = self.text[MQL_ROOT / "Include" / "AutopsyX" / "ExitEngine.mqh"]
        self.assertNotIn("CheckPartialTakeProfit(", source)
        self.assertNotIn("volumeToCloseOut", source)

    def test_partial_close_ambiguous_transport_outcomes_are_not_retried(self):
        execution = self.text[MQL_ROOT / "Include" / "AutopsyX" / "ExecutionEngine.mqh"]
        start = execution.find("ClosePartial(const string symbol")
        end = execution.find("//--- flip = close", start)
        self.assertGreaterEqual(start, 0, "ClosePartial compatibility guard not found")
        self.assertGreater(end, start, "ClosePartial guard end boundary not found")
        body = execution[start:end]
        self.assertIn("Partial exits are disabled; use the full-position campaign exit.", body)
        self.assertIn("outcomeUncertain=false;", body)
        self.assertIn("return(false);", body)
        self.assertNotIn("m_trade.PositionClosePartial(", execution)
        self.assertNotIn('"AXFDX|PARTIAL"', execution)


    def test_full_close_history_reconciles_all_exit_deal_volume(self):
        execution = self.text[MQL_ROOT / "Include" / "AutopsyX" / "ExecutionEngine.mqh"]
        self.assertNotIn("PositionClosePartial(", execution)
        self.assertNotIn('"AXFDX|PARTIAL"', execution)

        main = self.text[MQL_ROOT / "Experts" / "AutopsyX" / "AutopsyX_FlipDemon_Extreme.mq5"]
        start = main.find("bool AxFetchCloseFinancials(")
        end = main.find("\nstring AxBuildEntryReason", start)
        body = main[start:end]
        self.assertGreaterEqual(start, 0, "full-close financial history reconciler not found")
        self.assertGreater(end, start, "full-close financial history boundary not found")
        self.assertIn("double &closedVolumeOut", body)
        self.assertIn("HistoryDealGetDouble(dealTicket,DEAL_VOLUME)", body)
        self.assertIn("weightedCloseValue+=dealPrice*dealVolume", body)
        self.assertIn("PositionSelectByTicket(posTicket)", body)
        self.assertIn("MathAbs(actualClosed-closedVolume)>volumeTolerance", main)


    def test_pending_partial_and_external_close_detection_use_tracked_ticket(self):
        main = self.text[MQL_ROOT / "Experts" / "AutopsyX" / "AutopsyX_FlipDemon_Extreme.mq5"]
        retry_start = main.find("void AxRetryPendingPartialClose(")
        retry_end = main.find("\nbool AxSaveVirtualExitState", retry_start)
        retry = main[retry_start:retry_end]
        self.assertIn("PositionSelectByTicket(g_posState.ticket)", retry)
        self.assertNotIn("HasOpenPosition(_Symbol)", retry)
        self.assertIn("if(g_haveOpenPosition && !PositionSelectByTicket(g_posState.ticket))", main)
        self.assertIn("if(isExit && dealEntry!=DEAL_ENTRY_INOUT && !PositionSelectByTicket(g_posState.ticket))", main)


    def test_final_close_persists_deal_identity_and_checks_journal_boundary(self):
        main = self.text[MQL_ROOT / "Experts" / "AutopsyX" / "AutopsyX_FlipDemon_Extreme.mq5"]
        start = main.find("void AxFinalizeTrade(")
        end = main.find("\nbool AxCloseAndRecord", start)
        body = main[start:end]
        self.assertIn("rec.dealIdOut=lastDealTicket;", body)
        self.assertIn("rec.positionIdentifier=g_positionIdentifier;", body)
        self.assertIn("LastAccountedDealTicket(g_positionIdentifier)<lastDealTicket", body)
        self.assertIn("AxFinalizeTrade(closePrice,grossProfit,commission,swap,closeTime,reason,lastTicket);", main)

    def test_netting_reversal_deals_fail_closed_instead_of_being_miscounted(self):
        main = self.text[MQL_ROOT / "Experts" / "AutopsyX" / "AutopsyX_FlipDemon_Extreme.mq5"]
        start = main.find("bool AxFetchCloseFinancials(")
        end = main.find("\nstring AxBuildEntryReason", start)
        body = main[start:end]
        self.assertIn("entryType==DEAL_ENTRY_INOUT", body)
        self.assertIn("g_recoveryReady=false;", body)
        self.assertIn("g_accountRiskReconciliationPending=true;", body)
        self.assertIn("return(false);", body)
        tx_start = main.find("void OnTradeTransaction(")
        tx_end = main.find("\nvoid OnChartEvent", tx_start)
        tx = main[tx_start:tx_end]
        self.assertIn("dealEntry==DEAL_ENTRY_INOUT", tx)
        self.assertIn("dealEntry==DEAL_ENTRY_OUT || dealEntry==DEAL_ENTRY_OUT_BY ||", tx)

    def test_netting_reversal_quarantines_new_position_from_stale_campaign_management(self):
        main = self.text[MQL_ROOT / "Experts" / "AutopsyX" / "AutopsyX_FlipDemon_Extreme.mq5"]
        self.assertIn("g_nettingReversalQuarantined=true;", main)
        tx_start = main.find("void OnTradeTransaction(")
        tx_end = main.find("\\nvoid OnChartEvent", tx_start)
        tx = main[tx_start:tx_end]
        self.assertIn("dealEntry!=DEAL_ENTRY_INOUT && !PositionSelectByTicket(g_posState.ticket)", tx)
        tick_start = main.find("// A netting reversal preserves POSITION_IDENTIFIER")
        tick_end = main.find("//--- position may have closed externally", tick_start)
        quarantine = main[tick_start:tick_end]
        self.assertIn("if(g_nettingReversalQuarantined)", quarantine)
        self.assertIn("g_engineState=AX_ENGINE_PAUSED;", quarantine)
        self.assertIn("return;", quarantine)
        manage_start = main.find("//--- MANAGE / FLIP / EXIT ---")
        self.assertGreater(manage_start, tick_end)
        self.assertIn("g_nettingReversalQuarantined", main[:manage_start])

    def test_order_volume_has_no_ea_gross_or_directional_lot_ceiling(self):
        main = self.text[MQL_ROOT / "Experts" / "AutopsyX" / "AutopsyX_FlipDemon_Extreme.mq5"]
        risk = self.text[MQL_ROOT / "Include" / "AutopsyX" / "RiskEngine.mqh"]

        self.assertNotIn("InpMaxExposureLots", main)
        self.assertNotIn("InpMaxDirectionalExposureLots", main)
        self.assertNotIn("m_maxExposureLots", risk)
        self.assertNotIn("m_maxDirectionalExposureLots", risk)
        self.assertNotIn("Max exposure reached", risk)
        self.assertNotIn("Max directional exposure reached", risk)
        monetary = risk[risk.index("CalculateLotSizeFromMoney("):risk.index("DailyLossLimitBreached")]
        self.assertIn("double lots=md.NormalizeVolume(decision.rawLots);", monetary)
        self.assertIn("availableRiskMoney/decision.oneLotStopLossMoney", monetary)
        self.assertIn("LEGACY_PERCENT_SIZING_DISABLED_USE_MONETARY_ALLOWANCE", risk)
        self.assertNotIn("m_riskPercent", risk)

        preflight_start = main.find("bool AxBrokerSymbolOrderPreflight(")
        preflight_end = main.find("\n//====================================================================", preflight_start)
        self.assertGreaterEqual(preflight_start, 0)
        preflight = main[preflight_start:preflight_end]
        self.assertIn("SYMBOL_VOLUME_MIN", preflight)
        self.assertIn("SYMBOL_VOLUME_MAX", preflight)
        self.assertIn("SYMBOL_VOLUME_STEP", preflight)
        self.assertIn("SYMBOL_VOLUME_LIMIT", preflight)
        self.assertIn("AxBrokerSymbolOrderPreflight(campaign.symbol,campaign.dir,requestedLots", main)
        self.assertIn("AxBrokerSymbolOrderPreflight(campaign.symbol,campaign.dir,approvedLots", main)
        self.assertIn("OrderCalcMargin(orderType,campaign.symbol,approvedLots", main)
        self.assertIn("g_multiSymbolRiskRegistry.CalculateLotSizeFromMoney(", main)
        self.assertIn("bool symbolSizingReady=false;", main)
        self.assertIn("else if(!symbolSizingReady)", main)
        self.assertIn("g_accountRisk.EvaluateMonetaryWithReservations(", main)
        self.assertIn("approvedLots=MathMin(requestedLots,survivalAllowedLots);", main)

    def test_copybuffer_results_are_checked_for_exact_or_minimum_count(self):
        failures = []
        for path, source in self.text.items():
            if "CopyBuffer(" not in source:
                continue
            # Require the result to participate in a comparison, rather than merely
            # calling CopyBuffer and proceeding with potentially incomplete data.
            checked = re.search(
                r"CopyBuffer\s*\([^;]+\)\s*(?:!=|<|<=|>|>=)\s*[^;]+;",
                source, re.DOTALL
            )
            assigned_and_checked = re.search(
                r"(?:int|const\s+int)\s+\w+\s*=\s*CopyBuffer\s*\([^;]+\);"
                r"[\s\S]{0,240}?\b\w+\s*(?:!=|<|<=|>|>=)\s*[^;]+",
                source
            )
            if not checked and not assigned_and_checked:
                failures.append(str(path.relative_to(ROOT)))
        self.assertEqual(
            [], failures,
            "CopyBuffer return count is not visibly checked in: " + ", ".join(failures)
        )


    def test_fresh_entry_verifies_postfill_protection_repairs_or_emergency_closes(self):
        execution = self.text[MQL_ROOT / "Include" / "AutopsyX" / "ExecutionEngine.mqh"]
        open_start = execution.index("bool              OpenMarket(")
        open_end = execution.index("//--- add to an existing NETTING position", open_start)
        open_body = execution[open_start:open_end]
        self.assertLess(
            open_body.index("ConfirmMarketOrder"),
            open_body.index("EnsurePostFillProtection"),
        )
        self.assertIn("outcomeUncertain=true;", open_body)

        verify_start = execution.index("bool              EnsurePostFillProtection(")
        verify_end = execution.index("//--- confirm a fresh entry", verify_start)
        verify = execution[verify_start:verify_end]
        for token in (
            "PositionSelectByTicket(positionTicket)",
            "POSITION_IDENTIFIER",
            "POSITION_MAGIC",
            "PrepareProtectionPrices",
            "m_trade.PositionModify(positionTicket",
            "m_trade.PositionClose(positionTicket)",
            "HistorySelectByPosition((long)positionId)",
            "DEAL_ENTRY_OUT",
            "closedVolume+volumeTolerance>=volumeBeforeClose",
            "outcomeUncertain=true;",
        ):
            self.assertIn(token, verify)
        self.assertIn("POST_FILL_PROTECTION_UNVERIFIED", verify)

        add_start = execution.index("bool              AddToNettingPosition(")
        add_end = execution.index("//--- close one exact broker position", add_start)
        add_body = execution[add_start:add_end]
        self.assertLess(
            add_body.index("fillMatchesPosition"),
            add_body.index("EnsurePostFillProtection"),
        )
        self.assertIn("EnsurePostFillProtection(symbol,dir,afterTicket,beforeSl,beforeTp", add_body)


    def test_trade_autopsy_checks_array_resize_results_and_fails_closed(self):
        path = MQL_ROOT / "Include" / "AutopsyX" / "TradeAutopsy.mqh"
        source = self.text[path]
        bare_calls = re.findall(r"^\s*ArrayResize\s*\([^;]*\);\s*$", source, re.MULTILINE)
        self.assertEqual([], bare_calls, "TradeAutopsy contains unchecked standalone ArrayResize calls")
        self.assertIn("if(ArrayResize(m_records,m_count+1,256)!=m_count+1)", source)
        self.assertIn("m_persistenceHealthy=false;", source)
        self.assertIn("if(!AddRiskHistory(", source)
        self.assertIn("if(ArrayResize(out,found+1)!=found+1) return(-1);", source)

    def test_distributed_risk_request_buffer_resize_is_checked(self):
        path = MQL_ROOT / "Include" / "AutopsyX" / "DistributedRiskCoordinator.mqh"
        source = self.text[path]
        self.assertNotRegex(
            source,
            r"^\s*ArrayResize\s*\([^;]*\);\s*$",
            "DistributedRiskCoordinator contains an unchecked standalone ArrayResize call",
        )
        self.assertIn("if(ArrayResize(requestData,byteCount-1)!=byteCount-1)", source)
        self.assertIn("DISTRIBUTED_RISK_REQUEST_BUFFER_ALLOCATION_FAILED", source)


class D1InstitutionalDirectionTests(unittest.TestCase):
    """Static contract checks for the closed-bar D1 institutional layer."""

    @classmethod
    def setUpClass(cls):
        cls.d1_path = MQL_ROOT / "Include" / "AutopsyX" / "D1InstitutionalLevels.mqh"
        cls.ea_path = MQL_ROOT / "Experts" / "AutopsyX" / "AutopsyX_FlipDemon_Extreme.mq5"
        cls.d1 = cls.d1_path.read_text(encoding="utf-8-sig")
        cls.ea = cls.ea_path.read_text(encoding="utf-8-sig")

    def test_d1_structure_uses_completed_bars_only(self):
        self.assertIn("CopyRates(m_symbol,PERIOD_D1,1,m_lookback,rates)", self.d1)
        self.assertIn("iTime(m_symbol,PERIOD_D1,1)", self.d1)
        self.assertIn("m_structure.Update();", self.d1)
        self.assertIn("LastEventTime()==rates[0].time", self.d1)

    def test_forming_day_price_is_context_not_structural_bias_evidence(self):
        refresh = self.d1.index("void RefreshCurrentDayContext(void)")
        evaluate = self.d1.index("void EvaluateClosedDay(")
        update = self.d1.index("bool Update(const bool force=false)")
        self.assertLess(refresh, evaluate)
        self.assertIn("RefreshCurrentDayContext();", self.d1[update:])
        evidence_start = self.d1.index("m_state.bullishEvidence=0;", evaluate)
        evidence_end = self.d1.index("// A sweep by itself never flips D1.", evidence_start)
        evidence = self.d1[evidence_start:evidence_end]
        self.assertNotIn("currentDayOpen", evidence)
        self.assertNotIn("currentPrice", evidence)

    def test_daily_liquidity_and_imbalance_levels_are_calculated(self):
        for token in (
            "previousDayHigh=rates[0].high",
            "previousDayLow=rates[0].low",
            "buySideSweep=(rates[0].high>rates[1].high",
            "sellSideSweep=(rates[0].low<rates[1].low",
            "equalHighLevel=",
            "equalLowLevel=",
            "bullishFvgLow=",
            "bearishFvgLow=",
            "dealingRangeMid=",
        ):
            self.assertIn(token, self.d1)

    def test_sweep_alone_cannot_confirm_a_d1_reversal(self):
        self.assertIn("!bearishMss && m_state.structureTrend!=AX_STRUCT_TREND_BEARISH", self.d1)
        self.assertIn("!bullishMss && m_state.structureTrend!=AX_STRUCT_TREND_BULLISH", self.d1)
        self.assertIn("AX_D1_REVERSAL_PENDING", self.d1)

    def test_w1_and_d1_are_non_bypassable_entry_authorities(self):
        start = self.ea.index("bool AxHtfConfluenceOk(const ENUM_AX_DIR dir)")
        end = self.ea.index("//--- blends order flow", start)
        gate = self.ea[start:end]
        self.assertIn("g_w1Institutional.AllowsDirection(dir)", gate)
        self.assertIn("g_d1Institutional.AllowsDirection(dir)", gate)
        self.assertLess(gate.index("g_d1Institutional.AllowsDirection(dir)"),
                        gate.index("if(!InpRequireHtfConfluence)"))

    def test_pyramid_adds_obey_both_weekly_and_daily_authority(self):
        start = self.ea.index("bool AxAttemptPyramidNettingAdd(")
        end = self.ea.index("//--- self-tuning:", start)
        gate = self.ea[start:end]
        self.assertIn("g_multiSymbolPortfolio.GetSnapshot(campaign.symbol,campaignSnapshot)", gate)
        self.assertIn("campaignSnapshot.directionReady", gate)
        self.assertIn("campaignSnapshot.signalReady", gate)
        self.assertIn("campaignSnapshot.trendAllowsBuy", gate)
        self.assertIn("campaignSnapshot.trendAllowsSell", gate)
        self.assertIn("campaignSnapshot.allowsBuy", gate)
        self.assertIn("campaignSnapshot.allowsSell", gate)
        self.assertIn("g_multiSymbolPortfolio.GetSnapshot(campaign.symbol,", gate)
        self.assertIn("lockedTrendAllows", gate)
        self.assertIn("lockedSignalAllows", gate)

    def test_daily_swing_is_available_for_valid_side_structural_stops(self):
        self.assertIn("NearestValidSwingLevel", self.d1)
        self.assertIn("g_d1Institutional.NearestValidSwingLevel(wantHighLevel,intendedPrice)", self.ea)
        self.assertIn("bool correctSide", self.ea)

class LiquidityUpdateTickScopeTests(unittest.TestCase):
    """Keep validated quote-history writes inside the liquidity tick method."""

    @classmethod
    def setUpClass(cls):
        cls.source = (
            MQL_ROOT / "Include" / "AutopsyX" / "Liquidity.mqh"
        ).read_text(encoding="utf-8-sig")

    def test_previous_quote_state_is_updated_inside_update_tick(self):
        start = self.source.index("void              UpdateTick(")
        end = self.source.index("void              ClassifyClosedBar(", start)
        body = self.source[start:end]
        method_close = body.rfind("}")
        self.assertGreaterEqual(method_close, 0)
        for token in (
            "m_previousBid=bid;",
            "m_previousAsk=ask;",
            "m_hasPreviousQuote=true;",
        ):
            self.assertIn(token, body)
            self.assertLess(
                body.index(token),
                method_close,
                f"{token} must remain inside UpdateTick, not at class scope",
            )

class ExecutionSingleShotHygieneTests(unittest.TestCase):
    """Execution requests must never block the EA thread for retry delays."""

    @classmethod
    def setUpClass(cls):
        cls.execution = (
            MQL_ROOT / "Include" / "AutopsyX" / "ExecutionEngine.mqh"
        ).read_text(encoding="utf-8-sig")
        cls.ea = (
            MQL_ROOT / "Experts" / "AutopsyX" / "AutopsyX_FlipDemon_Extreme.mq5"
        ).read_text(encoding="utf-8-sig")

    def test_execution_engine_has_no_blocking_sleep_or_retry_loop(self):
        self.assertNotRegex(self.execution, r"\bSleep\s*\(")
        self.assertNotIn("m_retryDelayMs", self.execution)
        self.assertNotIn("m_maxRetries", self.execution)
        methods = (
            ("bool              OpenMarket(", "//--- add to an existing NETTING position"),
            ("bool              ClosePartial(", "//--- flip = close, confirm flat"),
            ("bool              CancelPendingOrder(", "CTrade*"),
        )
        for start_token, end_token in methods:
            start = self.execution.find(start_token)
            self.assertGreaterEqual(start, 0, f"Missing method: {start_token}")
            end = self.execution.find(end_token, start + len(start_token))
            self.assertGreater(end, start, f"Missing end boundary: {end_token}")
            body = self.execution[start:end]
            self.assertNotRegex(body, r"for\s*\(\s*int\s+attempt")
            self.assertNotRegex(body, r"\bSleep\s*\(")

    def test_legacy_retry_input_is_explicitly_non_operational(self):
        self.assertIn(
            "InpMaxExecRetries          = 2;        // Legacy compatibility; in-call retries disabled",
            self.ea,
        )
        self.assertIn(
            "requests are single-shot and re-evaluated only on a later fresh tick",
            self.execution,
        )
        self.assertIn("definitive rejection, re-evaluate only on a later fresh tick", self.execution)


class ExecutionRequestJournalHygieneTests(unittest.TestCase):
    """Durable request state must be fail-closed before async transport is enabled."""

    @classmethod
    def setUpClass(cls):
        cls.journal = (
            MQL_ROOT / "Include" / "AutopsyX" / "ExecutionRequestJournal.mqh"
        ).read_text(encoding="utf-8-sig")

    def test_request_journal_has_bounded_persistent_identity_and_recovery(self):
        for token in (
            "AX_EXECUTION_REQUEST_CAPACITY 2048",
            "AX_EXECUTION_REQUEST_FIELD_COUNT 12",
            "terminalRequestId",
            "FindTerminalRequestIndex(record.terminalRequestId)>=0",
            "requestId",
            "decisionId",
            "positionIdentifier",
            "m_nextRequestId",
            "FindIndex(record.requestId)>=0",
            "m_nextRequestId=record.requestId+1",
            "m_persistOk=false;",
            "return(false);",
        ):
            self.assertIn(token, self.journal)

    def test_snapshot_write_flushes_verifies_and_replaces_without_truncating_active_file(self):
        start = self.journal.index("bool RewriteFile(void)")
        end = self.journal.index("\npublic:", start)
        body = self.journal[start:end]
        for token in (
            'm_fileName+".tmp"',
            "FileFlush(handle);",
            "FileSize(handle)",
            "actualBytes!=expectedBytes",
            "FileMove(tempName,0,m_fileName,FILE_REWRITE)",
            "m_persistOk=false;",
        ):
            self.assertIn(token, body)

    def test_request_state_machine_blocks_duplicate_identity_and_regression(self):
        for token in (
            "AllowedTransition(",
            "if(IsTerminal(from)) return(false);",
            "if(to==AX_EXEC_STATE_SUBMITTED) return(false);",
            "from==AX_EXEC_STATE_UNCERTAIN",
            "orderTicket!=previous.orderTicket",
            "dealTicket!=previous.dealTicket",
            "positionIdentifier!=previous.positionIdentifier",
            "terminalRequestId!=previous.terminalRequestId",
            "terminalOwner>=0 && terminalOwner!=index",
            "confirmedVolume+0.0000001<previous.confirmedVolume",
        ):
            self.assertIn(token, self.journal)

    def test_journal_must_be_persisting_before_a_request_can_be_registered(self):
        start = self.journal.index("BeginRequest(")
        end = self.journal.index("UpdateRequest(", start)
        body = self.journal[start:end]
        self.assertIn("if(!m_persistOk", body)
        self.assertIn("if(!RewriteFile())", body)
        self.assertIn("requestIdOut=record.requestId;", body)
        self.assertLess(body.index("if(!RewriteFile())"),
                        body.index("requestIdOut=record.requestId;"))


class AdaptiveVolatilityClusterHygieneTests(unittest.TestCase):
    """K-means volatility classification must be deterministic and fail closed."""

    @classmethod
    def setUpClass(cls):
        cls.volatility = (
            MQL_ROOT / "Include" / "AutopsyX" / "VolatilityEngine.mqh"
        ).read_text(encoding="utf-8-sig")
        cls.classifier = (
            MQL_ROOT / "Include" / "AutopsyX" / "RegimeClassifierEngine.mqh"
        ).read_text(encoding="utf-8-sig")

    def test_cluster_uses_bounded_closed_bar_atr_samples_and_deterministic_seeds(self):
        for token in (
            "AX_VOL_MAX_CLUSTER_SAMPLES 512",
            "ClassifyAdaptiveCluster(const double &atrBuf[])",
            "if(!ArraySort(sorted))",
            "if(ArrayResize(sorted,sampleCount)!=sampleCount)",
            "centroids[0]=sorted[0]",
            "centroids[1]=sorted[sampleCount/2]",
            "centroids[2]=sorted[sampleCount-1]",
            "for(int iteration=0;iteration<12;iteration++)",
            "if(counts[k]<=0)",
            "ResetAdaptiveCluster();",
        ):
            self.assertIn(token, self.volatility)

    def test_adaptive_multiplier_is_ordered_validated_and_observational(self):
        self.assertIn("ConfigureAdaptiveMultipliers(", self.volatility)
        self.assertIn("lowVolatility>mediumVolatility", self.volatility)
        self.assertIn("mediumVolatility>highVolatility", self.volatility)
        self.assertIn("AdaptiveMultiplier(void) const", self.volatility)
        self.assertIn("m_adaptiveMultiplier=0.0;", self.volatility)
        self.assertIn("ATR K-means volatility cluster=", self.classifier)
        self.assertIn("ATR K-means volatility cluster unavailable", self.classifier)
        self.assertNotIn("CTrade", self.volatility)

    def test_cluster_failure_does_not_replace_existing_volatility_state(self):
        self.assertIn("Classify();\n      ClassifyAdaptiveCluster(atrBuf);", self.volatility)
        self.assertIn("if(!m_clusterValid)\n         ResetAdaptiveCluster();", self.volatility)
        self.assertIn("return(m_clusterValid?m_adaptiveMultiplier:0.0);", self.volatility)


    def test_adaptive_supertrend_uses_closed_bars_and_bounded_history(self):
        for token in (
            "CalculateAdaptiveSuperTrend(void)",
            "CopyRates(m_symbol,m_tf,1,lookback,rates)!=lookback",
            "CopyBuffer(m_atrHandle,0,1,lookback,atr)!=lookback",
            "const int lookback=(int)MathMax(50,m_percentileLookback);",
            "m_clusterValid?m_adaptiveMultiplier:m_mediumMultiplier",
            "m_superTrendBarTime=rates[0].time;",
            "m_superTrendAdaptive=m_clusterValid;",
            "ResetSuperTrend();",
        ):
            self.assertIn(token, self.volatility)

    def test_supertrend_is_observational_and_exported_with_availability_guards(self):
        for token in (
            "SuperTrendAvailable(void) const",
            "SuperTrendUsesAdaptiveMultiplier(void) const",
            "SuperTrendDirection(void) const",
            "SuperTrendValue(void) const",
            "SuperTrendBarTime(void) const",
        ):
            self.assertIn(token, self.volatility)
        self.assertNotIn("CTrade", self.volatility)
        self.assertIn("Closed-bar SuperTrend=", self.classifier)
        self.assertIn("Closed-bar SuperTrend unavailable", self.classifier)


    def test_volatility_engine_reinitialization_releases_and_resets_state(self):
        init_start = self.volatility.index("bool              Init(")
        init_end = self.volatility.index("void              Deinit(", init_start)
        init = self.volatility[init_start:init_end]
        self.assertIn("if(m_atrHandle!=INVALID_HANDLE)", init)
        self.assertIn("IndicatorRelease(m_atrHandle);", init)
        self.assertIn("m_atrHandle=INVALID_HANDLE;", init)
        self.assertIn("ResetAdaptiveCluster();", init)
        self.assertIn("ResetSuperTrend();", init)
        self.assertIn("if(StringLen(symbol)<=0 || atrPeriod<1)", init)
        self.assertIn("if(m_atrHandle==INVALID_HANDLE)", init)

    def test_invalid_adaptive_multiplier_configuration_clears_stale_observation(self):
        start = self.volatility.index("void ConfigureAdaptiveMultipliers(")
        end = self.volatility.index("void              Classify(void)", start)
        body = self.volatility[start:end]
        self.assertIn("ResetAdaptiveCluster();", body)
        self.assertIn("ResetSuperTrend();", body)


    @staticmethod
    def _reference_supertrend(rates, atr, multiplier):
        """Independent deterministic reference for the MQL5 band recurrence."""
        if len(rates) != len(atr) or not rates:
            raise ValueError("rates and ATR must have matching non-empty samples")
        final_upper = final_lower = 0.0
        trend = 1
        seeded = False
        for index in range(len(rates) - 1, -1, -1):
            high, low, close = rates[index]
            if high < low or atr[index] <= 0 or multiplier <= 0:
                raise ValueError("invalid market sample")
            midpoint = (high + low) * 0.5
            basic_upper = midpoint + multiplier * atr[index]
            basic_lower = midpoint - multiplier * atr[index]
            if not seeded:
                final_upper = basic_upper
                final_lower = basic_lower
                trend = 1 if close >= midpoint else -1
                seeded = True
                continue
            previous_close = rates[index + 1][2]
            previous_upper = final_upper
            previous_lower = final_lower
            final_upper = (
                basic_upper
                if basic_upper < previous_upper or previous_close > previous_upper
                else previous_upper
            )
            final_lower = (
                basic_lower
                if basic_lower > previous_lower or previous_close < previous_lower
                else previous_lower
            )
            if trend > 0:
                trend = -1 if close < final_lower else 1
            else:
                trend = 1 if close > final_upper else -1
        return trend, final_upper, final_lower

    def test_supertrend_reference_fixture_covers_direction_reversal_and_bands(self):
        rates = [
            (101.0, 99.0, 100.0),
            (102.0, 100.0, 101.0),
            (103.0, 101.0, 102.0),
            (102.0, 99.0, 99.5),
            (100.0, 97.0, 97.5),
            (98.0, 95.0, 95.5),
        ]
        trend, upper, lower = self._reference_supertrend(rates, [1.0] * 6, 2.0)
        self.assertEqual(trend, 1)
        self.assertAlmostEqual(upper, 102.0, places=8)
        self.assertAlmostEqual(lower, 100.0, places=8)
        self.assertIn("finalUpper=(basicUpper<previousUpper || previousClose>previousUpper)?", self.volatility)
        self.assertIn("finalLower=(basicLower>previousLower || previousClose<previousLower)?", self.volatility)
        self.assertIn("trend=(rates[i].close<finalLower)?-1:1;", self.volatility)
        self.assertIn("trend=(rates[i].close>finalUpper)?1:-1;", self.volatility)

    def test_supertrend_reference_rejects_invalid_market_samples(self):
        with self.assertRaises(ValueError):
            self._reference_supertrend([(99.0, 101.0, 100.0)], [1.0], 2.0)
        with self.assertRaises(ValueError):
            self._reference_supertrend([(101.0, 99.0, 100.0)], [0.0], 2.0)


    def test_regime_classifier_fuses_fresh_supertrend_as_observation_only(self):
        start = self.classifier.index("bool hasClearLocalDirection")
        end = self.classifier.index("int currentDirSign", start)
        agreement = self.classifier[start:end]
        self.assertIn("vol.SuperTrendBarTime()==lastClosedBarTime", agreement)
        self.assertIn("localDirection==vol.SuperTrendDirection()", agreement)
        self.assertIn("Trend agreement:", agreement)
        self.assertIn("Trend conflict:", agreement)
        self.assertIn("stale trend evidence excluded from agreement", agreement)
        self.assertNotIn("CTrade", agreement)
        self.assertNotIn("OrderSend(", agreement)
        self.assertNotIn("PositionOpen(", agreement)


    def test_market_snapshot_exports_timestamped_regime_and_supertrend_evidence(self):
        recorder_path = ROOT / "MQL5/Include/AutopsyX/MarketSnapshotRecorder.mqh"
        recorder = recorder_path.read_text()
        for token in (
            "regime_classification_available",
            "regime_classification_time",
            "regime_class",
            "regime_confidence",
            "supertrend_available",
            "supertrend_direction",
            "supertrend_value",
            "supertrend_multiplier",
            "supertrend_bar_time",
            '"TICK",2,row.sequence',
        ):
            self.assertIn(token, recorder)
        ea = (MQL_ROOT / "Experts" / "AutopsyX" / "AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8-sig")
        self.assertIn("g_regimeClassification.timestamp", ea)
        self.assertIn("g_volatility.SuperTrendBarTime()", ea)
        self.assertIn("g_marketSnapshotRecorder.Record(", ea)
        self.assertIn("g_marketSnapshotRecorder.UpdateLastDecision(", ea)


class HedgingCampaignLifecycleHygieneTests(unittest.TestCase):
    """Static contracts for ticket-by-ticket multi-position campaign integrity."""

    @classmethod
    def setUpClass(cls):
        cls.lifecycle = (
            MQL_ROOT / "Include" / "AutopsyX" / "HedgingCampaignLifecycle.mqh"
        ).read_text(encoding="utf-8-sig")
        cls.ea = (
            MQL_ROOT / "Experts" / "AutopsyX" / "AutopsyX_FlipDemon_Extreme.mq5"
        ).read_text(encoding="utf-8-sig")

    def test_campaign_audit_requires_complete_broker_and_durable_registries(self):
        for token in (
            "positions.IsComplete()",
            "virtualExits.IsPersisting()",
            "campaigns.IsPersisting()",
            'snapshot.failureReason="INCOMPLETE_BROKER_OR_DURABLE_STATE";',
        ):
            self.assertIn(token, self.lifecycle)

    def test_every_live_leg_must_match_its_own_virtual_exit_and_campaign_identity(self):
        for token in (
            "virtualExits.Find(live.positionIdentifier,exitRecord)",
            "exitRecord.positionIdentifier!=live.positionIdentifier",
            "exitRecord.ticket!=live.ticket",
            "exitRecord.symbol!=live.symbol",
            "exitRecord.dir!=live.direction",
            "campaigns.Find(live.positionIdentifier,campaign)",
            "campaign.positionIdentifier!=live.positionIdentifier",
            "campaign.ticket!=live.ticket",
            "campaign.symbol!=live.symbol",
            "campaign.dir!=live.direction",
            "campaign.lastTierDealTicket==0",
        ):
            self.assertIn(token, self.lifecycle)

    def test_mixed_direction_unprotected_or_action_locked_campaigns_fail_closed(self):
        for token in (
            'snapshot.failureReason="MIXED_DIRECTION_CAMPAIGN";',
            "if(exitRecord.actionLocked)",
            'snapshot.failureReason="TICKET_HAS_UNRESOLVED_EXIT_ACTION";',
            "if(!snapshot.allProtected)",
            'snapshot.failureReason="ONE_OR_MORE_LEGS_LACK_VALID_BROKER_STOP";',
        ):
            self.assertIn(token, self.lifecycle)

    def test_main_tick_runs_campaign_audit_after_broker_and_registry_reconciliation(self):
        refresh = self.ea.index("if(!g_hedgingPositionManager.RefreshAll(InpMagicNumber))",
                                self.ea.index("// Refresh broker tickets each valid tick."))
        virtual_reconcile = self.ea.index("if(!AxReconcileVirtualExitTickets(false))", refresh)
        pyramid_reconcile = self.ea.index("if(!AxReconcilePyramidCampaignTickets(false))", virtual_reconcile)
        audit = self.ea.index("g_hedgingCampaignLifecycle.Evaluate(", pyramid_reconcile)
        self.assertLess(refresh, virtual_reconcile)
        self.assertLess(virtual_reconcile, pyramid_reconcile)
        self.assertLess(pyramid_reconcile, audit)

    def test_campaign_audit_failure_pauses_engine_and_blocks_new_execution(self):
        start = self.ea.index("if(!g_hedgingCampaignLifecycle.Evaluate(")
        end = self.ea.index("if(portfolioPositionLifecycleRequired)", start)
        failure_path = self.ea[start:end]
        for token in (
            "g_hedgingLifecycleLock=true;",
            "g_pyramidReady=false;",
            "g_engineState=AX_ENGINE_PAUSED;",
            "all new execution remains blocked.",
        ):
            self.assertIn(token, failure_path)


    def test_campaign_lifecycle_accepts_portfolio_registry_adapters(self):
        for token in (
            "const CMultiSymbolPositionStateRegistry &positionStates",
            "const CMultiSymbolVirtualExitRegistry &virtualExits",
            "const CMultiSymbolPyramidCampaignRegistry &campaigns",
        ):
            self.assertIn(token, self.lifecycle)
        self.assertNotIn("const CPositionStateRegistry &positionStates", self.lifecycle)
        self.assertNotIn("const CVirtualExitRegistry &virtualExits", self.lifecycle)
        self.assertNotIn("const CPyramidCampaignRegistry &campaigns", self.lifecycle)


if __name__ == "__main__":
    unittest.main()
