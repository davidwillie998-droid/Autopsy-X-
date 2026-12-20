"""Regression contracts for configured-universe versus chart-symbol execution safety."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
PORTFOLIO = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolPortfolioContext.mqh").read_text(encoding="utf-8")


class ExecutionUniverseGuardTests(unittest.TestCase):
    def test_portfolio_exposes_exact_symbol_membership(self):
        self.assertIn("bool ContainsSymbol(const string symbol) const", PORTFOLIO)
        self.assertIn("FindSymbol(symbol)>=0", PORTFOLIO)

    def test_single_symbol_execution_requires_chart_symbol_in_universe(self):
        guard_start = EA.index("if(g_multiSymbolPortfolio.SymbolCount()==1 &&")
        guard_end = EA.index("// PAPER has an independent virtual-fill journal", guard_start)
        guard = EA[guard_start:guard_end]
        self.assertIn("!g_multiSymbolPortfolio.ContainsSymbol(_Symbol)", guard)
        self.assertIn("return(INIT_FAILED)", guard)

    def test_off_chart_scan_remains_available_in_analysis_only(self):
        self.assertIn("if(g_multiSymbolPortfolio.SymbolCount()==1 &&", EA)
        self.assertIn("InpExecutionMode!=AX_EXEC_ANALYSIS_ONLY", EA)
        self.assertIn("ANALYSIS_ONLY for off-chart scanning", EA)

    def test_entry_requires_symbol_owned_direction_authority(self):
        start = EA.index("bool AxAttemptEntry(")
        end = EA.index("void AxProcessTick(void)", start)
        entry = EA[start:end]
        self.assertIn("AxFinalDirectionalConfirmation(_Symbol,dir,finalConfirmationReason)", entry)
        helper_start = EA.index("bool AxFinalDirectionalConfirmation(")
        helper_end = EA.index("\nbool ", helper_start + 1)
        helper = EA[helper_start:helper_end]
        self.assertIn("g_multiSymbolPortfolio.IsInitialized()", helper)
        self.assertIn("g_multiSymbolPortfolio.SignalAllowsDirection(symbol,direction)", helper)

    def test_multi_symbol_startup_is_not_bound_to_the_chart_symbol(self):
        broker = (ROOT / "MQL5/Include/AutopsyX/BrokerCompatibility.mqh").read_text(encoding="utf-8")
        self.assertIn("AxConfiguredPortfolioSymbolCount()>1", EA)
        self.assertIn("g_brokerCompatibility.CaptureAccountOnly(g_brokerSnapshot)", EA)
        self.assertIn("bool CaptureAccountOnly(SAxBrokerCompatibilitySnapshot &out) const", broker)
        self.assertIn("HEDGING_TICKET_LIFECYCLE_ACTIVE", broker)
        self.assertIn("out.positionManagementCapability=AX_CAPABILITY_SUPPORTED;", broker)
        self.assertIn("bool chartExecutionRequired=(g_multiSymbolPortfolio.SymbolCount()<=1);", EA)

    def test_live_and_paper_portfolio_modes_have_separate_execution_routes(self):
        self.assertIn(
            "if(InpExecutionMode==AX_EXEC_PAPER)",
            EA,
        )
        self.assertIn("g_multiSymbolPaperExecution.Init(portfolioSymbols,InpMagicNumber)", EA)
        self.assertIn("AxExecutePortfolioPaperOpportunity(selectedOpportunity", EA)
        self.assertIn("CanEnterPaperDirection(opportunity.direction,gateReason)", EA)
        self.assertIn("AxExecutePortfolioOpportunity(selectedOpportunity);", EA)
        live_start = EA.index("bool AxExecutePortfolioOpportunity(")
        live_body = EA[live_start:EA.index("void AxReconcileAccountRiskOnTimer(", live_start)]
        self.assertIn(
            "if(AccountInfoInteger(ACCOUNT_TRADE_MODE)!=ACCOUNT_TRADE_MODE_DEMO)",
            live_body,
        )
        self.assertIn(
            "FLIPDEMON PORTFOLIO LIVE BLOCKED: demo account required",
            live_body,
        )


if __name__ == "__main__":
    unittest.main(verbosity=2)
