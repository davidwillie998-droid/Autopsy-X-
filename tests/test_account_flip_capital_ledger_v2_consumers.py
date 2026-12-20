"""Contracts for V2 accounting-consumer cutover and restart-safe baseline migration."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
V2 = (ROOT / "MQL5/Include/AutopsyX/AccountFlipCapitalLedgerV2.mqh").read_text(encoding="utf-8-sig")
ENGINE = (ROOT / "MQL5/Include/AutopsyX/AccountFlipEngine.mqh").read_text(encoding="utf-8-sig")
MAIN = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8-sig")


class AccountFlipV2ConsumerTests(unittest.TestCase):
    def test_read_only_loaded_state_is_separate_from_mutation_lock(self):
        self.assertIn("bool IsActiveJournalLoaded(void) const", V2)
        self.assertIn("return(IsActiveJournalLoaded() && HasMigrationLock());", V2)

    def test_standalone_costs_must_be_proven_ea_owned(self):
        start = V2.index("bool ActiveAccountedRealizedNet(")
        end = V2.index("bool NetBalanceCashFlowsSince(", start)
        method = V2[start:end]
        self.assertIn("record.attributionStatus!=AX_COST_ATTR_CONFIRMED_EA_OWNED", method)
        self.assertIn("return(false);", method)
        self.assertIn("total+=record.commission+record.fee;", method)

    def test_period_cashflow_normalization_uses_balance_deals_from_v2(self):
        start = V2.index("bool NetBalanceCashFlowsSince(")
        end = V2.index("string Header(", start)
        method = V2[start:end]
        self.assertIn("record.dealType!=DEAL_TYPE_BALANCE", method)
        self.assertIn("record.timeMsc<startMsc", method)
        self.assertIn("MathIsValidNumber(netFlows)", method)
        self.assertIn("IsActiveJournalLoaded()", method)

    def test_growth_baseline_migration_tracks_applied_offset(self):
        start = ENGINE.index("bool              MigrateCapitalLedgerBaseline(")
        end = ENGINE.index("bool              RefreshCapitalLedger(", start)
        method = ENGINE[start:end]
        self.assertIn('m_persistKey+"_GV2R"', method)
        self.assertIn('m_persistKey+"_GV2E"', method)
        self.assertIn("nextRealizedOffset-previousRealizedOffset", method)
        self.assertIn("nextExternalOffset-previousExternalOffset", method)
        self.assertIn('m_persistKey+"_GV2S"', method)
        self.assertIn("GlobalVariableGet(migrationStateKey)==1.0", method)
        self.assertIn("GlobalVariableSet(migrationStateKey,2.0)", method)

    def test_startup_moves_growth_accounting_to_v2_after_reconciliation(self):
        reconcile = MAIN.index("g_accountFlipCapitalLedgerV2.ReconcileActiveHistory(0)")
        migration = MAIN.index("g_accountFlip.MigrateCapitalLedgerBaseline(", reconcile)
        self.assertLess(reconcile, migration)
        self.assertIn("ActiveAccountedRealizedNet(v2RealizedNet)", MAIN)
        self.assertIn("g_accountFlip.InvalidateCapitalLedger();", MAIN)

    def test_live_growth_refresh_occurs_after_v2_durable_append(self):
        callback = MAIN.index("g_accountFlipCapitalLedgerV2.ObserveBrokerDeal(trans.deal)")
        refresh = MAIN.index("g_accountFlip.RefreshCapitalLedger(", callback)
        self.assertLess(callback, refresh)
        self.assertIn("ActiveAccountedRealizedNet(v2RealizedNet)", MAIN[callback:refresh+900])

    def test_multi_instance_refresh_replays_active_tail_under_mutex(self):
        start = V2.index("bool RefreshActiveJournalUnderLock(")
        end = V2.index("bool ObserveBrokerDeal(", start)
        method = V2[start:end]
        self.assertIn("IsActiveJournalReady()", method)
        self.assertIn("m_activeBaseCount", method)
        self.assertIn("AdvanceTotals(baseRecords[i]", method)
        self.assertIn("InitializeActiveJournal(identity,baseRecords", method)

    def test_active_file_allows_shared_write_handles_only_with_mutex_serialization(self):
        start = V2.index("int append=FileOpen(activeName,")
        end = V2.index(";", start)
        open_call = V2[start:end]
        self.assertIn("FILE_SHARE_READ", open_call)
        self.assertIn("FILE_SHARE_WRITE", open_call)
        callback = MAIN.index("g_accountFlipCapitalLedgerV2.AcquireMigrationLock()")
        refresh = MAIN.index("RefreshActiveJournalUnderLock()", callback)
        observe = MAIN.index("ObserveBrokerDeal(trans.deal)", refresh)
        release = MAIN.index("ReleaseMigrationLock()", observe)
        self.assertLess(callback, refresh)
        self.assertLess(refresh, observe)
        self.assertLess(observe, release)

    def test_daily_and_weekly_cashflow_consumers_use_v2(self):
        start = MAIN.index("bool AxRefreshPeriodCashFlowBaselines(")
        end = MAIN.index("int OnInit(", start)
        method = MAIN[start:end]
        self.assertIn("g_accountFlipCapitalLedgerV2.NetBalanceCashFlowsSince(dayCapturedAt+1,dayFlows)", method)
        self.assertIn("g_accountFlipCapitalLedgerV2.NetBalanceCashFlowsSince(weekCapturedAt+1,weekFlows)", method)
        self.assertNotIn("g_accountFlipCapitalLedger.NetBalanceCashFlowsSince", method)


    def test_prior_v2_generations_are_scanned_and_validated(self):
        start = V2.index("bool CarryForwardStandaloneCosts(")
        end = V2.index("bool InitializeActiveJournal(", start)
        method = V2[start:end]
        self.assertIn('".active"', method)
        self.assertIn("FileFindFirst(pattern,foundName)", method)
        self.assertIn("CalculateRawFileFingerprint", method)
        self.assertIn("ValidateActiveJournalHeader", method)
        self.assertIn("record.sequence!=expectedSequence", method)
        self.assertIn("AdvanceTotals(record,strategy,external,costs)", method)

    def test_v2_only_standalone_costs_survive_v1_generation_changes(self):
        start = V2.index("bool CarryForwardStandaloneCosts(")
        end = V2.index("bool InitializeActiveJournal(", start)
        method = V2[start:end]
        self.assertIn("record.eventType==AX_CAPITAL_V2_STANDALONE_COST", method)
        self.assertIn("SameDealPayload(records[existing],record)", method)
        self.assertIn("record.sequence=(long)count+1", method)
        self.assertIn("standaloneCosts)", method)
        self.assertIn("return(valid)", method)

    def test_startup_carries_forward_costs_before_active_journal_initialization(self):
        carry = MAIN.index("g_accountFlipCapitalLedgerV2.CarryForwardStandaloneCosts(")
        initialize = MAIN.index("g_accountFlipCapitalLedgerV2.InitializeActiveJournal(", carry)
        reconcile = MAIN.index("g_accountFlipCapitalLedgerV2.ReconcileActiveHistory(", initialize)
        self.assertLess(carry, initialize)
        self.assertLess(initialize, reconcile)
        self.assertIn("migratedStandaloneCosts", MAIN[carry:initialize])

if __name__ == "__main__":
    unittest.main(verbosity=2)
