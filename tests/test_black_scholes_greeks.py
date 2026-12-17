"""Reference and source-contract tests for the isolated option analytics module."""
from pathlib import Path
import math
import unittest

ROOT = Path(__file__).resolve().parents[1]
MODULE = ROOT / "MQL5/Include/AutopsyX/BlackScholesGreeks.mqh"
EA = ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"


def cdf(x):
    return 0.5 * (1.0 + math.erf(x / math.sqrt(2.0)))


def price(spot, strike, years, rate, vol, carry, is_call):
    d1 = (math.log(spot / strike) +
          (rate - carry + 0.5 * vol * vol) * years) / (vol * math.sqrt(years))
    d2 = d1 - vol * math.sqrt(years)
    if is_call:
        return (spot * math.exp(-carry * years) * cdf(d1) -
                strike * math.exp(-rate * years) * cdf(d2))
    return (strike * math.exp(-rate * years) * cdf(-d2) -
            spot * math.exp(-carry * years) * cdf(-d1))


def greeks(spot, strike, years, rate, vol, carry, is_call):
    root_t = math.sqrt(years)
    d1 = (math.log(spot / strike) +
          (rate - carry + 0.5 * vol * vol) * years) / (vol * root_t)
    d2 = d1 - vol * root_t
    pdf = math.exp(-0.5 * d1 * d1) / math.sqrt(2.0 * math.pi)
    dq, dr = math.exp(-carry * years), math.exp(-rate * years)
    common_theta = -spot * dq * pdf * vol / (2.0 * root_t)
    gamma = dq * pdf / (spot * vol * root_t)
    vega = spot * dq * pdf * root_t
    if is_call:
        delta = dq * cdf(d1)
        theta = (common_theta + carry * spot * dq * cdf(d1)
                 - rate * strike * dr * cdf(d2))
        rho = strike * years * dr * cdf(d2)
        carry_rho = -spot * years * dq * cdf(d1)
    else:
        delta = dq * (cdf(d1) - 1.0)
        theta = (common_theta - carry * spot * dq * cdf(-d1)
                 + rate * strike * dr * cdf(-d2))
        rho = -strike * years * dr * cdf(-d2)
        carry_rho = spot * years * dq * cdf(-d1)
    return delta, gamma, vega, theta, rho, carry_rho


class BlackScholesReferenceTests(unittest.TestCase):
    def setUp(self):
        self.args = (100.0, 100.0, 0.5, 0.04, 0.20, 0.0)

    def test_at_the_money_call_reference_price(self):
        self.assertAlmostEqual(price(*self.args, True), 6.1207, delta=0.002)

    def test_put_call_parity_with_nonzero_carry(self):
        args = (1.085, 1.09, 0.75, 0.045, 0.11, 0.025)
        call = price(*args, True)
        put = price(*args, False)
        lhs = call - put
        rhs = args[0] * math.exp(-args[5] * args[2]) - args[1] * math.exp(-args[3] * args[2])
        self.assertAlmostEqual(lhs, rhs, places=10)

    def test_delta_matches_central_finite_difference(self):
        s, k, t, r, v, q = self.args
        h = 1e-3
        analytical = greeks(*self.args, True)[0]
        numerical = (price(s+h, k, t, r, v, q, True) -
                     price(s-h, k, t, r, v, q, True)) / (2*h)
        self.assertAlmostEqual(analytical, numerical, places=6)

    def test_vega_matches_central_finite_difference(self):
        s, k, t, r, v, q = self.args
        h = 1e-5
        analytical = greeks(*self.args, True)[2]
        numerical = (price(s, k, t, r, v+h, q, True) -
                     price(s, k, t, r, v-h, q, True)) / (2*h)
        self.assertAlmostEqual(analytical, numerical, places=5)

    def test_call_and_put_gamma_vega_are_positive_and_equal(self):
        call = greeks(*self.args, True)
        put = greeks(*self.args, False)
        self.assertGreater(call[1], 0.0)
        self.assertGreater(call[2], 0.0)
        self.assertAlmostEqual(call[1], put[1], places=12)
        self.assertAlmostEqual(call[2], put[2], places=12)

    def test_mql_source_is_isolated_from_execution_and_sizing(self):
        source = MODULE.read_text(encoding="utf-8")
        ea = EA.read_text(encoding="utf-8-sig")
        self.assertIn('#include <AutopsyX/BlackScholesGreeks.mqh>', ea)
        self.assertIn("class CBlackScholesGreeks", source)
        self.assertIn("carryRhoPerYear", source)
        self.assertIn("thetaPerYear", source)
        for forbidden in ("OrderSend(", "OrderSendAsync(", "PositionOpen(",
                          "CalculateLotSize", "ClosePartial("):
            self.assertNotIn(forbidden, source)
        self.assertNotIn("CBlackScholesGreeks", ea.replace(
            '#include <AutopsyX/BlackScholesGreeks.mqh>', ""))


if __name__ == "__main__":
    unittest.main(verbosity=2)
