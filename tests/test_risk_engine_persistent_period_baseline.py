import pathlib
import unittest


ROOT = pathlib.Path(__file__).resolve().parents[1]
RISK_ENGINE = ROOT / "MQL5/Include/AutopsyX/RiskEngine.mqh"
REGISTRY = ROOT / "MQL5/Include/AutopsyX/MultiSymbolRiskRegistry.mqh"


class PersistentPeriodBaselineContract(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.risk = RISK_ENGINE.read_text(encoding="utf-8-sig")
        cls.registry = REGISTRY.read_text(encoding="utf-8-sig")

    def test_period_keys_are_account_server_and_period_scoped(self):
        self.assertIn('AccountInfoInteger(ACCOUNT_LOGIN)', self.risk)
        self.assertIn('AccountInfoString(ACCOUNT_SERVER)', self.risk)
        self.assertIn('PeriodStateKey(const string period,const datetime start', self.risk)
        self.assertIn('StringFormat("AXR_%s_%I64d_%u_%I64d_%s"', self.risk)

    def test_daily_and_weekly_baselines_load_from_terminal_persistence(self):
        self.assertIn('LoadOrCreatePeriodState("D",dayStart,m_dayStartEquity,m_dailyLockout)', self.risk)
        self.assertIn('LoadOrCreatePeriodState("W",weekStart,m_weekStartEquity,m_weeklyLockout)', self.risk)
        self.assertIn('GlobalVariableCheck(baselineKey)', self.risk)
        self.assertIn('GlobalVariableGet(baselineKey)', self.risk)

    def test_breached_daily_and_weekly_lockouts_survive_restart(self):
        self.assertIn('PersistPeriodLockout("D",m_dayStartTime)', self.risk)
        self.assertIn('PersistPeriodLockout("W",m_weekStartTime)', self.risk)
        self.assertIn('GlobalVariableSet(lockKey,1.0)', self.risk)
        self.assertIn('locked=(GlobalVariableGet(lockKey)>0.5)', self.risk)

    def test_unavailable_persistent_state_fails_closed(self):
        self.assertIn('m_periodStateReady=(dayReady && weekReady', self.risk)
        self.assertIn('if(!m_periodStateReady)', self.risk)
        self.assertIn('PERSISTENT_DAILY_WEEKLY_BASELINE_NOT_READY', self.risk)
        self.assertIn('if(!m_periodStateReady ||', self.risk)

    def test_all_symbol_engines_use_the_same_account_scoped_key_contract(self):
        self.assertIn('m_engines[m_count].Configure', self.registry)
        self.assertIn('m_engines[m_count].OnTickHousekeeping()', self.registry)
        self.assertIn('m_engines[i].OnTickHousekeeping()', self.registry)
        self.assertNotIn('symbol,period,start', self.risk)


if __name__ == "__main__":
    unittest.main()
