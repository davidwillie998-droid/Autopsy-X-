"""Source-contract and arithmetic tests for portfolio currency exposure.

The Python reference tests do not emulate MT5 symbol metadata or prove that
PortfolioIntelligence.mqh compiles. Native MetaEditor validation remains required.
"""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"
MODULE = ROOT / "MQL5/Include/AutopsyX/PortfolioIntelligence.mqh"
HISTORY_RECONCILER = ROOT / "MQL5/Include/AutopsyX/CampaignHistoryReconciler.mqh"


def pair_exposure(base: str, quote: str, side: str, lots: float,
                  contract_size: float, price: float) -> dict[str, tuple[float, float]]:
    if side not in ("BUY", "SELL"):
        raise ValueError("INVALID_SIDE")
    if lots <= 0 or contract_size <= 0 or price <= 0:
        raise ValueError("INVALID_NOTIONAL")
    sign = 1.0 if side == "BUY" else -1.0
    base_units = lots * contract_size
    quote_units = base_units * price
    return {
        base: (sign * base_units, base_units),
        quote: (-sign * quote_units, quote_units),
    }


def aggregate(*instruments):
    result: dict[str, list[float]] = {}
    for item in instruments:
        for currency, (net, gross) in item.items():
            slot = result.setdefault(currency, [0.0, 0.0])
            slot[0] += net
            slot[1] += gross
    return result


class CurrencyExposureArithmeticTests(unittest.TestCase):
    def test_buy_creates_long_base_and_short_quote(self):
        result = pair_exposure("EUR", "USD", "BUY", 1.0, 100000.0, 1.10)
        self.assertAlmostEqual(result["EUR"][0], 100000.0)
        self.assertAlmostEqual(result["EUR"][1], 100000.0)
        self.assertAlmostEqual(result["USD"][0], -110000.0)
        self.assertAlmostEqual(result["USD"][1], 110000.0)

    def test_sell_reverses_currency_signs(self):
        result = pair_exposure("EUR", "USD", "SELL", 0.5, 100000.0, 1.10)
        self.assertAlmostEqual(result["EUR"][0], -50000.0)
        self.assertAlmostEqual(result["EUR"][1], 50000.0)
        self.assertAlmostEqual(result["USD"][0], 55000.0)
        self.assertAlmostEqual(result["USD"][1], 55000.0)

    def test_cross_pair_positions_reveal_shared_currency_concentration(self):
        eurusd = pair_exposure("EUR", "USD", "BUY", 1.0, 100000.0, 1.10)
        gbpusd = pair_exposure("GBP", "USD", "BUY", 1.0, 100000.0, 1.25)
        result = aggregate(eurusd, gbpusd)
        self.assertAlmostEqual(result["USD"][0], -235000.0)
        self.assertAlmostEqual(result["USD"][1], 235000.0)
        self.assertEqual(result["EUR"][0], 100000.0)
        self.assertEqual(result["GBP"][0], 100000.0)

    def test_opposing_pairs_net_currency_exposure_but_preserve_gross(self):
        buy = pair_exposure("EUR", "USD", "BUY", 1.0, 100000.0, 1.10)
        sell = pair_exposure("EUR", "USD", "SELL", 1.0, 100000.0, 1.10)
        result = aggregate(buy, sell)
        self.assertEqual(result["EUR"][0], 0.0)
        self.assertEqual(result["EUR"][1], 200000.0)
        self.assertEqual(result["USD"][0], 0.0)
        self.assertAlmostEqual(result["USD"][1], 220000.0)


class PortfolioIntelligenceSourceContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ea = EA.read_text(encoding="utf-8")
        cls.module = MODULE.read_text(encoding="utf-8")

    def test_module_scans_positions_pending_orders_and_candidate(self):
        for token in ("PositionsTotal()", "OrdersTotal()", "ORDER_VOLUME_CURRENT",
                      "POSITION_VOLUME", "proposedSymbol", "proposedVolume"):
            self.assertIn(token, self.module)

    def test_currency_exposure_uses_broker_symbol_metadata(self):
        for token in ("SYMBOL_CURRENCY_BASE", "SYMBOL_CURRENCY_PROFIT",
                      "SYMBOL_TRADE_CONTRACT_SIZE", "POSITION_PRICE_CURRENT"):
            self.assertIn(token, self.module)

    def test_both_net_and_gross_exposure_are_retained(self):
        self.assertIn("snapshot.netUnits[baseIndex]", self.module)
        self.assertIn("snapshot.grossUnits[baseIndex]", self.module)
        self.assertIn("snapshot.netUnits[quoteIndex]", self.module)
        self.assertIn("snapshot.grossUnits[quoteIndex]", self.module)

    def test_unsupported_instruments_are_reported_not_silently_zeroed(self):
        self.assertIn("snapshot.unsupportedInstruments++", self.module)
        self.assertIn("snapshot.factorCoverageComplete=false", self.module)
        self.assertIn("Unsupported non-FX instruments are reported, not vetoed", self.module)

    def test_no_fixed_position_or_percentage_limit_is_added(self):
        for forbidden in ("MaxOpenPositions", "MaxPositionsPerSymbol",
                          "MaxExposureLots", "2.0", "riskPercent"):
            self.assertNotIn(forbidden, self.module)

    def test_live_entry_wires_observer_after_account_mutex(self):
        self.assertIn("#include <AutopsyX/PortfolioIntelligence.mqh>", self.ea)
        self.assertIn("CPortfolioIntelligence g_portfolioIntelligence;", self.ea)
        acquire = self.ea.index("g_accountRiskCoordinator.TryAcquire()")
        scan = self.ea.index("g_portfolioIntelligence.Scan(", acquire)
        account_risk = self.ea.index("g_accountRisk.Evaluate(", acquire)
        self.assertLess(acquire, scan)
        self.assertLess(scan, account_risk)

    def test_live_entry_uses_declared_factor_coverage_field(self):
        self.assertIn("portfolioSnapshot.factorCoverageComplete", self.ea)
        self.assertNotIn("portfolioSnapshot.fxCoverageComplete", self.ea)
        self.assertIn("bool   factorCoverageComplete;", self.module)


    def test_restart_recovery_has_no_fixed_position_record_ceiling(self):
        recovery = (ROOT / "MQL5/Include/AutopsyX/RestartRecovery.mqh").read_text(encoding="utf-8")
        self.assertIn("SAxOpenSetupRecord m_records[];", recovery)
        self.assertIn("ArrayResize(m_records,m_count+1)", recovery)
        self.assertIn("SAxOpenSetupRecord snapshot[];", recovery)
        self.assertNotIn("AX_RECOVERY_MAX_ENTRIES", recovery)

    def test_history_recovery_handles_multiple_prepared_intents_without_one_intent_cap(self):
        reconciler = HISTORY_RECONCILER.read_text(encoding="utf-8")
        intent_journal = (ROOT / "MQL5/Include/AutopsyX/CampaignIntentJournal.mqh").read_text(encoding="utf-8")
        self.assertIn("intentJournal.ReconcilePreparedOrders(0,boundCount,rejectedCount,ambiguousCount)", reconciler)
        self.assertIn("intentJournal.PreparedIntentCount()>0", reconciler)
        self.assertIn("for(int i=0;i<ArraySize(m_items);i++)", intent_journal)
        self.assertNotIn("MULTIPLE_UNRESOLVED_CAMPAIGN_INTENTS", reconciler)
        self.assertNotIn("FindOnlyPreparedIntent", reconciler)


if __name__ == "__main__":
    unittest.main(verbosity=2)
