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

    def test_two_of_three_higher_timeframes_must_support_the_held_trend(self):
        holding = EA[EA.index("bool AxHoldingThesisInvalidated("):EA.index("bool AxMacroConfirmedStructureExit(")]
        for tf in ("W1", "D1", "H4"):
            self.assertIn(f"g_holdingStructure{tf}.SnapshotValid()", holding)
        self.assertIn("alignedStructureCount<2 && opposingStructureCount<2", holding)
        self.assertIn("return(opposingStructureCount==3);", holding)
        self.assertIn("alignedStructureCount++", holding)
        self.assertIn("opposingStructureCount++", holding)
        self.assertIn("AxHoldingThesisInvalidated(live.direction)", EA)
        self.assertIn("AxHoldingThesisInvalidated(g_posState.dir)", EA)

    def test_missing_history_does_not_force_exit_but_valid_mixed_structure_does(self):
        holding = EA[EA.index("bool AxHoldingThesisInvalidated("):EA.index("bool AxMacroConfirmedStructureExit(")]
        self.assertIn("!g_holdingStructureW1.SnapshotValid()", holding)
        self.assertIn("!g_holdingStructureD1.SnapshotValid()", holding)
        self.assertIn("!g_holdingStructureH4.SnapshotValid()", holding)
        self.assertIn("return(false);", holding)
        self.assertIn("Valid neutral/mixed reads are.", holding)
    def test_only_campaign_thesis_invalidation_is_strategy_exit_authority(self):
        self.assertNotIn("g_flip.Evaluate(", EA)
        self.assertNotIn("g_exit.CheckBreakEven(", EA)
        self.assertNotIn("RecordBreakEven(", EA)
        self.assertNotIn("mom.PersistentBear()", EXIT)
        self.assertNotIn("micro.TickImbalance()", EXIT)
        self.assertNotIn("AX_VWAP_EXIT_CONFIRMED_CROSS", EXIT)
        self.assertIn("if(campaignThesisInvalidated)", EXIT)
        self.assertIn("AX_EXIT_TREND_QUALIFICATION_LOST", EXIT)

    def test_no_fixed_target_or_holding_clock_and_no_partial_profit_exit(self):
        self.assertNotIn("InpDynamicTpRR", EA)
        self.assertIn("tpPriceOut=0.0;", EXIT)
        self.assertNotIn("m_dynamicTpRR", EXIT)
        self.assertNotIn("m_maxHoldSeconds", EXIT)
        self.assertNotIn("m_spreadAbnormalMult", EXIT)
        self.assertNotIn("m_opposingExitConfidence", EXIT)
        self.assertIn("InpMaxHoldSeconds          = 0", EA)
        self.assertNotIn("#define AX_ENABLE_PARTIAL_PROFIT_EXITS", EA)
        self.assertNotIn("void AxExecutePartialClose(", EA)
        self.assertNotIn("g_exec.ClosePartial(", EA)
        self.assertNotIn("PositionClosePartial(", EA)
        self.assertNotIn("AxRetryPendingPartialClose();", EA)
        self.assertIn("AxRecoverLockedPartialCloseActions()", EA)

    def test_chandelier_is_not_a_live_exit_or_trailing_stop_authority(self):
        self.assertNotIn("AX_EXIT_CHANDELIER_EXIT", EA)
        self.assertNotIn("decision.reason=AX_EXIT_CHANDELIER_EXIT", EA)
        self.assertNotIn("dec.reason=AX_EXIT_CHANDELIER_EXIT", EA)
        self.assertNotIn("PositionModify(", EA)
        self.assertNotIn("ModifyStopsByTicket(", EA)
        self.assertNotIn("AxManageHedgingTrailingTickets(", EA)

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
