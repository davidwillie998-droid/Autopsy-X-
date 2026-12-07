"""European option pricing and Greeks for offline AUTOPSY X research.

This is a Black-Scholes-Merton / Garman-Kohlhagen valuation utility, not a
spot-market signal, trade trigger, or live sizing authority. For FX options,
pass the domestic risk-free rate as risk_free_rate and the foreign rate as
carry_yield. For dividend-paying equities, carry_yield is the continuous
dividend yield. The model assumes European exercise, lognormal underlying
prices, constant volatility and rates, and frictionless markets.
"""
from __future__ import annotations

from dataclasses import dataclass
from math import erf, exp, isfinite, log, pi, sqrt
from numbers import Integral, Real
from typing import Literal


OptionType = Literal["call", "put"]


@dataclass(frozen=True)
class OptionValuation:
    spot: float
    strike: float
    time_to_expiry_years: float
    volatility: float
    risk_free_rate: float
    carry_yield: float
    d1: float
    d2: float
    call_price: float
    put_price: float
    call_delta: float
    put_delta: float
    gamma: float
    vega: float
    call_theta: float
    put_theta: float
    call_rho: float
    put_rho: float
    note: str


def _normal_cdf(value: float) -> float:
    return 0.5 * (1.0 + erf(value / sqrt(2.0)))


def _normal_pdf(value: float) -> float:
    return exp(-0.5 * value * value) / sqrt(2.0 * pi)


def _validate_inputs(
    spot: float,
    strike: float,
    time_to_expiry_years: float,
    volatility: float,
    risk_free_rate: float,
    carry_yield: float,
) -> None:
    values = (
        spot,
        strike,
        time_to_expiry_years,
        volatility,
        risk_free_rate,
        carry_yield,
    )
    if any(
        isinstance(value, bool) or not isinstance(value, Real)
        or not isfinite(float(value))
        for value in values
    ):
        raise ValueError("all option inputs must be finite real numbers")
    if spot <= 0.0 or strike <= 0.0:
        raise ValueError("spot and strike must be positive")
    if time_to_expiry_years < 0.0:
        raise ValueError("time_to_expiry_years cannot be negative")
    if volatility < 0.0:
        raise ValueError("volatility cannot be negative")


def price_european_option(
    spot: float,
    strike: float,
    time_to_expiry_years: float,
    volatility: float,
    risk_free_rate: float,
    *,
    carry_yield: float = 0.0,
) -> OptionValuation:
    """Return European call/put prices and first- and second-order Greeks.

    Rates and volatility are decimals (e.g. 5% = 0.05). Vega and rho are
    changes per 1.00 absolute change in volatility/rate, not per percentage
    point. Theta is calendar-time decay per year, expressed as dV/dt.
    """
    _validate_inputs(
        spot, strike, time_to_expiry_years, volatility,
        risk_free_rate, carry_yield,
    )
    t = float(time_to_expiry_years)
    sigma = float(volatility)
    r = float(risk_free_rate)
    q = float(carry_yield)
    spot_discount = exp(-q * t)
    strike_discount = exp(-r * t)

    if t == 0.0:
        call = max(spot - strike, 0.0)
        put = max(strike - spot, 0.0)
        if spot > strike:
            call_delta, put_delta = 1.0, 0.0
        elif spot < strike:
            call_delta, put_delta = 0.0, -1.0
        else:
            call_delta, put_delta = 0.5, -0.5
        return OptionValuation(
            spot, strike, t, sigma, r, q, 0.0, 0.0,
            call, put, call_delta, put_delta, 0.0, 0.0,
            0.0, 0.0, 0.0, 0.0,
            "At expiry: intrinsic value; Greeks use finite boundary conventions.",
        )

    if sigma == 0.0:
        discounted_spot = spot * spot_discount
        discounted_strike = strike * strike_discount
        forward_moneyness = discounted_spot - discounted_strike
        call = max(forward_moneyness, 0.0)
        put = max(-forward_moneyness, 0.0)
        if forward_moneyness > 0.0:
            call_delta, put_delta = spot_discount, 0.0
        elif forward_moneyness < 0.0:
            call_delta, put_delta = 0.0, -spot_discount
        else:
            call_delta, put_delta = 0.5 * spot_discount, -0.5 * spot_discount
        call_theta = q * discounted_spot - r * discounted_strike if forward_moneyness > 0 else 0.0
        put_theta = -q * discounted_spot + r * discounted_strike if forward_moneyness < 0 else 0.0
        return OptionValuation(
            spot, strike, t, sigma, r, q, 0.0, 0.0,
            call, put, call_delta, put_delta, 0.0, 0.0,
            call_theta, put_theta, 0.0, 0.0,
            "Zero-volatility deterministic-forward boundary; gamma, vega and rho are zero.",
        )

    root_t = sqrt(t)
    sigma_root_t = sigma * root_t
    d1 = (
        log(spot) - log(strike)
        + (r - q + 0.5 * sigma * sigma) * t
    ) / sigma_root_t
    d2 = d1 - sigma_root_t
    nd1 = _normal_cdf(d1)
    nd2 = _normal_cdf(d2)
    n_minus_d1 = _normal_cdf(-d1)
    n_minus_d2 = _normal_cdf(-d2)
    density = _normal_pdf(d1)

    call = spot * spot_discount * nd1 - strike * strike_discount * nd2
    put = strike * strike_discount * n_minus_d2 - spot * spot_discount * n_minus_d1
    gamma = spot_discount * density / (spot * sigma_root_t)
    vega = spot * spot_discount * density * root_t
    call_theta = (
        -spot * spot_discount * density * sigma / (2.0 * root_t)
        + q * spot * spot_discount * nd1
        - r * strike * strike_discount * nd2
    )
    put_theta = (
        -spot * spot_discount * density * sigma / (2.0 * root_t)
        - q * spot * spot_discount * n_minus_d1
        + r * strike * strike_discount * n_minus_d2
    )
    call_rho = strike * t * strike_discount * nd2
    put_rho = -strike * t * strike_discount * n_minus_d2

    calculated = (
        call, put, gamma, vega, call_theta, put_theta, call_rho, put_rho
    )
    if not all(isfinite(value) for value in calculated):
        raise ValueError("option valuation produced a non-finite result")

    return OptionValuation(
        spot, strike, t, sigma, r, q, d1, d2,
        max(0.0, call), max(0.0, put),
        spot_discount * nd1,
        spot_discount * (nd1 - 1.0),
        gamma, vega, call_theta, put_theta, call_rho, put_rho,
        "European Black-Scholes-Merton / Garman-Kohlhagen valuation; model assumptions apply.",
    )


