"""Trend-direction and independent chart-symbol execution contracts."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
DOC = (ROOT / "docs/FLIPDEMON_TREND_AND_MULTI_SYMBOL_EXECUTION.md").read_text(encoding="utf-8")


def function_body(source, signature, next_signature):
    start = source.index(signature)
    end = source.index(next_signature, start)
    return source[start:end]


class TrendAndMultiSymbolExecutionTests(unittest.TestCase):
    def test_every_entry_route_hits_hard_w1_d1_h4_direction_gate_before_sizing(self):
        entry = function_body(EA, "bool AxAttemptEntry(", "bool AxAttemptPyramidNettingAdd(")
        gate = entry.index("if(!AxHtfConfluenceOk(dir))")
        sizing = entry.index("CalculateLotSizeFromMoney")
        broker = entry.index("g_brokerCompatibility.Capture")
        self.assertLess(gate, sizing)
        self.assertLess(gate, broker)
        self.assertIn("W1/D1/H4 trend stack", entry)

    def test_trend_authority_rejects_opposite_or_unavailable_direction(self):
        gate = function_body(EA, "bool AxHtfConfluenceOk(", "double AxOrderFlowRegimeMultiplier(")
        self.assertIn("g_w1Institutional.AllowsDirection(dir)", gate)
        self.assertIn("g_d1Institutional.AllowsDirection(dir)", gate)
        self.assertIn("g_h4TrendBreakout.AllowsDirection(dir)", gate)
        self.assertIn("g_precisionEntry.AllowsDirection(dir)", gate)

    def test_entry_funnel_does_not_serialize_other_symbols_on_global_position_flag(self):
        entry = function_body(EA, "bool AxAttemptEntry(", "bool AxAttemptPyramidNettingAdd(")
        self.assertNotIn("g_haveOpenPosition", entry)
        self.assertNotIn("PositionsTotal()", entry)
        self.assertIn("AxHasForeignPositionOnSymbol(gateReason)", entry)

    def test_one_chart_scans_and_executes_selected_symbols_through_portfolio_controller(self):
        tick = function_body(EA, "void AxProcessTick(void)", "void OnTick(void)")
        portfolio = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolPortfolioContext.mqh").read_text(encoding="utf-8")
        timer = EA[EA.index("void OnTimer(void)"): ]
        self.assertIn("g_md.OnTickUpdate()", tick)
        self.assertIn("g_hedgingPositionManager.RefreshAll(InpMagicNumber)", tick)
        self.assertIn("InpPortfolioSymbols", EA)
        self.assertIn("GetSnapshotAt", portfolio)
        self.assertIn("AxExecutePortfolioOpportunity(selectedOpportunity);", timer)
        self.assertIn("g_multiSymbolEntryController.Execute(", EA)
        self.assertIn("optional distributed reservation", DOC)
        self.assertIn("symbol-partitioned position, restart, virtual-exit, campaign and close ledgers", DOC)

    def test_each_symbol_uses_its_own_exit_authority_and_campaign_scope(self):
        exit_manager = function_body(EA, "bool AxManageHedgingSignalExitTickets(", "// Forward declaration: the exact-ticket close implementation follows")
        self.assertIn("if(live.symbol==_Symbol && g_multiSymbolPortfolio.SymbolCount()<=1)", exit_manager)
        self.assertIn("g_multiSymbolPortfolio.EvaluateHoldingExit(", exit_manager)
        self.assertIn("exitCampaignId=saved.state.campaignId;", exit_manager)
        self.assertIn("candidate.symbol!=exitSymbol", exit_manager)
        self.assertIn("candidateState.state.campaignId!=exitCampaignId", exit_manager)
        close_helper = function_body(EA, "bool AxCloseHedgingPositionByTicket(", "bool AxManageHedgingVirtualExitTickets(")
        self.assertIn("g_multiSymbolExecutionRouter.ClosePosition(", close_helper)
        self.assertNotIn("live.symbol!=_Symbol", close_helper)

    def test_countertrend_signal_is_blocked_not_flipped(self):
        entry = function_body(EA, "bool AxAttemptEntry(", "bool AxAttemptPyramidNettingAdd(")
        gate = entry.index("if(!AxHtfConfluenceOk(dir))")
        self.assertIn("return(false);", entry[gate:gate + 600])
        self.assertNotIn("dir=(dir==AX_DIR_BUY)?AX_DIR_SELL:AX_DIR_BUY", entry)


if __name__ == "__main__":
    unittest.main(verbosity=2)
