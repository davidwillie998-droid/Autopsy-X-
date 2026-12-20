from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]
LEDGER = ROOT / "MQL5/Include/AutopsyX/AccountFlipCapitalLedger.mqh"


class AccountFlipPeriodCashFlowContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = LEDGER.read_text(encoding="utf-8-sig")


    def test_history_reconciliation_failure_invalidates_ledger(self):
        start = self.source.index("bool ReconcileHistory(")
        end = self.source.index("double RealizedNet(", start)
        replay = self.source[start:end]
        self.assertIn("if(toTime<=fromTime || !HistorySelect(fromTime,toTime))", replay)
        self.assertIn("m_ready=false;", replay)
        self.assertIn("if(!RecordTradeDeal(ticket))", replay)
        self.assertIn("if(!RecordExternalFlow(ticket))", replay)
        self.assertIn("m_ready=false;", replay)

    def test_identical_duplicate_deal_is_idempotent(self):
        start = self.source.index("bool Append(")
        end = self.source.index("bool IsExternalAdjustment(", start)
        append = self.source[start:end]
        self.assertIn("if(existing>=0)", append)
        self.assertIn("if(!identical) m_ready=false;", append)
        self.assertIn("return(identical);", append)

    def test_live_duplicate_lookup_uses_open_addressed_ticket_index(self):
        self.assertIn("ulong m_ticketKeys[];", self.source)
        self.assertIn("int m_ticketValues[];", self.source)
        start = self.source.index("int FindDeal(")
        end = self.source.index("bool ContainsSortedTicket(", start)
        lookup = self.source[start:end]
        self.assertIn("ticket%(ulong)m_ticketCapacity", lookup)
        self.assertIn("for(int probe=0;probe<m_ticketCapacity;probe++)", lookup)
        self.assertIn("m_ticketKeys[slot]==ticket", lookup)
        self.assertNotIn("for(int i=0;i<ArraySize(m_records);i++)", lookup)

    def test_ticket_index_is_built_during_journal_recovery(self):
        start = self.source.index("bool Init(")
        end = self.source.index("bool IsReady(", start)
        recovery = self.source[start:end]
        self.assertIn("AddTicketIndex(record.dealTicket,n)", recovery)

    def test_ticket_index_is_updated_for_new_records(self):
        start = self.source.index("bool Append(")
        end = self.source.index("bool IsExternalAdjustment(", start)
        append = self.source[start:end]
        self.assertIn("InsertTicketSlot(m_ticketKeys,m_ticketValues,m_ticketCapacity", append)
        self.assertIn("if(!InsertTicketSlot", append)
        self.assertIn("m_ticketCount++;", append)

    def test_ticket_index_rehash_preserves_exact_ticket_to_record_mapping(self):
        start = self.source.index("bool EnsureTicketIndexCapacity(")
        end = self.source.index("int FindDeal(", start)
        index = self.source[start:end]
        self.assertIn("InsertTicketSlot(newKeys,newValues,newCapacity", index)
        self.assertIn("m_ticketValues[i]-1", index)
        self.assertIn("ArrayCopy(m_ticketKeys,newKeys)!=newCapacity", index)
        self.assertIn("ArrayCopy(m_ticketValues,newValues)!=newCapacity", index)

    def test_ticket_index_teardown_clears_all_index_state(self):
        start = self.source.index("void Deinit(void)")
        end = self.source.index("};", start)
        deinit = self.source[start:end]
        self.assertIn("ArrayResize(m_ticketKeys,0);", deinit)
        self.assertIn("ArrayResize(m_ticketValues,0);", deinit)
        self.assertIn("m_ticketCapacity=0;", deinit)
        self.assertIn("m_ticketCount=0;", deinit)

    def test_append_uses_same_crlf_record_delimiter_as_journal_header(self):
        self.assertIn('string header=Header()+"\\r\\n";', self.source)
        self.assertIn('string line=Serialize(r,m_sequence+1)+"\\r\\n";', self.source)
        self.assertNotIn('string line=Serialize(r,m_sequence+1)+"\\\\r\\\\n";', self.source)

    def test_append_reserves_memory_and_index_capacity_before_journal_write(self):
        start = self.source.index("bool Append(")
        end = self.source.index("bool IsExternalAdjustment(", start)
        append = self.source[start:end]
        reserve_records = append.index("ArrayResize(m_records,n+1)")
        reserve_index = append.index("EnsureTicketIndexCapacity(m_ticketCount+1)")
        durable_write = append.index("FileWriteString(m_handle,line)")
        memory_commit = append.index("m_records[n]=r;")
        index_commit = append.index("InsertTicketSlot(m_ticketKeys,m_ticketValues,m_ticketCapacity")
        self.assertLess(reserve_records, durable_write)
        self.assertLess(reserve_index, durable_write)
        self.assertLess(durable_write, memory_commit)
        self.assertLess(durable_write, index_commit)
        self.assertNotIn("AddTicketIndex(r.dealTicket,n)", append)

    def test_append_quarantines_when_prewrite_reservation_fails(self):
        start = self.source.index("bool Append(")
        end = self.source.index("bool IsExternalAdjustment(", start)
        append = self.source[start:end]
        reservation = append.index("if(n==2147483647")
        write = append.index("FileWriteString(m_handle,line)")
        self.assertLess(reservation, write)
        self.assertIn("m_ready=false;", append[reservation:write])

    def test_append_fails_closed_when_file_seek_fails(self):
        start = self.source.index("bool Append(")
        end = self.source.index("bool IsExternalAdjustment(", start)
        append = self.source[start:end]
        self.assertIn("if(!FileSeek(m_handle,0,SEEK_END))", append)
        self.assertIn("m_ready=false;", append)
        self.assertIn("if(written!=expected)", append)
        self.assertIn("m_ready=false;", append[append.index("if(written!=expected)"):])

    def test_append_rejects_invalid_financial_records(self):
        start = self.source.index("bool Append(")
        end = self.source.index("bool IsExternalAdjustment(", start)
        append = self.source[start:end]
        self.assertIn("MathIsValidNumber(r.profit)", append)
        self.assertIn("MathIsValidNumber(r.externalFlow)", append)
        self.assertIn("!valuesValid || !typeValid", append)

    def test_recovery_requires_crlf_termination_for_header_and_every_record(self):
        start = self.source.index("bool Init(")
        end = self.source.index("bool IsReady(", start)
        recovery = self.source[start:end]
        self.assertIn("journalHeader!=Header() || !FileIsLineEnding(m_handle)", recovery)
        self.assertIn('if(line=="" || !FileIsLineEnding(m_handle))', recovery)
        self.assertLess(recovery.index("journalHeader!=Header()"),
                        recovery.index("while(!FileIsEnding(m_handle))"))
        self.assertLess(recovery.index('if(line=="" || !FileIsLineEnding(m_handle))'),
                        recovery.index("Parse(line,sequence,record)"))

    def test_recovery_rejects_incomplete_final_record_without_rewriting_journal(self):
        start = self.source.index("bool Parse(")
        end = self.source.index("bool Append(", start)
        parser = self.source[start:end]
        self.assertIn("StringSplit(line,'|',f)!=15", parser)
        self.assertIn("HashText(StringSubstr(line,0,delimiter))", parser)

        start = self.source.index("bool Init(")
        end = self.source.index("bool IsReady(", start)
        recovery = self.source[start:end]
        self.assertIn("if(!Parse(line,sequence,record)", recovery)
        self.assertIn("Deinit(); return(false);", recovery)
        self.assertNotIn("FileDelete(", recovery)
        self.assertNotIn("FileWriteString(", recovery)
        self.assertNotIn("FileMove(", recovery)
        self.assertNotIn("FileCopy(", recovery)

    def test_durable_append_checks_complete_ansi_record_write_before_memory_commit(self):
        start = self.source.index("bool Append(")
        end = self.source.index("bool IsExternalAdjustment(", start)
        append = self.source[start:end]
        write = append.index("uint written=FileWriteString(m_handle,line);")
        flush = append.index("FileFlush(m_handle);", write)
        verify = append.index("if(written!=expected)", flush)
        memory = append.index("m_records[n]=r;", verify)
        self.assertLess(write, flush)
        self.assertLess(flush, verify)
        self.assertLess(verify, memory)
        self.assertIn("uint expected=(uint)StringLen(line);", append)

    def test_recovery_rejects_corrupt_or_truncated_records(self):
        start = self.source.index("while(!FileIsEnding(m_handle))")
        end = self.source.index("m_sequence=previous;", start)
        recovery = self.source[start:end]
        self.assertIn("if(!Parse(line,sequence,record)", recovery)
        self.assertIn("Deinit(); return(false);", recovery)
        self.assertIn("sequence!=previous+1", recovery)

    def test_recovery_rejects_blank_journal_records(self):
        start = self.source.index("while(!FileIsEnding(m_handle))")
        end = self.source.index("m_sequence=previous;", start)
        recovery = self.source[start:end]
        self.assertIn('if(line=="")', recovery)
        self.assertIn("Deinit();", recovery)

    def test_ledger_aggregate_totals_fail_closed_on_overflow(self):
        helper_start = self.source.index("bool CalculateNextTotals(")
        helper_end = self.source.index("bool Append(", helper_start)
        helper = self.source[helper_start:helper_end]
        self.assertIn("nextRealized+=r.profit+r.swap+r.commission+r.fee;", helper)
        self.assertIn("nextExternal+=r.externalFlow;", helper)
        self.assertIn("MathIsValidNumber(nextRealized)", helper)
        self.assertIn("MathIsValidNumber(nextExternal)", helper)

        append_start = self.source.index("bool Append(")
        append_end = self.source.index("bool IsExternalAdjustment(", append_start)
        append = self.source[append_start:append_end]
        self.assertLess(append.index("CalculateNextTotals(r,nextRealized,nextExternal)"),
                        append.index("FileWriteString(m_handle,line)"))
        self.assertIn("m_realizedNet=nextRealized;", append)
        self.assertIn("m_externalFlows=nextExternal;", append)

        init_start = self.source.index("bool Init(")
        init_end = self.source.index("bool IsReady(", init_start)
        recovery = self.source[init_start:init_end]
        self.assertIn("CalculateNextTotals(record,nextRealized,nextExternal)", recovery)
        self.assertIn("Deinit();", recovery)

    def test_journal_serializes_financial_doubles_with_roundtrip_precision(self):
        start = self.source.index("string Serialize(")
        end = self.source.index("bool Parse(", start)
        serializer = self.source[start:end]
        for field in ("profit", "swap", "commission", "fee", "externalFlow"):
            self.assertIn('StringFormat("%.17g",r.' + field + ')', serializer)
        self.assertNotIn("DoubleToString(r.profit,8)", serializer)
        self.assertNotIn("DoubleToString(r.externalFlow,8)", serializer)

    def test_parser_requires_canonical_numeric_and_field_encoding(self):
        start = self.source.index("bool Parse(")
        end = self.source.index("bool Append(", start)
        parser = self.source[start:end]
        self.assertIn("return(Serialize(r,sequence)==line);", parser)
        self.assertIn("StringToInteger(f[2])", parser)
        self.assertIn("StringToDouble(f[9])", parser)
        self.assertIn("if(sequence<=0 || r.dealTicket==0 || r.timeMsc<=0 || !valuesValid", parser)
        self.assertLess(parser.index("!eventValid"), parser.index("Serialize(r,sequence)==line"))

    def test_trade_and_external_flow_fields_cannot_mix(self):
        start = self.source.index("bool Parse(")
        end = self.source.index("bool Append(", start)
        parser = self.source[start:end]
        self.assertIn("r.symbol!=\"\"", parser)
        self.assertIn("r.externalFlow==0.0", parser)
        self.assertIn("r.profit==0.0", parser)
        self.assertIn("r.swap==0.0", parser)
        self.assertIn("r.commission==0.0", parser)
        self.assertIn("r.fee==0.0", parser)
        self.assertIn("eventValid=(eventValid && accountingFieldsValid);", parser)

        start = self.source.index("bool Append(")
        end = self.source.index("bool IsExternalAdjustment(", start)
        append = self.source[start:end]
        self.assertIn("r.externalFlow==0.0", append)
        self.assertIn("r.profit==0.0", append)
        self.assertIn("r.swap==0.0", append)
        self.assertIn("r.commission==0.0", append)
        self.assertIn("r.fee==0.0", append)
        self.assertIn("typeValid=(typeValid && accountingFieldsValid);", append)

    def test_recovery_validates_record_event_semantics(self):
        start = self.source.index("bool Parse(")
        end = self.source.index("bool Append(", start)
        parser = self.source[start:end]
        self.assertIn("IsTradeExecutionDeal(r.dealType)", parser)
        self.assertIn("IsExternalAdjustment(r.dealType)", parser)
        self.assertIn("StringFind(r.symbol,\"|\")<0", parser)

    def test_period_flow_api_requires_ready_ledger_and_valid_start(self):
        self.assertIn("bool NetBalanceCashFlowsSince(const datetime periodStart,double &netFlows) const", self.source)
        self.assertIn("if(!IsReady() || periodStart<=0)", self.source)

    def test_only_signed_balance_deals_adjust_cash_flow_baseline(self):
        self.assertIn("m_records[i].dealType!=DEAL_TYPE_BALANCE", self.source)
        self.assertIn("netFlows+=m_records[i].externalFlow", self.source)
        self.assertIn("m_records[i].timeMsc<startMsc", self.source)

    def test_other_adjustments_are_not_misclassified_as_deposits(self):
        self.assertIn("Credits, bonuses, corrections, charges,", self.source)
        self.assertIn("interest and tax remain visible as account adjustments", self.source)

    def test_cash_flow_totals_fail_closed_on_invalid_values(self):
        self.assertIn("if(!MathIsValidNumber(m_records[i].externalFlow))", self.source)
        self.assertIn("if(!MathIsValidNumber(netFlows))", self.source)
        self.assertIn("netFlows=0.0;", self.source)


    def test_startup_replays_full_available_broker_history_before_growth_binding(self):
        main = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8-sig")
        init = main.index("g_accountFlipCapitalLedger.Init(InpMagicNumber)")
        replay = main.index("g_accountFlipCapitalLedger.ReconcileHistory(0)", init)
        bind = main.index("g_accountFlip.BindCapitalLedger(", replay)
        self.assertLess(init, replay)
        self.assertLess(replay, bind)

    def test_reconciliation_snapshots_all_tickets_before_individual_selection(self):
        start = self.source.index("bool ReconcileHistory(")
        end = self.source.index("double RealizedNet(", start)
        replay = self.source[start:end]
        snapshot = replay.index("for(int i=0;i<total;i++)")
        selection = replay.index("if(!HistoryDealSelect(ticket))")
        self.assertLess(snapshot, selection)
        self.assertIn("tickets[i]=HistoryDealGetTicket(i);", replay)
        self.assertIn("if(tickets[i]==0)", replay)

    def test_reconciliation_covers_history_from_epoch_to_current_server_time(self):
        start = self.source.index("bool ReconcileHistory(")
        end = self.source.index("double RealizedNet(", start)
        replay = self.source[start:end]
        self.assertIn("datetime toTime=TimeCurrent();", replay)
        self.assertIn("HistorySelect(fromTime,toTime)", replay)
        main = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8-sig")
        self.assertIn("g_accountFlipCapitalLedger.ReconcileHistory(0)", main)

    def test_live_deal_callback_uses_same_idempotent_ledger_observer(self):
        main = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8-sig")
        callback = main.index("g_accountFlipCapitalLedger.ObserveBrokerDeal(trans.deal)")
        self.assertIn("TRADE_TRANSACTION_DEAL_ADD", main[max(0, callback-900):callback])
        self.assertIn("g_accountFlipCapitalLedger.IsReady()", main[callback:callback+1200])

    def test_reconciliation_never_restores_readiness_after_a_replay_error(self):
        start = self.source.index("bool ReconcileHistory(")
        end = self.source.index("double RealizedNet(", start)
        replay = self.source[start:end]
        self.assertIn("if(!HistoryDealSelect(ticket))", replay)
        self.assertIn("if(!RecordTradeDeal(ticket))", replay)
        self.assertIn("if(!RecordExternalFlow(ticket))", replay)
        self.assertIn("m_ready=false;", replay)
        self.assertTrue(replay.rstrip().endswith("return(IsReady());\n     }"))


    def test_reconciliation_quarantines_when_existing_journal_ticket_is_missing_from_history(self):
        start = self.source.index("bool ReconcileHistory(")
        end = self.source.index("double RealizedNet(", start)
        replay = self.source[start:end]
        self.assertIn("for(int recordIndex=0;recordIndex<ArraySize(m_records);recordIndex++)", replay)
        self.assertIn("ContainsSortedTicket(tickets,m_records[recordIndex].dealTicket)", replay)
        self.assertIn("if(!ArraySort(tickets))", replay)
        self.assertIn("m_ready=false;", replay)

    def test_reconciliation_sorts_only_snapshot_and_rejects_duplicate_history_tickets(self):
        start = self.source.index("bool ReconcileHistory(")
        end = self.source.index("double RealizedNet(", start)
        replay = self.source[start:end]
        self.assertIn("if(!ArraySort(tickets))", replay)
        self.assertIn("if(tickets[ticketIndex]==tickets[ticketIndex-1])", replay)
        self.assertIn("m_records[recordIndex].dealTicket", replay)
        self.assertNotIn("ArraySort(m_records", replay)

    def test_sorted_ticket_lookup_uses_unsigned_binary_search(self):
        start = self.source.index("bool ContainsSortedTicket(")
        end = self.source.index("string Header(", start)
        lookup = self.source[start:end]
        self.assertIn("int low=0;", lookup)
        self.assertIn("int high=ArraySize(tickets)-1;", lookup)
        self.assertIn("int middle=low+(high-low)/2;", lookup)
        self.assertIn("tickets[middle]==ticket", lookup)
        self.assertIn("tickets[middle]<ticket", lookup)
        self.assertIn("return(false);", lookup)

    def test_reconciliation_preserves_duplicate_validation_with_ticket_index(self):
        append_start = self.source.index("bool Append(")
        append_end = self.source.index("bool IsExternalAdjustment(", append_start)
        append = self.source[append_start:append_end]
        self.assertIn("int existing=FindDeal(r.dealTicket);", append)
        self.assertIn("if(!identical) m_ready=false;", append)

        replay_start = self.source.index("bool ReconcileHistory(")
        replay_end = self.source.index("double RealizedNet(", replay_start)
        replay = self.source[replay_start:replay_end]
        self.assertLess(replay.index("ContainsSortedTicket(tickets,m_records[recordIndex].dealTicket)"),
                        replay.index("for(int i=0;i<total;i++)"))
        self.assertIn("if(!HistoryDealSelect(ticket))", replay)




if __name__ == "__main__":
    unittest.main()
