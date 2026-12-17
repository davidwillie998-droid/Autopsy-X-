# Day 25: Black-Scholes and FX Option Greeks

## Implementation boundary

This change adds `BlackScholesGreeks.mqh` to the EA's compile-time include graph.
The class is not instantiated or called by the trading pipeline. It cannot approve
entries, alter lot sizing, modify stops or exits, submit orders, or change execution
permissions. The EA's existing `ANALYSIS_ONLY` default is unchanged.

This is deliberate. AUTOPSY X primarily trades spot FX, metals and synthetic
instruments. No verified options chain, implied-volatility surface, contract
multiplier, or option settlement specification is available in the current EA
market-data contract. A theoretical option value must not be presented as an
observable signal for a spot instrument.

## Supported model

The implementation prices European calls and puts using the generalized
Black-Scholes-Merton form:

`d1 = [ln(S/K) + (r-q+0.5*sigma^2)*T] / (sigma*sqrt(T))`

`d2 = d1 - sigma*sqrt(T)`

Here `q` is a continuous carry yield. For FX options, use the foreign
continuously compounded rate as `q` and the domestic rate as `r`
(Garman-Kohlhagen). For a non-dividend-paying underlying, set `q=0`.

The result contains price, Delta, Gamma, Vega, Theta per year, domestic Rho
per year, carry-yield sensitivity per year, and d1/d2. Vega and both rate
sensitivities are per 1.00 change in the corresponding decimal input. Divide
by 100 for a one-percentage-point change. Theta is per year, not per day.

The normal CDF uses the Abramowitz-Stegun 7.1.26 rational approximation.
Inputs with non-positive spot, strike, time to expiry or volatility are rejected.
Expiry-boundary and zero-volatility limiting Greeks are intentionally not
fabricated.

## Validation

`tests/test_black_scholes_greeks.py` supplies independent Python reference
calculations and checks:
- ATM call reference price.
- Put-call parity with non-zero carry.
- Delta and Vega against central finite differences.
- Positive and equal call/put Gamma and Vega.
- Source isolation from order submission and lot-sizing functions.

These tests validate the mathematical reference and source contract. They do
not compile MQL5 or establish that market option prices fit the model.

## Required before any future use

1. Native MetaEditor compile with zero errors and warnings.
2. Compare MQL5 outputs directly against an independent library over a broad
   parameter grid, including deep ITM/OTM and short-dated cases.
3. Verify broker option contract conventions, rates, calendars, day-count
   conventions, settlement and implied-volatility inputs.
4. For FX, validate domestic/foreign rate conventions and volatility surface
   calibration.
5. Keep any later analytics observational until a separate, explicit strategy
   approval and out-of-sample evidence exist.

## References

- Black, F. and Scholes, M. (1973), The Pricing of Options and Corporate Liabilities,
  *Journal of Political Economy*, 81(3), 637-654.
- Merton, R. C. (1973), Theory of Rational Option Pricing,
  *Bell Journal of Economics and Management Science*, 4(1), 141-183.
- Garman, M. B. and Kohlhagen, S. (1983), Foreign Currency Option Values,
  *Journal of International Money and Finance*, 2(3), 231-237.
- Abramowitz, M. and Stegun, I. A. (1964), *Handbook of Mathematical Functions*,
  formula 7.1.26.
