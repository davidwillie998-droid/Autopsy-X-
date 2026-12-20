"""Virtual-exit registry identity and symbol ownership contracts."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
SOURCE = (ROOT / "MQL5/Include/AutopsyX/VirtualExitRegistry.mqh").read_text(encoding="utf-8")


class VirtualExitRegistryIdentityTests(unittest.TestCase):
    def test_init_rejects_incomplete_registry_identity(self):
        self.assertIn("long accountLogin=AccountInfoInteger(ACCOUNT_LOGIN);", SOURCE)
        self.assertIn('StringLen(eaName)==0 || StringLen(symbol)==0 || magic==0 || accountLogin<=0', SOURCE)
        self.assertIn('m_symbol=symbol;', SOURCE)

    def test_recovery_rejects_rows_owned_by_another_symbol(self):
        self.assertIn('StringLen(f[2])==0 || f[2]!=m_symbol', SOURCE)

    def test_writes_reject_rows_owned_by_another_symbol(self):
        self.assertIn('StringLen(record.symbol)==0 || record.symbol!=m_symbol', SOURCE)

    def test_persistence_remains_symbol_partitioned(self):
        self.assertIn('"%s_%s_%I64u_%I64u_VirtualExits_v1.csv"', SOURCE)


if __name__ == "__main__":
    unittest.main(verbosity=2)
