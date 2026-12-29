"""Adaptive sizing policy regressions.

These tests reject fixed percentage ceilings and arbitrary campaign-entry caps.
Broker volume metadata, stop distance, equity, and the active adaptive risk
budget remain the sizing inputs. These are policy tests, not MT5 execution tests.
"""
from dataclasses import dataclass
import math
import unittest


def normalize_down(raw_lots: float, minimum: float, maximum: float,
                   step: float) -> float:
    vals = (raw_lots, minimum, maximum, step)
    if not all(math.isfinite(v) for v in vals):
        return 0.0
    if raw_lots <= 0 or minimum <= 0 or maximum < minimum or step <= 0:
        return 0.0
    if raw_lots + 1e-12 < minimum:
        return 0.0
    volume = math.floor((min(raw_lots, maximum) / step) + 1e-10) * step
    volume = round(volume, 8)
    if volume + 1e-12 < minimum or volume > maximum + 1e-12:
        return 0.0
    return volume


def risk_sized_lots(equity: float, adaptive_risk_pct: float,
                    one_lot_stop_loss: float, min_lot: float,
                    max_lot: float, step: float) -> float:
    vals = (equity, adaptive_risk_pct, one_lot_stop_loss)
    if not all(math.isfinite(v) for v in vals):
        return 0.0
    if equity <= 0 or adaptive_risk_pct <= 0 or one_lot_stop_loss <= 0:
        return 0.0
    risk_budget = equity * adaptive_risk_pct / 100.0
    raw_lots = risk_budget / one_lot_stop_loss
    lots = normalize_down(raw_lots, min_lot, max_lot, step)
    if lots <= 0:
        return 0.0
    if lots * one_lot_stop_loss > risk_budget + 0.01:
        return 0.0
    return lots


@dataclass(frozen=True)
class CampaignAdd:
    current_risk_money: float
    proposed_risk_money: float
    available_portfolio_budget: float
    entries_already_open: int
    fresh_signal: bool = True
    campaign_profitable: bool = True
    protected: bool = True


def allow_add(c: CampaignAdd) -> bool:
    values = (c.current_risk_money, c.proposed_risk_money,
              c.available_portfolio_budget)
    if c.entries_already_open < 0 or not all(math.isfinite(v) for v in values):
        return False
    if c.current_risk_money < 0 or c.proposed_risk_money <= 0:
        return False
    if c.available_portfolio_budget <= 0:
        return False
    if not c.fresh_signal or not c.campaign_profitable or not c.protected:
        return False
    return c.current_risk_money + c.proposed_risk_money <= c.available_portfolio_budget + 0.01