def implied_volatility(
    option_type: OptionType,
    market_price: float,
    spot: float,
    strike: float,
    time_to_expiry_years: float,
    risk_free_rate: float,
    *,
    carry_yield: float = 0.0,
    lower_volatility: float = 1.0e-8,
    upper_volatility: float = 5.0,
    tolerance: float = 1.0e-10,
    max_iterations: int = 200,
) -> float:
    """Solve implied volatility by bounded bisection; raises if unbracketed."""
    if option_type not in ("call", "put"):
        raise ValueError("option_type must be 'call' or 'put'")
    _validate_inputs(
        spot, strike, time_to_expiry_years, lower_volatility,
        risk_free_rate, carry_yield,
    )
    if isinstance(market_price, bool) or not isinstance(market_price, Real) or not isfinite(float(market_price)) or market_price < 0.0:
        raise ValueError("market_price must be a finite non-negative real number")
    if isinstance(upper_volatility, bool) or not isinstance(upper_volatility, Real) or not isfinite(float(upper_volatility)):
        raise ValueError("upper_volatility must be a finite real number")
    if time_to_expiry_years <= 0.0:
        raise ValueError("implied volatility is undefined at or after expiry")
    if lower_volatility <= 0.0 or upper_volatility <= lower_volatility:
        raise ValueError("invalid volatility bounds")
    if isinstance(tolerance, bool) or not isinstance(tolerance, Real) or not isfinite(float(tolerance)) or tolerance <= 0.0:
        raise ValueError("tolerance must be a positive finite real number")
    if isinstance(max_iterations, bool) or not isinstance(max_iterations, Integral) or max_iterations < 1:
        raise ValueError("max_iterations must be a positive integer")

    def model_price(vol: float) -> float:
        report = price_european_option(
            spot, strike, time_to_expiry_years, vol, risk_free_rate,
            carry_yield=carry_yield,
        )
        return report.call_price if option_type == "call" else report.put_price

    low_price = model_price(lower_volatility)
    high_price = model_price(upper_volatility)
    if market_price < low_price - tolerance or market_price > high_price + tolerance:
        raise ValueError("market_price is outside the configured implied-volatility bracket")
    if abs(market_price - low_price) <= tolerance:
        return lower_volatility
    if abs(market_price - high_price) <= tolerance:
        return upper_volatility

    low, high = lower_volatility, upper_volatility
    for _ in range(max_iterations):
        mid = 0.5 * (low + high)
        mid_price = model_price(mid)
        if abs(mid_price - market_price) <= tolerance:
            return mid
        if mid_price < market_price:
            low = mid
        else:
            high = mid
        if high - low <= tolerance:
            return 0.5 * (low + high)
    raise ValueError("implied volatility solver did not converge within max_iterations")
