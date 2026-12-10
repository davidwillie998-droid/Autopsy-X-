"""Source contracts for portfolio-owned pyramid campaign persistence."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
REGISTRY = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolPyramidCampaignRegistry.mqh").read_text(encoding="utf-8")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


class MultiSymbolPyramidCampaignRegistryTests(unittest.TestCase):
    def test_campaign_ledgers_are_created_per_configured_symbol(self):
        self.assertIn("CPyramidCampaignRegistry m_registries[]", REGISTRY)
        self.assertIn("StringSplit(csvSymbols", REGISTRY)
        self.assertIn("m_registries[m_count].Init(eaName,symbol,magic)", REGISTRY)
        self.assertIn("FindSymbol(symbol)>=0", REGISTRY)

    def test_live_ticket_recovery_dispatches_using_broker_symbol_and_magic(self):
        reconcile = REGISTRY[REGISTRY.index("bool ReconcileLivePosition("):REGISTRY.index("bool Find(")]
        self.assertIn("PositionSelectByTicket(ticket)", reconcile)
        self.assertIn("PositionGetString(POSITION_SYMBOL)", reconcile)
        self.assertIn("POSITION_MAGIC", reconcile)
        self.assertIn("FindSymbol(symbol)", reconcile)
        self.assertIn("m_registries[index].ReconcileLivePosition(ticket,recoveredOut)", reconcile)

    def test_campaign_writes_are_symbol_routed(self):
        save = REGISTRY[REGISTRY.index("bool Save("):REGISTRY.index("bool GetAt(")]
        self.assertIn("FindSymbol(record.symbol)", save)
        self.assertIn("m_registries[index].Save(record)", save)
        self.assertIn("PYRAMID_SYMBOL_OUTSIDE_CONFIGURED_PORTFOLIO", save)

    def test_duplicate_identifiers_fail_closed(self):
        self.assertIn("if(owner>=0) return(-2)", REGISTRY)
        self.assertIn("DUPLICATE_PYRAMID_IDENTIFIER_ACROSS_SYMBOLS", REGISTRY)

    def test_ea_recovers_all_magic_owned_symbols_without_chart_symbol_filter(self):
        self.assertIn('#include <AutopsyX/MultiSymbolPyramidCampaignRegistry.mqh>', EA)
        self.assertIn('CMultiSymbolPyramidCampaignRegistry g_pyramidCampaignRegistry;', EA)
        self.assertIn('g_pyramidCampaignRegistry.Init("FlipDemon_Extreme_HFT",portfolioSymbols,InpMagicNumber)', EA)
        start = EA.index("if(pyramidRegistryReady)\n     {")
        end = EA.index("g_pyramidReady=(pyramidRegistryReady", start)
        recovery = EA[start:end]
        self.assertIn("PositionGetInteger(POSITION_MAGIC)!=InpMagicNumber", recovery)
        self.assertNotIn("POSITION_SYMBOL)!=_Symbol", recovery)


if __name__ == "__main__":
    unittest.main(verbosity=2)
