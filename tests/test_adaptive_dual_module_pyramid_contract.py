from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = ROOT / "MQL5/Experts/AutopsyX/Adaptive_DualModule_Pyramid.mq5"
DOC = ROOT / "docs/ADAPTIVE_DUAL_MODULE_PYRAMID.md"


class AdaptiveDualModuleContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = EA.read_text(encoding="utf-8")
        cls.doc = DOC.read_text(encoding="utf-8")

    def test_selected_chart_symbol_and_independent_module_switches(self):
        self.assertIn("g_symbol=_Symbol;", self.source)
        self.assertIn("InpEnableModuleA=true", self.source)
        self.assertIn("InpEnableModuleB=true", self.source)
        self.assertIn("InpMagicA=26121311", self.source)
        self.assertIn("InpMagicB=26121312", self.source)

    def test_module_a_ma_retest_trend_and_atr_pyramiding(self):
        self.assertIn("TrendSignalA(", self.source)
        self.assertIn("RetestSignalA(", self.source)
        self.assertIn("InpRetestATRDistanceA=0.30", self.source)
        self.assertIn("InpAddATRStepA=1.00", self.source)
        self.assertIn("InpAddStepWidenA=0.25", self.source)
        self.assertIn("InpAddLotMultiplierA=1.30", self.source)
        self.assertIn("InpAddLotMultiplierCapA=1.50", self.source)

    def test_module_b_williams_reversal_is_separate(self):
        self.assertIn("ReversalSignalB(", self.source)
        self.assertIn("iWPR(", self.source)
        self.assertIn("InpOversoldLevelB=-95.0", self.source)
        self.assertIn("InpOverboughtLevelB=-5.0", self.source)
        self.assertIn("InpMagicB", self.source)
        self.assertIn("InpAddRiskBudgetPercentB", self.source)

    def test_volume_precision_follows_broker_step(self):
        self.assertIn("while(digits<8", self.source)
        self.assertIn("NormalizeDouble(step,digits)", self.source)

    def test_equity_and_stop_distance_size_orders(self):
        self.assertIn("ACCOUNT_EQUITY", self.source)
        self.assertIn("OrderCalcProfit", self.source)
        self.assertIn("LotsFromRisk(", self.source)
        self.assertIn("AccountInfoDouble(ACCOUNT_EQUITY)*InpInitialRiskPercentA/100.0", self.source)
        self.assertIn("AccountInfoDouble(ACCOUNT_EQUITY)*InpInitialRiskPercentB/100.0", self.source)
        self.assertNotIn("InpMaxRiskPercentPerBasket", self.source)

    def test_fixed_two_percent_basket_ceiling_is_removed(self):
        self.assertNotIn("InpMaxRiskPercentPerBasket", self.source)
        self.assertIn("equity*riskBudgetPercent/100.0", self.source)
        self.assertIn("AccountInfoDouble(ACCOUNT_EQUITY)*riskBudgetPercent/100.0", self.source)

    def test_limits_and_costs_are_explicit(self):
        self.assertIn("InpMaxTotalLotsA=10.0", self.source)
        self.assertIn("InpMaxTotalLotsB=5.0", self.source)
        self.assertIn("InpMaxAddsA=4", self.source)
        self.assertIn("InpMaxAddsB=2", self.source)
        self.assertIn("InpMaxSpreadPoints=40", self.source)
        self.assertIn("InpDailyLossLimitPercent=3.0", self.source)
        self.assertIn("POSITION_SWAP", self.source)
        self.assertIn("DEAL_COMMISSION", self.source)
        self.assertIn("DEAL_FEE", self.source)

    def test_disabled_module_positions_remain_managed(self):
        self.assertIn("Existing positions remain protected even when a module is switched off", self.source)
        self.assertIn("if(!allowAdds || (moduleA && !InpEnableModuleA) || (!moduleA && !InpEnableModuleB)) return;", self.source)

    def test_daily_loss_lock_is_persisted_across_restarts(self):
        self.assertIn("AXDM_D_", self.source)
        self.assertIn("_LOCK", self.source)
        self.assertIn("_EQUITY", self.source)


    def test_basket_risk_call_matches_declared_signature(self):
        self.assertIn("double basketRisk=BasketRiskMoney(b,dir);", self.source)
        self.assertNotIn("BasketRiskMoney(b,magic,dir)", self.source)

    def test_automatic_stop_modification_and_ma_trailing_are_removed(self):
        for token in ("InpEnableMAStopTrail", "ModifyBasketStops", "PositionModify(",
                      "TRAIL_PROTECTION_UNCONFIRMED", "STOP_MODIFY_REJECTED", "STOP_VERIFY_FAILED"):
            self.assertNotIn(token, self.source)
        self.assertIn("POSITION_SL", self.source)
        self.assertIn("SYMBOL_TRADE_STOPS_LEVEL", self.source)

    def test_order_fills_are_reconciled_against_live_positions(self):
        self.assertIn("double ModuleLots(", self.source)
        self.assertIn("afterLots-beforeLots", self.source)
        self.assertIn("EXECUTION_QUARANTINED", self.source)
        self.assertIn("TRADE_RETCODE_TIMEOUT", self.source)
        self.assertIn("TRADE_RETCODE_CONNECTION", self.source)
        self.assertIn("BLOCKED_EXECUTION_QUARANTINE", self.source)

    def test_terminal_state_keys_are_account_and_server_scoped(self):
        self.assertIn('AXDM_D_%I64u_%I64u', self.source)
        self.assertIn('AXDM_R_%I64u_%I64u_%I64u', self.source)
        self.assertIn('ulong TextHash(const string value)', self.source)

    def test_hedging_account_is_required_for_module_isolation(self):
        self.assertIn("ACCOUNT_MARGIN_MODE_RETAIL_HEDGING", self.source)
        self.assertNotIn("if(!InpRequireHedgingAccount ||", self.source)

    def test_initial_entries_respect_module_total_lot_caps(self):
        self.assertIn("double maxAllowed=InpMaxTotalLotsA;", self.source)
        self.assertIn("InpMaxTotalLotsB-existingLots", self.source)

    def test_protection_is_checked_each_tick_and_adds_remain_new_bar_gated(self):
        self.assertIn("bool newBar=NewBar();", self.source)
        self.assertIn("const bool allowAdds", self.source)
        self.assertIn("if(!allowAdds", self.source)
        self.assertNotIn("TRAIL_PROTECTION_UNCONFIRMED", self.source)

    def test_missing_ticket_stop_invalidates_basket_stop(self):
        self.assertIn("everyTicketHasStop", self.source)
        self.assertIn("b.stop=(everyTicketHasStop?", self.source)

    def test_initial_and_add_stop_prices_are_validated(self):
        self.assertIn("INVALID_INITIAL_OR_ADD_STOP", self.source)
        self.assertIn("SYMBOL_TRADE_STOPS_LEVEL", self.source)

    def test_indicator_initialization_failure_releases_created_handles(self):
        self.assertIn("if(g_maA!=INVALID_HANDLE) IndicatorRelease(g_maA);", self.source)

    def test_daily_loss_baseline_is_shared_across_instances(self):
        self.assertIn("datetime serverNow=TimeTradeServer();", self.source)
        self.assertIn("if(serverNow<=0) return(false);", self.source)
        self.assertIn('GlobalVariableGet(g_dailyPrefix+"_EQUITY")', self.source)
        self.assertIn('GlobalVariableGet(g_dailyPrefix+"_LOCK")', self.source)

    def test_pre_order_intent_journal_is_flushed_and_reconciled(self):
        self.assertIn("bool WriteOrderJournal(", self.source)
        self.assertIn("if(!WriteOrderJournal(", self.source)
        self.assertIn("durable intent journal write failed", self.source)
        self.assertIn("if(GlobalVariableSet(RKey(magic),initialRisk)==0)", self.source)
        self.assertIn("WriteOrderJournal(", self.source)
        self.assertIn("GlobalVariablesFlush();", self.source)
        self.assertIn("ReconcileStartupModule(", self.source)
        self.assertIn("STARTUP_ORDER_AMBIGUOUS", self.source)
        self.assertIn("AXJ_%I64u_%I64u_%I64u_%s", self.source)

    def test_initial_r_is_persisted_inside_confirmed_order_path(self):
        self.assertIn("if(initialOrder)", self.source)
        self.assertIn("if(GlobalVariableSet(RKey(magic),initialRisk)==0)", self.source)

    def test_break_even_management_is_removed_and_post_fill_risk_is_rechecked(self):
        self.assertNotIn("CombinedBreakEven", self.source)
        self.assertNotIn("BASKET_BE_CONFIRMED", self.source)
        self.assertNotIn("CRITICAL_BASKET_BE_UNCONFIRMED", self.source)
        self.assertIn("POST_FILL_RISK_BUDGET_BREACH", self.source)
        self.assertIn("double postFillRisk=BasketRiskMoney(after,dir);", self.source)

    def test_existing_protective_stops_are_not_automatically_moved(self):
        self.assertNotIn("PositionModify(", self.source)
        self.assertNotIn("TRADE_ACTION_SLTP", self.source)

    def test_stop_prices_align_to_symbol_tick_size(self):
        self.assertIn("SYMBOL_TRADE_TICK_SIZE", self.source)
        self.assertIn("NormalizeStopPrice(", self.source)

    def test_basket_risk_rejects_wrong_side_or_wrong_direction_stops(self):
        self.assertIn("sl>=open", self.source)
        self.assertIn("sl<=open", self.source)

    def test_documentation_discloses_validation_gaps(self):
        self.assertIn("MetaEditor compile: NOT RUN", self.doc)
        self.assertIn("Strategy Tester: NOT RUN", self.doc)
        self.assertIn("No performance metrics are claimed", self.doc)
        self.assertIn("3x", self.doc)
        self.assertIn("1.3x", self.doc)

    def test_no_break_even_or_trailing_stop_implementation_remains(self):
        for token in ("CombinedBreakEven", "break-even", "BE=", "InpEnableMAStopTrail",
                      "ModifyBasketStops", "TRAIL_PROTECTION_UNCONFIRMED", "PositionModify("):
            self.assertNotIn(token, self.source)

    def test_stop_is_tick_aligned_before_initial_and_add_risk_sizing(self):
        entry_a = self.source.split("void TryEntryA()", 1)[1].split("void TryEntryB()", 1)[0]
        entry_b = self.source.split("void TryEntryB()", 1)[1].split("int CountModuleBaskets()", 1)[0]
        add_path = self.source.split("void ManageAddsAndProtection(", 1)[1]
        self.assertLess(entry_a.index("stop=NormalizeStopPrice(stop,dir);"), entry_a.index("LotsFromRisk("))
        self.assertLess(entry_b.index("stop=NormalizeStopPrice(stop,dir);"), entry_b.index("LotsFromRisk("))
        self.assertIn("double nextStop=NormalizeStopPrice(b.stop,dir);", add_path)
        self.assertLess(add_path.index("double nextStop=NormalizeStopPrice(b.stop,dir);"), add_path.index("LotsFromRisk("))


if __name__ == "__main__":
    unittest.main()
