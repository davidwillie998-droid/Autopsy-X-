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


if __name__ == "__main__":
    unittest.main(verbosity=2)
