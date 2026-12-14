import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text()
EXIT = (ROOT / "MQL5/Include/AutopsyX/ExitEngine.mqh").read_text()
MACRO = (ROOT / "MQL5/Include/AutopsyX/MacroSwingHoldingIntelligence.mqh").read_text()


class SwingHoldingAuthorityContract(unittest.TestCase):
    def test_dedicated_closed_bar_readers_exist_for_all_holding_timeframes(self):
        for tf in ("W1", "D1", "H4", "H1"):
            self.assertIn(f"g_holdingStructure{tf}.Init(_Symbol,PERIOD_{tf},300)", EA)
            self.assertIn(f"g_holdingStructure{tf}.Update()", EA)

    def test_exit_requires_all_three_primary_timeframes_to_confirm_reversal(self):
        self.assertIn("w1==AX_STRUCT_TREND_BEARISH", EA)
        self.assertIn("d1==AX_STRUCT_TREND_BEARISH", EA)
        self.assertIn("h4==AX_STRUCT_TREND_BEARISH", EA)
        self.assertIn("w1==AX_STRUCT_TREND_BULLISH", EA)
        self.assertIn("d1==AX_STRUCT_TREND_BULLISH", EA)
        self.assertIn("h4==AX_STRUCT_TREND_BULLISH", EA)
        self.assertIn("AxHoldingThesisInvalidated(live.direction)", EA)
        self.assertIn("AxHoldingThesisInvalidated(g_posState.dir)", EA)

    def test_missing_or_mixed_higher_timeframe_data_is_not_an_exit(self):
        self.assertIn("w1==AX_STRUCT_TREND_UNDEFINED", EA)
        self.assertIn("d1==AX_STRUCT_TREND_UNDEFINED", EA)
        self.assertIn("h4==AX_STRUCT_TREND_UNDEFINED", EA)
        self.assertIn("return(false);", EA[EA.index("bool AxHoldingThesisInvalidated"):EA.index("double AxRiskPercentForMode")])

    def test_intraday_exit_triggers_and_automatic_flip_are_not_live_authority(self):
        self.assertNotIn("g_flip.Evaluate(", EA)
        self.assertNotIn("g_exit.CheckBreakEven(", EA)
        self.assertNotIn("RecordBreakEven(", EA)
        self.assertNotIn("mom.PersistentBear()", EXIT)
        self.assertNotIn("micro.TickImbalance()", EXIT)
        self.assertNotIn("AX_VWAP_EXIT_CONFIRMED_CROSS", EXIT)
        self.assertIn("if(structureConfirmsReversal)", EXIT)

    def test_no_fixed_target_or_holding_clock_and_no_partial_profit_exit(self):
        self.assertNotIn("InpDynamicTpRR", EA)
        self.assertIn("double tpDist = 0.0;", EXIT)
        self.assertIn("InpMaxHoldSeconds          = 0", EA)
        self.assertNotIn("#define AX_ENABLE_PARTIAL_PROFIT_EXITS", EA)
        self.assertNotIn("void AxExecutePartialClose(", EA)
        self.assertNotIn("g_exec.ClosePartial(", EA)
        self.assertIn("AxRetryPendingPartialClose();", EA)

    def test_chandelier_is_not_a_live_exit_or_trailing_stop_authority(self):
        self.assertNotIn("AX_EXIT_CHANDELIER_EXIT", EA)
        self.assertNotIn("decision.reason=AX_EXIT_CHANDELIER_EXIT", EA)
        self.assertNotIn("dec.reason=AX_EXIT_CHANDELIER_EXIT", EA)
        self.assertIn("Automatic break-even and post-entry stop modification are disabled.", EA)

    def test_initial_broker_protective_stop_is_preserved(self):
        self.assertIn("InpEmergencySlPoints", EA)
        self.assertIn("ComputeInitialStops", EA)
        self.assertIn("brokerSl<=0.0", EA)

    def test_cot_evidence_is_commercial_only_and_history_is_completed(self):
        self.assertIn('StringFind(cotSource,"COMMERCIAL")<0', MACRO)
        self.assertIn("item.periodEndTime>asOf", MACRO)
        self.assertIn("item.sampleCount<m_minCompletedHistorySamples", MACRO)
        self.assertIn("AX_MACRO_SWING_COT_POSITIONING", MACRO)


if __name__ == "__main__":
    unittest.main()
