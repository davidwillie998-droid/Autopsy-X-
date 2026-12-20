"""Source contracts for portfolio-owned hedging close ledgers."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
FULL = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolHedgingFullCloseLedger.mqh").read_text(encoding="utf-8")
PARTIAL = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolHedgingPartialCloseLedger.mqh").read_text(encoding="utf-8")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


class MultiSymbolHedgingCloseLedgerTests(unittest.TestCase):
    def test_full_close_ledger_is_partitioned_by_configured_symbol(self):
        self.assertIn("CHedgingFullCloseLedger m_ledgers[]", FULL)
        self.assertIn("StringSplit(csvSymbols", FULL)
        self.assertIn("m_ledgers[m_count].Init(eaName,symbol,magic)", FULL)
        record = FULL[FULL.index("bool Record("):FULL.index("bool Find(")]
        self.assertIn("record.magic!=m_magic", record)
        self.assertIn("FindSymbol(record.symbol)", record)
        self.assertIn("m_ledgers[index].Record(record)", record)

    def test_full_close_lookup_rejects_duplicate_position_ownership(self):
        lookup = FULL[FULL.index("bool Find("):FULL.index("int Count(")]
        self.assertIn("bool found=false", lookup)
        self.assertIn("if(found) return(false)", lookup)

    def test_partial_close_ledger_is_partitioned_by_configured_symbol(self):
        self.assertIn("CHedgingPartialCloseLedger m_ledgers[]", PARTIAL)
        self.assertIn("StringSplit(csvSymbols", PARTIAL)
        self.assertIn("m_ledgers[m_count].Init(eaName,symbol,magic)", PARTIAL)
        record = PARTIAL[PARTIAL.index("bool Record("):PARTIAL.index("bool Find(")]
        self.assertIn("record.magic!=m_magic", record)
        self.assertIn("FindSymbol(record.symbol)", record)
        self.assertIn("m_ledgers[index].Record(record)", record)

    def test_partial_deal_lookup_and_last_deal_are_position_scoped(self):
        self.assertIn("bool Find(const ulong positionIdentifier,const ulong dealTicket", PARTIAL)
        self.assertIn("int FindOwner(const ulong positionIdentifier)", PARTIAL)
        self.assertIn("if(owner>=0 && owner!=i)", PARTIAL)
        self.assertIn("return(m_ledgers[owner].LastDealTicket(positionIdentifier))", PARTIAL)

    def test_ea_initializes_both_close_ledgers_for_the_portfolio(self):
        self.assertIn('#include <AutopsyX/MultiSymbolHedgingFullCloseLedger.mqh>', EA)
        self.assertIn('#include <AutopsyX/MultiSymbolHedgingPartialCloseLedger.mqh>', EA)
        self.assertIn('CMultiSymbolHedgingFullCloseLedger g_hedgingFullCloseLedger;', EA)
        self.assertIn('CMultiSymbolHedgingPartialCloseLedger g_hedgingPartialCloseLedger;', EA)
        self.assertIn('g_hedgingFullCloseLedger.Init(\n                                    "FlipDemon_Extreme_HFT",portfolioSymbols,InpMagicNumber)', EA)
        self.assertIn('g_hedgingPartialCloseLedger.Init(\n                                  "FlipDemon_Extreme_HFT",portfolioSymbols,InpMagicNumber)', EA)


if __name__ == "__main__":
    unittest.main(verbosity=2)
