"""Grouped hedging-campaign aggregation contracts and reference model."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
LIFECYCLE = (ROOT / "MQL5/Include/AutopsyX/HedgingCampaignLifecycle.mqh").read_text(encoding="utf-8")


def aggregate_legs(legs):
    """Reference model for shared-campaign aggregation, not a broker simulator."""
    groups = {}
    for leg in legs:
        key = leg["campaign_id"]
        group = groups.setdefault(key, {
            "direction": leg["direction"], "symbol": leg["symbol"],
            "magic": leg["magic"], "legs": 0, "tiers": 0,
            "lots": 0.0, "pnl": 0.0, "base_time": None,
            "base_id": None, "base_lots": 0.0, "latest_deal": 0,
            "parent_ticket": 0, "parent_id": 0,
            "last_fill_price": 0.0, "last_fill_lots": 0.0,
        })
        if (group["direction"], group["symbol"], group["magic"]) != (
            leg["direction"], leg["symbol"], leg["magic"]
        ):
            raise ValueError("campaign identity conflict")
        group["legs"] += 1
        group["tiers"] += leg["tiers"]
        group["lots"] += leg["lots"]
        group["pnl"] += leg["pnl"]
        base_key = (leg["start_time"], leg["position_id"])
        current_base = (group["base_time"], group["base_id"])
        if group["base_time"] is None or base_key < current_base:
            group["base_time"], group["base_id"] = base_key
            group["base_lots"] = leg["base_lots"]
        if leg["last_deal"] > group["latest_deal"]:
            group["latest_deal"] = leg["last_deal"]
            group["parent_ticket"] = leg["ticket"]
            group["parent_id"] = leg["position_id"]
            group["last_fill_price"] = leg["last_fill_price"]
            group["last_fill_lots"] = leg["last_fill_lots"]
    return groups


class HedgingCampaignGroupTests(unittest.TestCase):
    def test_group_aggregator_is_defined_and_live_tick_wired(self):
        self.assertIn("struct SAxHedgingCampaignGroup", LIFECYCLE)
        self.assertIn("bool BuildGroups(", LIFECYCLE)
        self.assertIn("groups[groupIndex].floatingPnl+=legPnl", LIFECYCLE)
        self.assertIn("groups[groupIndex].tierCount+=legCampaign.tierCount", LIFECYCLE)
        self.assertIn("groups[groupIndex].grossLots+=live.volume", LIFECYCLE)
        self.assertIn("g_hedgingCampaignLifecycle.BuildGroups(", EA)
        self.assertIn("campaignGroupFailure", EA)

    def test_combines_pnl_volume_and_tiers_per_campaign(self):
        rows = [
            dict(campaign_id="C1", direction="BUY", symbol="XAUUSD", magic=15,
                 tiers=1, lots=0.02, pnl=3.5, start_time=100, position_id=11,
                 base_lots=0.02, last_deal=101, ticket=501,
                 last_fill_price=2000.0, last_fill_lots=0.02),
            dict(campaign_id="C1", direction="BUY", symbol="XAUUSD", magic=15,
                 tiers=2, lots=0.03, pnl=-0.5, start_time=110, position_id=12,
                 base_lots=0.03, last_deal=103, ticket=502,
                 last_fill_price=2002.0, last_fill_lots=0.01),
        ]
        group = aggregate_legs(rows)["C1"]
        self.assertEqual(group["legs"], 2)
        self.assertEqual(group["tiers"], 3)
        self.assertAlmostEqual(group["lots"], 0.05)
        self.assertAlmostEqual(group["pnl"], 3.0)

    def test_base_leg_and_parent_are_deterministic_and_independent(self):
        rows = [
            dict(campaign_id="C1", direction="BUY", symbol="XAUUSD", magic=15,
                 tiers=1, lots=0.02, pnl=1.0, start_time=100, position_id=20,
                 base_lots=0.02, last_deal=101, ticket=501,
                 last_fill_price=2000.0, last_fill_lots=0.02),
            dict(campaign_id="C1", direction="BUY", symbol="XAUUSD", magic=15,
                 tiers=1, lots=0.02, pnl=2.0, start_time=100, position_id=10,
                 base_lots=0.01, last_deal=102, ticket=502,
                 last_fill_price=2001.0, last_fill_lots=0.01),
            dict(campaign_id="C2", direction="SELL", symbol="XAUUSD", magic=15,
                 tiers=1, lots=0.04, pnl=4.0, start_time=90, position_id=30,
                 base_lots=0.04, last_deal=103, ticket=503,
                 last_fill_price=1999.0, last_fill_lots=0.04),
        ]
        groups = aggregate_legs(rows)
        self.assertEqual(groups["C1"]["base_id"], 10)
        self.assertEqual(groups["C1"]["base_lots"], 0.01)
        self.assertEqual(groups["C1"]["parent_ticket"], 502)
        self.assertEqual(groups["C2"]["legs"], 1)
        self.assertEqual(groups["C2"]["direction"], "SELL")

    def test_mixed_direction_inside_one_campaign_is_rejected(self):
        rows = [
            dict(campaign_id="C1", direction="BUY", symbol="XAUUSD", magic=15,
                 tiers=1, lots=0.02, pnl=1.0, start_time=100, position_id=11,
                 base_lots=0.02, last_deal=101, ticket=501,
                 last_fill_price=2000.0, last_fill_lots=0.02),
            dict(campaign_id="C1", direction="SELL", symbol="XAUUSD", magic=15,
                 tiers=1, lots=0.02, pnl=1.0, start_time=110, position_id=12,
                 base_lots=0.02, last_deal=102, ticket=502,
                 last_fill_price=1999.0, last_fill_lots=0.02),
        ]
        with self.assertRaises(ValueError):
            aggregate_legs(rows)


if __name__ == "__main__":
    unittest.main(verbosity=2)
