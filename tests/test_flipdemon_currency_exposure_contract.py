"""Source-contract regression tests for portfolio currency exposure attribution.

These checks protect the MQL5 aggregation boundary. They do not claim to
calculate correlations or replace native MetaTrader broker validation.
"""
from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]
SOURCE = (ROOT / "MQL5/Include/AutopsyX/AccountRiskCalculator.mqh").read_text(
    encoding="utf-8"
)


class CurrencyExposureContractTests(unittest.TestCase):
    def setUp(self):
        start = SOURCE.index("bool AccumulateCurrencyExposure(")
        end = SOURCE.index("bool AccumulateSymbolExposure(", start)
        self.currency_aggregate = SOURCE[start:end]

        start = SOURCE.index("bool AccumulateSymbolExposure(")
        end = SOURCE.index("bool WriteAudit(", start)
        self.symbol_aggregate = SOURCE[start:end]

        start = SOURCE.index("bool              ScanPortfolioExposure(")
        end = SOURCE.index("bool              CaptureOpenPositionScenarioLegs(", start)
        self.scan = SOURCE[start:end]

    def test_currency_rows_net_and_retain_gross_directional_units(self):
        self.assertIn("rows[index].netUnits+=signedUnits", self.currency_aggregate)
        self.assertIn("rows[index].grossLongUnits+=signedUnits", self.currency_aggregate)
        self.assertIn("rows[index].grossShortUnits+=MathAbs(signedUnits)", self.currency_aggregate)
        self.assertIn("CURRENCY_EXPOSURE_AGGREGATE_OVERFLOW", self.currency_aggregate)

    def test_forex_buy_and_sell_map_base_and_profit_currency_with_opposite_signs(self):
        self.assertIn("SYMBOL_CALC_MODE_FOREX", self.symbol_aggregate)
        self.assertIn("SYMBOL_CALC_MODE_FOREX_NO_LEVERAGE", self.symbol_aggregate)
        self.assertIn('rows[index].baseCurrency=="" || rows[index].profitCurrency==""',
                      self.symbol_aggregate)
        self.assertIn("(direction==AX_DIR_BUY)?baseUnits:-baseUnits", self.symbol_aggregate)
        self.assertIn("(direction==AX_DIR_BUY)?-profitUnits:profitUnits",
                      self.symbol_aggregate)
        self.assertIn("volume*rows[index].contractSize", self.symbol_aggregate)

    def test_non_forex_assets_are_explicitly_unmapped_not_assumed_uncorrelated(self):
        self.assertIn("CFDs, metals, crypto, indices and synthetic products",
                      self.symbol_aggregate)
        self.assertIn("currencyMappingComplete=false", self.symbol_aggregate)
        non_forex = self.symbol_aggregate.split(
            "// CFDs, metals, crypto, indices and synthetic products", 1
        )[1]
        self.assertIn("currencyMappingComplete=false", non_forex)
        self.assertNotIn("AccumulateCurrencyExposure(currencyRows", non_forex)

    def test_portfolio_scan_propagates_mapping_completeness_and_counts_broker_rows(self):
        self.assertIn("currencyMappingComplete=true", self.scan)
        self.assertIn("AccumulateSymbolExposure(rows,currencyRows,currencyMappingComplete",
                      self.scan)
        self.assertIn("PositionsTotal()", self.scan)
        self.assertIn("OrdersTotal()", self.scan)
        self.assertIn("ORDER_VOLUME_CURRENT", self.scan)
        self.assertIn("SYMBOL_RELATIONSHIP_METADATA_UNKNOWN", self.scan)

    def test_currency_metadata_is_not_guessed_from_symbol_names(self):
        profile_start = SOURCE.index("bool LoadSymbolProfile(")
        profile_end = SOURCE.index("bool ", profile_start + 5)
        profile = SOURCE[profile_start:profile_end]
        self.assertIn("SYMBOL_CURRENCY_BASE", profile)
        self.assertIn("SYMBOL_CURRENCY_PROFIT", profile)
        self.assertIn("SYMBOL_CURRENCY_MARGIN", profile)
        self.assertIn("Blank currency fields are retained as unknown", profile)


if __name__ == "__main__":
    unittest.main(verbosity=2)
