from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]
EA = ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"


class MultiSymbolBreakEvenMetadataContract(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = EA.read_text(encoding="utf-8")
        start = cls.source.index("bool AxManageHedgingBreakEvenTickets(void)")
        end = cls.source.index("//====================================================================\n// MAIN TICK LOOP", start)
        cls.function = cls.source[start:end]

    def test_all_broker_metadata_is_resolved_for_the_live_position_symbol(self):
        for prop in (
            "SYMBOL_POINT",
            "SYMBOL_TRADE_TICK_SIZE",
            "SYMBOL_DIGITS",
            "SYMBOL_TRADE_STOPS_LEVEL",
            "SYMBOL_TRADE_FREEZE_LEVEL",
        ):
            self.assertIn(f"SymbolInfo", self.function)
            self.assertRegex(
                self.function,
                rf"SymbolInfo(?:Double|Integer)\(live\.symbol,\s*{prop}\)",
                msg=f"{prop} must come from the position's own symbol",
            )

    def test_break_even_manager_never_uses_chart_symbol_contract_metadata(self):
        self.assertNotRegex(
            self.function,
            r"SymbolInfo(?:Double|Integer)\(_Symbol,\s*SYMBOL_(?:POINT|TRADE_TICK_SIZE|DIGITS|TRADE_STOPS_LEVEL|TRADE_FREEZE_LEVEL)\)",
        )

    def test_per_symbol_metadata_is_validated_before_price_calculation(self):
        metadata = self.function.index("SymbolInfoDouble(live.symbol,SYMBOL_POINT)")
        validation = self.function.index("if(point<=0.0 || tickSize<=0.0 || digits<0", metadata)
        calculation = self.function.index("double favorablePoints=", validation)
        self.assertLess(metadata, validation)
        self.assertLess(validation, calculation)


if __name__ == "__main__":
    unittest.main()
