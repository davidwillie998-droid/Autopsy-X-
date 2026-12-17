"""Independent reference and source-contract tests for optimal execution."""
from pathlib import Path
import unittest
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
MODULE = ROOT / "MQL5/Include/AutopsyX/OptimalExecution.mqh"
EA = ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"


def solve(quantity, intervals, horizon, volatility, impact, risk_aversion):
    dt = horizon / intervals
    a, b = impact / dt, risk_aversion * volatility**2 * dt
    if intervals == 1:
        inventory = np.array([quantity, 0.0])
    else:
        n = intervals - 1
        matrix = np.diag(np.full(n, 2*a+b))
        if n > 1:
            matrix += np.diag(np.full(n-1, -a), 1)
            matrix += np.diag(np.full(n-1, -a), -1)
        rhs = np.zeros(n)
        rhs[0] = a * quantity
        inventory = np.r_[quantity, np.linalg.solve(matrix, rhs), 0.0]
    child = inventory[:-1] - inventory[1:]
    rates = child / dt
    temporary = impact * np.sum(rates**2) * dt
    inventory_risk = risk_aversion * volatility**2 * np.sum(inventory[:-1]**2) * dt
    return inventory, child, temporary, inventory_risk


class OptimalExecutionTests(unittest.TestCase):
    def test_boundaries_conservation_and_monotonic_inventory(self):
        x, child, _, _ = solve(100, 20, 1.0, 0.02, 0.01, 1.0)
        self.assertEqual(x[0], 100.0)
        self.assertEqual(x[-1], 0.0)
        self.assertTrue(np.all(np.diff(x) <= 1e-10))
        self.assertTrue(np.all(child >= -1e-10))
        self.assertAlmostEqual(child.sum(), 100.0, places=9)

    def test_zero_risk_aversion_is_uniform_execution(self):
        _, child, _, _ = solve(80, 8, 2.0, 0.03, 0.02, 0.0)
        np.testing.assert_allclose(child, np.full(8, 10.0), atol=1e-10)

    def test_higher_risk_aversion_accelerates_early_execution(self):
        low = solve(100, 20, 1.0, 0.02, 0.01, 0.1)[1]
        high = solve(100, 20, 1.0, 0.02, 0.01, 10.0)[1]
        self.assertGreater(high[0], low[0])
        self.assertGreater(high[:5].sum(), low[:5].sum())

    def test_higher_temporary_impact_slows_early_execution(self):
        low = solve(100, 20, 1.0, 0.02, 0.002, 1.0)[1]
        high = solve(100, 20, 1.0, 0.02, 0.05, 1.0)[1]
        self.assertLess(high[0], low[0])

    def test_single_interval_and_cost_decomposition(self):
        x, child, temporary, inventory_risk = solve(5, 1, 2.0, 0.1, 0.5, 2.0)
        np.testing.assert_allclose(x, [5.0, 0.0])
        np.testing.assert_allclose(child, [5.0])
        self.assertGreater(temporary, 0.0)
        self.assertGreater(inventory_risk, 0.0)

    def test_source_is_analytics_only_and_included_by_ea(self):
        source = MODULE.read_text(encoding="utf-8")
        ea = EA.read_text(encoding="utf-8-sig")
        self.assertIn("class COptimalExecutionPlanner", source)
        self.assertIn('#include <AutopsyX/OptimalExecution.mqh>', ea)
        for forbidden in ("OrderSend(", "OrderSendAsync(", "PositionOpen(",
                          "PositionClose(", "ClosePartial(", "CalculateLotSize"):
            self.assertNotIn(forbidden, source)
        self.assertNotIn("COptimalExecutionPlanner", ea.replace(
            '#include <AutopsyX/OptimalExecution.mqh>', ""))


if __name__ == "__main__":
    unittest.main(verbosity=2)
