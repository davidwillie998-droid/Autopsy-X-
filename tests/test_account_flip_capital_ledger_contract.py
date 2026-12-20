"""Source contracts for cash-flow-separated account-flip capital accounting."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
LEDGER = (ROOT / "MQL5/Include/AutopsyX/AccountFlipCapitalLedger.mqh").read_text(encoding="utf-8-sig")


class AccountFlipCapitalLedgerContractTests(unittest.TestCase):
    def test_only_buy_and_sell_execution_deals_enter_strategy_pnl(self):
        self.assertIn("bool IsTradeExecutionDeal(const long type) const", LEDGER)
        self.assertIn("type==DEAL_TYPE_BUY || type==DEAL_TYPE_SELL", LEDGER)
        start = LEDGER.index("bool RecordTradeDeal(")
        end = LEDGER.index("// Cash deposits", start)
        record = LEDGER[start:end]
        self.assertIn("!IsTradeExecutionDeal(dealType)", record)

    def test_non_execution_deals_with_ea_magic_are_not_misclassified(self):
        start = LEDGER.index("bool ObserveBrokerDeal(")
        end = LEDGER.index("// Full broker-history replay", start)
        observer = LEDGER[start:end]
        self.assertIn("if(!IsTradeExecutionDeal(type)) return(true);", observer)
        self.assertIn("if(dealMagic!=m_magic) return(true);", observer)

    def test_history_replay_uses_the_same_strict_trade_classification(self):
        start = LEDGER.index("bool ReconcileHistory(")
        end = LEDGER.index("double RealizedNet(", start)
        replay = LEDGER[start:end]
        self.assertIn("dealMagic==m_magic && IsTradeExecutionDeal(type)", replay)
        self.assertIn("else if(IsExternalAdjustment(type))", replay)

    def test_attached_trade_costs_are_included_and_external_flows_separated(self):
        self.assertIn("m_realizedNet+=r.profit+r.swap+r.commission+r.fee;", LEDGER)
        self.assertIn("m_externalFlows+=r.externalFlow;", LEDGER)
        self.assertIn("r.externalFlow=HistoryDealGetDouble(ticket,DEAL_PROFIT);", LEDGER)

    def test_account_flip_engine_uses_persistent_realized_growth_baseline(self):
        engine = (ROOT / "MQL5/Include/AutopsyX/AccountFlipEngine.mqh").read_text(encoding="utf-8-sig")
        self.assertIn("bool BindCapitalLedger(const double realizedNet,const double externalFlows)", engine)
        self.assertIn('m_persistKey+"_GR"', engine)
        self.assertIn('m_persistKey+"_GE"', engine)
        self.assertIn("m_growthCurrentRealized-m_growthBaselineRealized", engine)
        self.assertIn("m_growthCurrentExternal-m_growthBaselineExternal", engine)
        self.assertIn("bool GrowthEvidenceReady(void) const", engine)
        self.assertNotIn("realizedNet+1.0e-8<m_growthCurrentRealized", engine)

    def test_main_ea_binds_and_refreshes_growth_from_capital_ledger(self):
        main = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8-sig")
        self.assertIn("g_accountFlip.BindCapitalLedger(g_accountFlipCapitalLedger.RealizedNet()", main)
        self.assertIn("g_accountFlip.RefreshCapitalLedger(g_accountFlipCapitalLedger.RealizedNet()", main)

    def test_progressive_growth_scales_all_existing_opportunity_routes(self):
        main = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8-sig")
        start = main.index("bool AxCalculateOpportunityAllocation(")
        end = main.index("\nbool AxAdaptiveSurvivalBudgetWithinCapacity", start)
        helper = main[start:end]
        self.assertIn("g_accountFlip.GrowthEvidenceReady()", helper)
        self.assertIn("g_accountFlip.RealizedGrowthNet()", helper)
        self.assertIn("positiveGrowth/(baselineCapital+positiveGrowth)", helper)
        self.assertIn("(1.0-allocationFraction)*growthParticipation", helper)
        self.assertEqual(main.count("g_opportunityRiskAllocator.Calculate("), 1)
        self.assertEqual(main.count("AxCalculateOpportunityAllocation("), 7)
        self.assertIn("remainingNewRiskMoney*opportunityAllocationFraction", main)


if __name__ == "__main__":
    unittest.main(verbosity=2)
