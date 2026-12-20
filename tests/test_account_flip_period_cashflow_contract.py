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
        self.assertIn("if(!RecordTradeDeal(ticket)) { m_ready=false; return(false); }", replay)
        self.assertIn("if(!RecordExternalFlow(ticket)) { m_ready=false; return(false); }", replay)

    def test_identical_duplicate_deal_is_idempotent(self):
        start = self.source.index("bool Append(")
        end = self.source.index("bool IsExternalAdjustment(", start)
        append = self.source[start:end]
        self.assertIn("if(existing>=0)", append)
        self.assertIn("if(!identical) m_ready=false;", append)
        self.assertIn("return(identical);", append)

    def test_append_fails_closed_when_file_seek_fails(self):
        start = self.source.index("bool Append(")
        end = self.source.index("bool IsExternalAdjustment(", start)
        append = self.source[start:end]
        self.assertIn("if(!FileSeek(m_handle,0,SEEK_END))", append)
        self.assertIn("m_ready=false;", append)
        self.assertIn("if(written!=expected) { m_ready=false; return(false); }", append)

    def test_append_rejects_invalid_financial_records(self):
        start = self.source.index("bool Append(")
        end = self.source.index("bool IsExternalAdjustment(", start)
        append = self.source[start:end]
        self.assertIn("MathIsValidNumber(r.profit)", append)
        self.assertIn("MathIsValidNumber(r.externalFlow)", append)
        self.assertIn("!valuesValid || !typeValid", append)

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


if __name__ == "__main__":
    unittest.main()
