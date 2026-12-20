import pathlib
import unittest


ROOT = pathlib.Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
PAPER = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolPaperExecution.mqh").read_text(encoding="utf-8")


class PaperTrendInvalidationTests(unittest.TestCase):
    def test_paper_manager_receives_independent_symbol_trend_state(self):
        self.assertIn("const int &trendDirections[]", PAPER)
        self.assertIn("trendDirections[s]!=m_campaigns[i].direction", PAPER)
        self.assertIn('exitReason="HIGHER_TIMEFRAME_TREND_INVALIDATED"', PAPER)

    def test_timer_includes_ready_neutral_symbols_for_existing_campaign_exits(self):
        start = EA.index("void OnTimer(void)")
        end = EA.index("//+------------------------------------------------------------------+", start)
        timer = EA[start:end]
        self.assertIn("paperSnapshot.directionReady", timer)
        self.assertIn("paperTrendDirections[paperCount]=paperTrendDirection", timer)
        self.assertIn("paperSignalDirections[paperCount]=paperDirection", timer)
        self.assertIn("paperSignalDirections,paperTrendDirections", timer)
        self.assertNotIn("if(paperDirection==0) continue;", timer)

    def test_paper_campaign_still_uses_full_close_for_trend_invalidation(self):
        start = PAPER.index("bool Manage(")
        end = PAPER.index("bool CalculateOpenStopRiskMoney", start)
        manage = PAPER[start:end]
        self.assertIn('Close(m_campaigns[i].id,exitPrice,exitReason,commissionPerLot)', manage)
        self.assertIn('exitReason="HIGHER_TIMEFRAME_TREND_INVALIDATED"', manage)


if __name__ == "__main__":
    unittest.main()
