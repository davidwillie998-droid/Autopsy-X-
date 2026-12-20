"""Regression contracts for portfolio concentration evidence boundaries."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
RISK = (ROOT / "MQL5/Include/AutopsyX/AccountRiskCalculator.mqh").read_text(encoding="utf-8-sig")
CORRELATION = (ROOT / "MQL5/Include/AutopsyX/PortfolioCorrelationEngine.mqh").read_text(encoding="utf-8-sig")
BUDGET = (ROOT / "MQL5/Include/AutopsyX/AccountSurvivalBudget.mqh").read_text(encoding="utf-8-sig")
CAPACITY = (ROOT / "MQL5/Include/AutopsyX/AdaptiveSurvivalCapacity.mqh").read_text(encoding="utf-8-sig")
DOCS = (ROOT / "docs/MODULE_WIRING.md").read_text(encoding="utf-8-sig")

class PortfolioConcentrationEvidenceContractTests(unittest.TestCase):
    def test_non_forex_instruments_invalidate_currency_mapping(self):
        self.assertIn("currencyMappingComplete=false;", RISK)
        self.assertIn("CFDs, metals, crypto, indices and synthetic products", RISK)
        self.assertIn("FOREX_CURRENCY_METADATA_MISSING", RISK)

    def test_currency_units_are_not_promoted_to_cash_without_conversion(self):
        self.assertIn("grossLongUnits", RISK)
        self.assertIn("grossShortUnits", RISK)
        self.assertIn("OrderCalcProfit", RISK)
        self.assertNotIn("concentrationCapacityMoney=", RISK)
        self.assertIn("concentrationCapacityKnown=false;", CAPACITY)

    def test_joint_returns_are_symbol_level_log_returns(self):
        self.assertIn("jointReturns[(scenario+1)*symbolCount]", CORRELATION)
        self.assertIn("MathLog(currentClose/previousClose)", CORRELATION)
        self.assertNotIn("portfolioWeights", CORRELATION)
        self.assertNotIn("portfolioPnlMoney", CORRELATION)

    def test_survival_budget_rejects_unknown_concentration(self):
        self.assertIn("!input.concentrationCapacityKnown", BUDGET)
        self.assertIn("ONE_OR_MORE_SURVIVAL_INPUTS_UNKNOWN", BUDGET)

    def test_documented_policy_and_valuation_gaps_remain_explicit(self):
        self.assertIn("Portfolio concentration producer audit", DOCS)
        self.assertIn("must not invent the policy threshold", DOCS)
        self.assertIn("concentrationCapacityKnown must remain false", DOCS)

if __name__ == "__main__":
    unittest.main(verbosity=2)
