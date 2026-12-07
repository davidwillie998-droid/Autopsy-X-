"""Analytical and numerical regression tests for European option pricing."""
from __future__ import annotations

import math

import pytest

from python.autopsy_research.black_scholes import (
    implied_volatility,
    price_european_option,
)


def test_atm_european_prices_match_reference_values():
    result = price_european_option(100.0, 100.0, 1.0, 0.20, 0.05)
    assert result.call_price == pytest.approx(10.4505835722, abs=1e-8)
    assert result.put_price == pytest.approx(5.5735260223, abs=1e-8)


def test_garman_kohlhagen_put_call_parity_with_foreign_carry():
    spot, strike, t, r, q = 1.10, 1.12, 0.75, 0.04, 0.02
    result = price_european_option(spot, strike, t, 0.15, r, carry_yield=q)
    expected = spot * math.exp(-q * t) - strike * math.exp(-r * t)
    assert result.call_price - result.put_price == pytest.approx(expected, abs=1e-12)


def test_greeks_are_finite_and_have_expected_signs():
    result = price_european_option(100.0, 105.0, 0.5, 0.25, 0.03, carry_yield=0.01)
    assert 0.0 < result.call_delta < 1.0
    assert -1.0 < result.put_delta < 0.0
    assert result.gamma > 0.0
    assert result.vega > 0.0
    assert result.call_rho > 0.0
    assert result.put_rho < 0.0
    assert all(math.isfinite(value) for value in (
        result.call_theta, result.put_theta, result.gamma, result.vega
    ))


def test_delta_matches_finite_difference():
    spot, strike, t, vol, rate = 102.0, 100.0, 0.8, 0.22, 0.035
    base = price_european_option(spot, strike, t, vol, rate)
    bump = 1e-3
    up = price_european_option(spot + bump, strike, t, vol, rate).call_price
    down = price_european_option(spot - bump, strike, t, vol, rate).call_price
    finite_difference = (up - down) / (2.0 * bump)
    assert base.call_delta == pytest.approx(finite_difference, rel=1e-6)


def test_implied_volatility_round_trip_for_call_and_put():
    for option_type in ("call", "put"):
        expected_vol = 0.31
        source = price_european_option(
            1.25, 1.27, 0.6, expected_vol, 0.045, carry_yield=0.018
        )
        market_price = source.call_price if option_type == "call" else source.put_price
        recovered = implied_volatility(
            option_type, market_price, 1.25, 1.27, 0.6, 0.045,
            carry_yield=0.018,
        )
        assert recovered == pytest.approx(expected_vol, abs=1e-8)


def test_expiry_and_zero_volatility_boundaries_are_finite():
    expiry = price_european_option(105.0, 100.0, 0.0, 0.2, 0.04)
    assert expiry.call_price == 5.0
    assert expiry.put_price == 0.0
    assert expiry.gamma == expiry.vega == 0.0

    deterministic = price_european_option(100.0, 100.0, 1.0, 0.0, 0.05)
    assert deterministic.call_price >= 0.0
    assert deterministic.put_price >= 0.0
    assert deterministic.gamma == deterministic.vega == 0.0


@pytest.mark.parametrize(
    "kwargs",
    [
        {"spot": 0.0},
        {"strike": -1.0},
        {"time_to_expiry_years": -0.1},
        {"volatility": -0.2},
        {"risk_free_rate": math.inf},
        {"carry_yield": math.nan},
    ],
)
def test_rejects_invalid_inputs(kwargs):
    args = {
        "spot": 100.0,
        "strike": 100.0,
        "time_to_expiry_years": 1.0,
        "volatility": 0.2,
        "risk_free_rate": 0.03,
    }
    args.update(kwargs)
    with pytest.raises(ValueError):
        price_european_option(**args)


def test_implied_volatility_is_undefined_at_expiry():
    with pytest.raises(ValueError, match="undefined at or after expiry"):
        implied_volatility("call", 0.0, 100.0, 100.0, 0.0, 0.03)


def test_implied_volatility_rejects_unbracketed_price_and_invalid_type():
    with pytest.raises(ValueError, match="outside"):
        implied_volatility("call", 1000.0, 100.0, 100.0, 1.0, 0.03)
    with pytest.raises(ValueError, match="option_type"):
        implied_volatility("binary", 5.0, 100.0, 100.0, 1.0, 0.03)
