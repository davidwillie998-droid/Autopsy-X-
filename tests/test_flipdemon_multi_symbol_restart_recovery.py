"""Source contracts for portfolio-wide restart recovery ownership."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
BASE = (ROOT / "MQL5/Include/AutopsyX/RestartRecovery.mqh").read_text(encoding="utf-8")
REGISTRY = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolRestartRecovery.mqh").read_text(encoding="utf-8")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


class MultiSymbolRestartRecoveryTests(unittest.TestCase):
    def test_underlying_restart_registry_enforces_symbol_identity(self):
        self.assertIn("string             m_symbol;", BASE)
        self.assertIn("ulong              m_magic;", BASE)
        self.assertIn("fields[3+offset]!=m_symbol", BASE)
        self.assertIn("symbol!=m_symbol", BASE)
        self.assertIn("symbol!=m_symbol || magic!=m_magic", BASE)

    def test_portfolio_owner_initializes_each_symbol_registry(self):
        self.assertIn("CRestartRecovery m_registries[]", REGISTRY)
        self.assertIn("StringSplit(csvSymbols", REGISTRY)
        self.assertIn("m_registries[m_count].Init(eaName,symbol,magic)", REGISTRY)

    def test_open_setup_writes_dispatch_by_symbol(self):
        record = REGISTRY[REGISTRY.index("bool RecordOpenSetup("):REGISTRY.index("bool RemoveOpenSetup(")]
        self.assertIn("FindSymbol(symbol)", record)
        self.assertIn("m_registries[index].RecordOpenSetup", record)
        self.assertIn("RESTART_SETUP_SYMBOL_OUTSIDE_CONFIGURED_PORTFOLIO", record)

    def test_ticket_and_identifier_removals_search_all_symbol_ledgers(self):
        self.assertIn("int FindOwnerByTicket(const ulong ticket)", REGISTRY)
        self.assertIn("int FindOwnerByIdentifier(const ulong positionIdentifier)", REGISTRY)
        self.assertIn("DUPLICATE_RESTART_TICKET_ACROSS_SYMBOLS", REGISTRY)
        self.assertIn("DUPLICATE_RESTART_POSITION_IDENTIFIER_ACROSS_SYMBOLS", REGISTRY)

    def test_reconcile_all_aggregates_every_symbol_and_checks_magic(self):
        reconcile = REGISTRY[REGISTRY.index("bool ReconcileAll("):REGISTRY.index("int RegistryCount(")]
        self.assertIn("magic!=m_magic", reconcile)
        self.assertIn("for(int i=0;i<m_count;i++)", reconcile)
        self.assertIn("m_registries[i].Reconcile(m_symbols[i],magic", reconcile)
        self.assertIn("matchedOut+=matched", reconcile)
        self.assertIn("untrackedOut+=untracked", reconcile)
        self.assertIn("staleRemovedOut+=stale", reconcile)

    def test_ea_uses_portfolio_recovery_and_reconciles_all_selected_symbols(self):
        self.assertIn('#include <AutopsyX/MultiSymbolRestartRecovery.mqh>', EA)
        self.assertIn('CMultiSymbolRestartRecovery g_restartRecovery;', EA)
        self.assertIn('g_restartRecovery.Init("FlipDemon_Extreme_HFT",portfolioSymbols,InpMagicNumber)', EA)
        self.assertIn('g_restartRecovery.ReconcileAll(InpMagicNumber,recoveryMatched,recoveryUntracked,recoveryStale,false)', EA)


if __name__ == "__main__":
    unittest.main(verbosity=2)
