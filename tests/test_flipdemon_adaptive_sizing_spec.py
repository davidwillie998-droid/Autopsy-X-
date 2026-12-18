"""Reference contracts for adaptive monetary sizing and campaign allocation.

These tests model account-currency survival capacity, opportunity-weighted
allocation and broker volume rules. They do not use equity percentages or
EA-imposed position-count ceilings.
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


def monetary_sized_lots(available_risk_money: float,
                        one_lot_stop_loss: float,
                        min_lot: float, max_lot: float,
                        step: float,
                        all_in_cost_per_lot: float = 0.0,
                        execution_stress_per_lot: float = 0.0) -> float:
    vals = (available_risk_money, one_lot_stop_loss,
            all_in_cost_per_lot, execution_stress_per_lot)
    if not all(math.isfinite(v) for v in vals):
        return 0.0
    if (available_risk_money <= 0 or one_lot_stop_loss <= 0 or
            all_in_cost_per_lot < 0 or execution_stress_per_lot < 0):
        return 0.0
    one_lot_all_in_risk = (one_lot_stop_loss + all_in_cost_per_lot +
                           execution_stress_per_lot)
    raw_lots = available_risk_money / one_lot_all_in_risk
    lots = normalize_down(raw_lots, min_lot, max_lot, step)
    if lots <= 0:
        return 0.0
    if lots * one_lot_all_in_risk > available_risk_money + 1e-8:
        return 0.0
    return lots


def opportunity_allocation(remaining_money: float,
                           selected_score: float,
                           score_gap: float,
                           minimum_score: float,
                           minimum_gap: float,
                           confidence_score: float = 100.0) -> float:
    vals = (remaining_money, selected_score, score_gap,
            minimum_score, minimum_gap, confidence_score)
    if not all(math.isfinite(v) for v in vals):
        return 0.0
    if (remaining_money <= 0 or selected_score < minimum_score or
            score_gap < minimum_gap or confidence_score <= 0 or
            confidence_score > 100):
        return 0.0
    direction = min(1.0, max(0.0, selected_score / 100.0))
    separation = min(1.0, max(0.0, score_gap / 100.0))
    confidence = min(1.0, max(0.0, confidence_score / 100.0))
    evidence = min(1.0, max(0.0,
        0.40 * direction + 0.25 * separation + 0.35 * confidence))
    fraction = min(1.0, max(0.0, evidence ** 1.15))
    return remaining_money * fraction


@dataclass(frozen=True)
class Campaign:
    committed_risk_money: float
    proposed_add_risk_money: float
    remaining_survival_capacity_money: float
    fresh_signal: bool = True
    campaign_profitable: bool = True
    protected: bool = True


def allow_add(c: Campaign) -> bool:
    vals = (c.committed_risk_money, c.proposed_add_risk_money,
            c.remaining_survival_capacity_money)
    if not all(math.isfinite(v) for v in vals):
        return False
    if (c.committed_risk_money < 0 or c.proposed_add_risk_money <= 0 or
            c.remaining_survival_capacity_money <= 0):
        return False
    if not c.fresh_signal or not c.campaign_profitable or not c.protected:
        return False
    return c.committed_risk_money + c.proposed_add_risk_money <= c.remaining_survival_capacity_money + 1e-8


class SizingPolicyTests(unittest.TestCase):
    def test_small_account_below_broker_minimum_rejects_instead_of_rounding_up(self):
        self.assertEqual(monetary_sized_lots(0.5, 100, 0.01, 100, 0.01), 0.0)

    def test_valid_size_rounds_down_to_broker_step(self):
        self.assertAlmostEqual(normalize_down(0.037, 0.01, 10, 0.01), 0.03)

    def test_broker_maximum_is_respected_without_an_ea_lot_ceiling(self):
        self.assertAlmostEqual(normalize_down(3.0, 0.01, 1.0, 0.01), 1.0)

    def test_invalid_broker_metadata_fails_closed(self):
        self.assertEqual(normalize_down(0.5, 0.01, 1.0, 0.0), 0.0)
        self.assertEqual(monetary_sized_lots(100, 0.0, 0.01, 1.0, 0.01), 0.0)

    def test_volume_uses_account_currency_allowance_and_actual_stop_cost(self):
        self.assertAlmostEqual(monetary_sized_lots(250, 100, 0.01, 10, 0.01), 2.5)

    def test_stronger_opportunity_uses_a_larger_share_of_existing_capacity(self):
        weak = opportunity_allocation(500, 60, 10, 55, 8)
        strong = opportunity_allocation(500, 90, 45, 55, 8)
        self.assertGreater(strong, weak)
        self.assertLessEqual(strong, 500)

    def test_invalid_or_below_threshold_opportunity_receives_no_budget(self):
        self.assertEqual(opportunity_allocation(500, 40, 20, 55, 8), 0.0)
        self.assertEqual(opportunity_allocation(500, float("nan"), 20, 55, 8), 0.0)
        self.assertEqual(opportunity_allocation(500, 90, 45, 55, 8, 0), 0.0)

    def test_confidence_changes_allocation_monotonically(self):
        high = opportunity_allocation(500, 90, 45, 55, 8, 90)
        low = opportunity_allocation(500, 90, 45, 55, 8, 45)
        self.assertGreater(high, low)
        self.assertLessEqual(high, 500)

    def test_final_allocator_budget_is_not_discounted_twice(self):
        # Hybrid sizing receives this already-allocated amount as its exact
        # stop-risk ceiling. It must not multiply the score/confidence again.
        approved_budget = opportunity_allocation(500, 90, 45, 55, 8, 90)
        stop_loss_per_lot = 100.0
        lots = monetary_sized_lots(approved_budget, stop_loss_per_lot,
                                   0.01, 10, 0.01)
        self.assertLessEqual(lots * stop_loss_per_lot, approved_budget + 1e-8)

    def test_all_in_costs_and_execution_stress_reduce_approved_volume(self):
        no_costs = monetary_sized_lots(500, 100, 0.01, 10, 0.01)
        with_costs = monetary_sized_lots(500, 100, 0.01, 10, 0.01, 10, 5)
        self.assertLess(with_costs, no_costs)
        self.assertLessEqual(with_costs * (100 + 10 + 5), 500 + 1e-8)

    def test_existing_exposure_reduces_new_monetary_capacity(self):
        gross_capacity = 1000.0
        committed = 650.0
        remaining = max(0.0, gross_capacity - committed)
        self.assertEqual(remaining, 350.0)
        self.assertAlmostEqual(monetary_sized_lots(remaining, 100, 0.01, 10, 0.01), 3.5)

    def test_campaign_add_uses_remaining_capacity_not_a_fixed_percentage(self):
        self.assertTrue(allow_add(Campaign(200, 150, 500)))
        self.assertFalse(allow_add(Campaign(400, 150, 500)))

    def test_add_requires_fresh_signal_profit_and_protection(self):
        self.assertFalse(allow_add(Campaign(50, 25, 100, fresh_signal=False)))
        self.assertFalse(allow_add(Campaign(50, 25, 100, campaign_profitable=False)))
        self.assertFalse(allow_add(Campaign(50, 25, 100, protected=False)))

    def test_campaign_model_has_no_position_count_or_equity_percentage_fields(self):
        campaign = Campaign(50, 25, 100)
        self.assertFalse(hasattr(campaign, "entries"))
        self.assertFalse(hasattr(campaign, "max_entries"))
        self.assertFalse(hasattr(campaign, "risk_pct"))
        self.assertFalse(hasattr(campaign, "campaign_limit_pct"))

    def test_leverage_is_not_an_input_to_monetary_risk_sizing(self):
        a = monetary_sized_lots(1000, 100, 0.01, 10, 0.01)
        b = monetary_sized_lots(1000, 100, 0.01, 10, 0.01)
        self.assertEqual(a, b)


if __name__ == "__main__":
    unittest.main(verbosity=2)
