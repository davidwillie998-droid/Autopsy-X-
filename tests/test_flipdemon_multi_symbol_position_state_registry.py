"""Source contracts for portfolio-owned, symbol-partitioned position-state persistence."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
REGISTRY = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolPositionStateRegistry.mqh").read_text(encoding="utf-8")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


class MultiSymbolPositionStateRegistryTests(unittest.TestCase):
    def test_registry_owns_one_identity_scoped_ledger_per_configured_symbol(self):
        self.assertIn("CPositionStateRegistry m_registries[]", REGISTRY)
        self.assertIn("StringSplit(csvSymbols", REGISTRY)
        self.assertIn("m_registries[m_count].Init(eaName,symbol,magic)", REGISTRY)
        self.assertIn("FindSymbol(symbol)>=0", REGISTRY)

    def test_writes_are_dispatched_by_symbol_and_magic(self):
        upsert = REGISTRY[REGISTRY.index("bool Upsert("):REGISTRY.index("bool FindByIdentifier(")]
        self.assertIn("magic!=m_magic", upsert)
        self.assertIn("FindSymbol(symbol)", upsert)
        self.assertIn("POSITION_SYMBOL_OUTSIDE_CONFIGURED_PORTFOLIO", upsert)
        self.assertIn("m_registries[index].Upsert(id,ticket,symbol,magic,state)", upsert)

    def test_identifier_lookup_rejects_cross_file_duplicates(self):
        lookup = REGISTRY[REGISTRY.index("bool FindByIdentifier("):REGISTRY.index("bool Remove(")]
        self.assertIn("bool found=false", lookup)
        self.assertIn("if(found)", lookup)
        self.assertIn("Duplicate stable identifiers across symbol files are ambiguous.", lookup)

    def test_registry_health_is_aggregated_across_every_symbol(self):
        health = REGISTRY[REGISTRY.index("bool IsPersisting(void) const"):REGISTRY.index("string FailureReason(")]
        self.assertIn("for(int i=0;i<m_count;i++)", health)
        self.assertIn("if(!m_registries[i].IsPersisting()) return(false)", health)

    def test_existing_per_symbol_files_are_preserved_as_migration_boundary(self):
        self.assertIn('m_registries[m_count].Init(eaName,symbol,magic)', REGISTRY)
        self.assertIn('StringFormat("%s_%s_%I64u_%I64u_PositionState_v1.csv"', 
                      (ROOT / "MQL5/Include/AutopsyX/PositionStateRegistry.mqh").read_text(encoding="utf-8"))

    def test_ea_initializes_registry_for_the_configured_portfolio(self):
        self.assertIn('#include <AutopsyX/MultiSymbolPositionStateRegistry.mqh>', EA)
        self.assertIn('CMultiSymbolPositionStateRegistry g_positionStateRegistry;', EA)
        self.assertIn('g_positionStateRegistry.Init("FlipDemon_Extreme_HFT",portfolioSymbols,InpMagicNumber)', EA)


if __name__ == "__main__":
    unittest.main(verbosity=2)
