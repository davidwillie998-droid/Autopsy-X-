"""Source contracts for the isolated v2 capital-ledger schema validator."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
V2 = (ROOT / "MQL5/Include/AutopsyX/AccountFlipCapitalLedgerV2.mqh").read_text(encoding="utf-8-sig")
V1 = (ROOT / "MQL5/Include/AutopsyX/AccountFlipCapitalLedger.mqh").read_text(encoding="utf-8-sig")


class AccountFlipCapitalLedgerV2SchemaTests(unittest.TestCase):
    def test_v2_is_separate_and_v1_source_is_not_rewritten(self):
        self.assertIn('AX_ACCOUNTFLIPCAPITALLEDGERV2_MQH', V2)
        self.assertIn('return(StringFormat("AXCL|1|', V1)
        self.assertIn('return(StringFormat("AXCL|2|', V2)

    def test_v2_persists_position_and_attribution(self):
        self.assertIn("ulong positionIdentifier;", V2)
        self.assertIn("ENUM_AX_COST_ATTRIBUTION attributionStatus;", V2)
        self.assertIn("r.positionIdentifier", V2)
        self.assertIn("r.attributionStatus", V2)

    def test_three_accounting_domains_are_separate(self):
        self.assertIn("AX_CAPITAL_V2_TRADE=1", V2)
        self.assertIn("AX_CAPITAL_V2_EXTERNAL_FLOW=2", V2)
        self.assertIn("AX_CAPITAL_V2_STANDALONE_COST=3", V2)
        self.assertIn("strategyNet", V2)
        self.assertIn("externalFlows", V2)
        self.assertIn("standaloneCosts", V2)

    def test_parser_requires_exact_field_count_checksum_and_canonical_encoding(self):
        self.assertIn("StringSplit(line,'|',f)!=17", V2)
        self.assertIn("HashText(StringSubstr(line,0,delimiter))", V2)
        self.assertIn("return(Serialize(r)==line);", V2)

    def test_trade_and_external_records_cannot_claim_standalone_attribution(self):
        self.assertIn("return(status==AX_COST_ATTR_LEGACY_UNASSESSED);", V2)
        self.assertIn("r.positionIdentifier==0", V2)
        self.assertIn("r.externalFlow==0.0", V2)

    def test_unallocated_and_ambiguous_costs_are_explicit(self):
        self.assertIn("AX_COST_ATTR_UNALLOCATED", V2)
        self.assertIn("AX_COST_ATTR_AMBIGUOUS", V2)
        self.assertIn("r.eventType==AX_CAPITAL_V2_STANDALONE_COST", V2)

    def test_totals_reject_non_finite_aggregate_overflow(self):
        self.assertIn("MathIsValidNumber(nextStrategy)", V2)
        self.assertIn("MathIsValidNumber(nextExternal)", V2)
        self.assertIn("MathIsValidNumber(nextCosts)", V2)


if __name__ == "__main__":
    unittest.main(verbosity=2)
