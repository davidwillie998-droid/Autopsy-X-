from pathlib import Path
import math
import unittest


ROOT = Path(__file__).resolve().parents[1]
MODULE = ROOT / "MQL5/Include/AutopsyX/StrategyArbitration.mqh"


def arbitrate_reference(evidence, regime, now, progression_approved=False):
    allowed = {
        "TREND": {"MOMENTUM", "TREND_FOLLOWING"},
        "STRONG_TREND": {"MOMENTUM", "TREND_FOLLOWING", "BREAKOUT"},
        "BREAKOUT": {"MOMENTUM", "TREND_FOLLOWING", "BREAKOUT"},
        "RANGE": {"MEAN_REVERSION", "PAIRS_TRADING"},
        "MEAN_REVERSION": {"MEAN_REVERSION", "PAIRS_TRADING"},
    }.get(regime, set())
    buy = sell = 0.0
    accepted = 0
    progression_present = False
    for item in evidence:
        if item["strategy"] == "GRID_MARTINGALE":
            if (item["qualified"] and item["direction"] == "NONE"
                    and item["source_time"] > 0 and now >= item["source_time"]
                    and item["source_interval"] > 0.0
                    and now - item["source_time"] <= item["source_interval"] + 180):
                progression_present = True
            continue
        if item["strategy"] not in allowed or not item["qualified"]:
            continue
        if item["direction"] not in ("BUY", "SELL"):
            continue
        if not (0.0 <= item["confidence"] <= 100.0):
            continue
        if item["confidence"] < 55.0 or not (0.0 <= item["edge_quality"] <= 1.0):
            continue
        if item["source_time"] <= 0 or now < item["source_time"]:
            continue
        if item["source_interval"] <= 0.0:
            continue
        if now - item["source_time"] > item["source_interval"] + 180:
            continue
        weight = (item["confidence"] / 100.0) * (1.0 + item["edge_quality"])
        if not math.isfinite(weight) or weight <= 0.0:
            continue
        if item["direction"] == "BUY":
            buy += weight
        else:
            sell += weight
        accepted += 1
    total = buy + sell
    if accepted == 0 or total <= 0.0:
        return None, progression_present, progression_approved if progression_present else False
    agreement = max(buy, sell) / total
    margin = abs(buy - sell) / total
    if agreement < 0.60 or margin < 0.15:
        return None, progression_present, progression_approved if progression_present else False
    return ("BUY" if buy > sell else "SELL"), progression_present, progression_approved if progression_present else False


def signal(strategy, direction, *, confidence=80.0, edge=1.0,
           source_time=1000, interval=60.0, qualified=True):
    return {
        "strategy": strategy, "direction": direction, "confidence": confidence,
        "edge_quality": edge, "source_time": source_time,
        "source_interval": interval, "qualified": qualified,
    }


class StrategyArbitrationContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = MODULE.read_text(encoding="utf-8")

    def test_all_six_strategy_ids_are_declared(self):
        for strategy in (
            "MOMENTUM", "MEAN_REVERSION", "TREND_FOLLOWING",
            "PAIRS_TRADING", "BREAKOUT", "GRID_MARTINGALE",
        ):
            self.assertIn("AX_STRATEGY_" + strategy, self.source)

    def test_trend_and_range_regime_compatibility_is_explicit(self):
        self.assertIn("AX_REGIME_STRONG_TREND", self.source)
        self.assertIn("AX_REGIME_BREAKOUT", self.source)
        self.assertIn("AX_REGIME_RANGE", self.source)
        self.assertIn("AX_REGIME_MEAN_REVERSION", self.source)

    def test_grid_martingale_cannot_vote_on_direction(self):
        self.assertIn("item.strategy==AX_STRATEGY_GRID_MARTINGALE", self.source)
        self.assertIn("It can only be approved by the separate campaign progression gate", self.source)
        self.assertIn("out.progressionApproved=progressionGateApproved", self.source)

    def test_stale_and_future_dated_evidence_is_rejected(self):
        self.assertIn("now<item.sourceBarTime", self.source)
        self.assertIn("sourceAge>maximumAge", self.source)
        self.assertIn("item.sourceIntervalSeconds+", self.source)

    def test_conflicting_signals_return_unresolved(self):
        self.assertIn("STRATEGY_EVIDENCE_CONFLICT", self.source)
        self.assertIn("directionalMargin<m_minDirectionalMargin", self.source)

    def test_no_execution_or_sizing_authority(self):
        for forbidden in (
            "OrderSend(", "OrderSendAsync(", "CTrade", "PositionOpen(",
            "PositionClose(", "CalculateLotSize(", "OrderCalcMargin(",
        ):
            self.assertNotIn(forbidden, self.source)

    def test_trend_consensus_selects_buy(self):
        result, _, _ = arbitrate_reference([
            signal("MOMENTUM", "BUY"),
            signal("TREND_FOLLOWING", "BUY", confidence=75.0),
        ], "TREND", 1050)
        self.assertEqual(result, "BUY")

    def test_mean_reversion_and_pairs_are_only_eligible_in_range(self):
        candidate = [
            signal("MEAN_REVERSION", "SELL"),
            signal("PAIRS_TRADING", "SELL", confidence=75.0),
        ]
        self.assertEqual(arbitrate_reference(candidate, "RANGE", 1050)[0], "SELL")
        self.assertIsNone(arbitrate_reference(candidate, "TREND", 1050)[0])

    def test_opposing_evidence_fails_closed(self):
        candidate = [
            signal("MOMENTUM", "BUY"),
            signal("TREND_FOLLOWING", "SELL"),
        ]
        self.assertIsNone(arbitrate_reference(candidate, "TREND", 1050)[0])

    def test_grid_progression_never_changes_directional_vote(self):
        directional = [signal("MOMENTUM", "BUY")]
        with_grid = directional + [signal("GRID_MARTINGALE", "NONE")]
        plain = arbitrate_reference(directional, "TREND", 1050)
        grid = arbitrate_reference(with_grid, "TREND", 1050, progression_approved=True)
        self.assertEqual(plain[0], grid[0])
        self.assertTrue(grid[1])
        self.assertTrue(grid[2])

    def test_stale_grid_evidence_cannot_enable_progression(self):
        stale_grid = signal("GRID_MARTINGALE", "NONE", source_time=1000, interval=60.0)
        result, present, approved = arbitrate_reference(
            [signal("MOMENTUM", "BUY"), stale_grid],
            "TREND", 2000, progression_approved=True)
        self.assertEqual(result, "BUY")
        self.assertFalse(present)
        self.assertFalse(approved)

    def test_source_age_scales_to_higher_timeframe(self):
        h4 = signal("TREND_FOLLOWING", "BUY", source_time=1000, interval=14400)
        self.assertEqual(arbitrate_reference([h4], "TREND", 10000)[0], "BUY")


if __name__ == "__main__":
    unittest.main()
