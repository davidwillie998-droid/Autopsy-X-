"""Regression contracts for read-only V1 to V2 record compatibility."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
V2 = (ROOT / "MQL5/Include/AutopsyX/AccountFlipCapitalLedgerV2.mqh").read_text(encoding="utf-8-sig")
V1 = (ROOT / "MQL5/Include/AutopsyX/AccountFlipCapitalLedger.mqh").read_text(encoding="utf-8-sig")


class AccountFlipCapitalLedgerV1CompatibilityTests(unittest.TestCase):
    def test_v1_header_identity_is_checked_exactly(self):
        self.assertIn("bool ValidateLegacyV1Header(const string header) const", V2)
        self.assertIn('StringFormat("AXCL|1|%I64d|%I64u|%u"', V2)
        self.assertIn("return(header==expected);", V2)

    def test_v1_record_parser_requires_exact_schema_and_checksum(self):
        self.assertIn("bool ParseLegacyV1(const string line", V2)
        self.assertIn("StringSplit(line,'|',f)!=15", V2)
        self.assertIn("HashText(StringSubstr(line,0,delimiter))", V2)
        self.assertIn("SerializeLegacyV1(sequence,ticket,timeMsc", V2)

    def test_v1_trade_records_are_checked_against_ea_magic_and_execution_type(self):
        self.assertIn("legacyEvent==1 && recordMagic==m_magic", V2)
        self.assertIn("IsTradeDeal(dealType) && symbol!=""", V2)

    def test_v1_external_flows_remain_separate_and_allow_original_symbol_value(self):
        self.assertIn("legacyEvent==2 && IsExternalAdjustment(dealType)", V2)
        self.assertIn("profit==0.0 && swap==0.0 && commission==0.0", V2)

    def test_conversion_preserves_values_without_inventing_position_ownership(self):
        for field in ("sequence", "dealTicket", "timeMsc", "magic", "symbol",
                      "dealType", "profit", "swap", "commission", "fee",
                      "externalFlow"):
            self.assertIn(f"converted.{field}=", V2)
        self.assertIn("converted.positionIdentifier=0;", V2)
        self.assertIn("converted.attributionStatus=AX_COST_ATTR_LEGACY_UNASSESSED;", V2)

    def test_v1_reader_is_read_only_and_does_not_open_or_write_files(self):
        start = V2.index("bool ValidateLegacyV1Header(")
        end = V2.index("bool AdvanceTotals(", start)
        reader = V2[start:end]
        self.assertNotIn("FileOpen(", reader)
        self.assertNotIn("FileWrite", reader)
        self.assertNotIn("FileDelete(", reader)
        self.assertIn("ParseLegacyV1", reader)

    def test_live_v1_ledger_remains_its_original_version_one_schema(self):
        self.assertIn('return(StringFormat("AXCL|1|', V1)
        self.assertNotIn("AXCL|2|", V1)


if __name__ == "__main__":
    unittest.main(verbosity=2)
