"""Deterministic mathematical reference tests for MQL5 portfolio scenarios.

This is a specification oracle, not an invocation of MetaTrader's OrderCalcProfit.
The supplied multiplier represents the broker contract P/L multiplier and the
conversion factor translates that P/L into account currency.
"""
from dataclasses import dataclass
import math


@dataclass(frozen=True)
class Leg:
    symbol: str
    direction: int  # +1 long, -1 short
    volume: float
    liquidation_mark: float
    contract_multiplier: float
    account_conversion: float


def gross_adverse_losses(scenarios, legs):
    """Apply symbol log returns and sum losing leg P/L without gain offsets."""
    losses = []
    for scenario in scenarios:
        gross_loss = 0.0
        for leg in legs:
            stressed_price = leg.liquidation_mark * math.exp(scenario[leg.symbol])
            pnl = (
                (stressed_price - leg.liquidation_mark)
                * leg.contract_multiplier
                * leg.volume
                * leg.direction
                * leg.account_conversion
            )
            if pnl < 0.0:
                gross_loss += -pnl
        losses.append(gross_loss)
    return losses


def empirical_var_es(losses):
    """Match the MQL5 module's floor-index VaR and ceil-5%-tail ES convention."""
    ordered = sorted(losses)
    if len(ordered) < 20:
        raise ValueError("at least 20 scenarios are required")
    var_index = math.floor(0.95 * (len(ordered) - 1))
    tail_count = max(1, math.ceil(0.05 * len(ordered)))
    tail = ordered[-tail_count:]
    return ordered[var_index], sum(tail) / tail_count, ordered[-1]


def test_long_and_short_positions_lose_on_opposite_return_directions():
    long_leg = Leg("XAUUSD", +1, 1.0, 100.0, 10.0, 1.0)
    short_leg = Leg("GBPJPY", -1, 1.0, 200.0, 5.0, 1.0)
    scenarios = [
        {"XAUUSD": math.log(0.99), "GBPJPY": math.log(1.01)},
        {"XAUUSD": math.log(1.01), "GBPJPY": math.log(0.99)},
    ]

    losses = gross_adverse_losses(scenarios, [long_leg, short_leg])

    assert math.isclose(losses[0], 10.0 + 10.0, rel_tol=1e-12)
    assert losses[1] == 0.0


def test_multi_instrument_gross_loss_does_not_net_winning_leg():
    legs = [
        Leg("XAUUSD", +1, 1.0, 100.0, 10.0, 1.0),
        Leg("EURUSD", +1, 1.0, 1.0, 1000.0, 1.0),
    ]
    scenarios = [{"XAUUSD": math.log(0.99), "EURUSD": math.log(1.10)}]

    losses = gross_adverse_losses(scenarios, legs)

    assert math.isclose(losses[0], 10.0, rel_tol=1e-12)


def test_native_profit_is_converted_to_account_currency():
    leg = Leg("SYNTH", +1, 2.0, 50.0, 4.0, 0.75)
    scenarios = [{"SYNTH": math.log(0.90)}]

    losses = gross_adverse_losses(scenarios, [leg])

    # Native loss: 5 price units * 4 contract units * 2 lots = 40.
    # Account-currency loss: 40 * 0.75 = 30.
    assert math.isclose(losses[0], 30.0, rel_tol=1e-12)


def test_var_es_and_worst_loss_follow_the_declared_empirical_convention():
    losses = list(range(40))
    var95, es95, worst = empirical_var_es(losses)

    assert var95 == 37
    assert es95 == 38.5
    assert worst == 39


def test_tail_statistics_reject_insufficient_scenario_history():
    try:
        empirical_var_es(list(range(19)))
    except ValueError as exc:
        assert "at least 20" in str(exc)
    else:
        raise AssertionError("insufficient scenario history must be rejected")
