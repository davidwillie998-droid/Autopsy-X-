"""Read-only V1 journal file-loader contracts."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
V2 = (ROOT / "MQL5/Include/AutopsyX/AccountFlipCapitalLedgerV2.mqh").read_text(encoding="utf-8-sig")
V1 = (ROOT / "MQL5/Include/AutopsyX/AccountFlipCapitalLedger.mqh").read_text(encoding="utf-8-sig")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8-sig")


class AccountFlipCapitalLedgerV1FileLoaderTests(unittest.TestCase):
    def test_loader_opens_source_read_only_with_shared_read_access(self):
        start = V2.index("bool LoadLegacyV1JournalReadOnly(")
        end = V2.index("bool WriteLegacyV2StageExclusive(", start)
        loader = V2[start:end]
        self.assertIn("FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ", loader)
        self.assertNotIn("FILE_WRITE", loader)
        self.assertNotIn("FileWrite", loader)
        self.assertNotIn("FileDelete", loader)
        self.assertNotIn("FileMove", loader)

    def test_header_and_every_record_require_line_termination(self):
        start = V2.index("bool LoadLegacyV1JournalReadOnly(")
        end = V2.index("bool WriteLegacyV2StageExclusive(", start)
        loader = V2[start:end]
        self.assertGreaterEqual(loader.count("FileIsLineEnding(handle)"), 2)
        self.assertIn('if(line=="" || !FileIsLineEnding(handle))', loader)

    def test_source_size_position_and_modification_time_must_remain_stable(self):
        start = V2.index("bool LoadLegacyV1JournalReadOnly(")
        end = V2.index("bool WriteLegacyV2StageExclusive(", start)
        loader = V2[start:end]
        self.assertIn("long initialSize=0,initialModify=0", loader)
        self.assertIn("CalculateRawFileFingerprint(fileName,initialHashA,initialHashB", loader)
        self.assertIn("initialModify", loader)
        self.assertIn("finalPosition=FileTell(handle)", loader)
        self.assertIn("finalSize!=initialSize", loader)
        self.assertIn("finalModify!=initialModify", loader)

    def test_raw_source_bytes_are_fingerprinted_before_and_after_text_read(self):
        self.assertIn("CalculateRawFileFingerprint(fileName,initialHashA,initialHashB", V2)
        self.assertIn("CalculateRawFileFingerprint(fileName,finalHashA,finalHashB", V2)
        self.assertIn("finalHashA!=initialHashA", V2)
        self.assertIn("finalHashB!=initialHashB", V2)
        self.assertIn("FILE_READ|FILE_BIN|FILE_SHARE_READ", V2)
        self.assertIn("FileReadArray(handle,buffer,0,requested)", V2)
        self.assertIn("-RAW-%u-%u", V2)

    def test_raw_fingerprint_rejects_non_crlf_and_incomplete_framing(self):
        start = V2.index("bool CalculateRawFileFingerprint(")
        end = V2.index("bool IsTradeDeal(", start)
        fingerprint = V2[start:end]
        self.assertIn("previousByte==13 && currentByte!=10", fingerprint)
        self.assertIn("currentByte==10 && (!hasPrevious || previousByte!=13)", fingerprint)
        self.assertIn("if(!lastPairWasCRLF)", fingerprint)
        self.assertIn("currentByte==0x00", fingerprint)

    def test_loaded_snapshot_must_pass_identity_and_full_journal_validation(self):
        start = V2.index("bool LoadLegacyV1JournalReadOnly(")
        end = V2.index("bool WriteLegacyV2StageExclusive(", start)
        loader = V2[start:end]
        self.assertIn("BuildLegacyV1MigrationIdentity(lines,identity)", loader)
        self.assertIn("ValidateLegacyV1Journal(lines,converted,strategyNet,externalFlows)", loader)

    def test_migration_mutex_uses_exclusive_handle_without_share_flags(self):
        start = V2.index("bool AcquireMigrationLock(")
        end = V2.index("bool HasMigrationLock(", start)
        lock = V2[start:end]
        self.assertIn("FILE_READ|FILE_WRITE|FILE_BIN", lock)
        open_start = lock.index("FileOpen(lockFile,")
        open_end = lock.index(";", open_start)
        open_call = lock[open_start:open_end]
        self.assertNotIn("FILE_SHARE_READ", open_call)
        self.assertNotIn("FILE_SHARE_WRITE", open_call)
        self.assertIn("FileSize(handle)!=0", lock)
        self.assertIn("FileClose(handle);", lock)

    def test_lock_is_persistent_and_release_closes_only_the_handle(self):
        start = V2.index("string MigrationLockFileName(")
        end = V2.index("bool HasMigrationLock(", start)
        lock = V2[start:end]
        self.assertIn("FlipDemon_CapitalV2_Migration_", lock)
        self.assertIn("FileClose(m_migrationLockHandle)", lock)
        self.assertNotIn("FileDelete", lock)
        self.assertNotIn("FileMove", lock)
        self.assertNotIn("FileWrite", lock)

    def test_v1_appends_hold_the_same_exclusive_migration_mutex(self):
        self.assertIn("AppendWhileMigrationGuardHeld", V1)
        self.assertIn("FlipDemon_CapitalV2_Migration_", V1)
        self.assertIn("FILE_READ|FILE_WRITE|FILE_BIN", V1)
        self.assertIn("FileClose(guard);", V1)
        self.assertIn("bool appended=AppendWhileMigrationGuardHeld(r);", V1)

    def test_v2_snapshot_requires_lock_before_reading_v1(self):
        start = V2.index("bool LoadLegacyV1JournalReadOnly(")
        end = V2.index("bool WriteLegacyV2StageExclusive(", start)
        loader = V2[start:end]
        self.assertIn("m_migrationLockHandle==INVALID_HANDLE", loader)

    def test_identity_cannot_change_while_migration_lock_is_held(self):
        start = V2.index("bool Configure(")
        end = V2.index("bool IsConfigured(", start)
        configure = V2[start:end]
        self.assertIn("m_migrationLockHandle!=INVALID_HANDLE", configure)

    def test_v2_stage_writer_requires_lock_and_never_truncates_existing_files(self):
        start = V2.index("bool WriteLegacyV2StageExclusive(")
        end = V2.index("bool PublishLegacyV2MigrationMarker(", start)
        writer = V2[start:end]
        self.assertIn("!HasMigrationLock()", writer)
        self.assertIn("FileIsExist(stageFileName)", writer)
        self.assertIn("FILE_READ|FILE_WRITE|FILE_TXT|FILE_ANSI", writer)
        self.assertNotIn("FileOpen(stageFileName,FILE_WRITE|FILE_TXT|FILE_ANSI)", writer)
        self.assertNotIn("FileDelete", writer)
        self.assertNotIn("FileMove", writer)

    def test_v2_stage_writer_flushes_and_reopens_for_independent_validation(self):
        start = V2.index("bool WriteLegacyV2StageExclusive(")
        end = V2.index("bool PublishLegacyV2MigrationMarker(", start)
        writer = V2[start:end]
        self.assertIn("FileFlush(handle)", writer)
        self.assertIn("FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ", writer)
        self.assertIn("Parse(line,decoded)", writer)
        self.assertIn("Serialize(decoded)!=Serialize(records[recordIndex])", writer)
        self.assertIn("verifiedStrategy==expectedStrategyNet", writer)
        self.assertIn("verifiedExternal==expectedExternalFlows", writer)

    def test_v2_stage_writer_enforces_contiguous_sequence_and_unique_tickets(self):
        start = V2.index("bool WriteLegacyV2StageExclusive(")
        end = V2.index("bool PublishLegacyV2MigrationMarker(", start)
        writer = V2[start:end]
        self.assertIn("record.sequence!=expectedSequence", writer)
        self.assertIn("records[prior].dealTicket==record.dealTicket", writer)
        self.assertIn("decoded.sequence!=(long)recordIndex+1", writer)

    def test_stage_recovery_inspects_existing_stage_read_only(self):
        start = V2.index("bool WriteLegacyV2StageExclusive(")
        end = V2.index("bool PublishLegacyV2MigrationMarker(", start)
        writer = V2[start:end]
        self.assertIn("FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ", writer)
        self.assertIn("prefixCount>=ArraySize(records)", writer)
        self.assertIn("!FileIsLineEnding(inspect)", writer)
        self.assertIn("Serialize(decoded)!=Serialize(records[prefixCount])", writer)

    def test_stage_recovery_appends_only_after_verified_prefix(self):
        start = V2.index("bool WriteLegacyV2StageExclusive(")
        end = V2.index("bool PublishLegacyV2MigrationMarker(", start)
        writer = V2[start:end]
        self.assertIn("prefixSize!=inspectedSize", writer)
        self.assertIn("FileSize(handle)!=prefixSize", writer)
        self.assertIn("FileSeek(handle,0,SEEK_END)", writer)
        self.assertIn("for(int i=prefixCount;i<ArraySize(records);i++)", writer)
        self.assertIn("if(prefixCount==ArraySize(records))", writer)

    def test_stage_recovery_never_repairs_partial_or_conflicting_records(self):
        start = V2.index("bool WriteLegacyV2StageExclusive(")
        end = V2.index("bool PublishLegacyV2MigrationMarker(", start)
        writer = V2[start:end]
        self.assertIn("if(!prefixValid || prefixSize!=inspectedSize", writer)
        self.assertIn("return(false);", writer)
        self.assertNotIn("FileDelete", writer)
        self.assertNotIn("FileMove", writer)

    def test_recovered_stage_is_reopened_and_fully_revalidated(self):
        start = V2.index("bool WriteLegacyV2StageExclusive(")
        end = V2.index("bool PublishLegacyV2MigrationMarker(", start)
        writer = V2[start:end]
        self.assertIn("FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ", writer)
        self.assertIn("verifyPosition==persistedSize", writer)
        self.assertIn("verifiedStrategy==expectedStrategyNet", writer)
        self.assertIn("verifiedExternal==expectedExternalFlows", writer)

    def test_stage_completion_marker_requires_a_fresh_stage_validation(self):
        start = V2.index("bool PublishLegacyV2MigrationMarker(")
        end = V2.index("bool VerifyLegacyV2MigrationPublicationReadOnly(", start)
        publisher = V2[start:end]
        self.assertIn("!HasMigrationLock()", publisher)
        self.assertIn("!FileIsExist(stageFileName)", publisher)
        self.assertIn("WriteLegacyV2StageExclusive(stageFileName", publisher)

    def test_existing_completion_marker_is_idempotent_but_conflicts_are_preserved(self):
        start = V2.index("bool PublishLegacyV2MigrationMarker(")
        end = V2.index("bool VerifyLegacyV2MigrationPublicationReadOnly(", start)
        publisher = V2[start:end]
        self.assertIn("if(FileIsExist(markerFileName))", publisher)
        self.assertIn("FileReadString(existing)==marker", publisher)
        self.assertIn("FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ", publisher)
        self.assertNotIn("FileDelete", publisher)
        self.assertNotIn("FileMove", publisher)

    def test_new_completion_marker_is_flushed_and_reopened_read_only(self):
        start = V2.index("bool PublishLegacyV2MigrationMarker(")
        end = V2.index("bool VerifyLegacyV2MigrationPublicationReadOnly(", start)
        publisher = V2[start:end]
        self.assertIn("FileFlush(handle)", publisher)
        self.assertIn("FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ", publisher)
        self.assertIn("verifyPosition==persistedSize", publisher)
        self.assertIn("verifySize==persistedSize", publisher)

    def test_startup_publication_verifier_requires_lock_and_both_artifacts(self):
        start = V2.index("bool VerifyLegacyV2MigrationPublicationReadOnly(")
        end = V2.index("bool VerifyCurrentV1MigrationReadOnly(", start)
        verifier = V2[start:end]
        self.assertIn("!HasMigrationLock()", verifier)
        self.assertIn("!FileIsExist(stageFileName)", verifier)
        self.assertIn("!FileIsExist(markerFileName)", verifier)

    def test_startup_publication_verifier_uses_read_only_handles(self):
        start = V2.index("bool VerifyLegacyV2MigrationPublicationReadOnly(")
        end = V2.index("bool VerifyCurrentV1MigrationReadOnly(", start)
        verifier = V2[start:end]
        self.assertIn("FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ", verifier)
        self.assertNotIn("FILE_WRITE", verifier)
        self.assertNotIn("FileDelete", verifier)
        self.assertNotIn("FileMove", verifier)

    def test_startup_publication_verifier_rejects_marker_or_stage_mismatch(self):
        start = V2.index("bool VerifyLegacyV2MigrationPublicationReadOnly(")
        end = V2.index("bool VerifyCurrentV1MigrationReadOnly(", start)
        verifier = V2[start:end]
        self.assertIn("FileReadString(markerHandle)==expectedMarker", verifier)
        self.assertIn("FileReadString(stageHandle)==expectedHeader", verifier)
        self.assertIn("Serialize(decoded)!=Serialize(records[index])", verifier)
        self.assertIn("index==ArraySize(records)", verifier)
        self.assertIn("stagePosition==stageSize", verifier)

    def test_ea_startup_runs_v2_preflight_only_after_v1_reconciliation(self):
        reconcile = EA.index("!g_accountFlipCapitalLedger.ReconcileHistory(0)")
        preflight = EA.index("V2 shadow startup")
        self.assertLess(reconcile, preflight)
        self.assertIn("g_accountFlipCapitalLedger.IsReady()", EA[preflight:])

    def test_ea_startup_initializes_and_reconciles_v2_active_shadow(self):
        start = EA.index("V2 shadow startup")
        end = EA.index("g_vwap.Configure", start)
        block = EA[start:end]
        self.assertIn("VerifyCurrentV1MigrationReadOnly", block)
        self.assertIn("InitializeActiveJournal", block)
        self.assertIn("ReconcileActiveHistory(0)", block)
        self.assertIn("ReleaseMigrationLock()", block)
        self.assertIn("g_accountFlipCapitalLedgerV2ShadowReady=true", block)
        self.assertIn("accounting_consumer=%s", block)
        self.assertIn("MigrateCapitalLedgerBaseline", block)

    def test_ea_v2_shadow_observes_deals_after_v1_append_under_shared_mutex(self):
        start = EA.index("V1 records the broker event first for rollback compatibility")
        end = EA.index("symbol=HistoryDealGetString(trans.deal,DEAL_SYMBOL)", start)
        block = EA[start:end]
        self.assertIn("g_accountFlipCapitalLedgerV2.AcquireMigrationLock()", block)
        self.assertIn("g_accountFlipCapitalLedgerV2.ObserveBrokerDeal(trans.deal)", block)
        self.assertIn("g_accountFlipCapitalLedgerV2.ReleaseMigrationLock()", block)
        self.assertIn("g_accountFlipCapitalLedger.ObserveBrokerDeal(trans.deal)", EA)

    def test_ea_deinit_closes_v2_active_handle_before_v1_deinit(self):
        start = EA.index("void OnDeinit")
        end = EA.index("void On", start + 8)
        block = EA[start:end]
        self.assertLess(block.index("g_accountFlipCapitalLedgerV2.CloseActiveJournal()"),
                        block.index("g_accountFlipCapitalLedger.Deinit()"))
        self.assertIn("g_accountFlipCapitalLedgerV2.ReleaseMigrationLock()", block)

    def test_ea_startup_moves_growth_consumers_to_verified_v2_domain(self):
        start = EA.index("V2 shadow startup")
        end = EA.index("g_vwap.Configure", start)
        block = EA[start:end]
        self.assertIn("accounting_consumer=%s", block)
        self.assertIn("MigrateCapitalLedgerBaseline", block)
        self.assertIn("g_accountFlipCapitalLedger.JournalFileName()", block)
        self.assertIn("g_accountFlipCapitalLedgerV2.VerifyCurrentV1MigrationReadOnly", block)
        self.assertIn("g_accountFlipCapitalLedgerV2.ReleaseMigrationLock()", block)
        self.assertIn("MigrateCapitalLedgerBaseline", block)
        self.assertIn("V2 cost attribution or baseline migration unavailable", block)
        self.assertNotIn("g_accountFlipCapitalLedgerV2.Init(", block)
        self.assertNotIn("g_accountFlipCapitalLedgerV2.Activate(", block)

    def test_live_journal_has_a_distinct_identity_bound_filename(self):
        start = V2.index("bool BuildActiveJournalFileName(")
        end = V2.index("string ActiveJournalHeader(", start)
        method = V2[start:end]
        self.assertIn('activeFileName=prefix+".active"', method)
        self.assertIn('StringFind(migrationIdentity,"|")', method)
        self.assertNotIn('FileDelete', method)
        self.assertNotIn('FileMove', method)

    def test_active_header_carries_verified_snapshot_sequence_and_totals(self):
        start = V2.index("string ActiveJournalHeader(")
        end = V2.index("bool ValidateActiveJournalHeader(", start)
        method = V2[start:end]
        self.assertIn('"AXCL|2ACTIVE|', method)
        self.assertIn('baseSequence', method)
        self.assertIn('baseStrategyNet', method)
        self.assertIn('baseExternalFlows', method)
        self.assertIn('baseStandaloneCosts', method)
        self.assertIn('baseSequence<0', method)
        self.assertIn('MathIsValidNumber', method)

    def test_active_artifact_rejects_single_path_separators(self):
        start = V2.index("bool BuildActiveJournalFileName(")
        end = V2.index("string ActiveJournalHeader(", start)
        filename = V2[start:end]
        self.assertIn('StringFind(migrationIdentity,"\\\\")', filename)
        header_start = V2.index("string ActiveJournalHeader(")
        header_end = V2.index("bool ValidateActiveJournalHeader(", header_start)
        header = V2[header_start:header_end]
        self.assertIn('StringFind(migrationIdentity,"/")', header)
        self.assertIn('StringFind(migrationIdentity,"\\\\")', header)

    def test_active_header_validation_is_exact_and_canonical(self):
        start = V2.index("bool ValidateActiveJournalHeader(")
        end = V2.index("string Header(", start)
        method = V2[start:end]
        self.assertIn("header==expected", method)
        self.assertIn("ActiveJournalHeader(", method)

    def test_legacy_stage_and_live_journal_are_separate_artifacts(self):
        self.assertIn('stageFileName=prefix+".stage"', V2)
        self.assertIn('activeFileName=prefix+".active"', V2)
        self.assertIn("The migrated stage is immutable", V2)
        self.assertIn("New active-journal records must continue at baseSequence + 1", V2)

    def test_active_journal_initialization_requires_migration_lock(self):
        start = V2.index("bool InitializeActiveJournal(")
        end = V2.index("bool AppendActiveRecord(", start)
        method = V2[start:end]
        self.assertIn("!HasMigrationLock()", method)
        self.assertIn("BuildActiveJournalFileName", method)
        self.assertIn("ActiveJournalHeader", method)

    def test_active_journal_replays_contiguous_records_and_rejects_torn_tail(self):
        start = V2.index("bool InitializeActiveJournal(")
        end = V2.index("bool AppendActiveRecord(", start)
        method = V2[start:end]
        self.assertIn("record.sequence!=(long)ArraySize(m_activeRecords)+1", method)
        self.assertIn("!FileIsLineEnding(inspect)", method)
        self.assertIn("inspectPosition!=inspectSize", method)
        self.assertNotIn("FileDelete", method)
        self.assertNotIn("FileMove", method)

    def test_active_journal_replay_checks_raw_framing_and_snapshot_stability(self):
        start = V2.index("bool InitializeActiveJournal(")
        end = V2.index("bool AppendActiveRecord(", start)
        method = V2[start:end]
        self.assertIn("CalculateRawFileFingerprint(activeName,initialHashA,initialHashB", method)
        self.assertIn("CalculateRawFileFingerprint(activeName,finalHashA,finalHashB", method)
        self.assertIn("initialHashA!=finalHashA", method)
        self.assertIn("initialHashB!=finalHashB", method)
        self.assertIn("initialSize!=finalSize", method)
        self.assertIn("initialModify!=finalModify", method)

    def test_active_journal_replay_rejects_duplicate_deal_tickets(self):
        start = V2.index("bool InitializeActiveJournal(")
        end = V2.index("bool AppendActiveRecord(", start)
        method = V2[start:end]
        self.assertIn("m_activeRecords[prior].dealTicket==record.dealTicket", method)

    def test_active_journal_writes_real_crlf_terminators(self):
        start = V2.index("bool InitializeActiveJournal(")
        end = V2.index("bool IsActiveJournalReady(", start)
        method = V2[start:end]
        slash = chr(92)
        self.assertIn('expectedHeader+"' + slash + 'r' + slash + 'n"', method)
        self.assertIn('serialized+"' + slash + 'r' + slash + 'n"', method)
        double_slash = slash * 2
        self.assertNotIn('expectedHeader+"' + double_slash + 'r' + double_slash + 'n"', method)
        self.assertNotIn('serialized+"' + double_slash + 'r' + double_slash + 'n"', method)

    def test_active_journal_append_is_durable_before_memory_commit(self):
        start = V2.index("bool AppendActiveRecord(")
        end = V2.index("bool IsActiveJournalReady(", start)
        method = V2[start:end]
        self.assertLess(method.index("FileWriteString"), method.index("m_activeRecords[count]=record"))
        self.assertIn("FileFlush(m_activeHandle)", method)
        self.assertIn("written!=expected", method)
        self.assertIn("m_activeReady=false", method)

    def test_active_journal_duplicate_ticket_is_idempotent_only_for_identical_payload(self):
        start = V2.index("bool AppendActiveRecord(")
        end = V2.index("bool IsActiveJournalReady(", start)
        method = V2[start:end]
        self.assertIn("SameDealPayload(m_activeRecords[i],candidate)", method)
        self.assertIn("return(SameDealPayload", method)
        self.assertIn("record.sequence=m_activeSequence+1", method)

    def test_active_journal_totals_include_base_snapshot_and_replayed_tail(self):
        start = V2.index("bool InitializeActiveJournal(")
        end = V2.index("bool IsActiveJournalReady(", start)
        method = V2[start:end]
        self.assertIn("AdvanceTotals(baseRecords[i],strategy,external,costs)", method)
        self.assertIn("AdvanceTotals(record,strategy,external,costs)", method)
        self.assertIn("m_activeStrategyNet=strategy", method)
        self.assertIn("m_activeExternalFlows=external", method)
        self.assertIn("m_activeStandaloneCosts=costs", method)

    def test_v2_observer_requires_active_journal_and_persists_by_ticket(self):
        start = V2.index("bool ObserveBrokerDeal(")
        end = V2.index("bool IsActiveJournalReady(", start)
        method = V2[start:end]
        self.assertIn("IsActiveJournalReady()", method)
        self.assertIn("HistoryDealSelect(ticket)", method)
        self.assertIn("AppendActiveRecord(record)", method)

    def test_v2_trade_deals_keep_position_id_and_execution_costs(self):
        start = V2.index("bool ObserveBrokerDeal(")
        end = V2.index("bool IsActiveJournalReady(", start)
        method = V2[start:end]
        self.assertIn("record.positionIdentifier=positionId", method)
        self.assertIn("DEAL_COMMISSION", method)
        self.assertIn("DEAL_FEE", method)
        self.assertIn("dealMagic!=m_magic", method)

    def test_v2_standalone_commissions_use_position_attribution(self):
        start = V2.index("bool ObserveBrokerDeal(")
        end = V2.index("bool IsActiveJournalReady(", start)
        method = V2[start:end]
        self.assertIn("IsCommissionDeal(dealType)", method)
        self.assertIn("ClassifyPositionCost(positionId,symbol)", method)
        self.assertIn("AX_CAPITAL_V2_STANDALONE_COST", method)

    def test_v2_cost_attribution_marks_mixed_magic_history_ambiguous(self):
        start = V2.index("ENUM_AX_COST_ATTRIBUTION ClassifyPositionCost(")
        end = V2.index("public:", start)
        method = V2[start:end]
        self.assertIn("HistorySelectByPosition", method)
        self.assertIn("foundEA && !foundOther", method)
        self.assertIn("foundEA && foundOther", method)
        self.assertIn("AX_COST_ATTR_AMBIGUOUS", method)
        self.assertIn("AX_COST_ATTR_UNALLOCATED", method)

    def test_v2_account_level_commission_does_not_require_symbol(self):
        start = V2.index("if(r.eventType==AX_CAPITAL_V2_STANDALONE_COST)")
        end = V2.index("return(false);", start)
        validator = V2[start:end]
        self.assertNotIn('r.symbol!=""', validator)

    def test_v2_reconciliation_requires_active_journal_and_broker_history(self):
        start = V2.index("bool ReconcileActiveHistory(")
        end = V2.index("bool IsActiveJournalReady(", start)
        method = V2[start:end]
        self.assertIn("IsActiveJournalReady()", method)
        self.assertIn("HistorySelect(fromTime,TimeCurrent())", method)
        self.assertIn("HistoryDealsTotal()", method)

    def test_v2_reconciliation_does_not_reclassify_existing_legacy_records(self):
        start = V2.index("bool ReconcileActiveHistory(")
        end = V2.index("bool IsActiveJournalReady(", start)
        method = V2[start:end]
        self.assertIn("FindActiveRecordIndex(brokerTickets[k])>=0", method)
        self.assertIn("continue;", method)
        self.assertIn("position ID zero", V2)

    def test_v2_reconciliation_verifies_every_journal_record_before_ingestion(self):
        start = V2.index("bool ReconcileActiveHistory(")
        end = V2.index("bool IsActiveJournalReady(", start)
        method = V2[start:end]
        self.assertIn("VerifyActiveRecordAgainstBroker(m_activeRecords[j])", method)
        self.assertIn("ObserveBrokerDeal(brokerTickets[k])", method)

    def test_v2_broker_verification_compares_identity_and_financial_payload(self):
        start = V2.index("bool VerifyActiveRecordAgainstBroker(")
        end = V2.index("bool ReconcileActiveHistory(", start)
        method = V2[start:end]
        for token in ["DEAL_TIME_MSC", "DEAL_MAGIC", "DEAL_POSITION_ID",
                      "DEAL_TYPE", "DEAL_SYMBOL", "DEAL_PROFIT",
                      "DEAL_SWAP", "DEAL_COMMISSION", "DEAL_FEE"]:
            self.assertIn(token, method)
        self.assertIn("brokerProfit+brokerCommission", method)

    def test_v2_reconciliation_fails_closed_on_missing_or_changed_broker_deal(self):
        start = V2.index("bool VerifyActiveRecordAgainstBroker(")
        end = V2.index("bool IsActiveJournalReady(", start)
        block = V2[start:end]
        self.assertIn("if(record.dealTicket==0 || !HistoryDealSelect(record.dealTicket))", block)
        self.assertIn("if(!VerifyActiveRecordAgainstBroker(m_activeRecords[j]))", block)
        self.assertIn("return(false);", block)

    def test_active_journal_handle_closes_before_migration_lock_release_on_destruction(self):
        start = V2.index("~CAccountFlipCapitalLedgerV2(void)")
        end = V2.index("bool Configure(", start)
        method = V2[start:end]
        self.assertLess(method.index("CloseActiveJournal()"), method.index("ReleaseMigrationLock()"))

    def test_v1_journal_path_accessor_is_read_only(self):
        self.assertIn("string JournalFileName(void) const { return(m_fileName); }", V1)

    def test_restart_gate_reloads_current_v1_and_derives_identity_bound_artifacts(self):
        start = V2.index("bool VerifyCurrentV1MigrationReadOnly(")
        end = V2.index("bool AdvanceTotals(", start)
        gate = V2[start:end]
        self.assertIn("HasMigrationLock()", gate)
        self.assertIn("LoadLegacyV1JournalReadOnly", gate)
        self.assertIn("BuildMigrationArtifactNames", gate)
        self.assertIn("VerifyLegacyV2MigrationPublicationReadOnly", gate)
        self.assertIn("migrationIdentity", gate)
        self.assertIn("stageFileName", gate)
        self.assertIn("markerFileName", gate)

    def test_restart_gate_clears_candidate_outputs_when_publication_is_stale(self):
        start = V2.index("bool VerifyCurrentV1MigrationReadOnly(")
        end = V2.index("bool AdvanceTotals(", start)
        gate = V2[start:end]
        failure = gate.index("if(!valid)")
        cleanup = gate.index('migrationIdentity="";', failure)
        self.assertLess(failure, cleanup)
        self.assertIn("ArrayResize(records,0)", gate[failure:])

    def test_ea_requires_second_current_v1_read_before_marking_migration_verified(self):
        start = EA.index("V2 shadow startup")
        end = EA.index("g_vwap.Configure", start)
        block = EA[start:end]
        self.assertIn("VerifyCurrentV1MigrationReadOnly", block)
        self.assertIn("restartMigrationIdentity==migrationIdentity", block)
        self.assertIn("restartStageFileName==stageFileName", block)
        self.assertIn("restartMarkerFileName==markerFileName", block)
        self.assertLess(block.index("VerifyCurrentV1MigrationReadOnly"), block.index("InitializeActiveJournal"))
        self.assertIn("accounting_consumer=%s", block)
        self.assertIn("MigrateCapitalLedgerBaseline", block)

    def test_failure_clears_outputs_and_closes_file_handle(self):
        start = V2.index("bool LoadLegacyV1JournalReadOnly(")
        end = V2.index("bool WriteLegacyV2StageExclusive(", start)
        loader = V2[start:end]
        self.assertIn("FileClose(handle);", loader)
        self.assertIn("ArrayResize(converted,0);", loader)
        self.assertIn("strategyNet=0.0;", loader)
        self.assertIn("externalFlows=0.0;", loader)


if __name__ == "__main__":
    unittest.main(verbosity=2)
