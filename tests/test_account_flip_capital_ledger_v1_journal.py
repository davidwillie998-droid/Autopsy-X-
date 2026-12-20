"""Whole-journal V1 validation contracts for the isolated V2 migration reader."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
V2 = (ROOT / "MQL5/Include/AutopsyX/AccountFlipCapitalLedgerV2.mqh").read_text(encoding="utf-8-sig")


class AccountFlipCapitalLedgerV1JournalTests(unittest.TestCase):
    def test_whole_journal_validator_requires_header_and_complete_snapshot(self):
        self.assertIn("bool ValidateLegacyV1Journal(const string &lines[]", V2)
        self.assertIn("ValidateLegacyV1Header(lines[0])", V2)
        self.assertIn("int recordCount=lineCount-1;", V2)

    def test_sequence_must_be_contiguous_and_start_at_one(self):
        self.assertIn("long expectedSequence=1;", V2)
        self.assertIn("record.sequence!=expectedSequence", V2)
        self.assertIn("expectedSequence++", V2)

    def test_duplicate_deal_tickets_are_rejected_independently(self):
        self.assertIn("tickets[i]==tickets[i-1]", V2)
        self.assertIn("ArraySort(tickets)", V2)

    def test_totals_are_recomputed_from_validated_converted_records(self):
        self.assertIn("AdvanceTotals(record,nextStrategy,nextExternal,standaloneCosts)", V2)
        self.assertIn("strategyNet=nextStrategy;", V2)
        self.assertIn("externalFlows=nextExternal;", V2)

    def test_v1_and_v2_totals_are_accumulated_independently_and_compared(self):
        self.assertIn("double legacyStrategyNet=0.0;", V2)
        self.assertIn("double legacyExternalFlows=0.0;", V2)
        self.assertIn("legacyStrategyNet+=record.profit+record.swap+record.commission+record.fee;", V2)
        self.assertIn("legacyExternalFlows+=record.externalFlow;", V2)
        self.assertIn("legacyStrategyNet!=nextStrategy", V2)
        self.assertIn("legacyExternalFlows!=nextExternal", V2)
        self.assertIn("standaloneCosts!=0.0", V2)

    def test_empty_records_and_invalid_rows_fail_closed(self):
        self.assertIn('if(lines[i+1]=="")', V2)
        self.assertIn("!ParseLegacyV1(lines[i+1],record)", V2)
        self.assertIn("ArrayResize(converted,0);", V2)

    def test_reader_is_in_memory_only_and_does_not_mutate_source_files(self):
        start = V2.index("bool ValidateLegacyV1Journal(")
        end = V2.index("bool AdvanceTotals(", start)
        reader = V2[start:end]
        for forbidden in ("FileOpen(", "FileWrite", "FileDelete(", "FileMove("):
            self.assertNotIn(forbidden, reader)

    def test_sequence_overflow_is_guarded_at_full_long_boundary(self):
        self.assertIn("expectedSequence==9223372036854775807", V2)


if __name__ == "__main__":
    unittest.main(verbosity=2)
