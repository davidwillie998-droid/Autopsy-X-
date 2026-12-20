"""Migration identity checksum contracts for the V1 to V2 ledger path."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
V2 = (ROOT / "MQL5/Include/AutopsyX/AccountFlipCapitalLedgerV2.mqh").read_text(encoding="utf-8-sig")


class AccountFlipCapitalLedgerMigrationIdentityTests(unittest.TestCase):
    def test_identity_requires_configured_matching_v1_header(self):
        self.assertIn("bool BuildLegacyV1MigrationIdentity(const string &lines[]", V2)
        self.assertIn("ValidateLegacyV1Header(lines[0])", V2)

    def test_identity_binds_account_magic_server_and_record_count(self):
        self.assertIn('"AXM1-%I64d-%I64u-%u-%d-%u-%u"', V2)
        self.assertIn("m_login,m_magic,m_serverHash", V2)
        self.assertIn("lineCount-1,hashA,hashB", V2)

    def test_checksum_includes_all_record_characters_and_crlf_boundaries(self):
        self.assertIn("HashJournalCharacter((ushort)StringGetCharacter(value,i),hashA,hashB)", V2)
        self.assertIn("HashJournalCharacter(13,hashA,hashB);", V2)
        self.assertIn("HashJournalCharacter(10,hashA,hashB);", V2)

    def test_empty_record_is_rejected(self):
        self.assertIn('if(lineIndex>0 && lines[lineIndex]=="")', V2)

    def test_identity_is_deterministic_and_read_only(self):
        start = V2.index("bool BuildLegacyV1MigrationIdentity(")
        end = V2.index("// Validate an entire in-memory V1 journal snapshot.", start)
        method = V2[start:end]
        for forbidden in ("FileOpen(", "FileWrite", "FileDelete(", "FileMove("):
            self.assertNotIn(forbidden, method)

    def test_checksum_strength_is_not_misrepresented_as_cryptographic(self):
        self.assertIn("not a", V2)
        self.assertIn("cryptographic authenticity", V2)


if __name__ == "__main__":
    unittest.main(verbosity=2)
