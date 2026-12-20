from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]
EA = ROOT / "MQL5/Experts/AutopsyX/CHFJPY_H1_TrendPyramid.mq5"
DOC = ROOT / "docs/CHFJPY_H1_TREND_PYRAMID.md"


class ChfjpyH1PyramidContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = EA.read_text(encoding="utf-8")
        cls.doc = DOC.read_text(encoding="utf-8")

    def test_symbol_timeframe_and_hedging_guard_are_configurable(self):
        self.assertIn('input string InpTradeSymbol="CHFJPY";', self.source)
        self.assertIn('input ENUM_TIMEFRAMES InpSignalTF=PERIOD_H1;', self.source)
        self.assertIn("ACCOUNT_MARGIN_MODE_RETAIL_HEDGING", self.source)

    def test_downtrend_and_pullback_rejection_are_required(self):
        self.assertIn("bool StructureDown(", self.source)
        self.assertIn("bool MASlopeDown()", self.source)
        self.assertIn("bool PullbackSellSignal(", self.source)
        self.assertIn("r[1].close>=r[2].low", self.source)

    def test_adds_are_profit_only_and_use_widening_observed_spacing(self):
        self.assertIn("BasketFloatingNet(p)<=0.0", self.source)
        self.assertIn("InpBaseAddDistancePips=20.0", self.source)
        self.assertIn("InpAdd2DistancePips=31.0", self.source)
        self.assertIn("InpAdd3DistancePips=45.0", self.source)
        self.assertIn("InpAdd4DistancePips=46.0", self.source)
        self.assertIn("InpAddBeyondFourthIncrementPips=8.0", self.source)
        self.assertIn("InpAddBeyondFourthIncrementPips", self.source)
        self.assertIn("InpMaxAdds=4", self.source)

    def test_tapered_lots_remain_bounded_by_risk_and_lot_caps(self):
        self.assertIn("InpFirstAddMultiplier=2.00", self.source)
        self.assertIn("InpMultiplierTaper=0.23", self.source)
        self.assertIn("InpMaxSingleAddLots=10.0", self.source)
        self.assertIn("InpMaxBasketLots=30.0", self.source)
        self.assertIn("InpMaxBasketRiskR=3.00", self.source)
        self.assertIn("InpMaxSingleAddRiskR=0.75", self.source)
        self.assertIn("MathMin(targetLots", self.source)
        self.assertIn("totalRisk>InpMaxBasketRiskR*g_initialRiskMoney", self.source)

    def test_basket_be_daily_loss_spread_swap_and_commission_controls_exist(self):
        self.assertIn("InpBreakEvenAfterAddNumber=2", self.source)
        self.assertIn("InpDailyLossLimitPercent=3.0", self.source)
        self.assertIn("InpMaxSpreadPoints=35", self.source)
        self.assertIn("POSITION_SWAP", self.source)
        self.assertIn("DEAL_COMMISSION", self.source)
        self.assertIn("DEAL_FEE", self.source)

    def test_leg_r_and_retrace_equity_drawdown_diagnostics_exist(self):
        self.assertIn("legR=", self.source)
        self.assertIn("riskPctEquity=", self.source)
        self.assertIn("RETRACE_TO_ENTRY", self.source)
        self.assertIn("equityDrawdown=", self.source)
        self.assertIn("BasketBreakEven(", self.source)

    def test_missing_stop_or_valuation_fails_closed(self):
        self.assertIn("if(p[i].stopLoss<=0.0) return(DBL_MAX);", self.source)
        self.assertIn("if(stopPrice<=0.0) return(DBL_MAX);", self.source)

    def test_test_protocol_refuses_to_invent_performance(self):
        self.assertIn("Expectancy / max drawdown / risk of ruin", self.doc)
        self.assertIn("not run", self.doc.lower())
        self.assertIn("single winning campaign is not evidence", self.doc)


if __name__ == "__main__":
    unittest.main()
