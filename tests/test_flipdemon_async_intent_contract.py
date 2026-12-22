from pathlib import Path
import re
import unittest


ROOT = Path(__file__).resolve().parents[1]
JOURNAL = ROOT / "MQL5" / "Include" / "AutopsyX" / "CampaignIntentJournal.mqh"
REGISTRY = ROOT / "MQL5" / "Include" / "AutopsyX" / "MultiSymbolCampaignIntentRegistry.mqh"
EA = ROOT / "MQL5" / "Experts" / "AutopsyX" / "AutopsyX_FlipDemon_Extreme.mq5"


class AsyncIntentFoundationTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.journal = JOURNAL.read_text(encoding="utf-8")
        cls.registry = REGISTRY.read_text(encoding="utf-8")
        cls.ea = EA.read_text(encoding="utf-8")

    def test_reservation_id_used_by_journal_is_declared_in_intent_record(self):
        record = self.journal.split("struct SAxCampaignIntent", 1)[1].split("};", 1)[0]
        self.assertIn("string   reservationId;", record)
        self.assertIn("item.reservationId", self.journal)
        self.assertIn('"RESERVE"', self.journal)

    def test_prepared_intent_is_durable_before_broker_submission(self):
        create = self.ea.find("g_multiSymbolCampaignIntentRegistry.CreateIntent(")
        submit = self.ea.find("g_exec.OpenMarket(")
        self.assertGreaterEqual(create, 0)
        self.assertGreaterEqual(submit, 0)
        self.assertLess(create, submit)

    def test_request_id_is_durable_and_recoverable(self):
        self.assertIn("#define AX_CAMPAIGN_INTENT_SCHEMA 6", self.journal)
        self.assertIn("(recordSchema>=2)?(uint)StringToInteger(f[18]):0", self.journal)
        self.assertIn("recordSchema==3 && fieldCount!=23", self.journal)
        self.assertIn("recordSchema==4 && fieldCount!=26", self.journal)
        self.assertIn("recordSchema==5 && fieldCount!=31", self.journal)
        self.assertIn("recordSchema==6 && fieldCount!=32", self.journal)
        self.assertIn("uint     requestId;", self.journal)
        self.assertIn('WriteEvent(item,"REQUEST")', self.journal)
        self.assertIn("FindByRequestId(const uint requestId", self.journal)
        self.assertIn("item.requestId", self.journal)

    def test_schema_one_journals_remain_readable(self):
        self.assertIn("fileHeader!=Header(1)", self.journal)
        self.assertIn("fileHeader!=Header(2)", self.journal)
        self.assertIn("recordSchema==2 && fieldCount!=21", self.journal)
        self.assertIn("recordSchema<1", self.journal)
        self.assertIn("recordSchema==1 && fieldCount!=19 && fieldCount!=20", self.journal)
        self.assertIn("(fieldCount==20)?f[18]:f[17]", self.journal)

    def test_partial_fill_waits_for_terminal_residual_order_before_handover(self):
        journal = (ROOT / "MQL5" / "Include" / "AutopsyX" / "CampaignIntentJournal.mqh").read_text(encoding="utf-8")
        active_check = journal.index("bool brokerOrderStillActive=OrderSelect(matchedTicket)")
        terminal_check = journal.index("bool brokerOrderTerminal=", active_check)
        handover_check = journal.index("bool exactOpeningFill=", terminal_check)
        self.assertLess(active_check, terminal_check)
        self.assertLess(terminal_check, handover_check)
        self.assertIn("matchedState==ORDER_STATE_FILLED", journal[terminal_check:handover_check])
        self.assertIn("matchedState==ORDER_STATE_CANCELED", journal[terminal_check:handover_check])
        self.assertIn("if(brokerOrderStillActive || !brokerOrderTerminal)", journal[terminal_check:handover_check])
        self.assertIn("ambiguousCount++;", journal[terminal_check:handover_check])

    def test_recovery_counts_active_orders_alongside_history_candidates(self):
        recovery = self.journal.split("bool ReconcilePreparedOrders(", 1)[1].split("bool CreateIntent(", 1)[0]
        history_scan = recovery.index("for(int n=0;n<HistoryOrdersTotal();n++)")
        active_scan = recovery.index("for(int n=0;n<OrdersTotal();n++)")
        candidate_gate = recovery.index("if(tokenMatches!=1 || matchedTicket==0 || metadataMismatch)")
        self.assertLess(history_scan, active_scan)
        self.assertLess(active_scan, candidate_gate)
        active_block = recovery[active_scan:candidate_gate]
        self.assertIn("OrderGetTicket(n)", active_block)
        self.assertIn("OrderGetString(ORDER_COMMENT)", active_block)
        self.assertIn("tokenMatches++;", active_block)
        self.assertIn("if(brokerOrderStillActive || !brokerOrderTerminal)", recovery)

    def test_duplicate_definitive_rejection_callback_is_idempotent(self):
        lookup = self.journal.split("bool FindByRequestId(const uint requestId", 1)[1].split("bool BindOrder(", 1)[0]
        self.assertIn('item.status=="REJECTED"', lookup)
        callback = self.ea.split("void OnTradeTransaction(", 1)[1]
        self.assertIn("DUPLICATE ASYNC REJECTION CALLBACK IGNORED", callback)
        self.assertIn("requestIntent.requestRetcode==result.retcode", callback)
        self.assertIn("requestIntent.requestOrderTicket==result.order", callback)

    def test_broker_response_code_and_order_ticket_are_persisted(self):
        self.assertIn("uint     requestRetcode;", self.journal)
        self.assertIn("ulong    requestOrderTicket;", self.journal)
        self.assertIn('WriteEvent(item,"ACK")', self.journal)
        self.assertIn("AttachRequestResponse(const string intentId", self.journal)
        self.assertIn("item.requestOrderTicket", self.journal)
        self.assertIn("item.requestRetcode", self.journal)

    def test_portfolio_registry_exposes_request_correlation(self):
        self.assertIn("AttachRequestId(const string symbol", self.registry)
        self.assertIn("FindByRequestId(const uint requestId", self.registry)
        self.assertIn("m_journals[i].FindByRequestId(requestId,candidate)", self.registry)

    def test_schema_four_intent_logs_remain_readable_after_benchmark_upgrade(self):
        self.assertIn("fileHeader!=Header(4)", self.journal)
        self.assertIn("recordSchema==4 && fieldCount!=26", self.journal)
        self.assertIn('(recordSchema>=5)?StringToDouble(f[25]):0.0', self.journal)
        self.assertIn('(recordSchema>=5)?StringToInteger(f[28]):0', self.journal)

    def test_pre_send_benchmark_is_durable_in_the_intent_record(self):
        record = self.journal.split("struct SAxCampaignIntent", 1)[1].split("};", 1)[0]
        for field in ("benchmarkBid", "benchmarkAsk", "benchmarkPoint",
                      "benchmarkTimeMsc", "benchmarkExecutablePrice"):
            self.assertIn(field, record)
        self.assertIn('WriteEvent(item,"BENCHMARK")', self.journal)
        self.assertIn('eventType=="BENCHMARK"', self.journal)
        self.assertIn("AttachExecutionBenchmark(const string symbol", self.registry)

    def test_async_dispatch_persists_executable_side_quote_before_order_send(self):
        engine = (ROOT / "MQL5" / "Include" / "AutopsyX" / "ExecutionEngine.mqh").read_text(encoding="utf-8")
        benchmark = engine.index("intentRegistry.AttachExecutionBenchmark(")
        send = engine.index("OrderSendAsync(request,result)")
        self.assertLess(benchmark, send)
        self.assertIn('request.price=(dir==AX_DIR_BUY)?quote.ask:quote.bid;', engine)
        self.assertIn("quote.time_msc<=0", engine)
        self.assertIn("ASYNC_EXECUTION_BENCHMARK_NOT_DURABLE; ORDER_NOT_SENT", engine)
        self.assertIn("quote.time_msc,request.price))", engine[benchmark:send])

    def test_schema_six_serializer_has_one_format_slot_per_persisted_field(self):
        match = re.search(r'string payload=StringFormat\("([^"]+)"', self.journal)
        self.assertIsNotNone(match)
        specifiers = re.findall(r'%I64[du]|%[dus]', match.group(1))
        self.assertEqual(len(specifiers), 30)
        self.assertIn("item.benchmarkTimeMsc", self.journal)
        self.assertIn("item.requestResponseRecorded", self.journal)

    def test_benchmark_is_single_assignment_and_side_correct(self):
        self.assertIn('double expectedExecutable=(item.direction=="BUY")?ask:bid;', self.journal)
        self.assertIn("MathAbs(executablePrice-expectedExecutable)>point*0.5", self.journal)
        self.assertIn("old.benchmarkTimeMsc!=0", self.journal)
        self.assertIn("item.benchmarkTimeMsc<=0", self.journal)
        self.assertIn("item.benchmarkPoint*0.5", self.journal)

    def test_async_adapter_is_explicit_and_does_not_change_legacy_sync_mode(self):
        engine = (ROOT / "MQL5" / "Include" / "AutopsyX" / "ExecutionEngine.mqh").read_text(encoding="utf-8")
        self.assertIn("m_trade.SetAsyncMode(false);", engine)
        self.assertIn("bool              SubmitMarketAsync(", engine)
        self.assertIn("OrderSendAsync(request,result)", engine)
        self.assertIn("intentRegistry.AttachRequestId(symbol,intentId,result.request_id)", engine)
        self.assertIn("request queued for broker processing", engine)

    def test_deal_fill_ledger_persists_original_benchmark_and_directional_slippage(self):
        journal = (ROOT / "MQL5" / "Include" / "AutopsyX" / "CampaignDealFillJournal.mqh").read_text(encoding="utf-8")
        for field in ("benchmarkBid", "benchmarkAsk", "benchmarkPoint",
                      "benchmarkTimeMsc", "benchmarkExecutablePrice",
                      "adverseSlippagePoints", "favorableSlippagePoints"):
            self.assertIn(field, journal)
        self.assertIn('StringFormat("AXDF|2|', journal)
        self.assertIn('(fill.price-fill.benchmarkAsk)/fill.benchmarkPoint', self.ea)
        self.assertIn('(fill.benchmarkBid-fill.price)/fill.benchmarkPoint', self.ea)
        self.assertIn('f[1]=="1" && fieldCount!=13', journal)
        self.assertIn("fileHeader!=Header() && fileHeader!=LegacyHeader()", journal)
        self.assertIn("if(old.benchmarkTimeMsc==0) return(true);", journal)
        self.assertIn("MathAbs(fill.benchmarkExecutablePrice-expectedExecutable)", journal)
        self.assertIn("MathAbs(fill.adverseSlippagePoints-MathMax(0.0,signedSlippage))", journal)
        self.assertIn("double signedSlippage=0.0;", journal)
        self.assertIn("MathAbs(fill.benchmarkExecutablePrice-expectedExecutable)>fill.benchmarkPoint*0.5", journal)
        self.assertEqual(len(re.findall(r'%I64[du]|%[dus]', re.search(r'string payload=StringFormat\("([^"]+)"', journal).group(1))), 17)
        self.assertIn('f[1]=="2" && fieldCount!=20', journal)

    def test_all_confirmed_fill_paths_copy_benchmark_from_correlated_intent(self):
        self.assertEqual(self.ea.count("fill.benchmarkExecutablePrice="), 3)
        self.assertEqual(self.ea.count("fill.adverseSlippagePoints=0.0;"), 3)

    def test_distributed_risk_recovery_fill_carries_original_intent_benchmark(self):
        recovery_marker = self.ea.index(
            'error="DISTRIBUTED_RISK_EXACT_DEAL_JOURNAL_WRITE_OR_CONFLICT"')
        recovery_start = self.ea.rfind("// Resolve one persisted distributed reservation", 0, recovery_marker)
        self.assertGreaterEqual(recovery_start, 0)
        recovery = self.ea[recovery_start:]
        record_at = recovery.index("g_campaignDealFillJournal.Record(fill)")
        self.assertIn("fill.benchmarkBid=intent.benchmarkBid;", recovery[:record_at])
        self.assertIn("fill.benchmarkAsk=intent.benchmarkAsk;", recovery[:record_at])
        self.assertIn("fill.benchmarkPoint=intent.benchmarkPoint;", recovery[:record_at])
        self.assertIn("fill.benchmarkTimeMsc=intent.benchmarkTimeMsc;", recovery[:record_at])
        self.assertIn("fill.benchmarkExecutablePrice=intent.benchmarkExecutablePrice;", recovery[:record_at])
        self.assertIn('(fill.price-fill.benchmarkAsk)/fill.benchmarkPoint', recovery[:record_at])
        self.assertIn('(fill.benchmarkBid-fill.price)/fill.benchmarkPoint', recovery[:record_at])
        self.assertLess(recovery[:record_at].index(
            "fill.benchmarkExecutablePrice=intent.benchmarkExecutablePrice;"), record_at)

    def test_zero_retcode_async_acknowledgement_is_durable_and_idempotent(self):
        record = self.journal.split("struct SAxCampaignIntent", 1)[1].split("};", 1)[0]
        self.assertIn("bool     requestResponseRecorded;", record)
        self.assertIn("item.requestResponseRecorded=(recordSchema>=6)", self.journal)
        self.assertIn('(eventType=="ACK" || (recordSchema>=3 && item.requestRetcode!=0))', self.journal)
        self.assertIn("old.requestResponseRecorded &&", self.journal)
        self.assertIn("(recordSchema==6 && fieldCount!=32)", self.journal)
        self.assertIn("prepared.requestResponseRecorded=false;", self.journal)
        self.assertIn("if(item.requestResponseRecorded)", self.journal)
        self.assertIn("item.requestResponseRecorded=true;", self.journal)
        self.assertIn("old.requestResponseRecorded ||", self.journal)
        self.assertIn("item.requestOrderTicket==orderTicket", self.journal)


    def test_ack_replay_rejects_conflicting_or_unrecorded_responses(self):
        replay = self.journal.split('else if(eventType=="ACK")', 1)[1].split('else if(eventType=="BIND")', 1)[0]
        self.assertIn('!item.requestResponseRecorded', replay)
        self.assertIn('item.requestId!=old.requestId', replay)
        self.assertIn('old.requestResponseRecorded', replay)
        self.assertIn('item.requestRetcode!=old.requestRetcode', replay)
        self.assertIn('item.requestOrderTicket!=old.requestOrderTicket', replay)

    def test_later_request_and_terminal_events_cannot_rewrite_ack_state(self):
        request = self.journal.split('else if(eventType=="REQUEST")', 1)[1].split('else if(eventType=="ACK")', 1)[0]
        bind = self.journal.split('else if(eventType=="BIND")', 1)[1].split('else if(eventType=="REJECT")', 1)[0]
        reject = self.journal.split('else if(eventType=="REJECT")', 1)[1].split('           }', 1)[0]
        self.assertIn('item.requestResponseRecorded!=old.requestResponseRecorded', request)
        self.assertIn('item.requestResponseRecorded!=old.requestResponseRecorded', bind)
        self.assertIn('item.requestResponseRecorded!=old.requestResponseRecorded', reject)



    def test_non_ack_replay_events_cannot_mutate_request_response_fields(self):
        replay = self.journal.split('else if(item.benchmarkBid!=old.benchmarkBid', 1)[1].split('else if(eventType=="RESERVE")', 1)[0]
        self.assertIn('(eventType!="REQUEST" && item.requestId!=old.requestId)', replay)
        self.assertIn('(eventType!="ACK" &&', replay)
        self.assertIn('item.requestRetcode!=old.requestRetcode', replay)
        self.assertIn('item.requestOrderTicket!=old.requestOrderTicket', replay)
        self.assertIn('item.requestResponseRecorded!=old.requestResponseRecorded', replay)



    def test_request_id_cannot_be_owned_by_multiple_campaign_intents(self):
        attach = self.journal.split("bool AttachRequestId(", 1)[1].split(
            "bool AttachRequestResponse(", 1)[0]
        self.assertIn("for(int n=0;n<ArraySize(m_items);n++)", attach)
        self.assertIn("n!=i && m_items[n].requestId==requestId", attach)
        self.assertLess(attach.index("m_items[n].requestId==requestId"),
                        attach.index('item.requestId=requestId;'))



    def test_restart_recovery_can_match_broker_token_without_persisted_request_id(self):
        recovery = self.journal.split("bool ReconcilePreparedOrders(", 1)[1].split(
            "bool CreateIntent(", 1)[0]
        self.assertIn("string token=BrokerToken(intent.intentId);", recovery)
        self.assertIn("CommentContainsToken(brokerComment,token)", recovery)
        self.assertNotIn("if(intent.requestId==0)", recovery)
        self.assertIn("if(intent.requestOrderTicket>0 && matchedTicket!=intent.requestOrderTicket)",
                      recovery)

    def test_recovery_requires_unique_token_owner_and_exact_order_metadata(self):
        recovery = self.journal.split("bool ReconcilePreparedOrders(", 1)[1].split(
            "bool CreateIntent(", 1)[0]
        self.assertIn("if(CountTokenOwners(token)!=1)", recovery)
        for condition in ("magic==(long)m_magic", "symbol==intent.symbol", "sideMatches",
                          "MathAbs(volume-intent.requestedVolume)<=volumeStep*0.51",
                          "MathAbs(stop-intent.intendedStop)<=tickSize*0.51",
                          "setupTime>=intent.createdAt-10",
                          "setupTime<=intent.createdAt+300"):
            self.assertIn(condition, recovery)
        self.assertIn("if(tokenMatches!=1 || matchedTicket==0 || metadataMismatch)", recovery)

    def test_recovery_aggregates_partial_deals_only_for_one_exact_position(self):
        recovery = self.journal.split("bool ReconcilePreparedOrders(", 1)[1].split(
            "bool CreateIntent(", 1)[0]
        deal_scan = recovery.split("for(int d=0;d<HistoryDealsTotal();d++)", 1)[1].split(
            "bool brokerOrderStillActive=", 1)[0]
        self.assertIn("DEAL_ORDER)!=matchedTicket", deal_scan)
        self.assertIn("dealEntry!=DEAL_ENTRY_IN", deal_scan)
        self.assertIn("dealMagic!=(long)m_magic", deal_scan)
        self.assertIn("dealSymbol!=intent.symbol", deal_scan)
        self.assertIn("(matchingPositionId>0 && matchingPositionId!=dealPositionId)", deal_scan)
        self.assertIn("matchingDealVolume+=dealVolume;", deal_scan)
        self.assertIn("matchingDealVolume<=intent.requestedVolume+dealTolerance", recovery)

    def test_partial_fill_binds_only_after_residual_order_is_terminal(self):
        recovery = self.journal.split("bool ReconcilePreparedOrders(", 1)[1].split(
            "bool CreateIntent(", 1)[0]
        gate = recovery.split("bool brokerOrderStillActive=", 1)[1].split(
            "bool exactOpeningFill=", 1)[0]
        self.assertIn("OrderSelect(matchedTicket)", gate)
        self.assertIn("ORDER_STATE_FILLED", gate)
        self.assertIn("ORDER_STATE_CANCELED", gate)
        self.assertIn("ORDER_STATE_REJECTED", gate)
        self.assertIn("ORDER_STATE_EXPIRED", gate)
        self.assertIn("if(brokerOrderStillActive || !brokerOrderTerminal)", gate)

    def test_no_fill_rejection_requires_terminal_rejected_canceled_or_expired_order(self):
        recovery = self.journal.split("bool ReconcilePreparedOrders(", 1)[1].split(
            "bool CreateIntent(", 1)[0]
        terminal = recovery.split("bool exactOpeningFill=", 1)[1]
        self.assertIn("if(exactOpeningFill)", terminal)
        self.assertIn("else if(dealMetadataMismatch ||", terminal)
        self.assertIn("matchedState==ORDER_STATE_REJECTED", terminal)
        self.assertIn("matchedState==ORDER_STATE_CANCELED", terminal)
        self.assertIn("matchedState==ORDER_STATE_EXPIRED", terminal)
        self.assertIn("if(RejectIntent(intent.intentId))", terminal)


if __name__ == "__main__":
    unittest.main()
