"""Source contracts for portfolio-owned virtual-exit persistence."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
REGISTRY = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolVirtualExitRegistry.mqh").read_text(encoding="utf-8")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


class MultiSymbolVirtualExitRegistryTests(unittest.TestCase):
    def test_registry_initializes_each_unique_configured_symbol(self):
        self.assertIn("CVirtualExitRegistry m_registries[]", REGISTRY)
        self.assertIn("StringSplit(csvSymbols", REGISTRY)
        self.assertIn("FindSymbol(symbol)>=0", REGISTRY)
        self.assertIn("m_registries[m_count].Init(eaName,symbol,magic)", REGISTRY)

    def test_save_dispatches_by_record_symbol(self):
        save = REGISTRY[REGISTRY.index("bool Save("):REGISTRY.index("bool Find(")]
        self.assertIn("FindSymbol(record.symbol)", save)
        self.assertIn("VIRTUAL_EXIT_SYMBOL_OUTSIDE_CONFIGURED_PORTFOLIO", save)
        self.assertIn("m_registries[index].Save(record)", save)

    def test_identifier_lookup_rejects_ambiguous_cross_symbol_ownership(self):
        self.assertIn("int FindOwner(const ulong positionIdentifier)", REGISTRY)
        self.assertIn("if(owner>=0) return(-2)", REGISTRY)
        self.assertIn("DUPLICATE_VIRTUAL_EXIT_IDENTIFIER_ACROSS_SYMBOLS", REGISTRY)

    def test_ticket_lifecycle_actions_dispatch_to_the_owning_symbol(self):
        for method in (
            "BeginAction", "ResolveAction", "BeginPartialCloseAction",
            "BeginFullCloseAction", "RecordPartialClose",
            "RecordRecoveredProtectionStop", "RecordBreakEven",
        ):
            self.assertIn(f"bool {method}(", REGISTRY)
            self.assertIn(f"m_registries[owner].{method}", REGISTRY)

    def test_portfolio_count_and_health_cover_all_ledgers(self):
        self.assertIn("int Count(void) const", REGISTRY)
        self.assertIn("total+=m_registries[i].Count()", REGISTRY)
        health = REGISTRY[REGISTRY.index("bool IsPersisting(void) const"):REGISTRY.index("string FailureReason(")]
        self.assertIn("for(int i=0;i<m_count;i++)", health)
        self.assertIn("if(!m_registries[i].IsPersisting()) return(false)", health)

    def test_ea_uses_portfolio_virtual_exit_owner(self):
        self.assertIn('#include <AutopsyX/MultiSymbolVirtualExitRegistry.mqh>', EA)
        self.assertIn('CMultiSymbolVirtualExitRegistry g_virtualExitRegistry;', EA)
        self.assertIn('g_virtualExitRegistry.Init("FlipDemon_Extreme_HFT",portfolioSymbols,InpMagicNumber)', EA)


if __name__ == "__main__":
    unittest.main(verbosity=2)