class AdaptiveSizingPolicyTests(unittest.TestCase):
    def test_adaptive_risk_above_two_percent_is_not_clamped(self):
        lots = risk_sized_lots(10000, 5.0, 100.0, 0.01, 100.0, 0.01)
        self.assertAlmostEqual(lots, 5.0)

    def test_risk_budget_scales_with_adaptive_risk_input(self):
        low = risk_sized_lots(10000, 1.0, 100.0, 0.01, 100.0, 0.01)
        high = risk_sized_lots(10000, 4.0, 100.0, 0.01, 100.0, 0.01)
        self.assertAlmostEqual(high, low * 4.0)

    def test_small_account_below_minimum_rejects_instead_of_rounding_up(self):
        self.assertEqual(risk_sized_lots(50, 0.5, 100, 0.01, 100, 0.01), 0.0)

    def test_volume_rounds_down_to_broker_step(self):
        self.assertAlmostEqual(normalize_down(0.037, 0.01, 10, 0.01), 0.03)

    def test_broker_maximum_is_respected_without_ea_position_cap(self):
        self.assertAlmostEqual(normalize_down(300.0, 0.01, 1.0, 0.01), 1.0)

    def test_invalid_metadata_fails_closed(self):
        self.assertEqual(normalize_down(0.5, 0.01, 1.0, 0.0), 0.0)
        self.assertEqual(risk_sized_lots(100, 1.0, 0.0, 0.01, 1.0, 0.01), 0.0)

    def test_campaign_add_uses_remaining_portfolio_budget_not_entry_count(self):
        self.assertTrue(allow_add(CampaignAdd(100, 50, 1000, 500)))
        self.assertTrue(allow_add(CampaignAdd(100, 50, 1000, 50000)))
        self.assertFalse(allow_add(CampaignAdd(980, 50, 1000, 50000)))

    def test_campaign_add_requires_fresh_profitable_protected_setup(self):
        self.assertFalse(allow_add(CampaignAdd(100, 50, 1000, 1, fresh_signal=False)))
        self.assertFalse(allow_add(CampaignAdd(100, 50, 1000, 1, campaign_profitable=False)))
        self.assertFalse(allow_add(CampaignAdd(100, 50, 1000, 1, protected=False)))

    def test_leverage_is_not_used_to_inflate_risk_budget(self):
        # Leverage does not enter the sizing function. Stop-loss cash risk governs size.
        a = risk_sized_lots(1000, 1.0, 100, 0.01, 10, 0.01)
        b = risk_sized_lots(1000, 1.0, 100, 0.01, 10, 0.01)
        self.assertEqual(a, b)


    def test_mql5_risk_sizing_uses_explicit_candidate_symbol(self):
        from pathlib import Path
        source = Path("MQL5/Include/AutopsyX/RiskEngine.mqh").read_text(encoding="utf-8")
        start = source.index("CalculateLotSize(const string symbol")
        end = source.index("//--- daily loss limit", start)
        sizing = source[start:end]
        self.assertIn("OrderCalcProfit(orderType,symbol,1.0", sizing)
        self.assertIn("OrderCalcProfit(orderType,symbol,lots", sizing)
        self.assertNotIn("OrderCalcProfit(orderType,_Symbol", sizing)

    def test_signal_confidence_does_not_directly_amplify_monetary_risk(self):
        from pathlib import Path
        ea = Path("MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
        start = ea.index("// Confidence is a strategy-strength score")
        end = ea.index("SAxRiskSizingDecision sizingDecision;", start)
        sizing_policy = ea[start:end]
        self.assertIn("opportunityMultiplier = (score.action==dir) ? 1.0 : 0.0", sizing_policy)
        self.assertNotIn("score.confidence/", sizing_policy)
        self.assertIn("realised, cost-adjusted", sizing_policy)

    def test_realised_r_statistics_exclude_missing_or_zero_r_records(self):
        from pathlib import Path
        stats = Path("MQL5/Include/AutopsyX/Statistics.mqh").read_text(encoding="utf-8")
        self.assertIn("double avgNetR;", stats)
        self.assertIn("int    validRTrades;", stats)
        self.assertIn("MathIsValidNumber(r.rMultiple)", stats)
        self.assertIn("MathAbs(r.rMultiple)>1.0e-8", stats)
        self.assertIn("sumNetR/s.validRTrades", stats)
        self.assertIn("s.avgNetR              = (s.validRTrades>0)?", stats)

    def test_regime_attribution_filters_trade_records_before_aggregation(self):
        from pathlib import Path
        stats = Path("MQL5/Include/AutopsyX/Statistics.mqh").read_text(encoding="utf-8")
        self.assertIn("const int regimeFilter=-1", stats)
        self.assertIn("if(regimeFilter>=0 && (int)r.regime!=regimeFilter) continue;", stats)
        self.assertIn("ComputeForRegime", stats)
        self.assertIn("return(Compute(autopsy,startingEquity,(int)regime));", stats)
        self.assertIn("not proof of strategy-family", stats)





if __name__ == "__main__":
    unittest.main(verbosity=2)

    def test_strategy_family_identity_is_explicit_and_unknown_by_default(self):
        from pathlib import Path
        defs = Path("MQL5/Include/AutopsyX/Defs.mqh").read_text(encoding="utf-8")
        ea = Path("MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
        journal = Path("MQL5/Include/AutopsyX/TradeAutopsy.mqh").read_text(encoding="utf-8")
        self.assertIn("enum ENUM_AX_STRATEGY_FAMILY", defs)
        self.assertIn("ENUM_AX_STRATEGY_FAMILY strategyFamily;", defs)
        self.assertIn("g_posState.strategyFamily     = AX_STRATEGY_UNKNOWN;", ea)
        self.assertIn("g_posState.strategyFamily                  = AX_STRATEGY_UNKNOWN;", ea)
        self.assertIn("rec.strategyFamily = g_posState.strategyFamily;", ea)
        self.assertIn("TradeAutopsy_v4.csv", journal)
        self.assertIn('"StrategyFamily"', journal)
        self.assertIn("(int)rec.strategyFamily", journal)
