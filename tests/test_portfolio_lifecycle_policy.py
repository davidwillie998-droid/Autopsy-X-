from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]
EA = ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"


def function_body(source: str, signature: str, next_signature: str) -> str:
    start = source.index(signature)
    end = source.index(next_signature, start)
    return source[start:end]


class PortfolioLifecyclePolicyContract(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = EA.read_text(encoding="utf-8")
        cls.partial_recovery = function_body(
            cls.source,
            "bool AxRecoverHedgingPartialCloseAction(",
            "// Rebuild the immutable final-liquidation record",
        )
        cls.partial_manager = function_body(
            cls.source,
            "bool AxManageHedgingPartialCloseTickets(void)",
            "bool AxManageHedgingBreakEvenTickets(void)",
        )
        cls.break_even = function_body(
            cls.source,
            "bool AxManageHedgingBreakEvenTickets(void)",
            "//====================================================================\n// MAIN TICK LOOP",
        )

    def test_off_chart_partial_action_recovery_is_symbol_scoped_not_chart_scoped(self):
        self.assertIn("saved.symbol==\"\"", self.partial_recovery)
        self.assertNotIn("saved.symbol!=_Symbol", self.partial_recovery)
        self.assertIn("SymbolInfoDouble(saved.symbol,SYMBOL_VOLUME_STEP)", self.partial_recovery)

    def test_partial_recovery_revalidates_exact_symbol_magic_and_direction(self):
        self.assertIn("PositionGetString(POSITION_SYMBOL)!=saved.symbol", self.partial_recovery)
        self.assertIn("POSITION_IDENTIFIER)!=saved.positionIdentifier", self.partial_recovery)
        self.assertIn("POSITION_MAGIC)!=InpMagicNumber", self.partial_recovery)
        self.assertIn("PositionGetInteger(POSITION_TYPE)", self.partial_recovery)

    def test_new_hedging_partial_closes_are_disabled(self):
        self.assertIn("return(true);", self.partial_manager)
        self.assertNotIn("ClosePartial(", self.partial_manager)
        self.assertNotIn("BeginPartialCloseAction(", self.partial_manager)

    def test_break_even_does_not_implement_or_depend_on_trailing_stops(self):
        self.assertNotIn("trailingActive", self.break_even)
        self.assertNotIn("trailingStopPrice", self.break_even)
        self.assertIn("ModifyStopsByTicket", self.break_even)

    def test_off_chart_break_even_uses_its_symbol_execution_adapter(self):
        self.assertIn("if(live.symbol==_Symbol)", self.break_even)
        self.assertIn("g_multiSymbolExecutionRouter.ModifyStopsByTicket(", self.break_even)
        self.assertIn('modifyError="SYMBOL_SPECIFIC_EXECUTION_ADAPTER_NOT_READY"', self.break_even)
        self.assertIn("live.symbol,live.ticket,live.positionIdentifier,live.magic", self.break_even)

    def test_portfolio_break_even_runs_for_one_position_as_well_as_multiple(self):
        self.assertIn("if(!AxManageHedgingBreakEvenTickets())", self.source)
        self.assertIn("if(multiSymbolMode && !AxManageHedgingBreakEvenTickets())", self.source)
        self.assertNotIn(
            "g_hedgingPositionManager.HasMultiplePositions() &&\n         !AxManageHedgingBreakEvenTickets()",
            self.source,
        )

    def test_partial_profit_exit_switch_remains_hard_disabled(self):
        self.assertIn("#define AX_ENABLE_PARTIAL_PROFIT_EXITS false", self.source)


if __name__ == "__main__":
    unittest.main()
