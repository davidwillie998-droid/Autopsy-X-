"""Crash-consistency contracts for the MT5 local reservation journal."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
SOURCE = (ROOT / "MQL5/Include/AutopsyX/DistributedRiskCoordinator.mqh").read_text(
    encoding="utf-8"
)


class LocalReservationJournalCrashConsistencyTests(unittest.TestCase):
    def block(self, start_marker, end_marker):
        start = SOURCE.index(start_marker)
        end = SOURCE.index(end_marker, start)
        return SOURCE[start:end]

    def test_commits_use_two_generation_slots_and_keep_the_other_slot_intact(self):
        commit = self.block("bool CommitJournalPayload(", "bool SavePendingJournal(")
        self.assertIn('m_journalFile+StringFormat(".slot%d",targetSlot)', commit)
        self.assertIn("long nextGeneration=m_journalGeneration+1;", commit)
        self.assertIn("int targetSlot=(m_journalSlot==0)?1:0;", commit)
        self.assertIn("m_journalSlot=targetSlot;", commit)
        self.assertIn("m_journalGeneration=nextGeneration;", commit)

    def test_staged_file_is_flushed_closed_and_verified_before_replacement(self):
        commit = self.block("bool CommitJournalPayload(", "bool SavePendingJournal(")
        self.assertLess(commit.index("FileFlush(handle);"), commit.index("FileClose(handle);"))
        self.assertLess(commit.index("FileClose(handle);"), commit.index("ReadJournalSlot(tempName"))
        self.assertLess(commit.index("ReadJournalSlot(tempName"), commit.index("FileMove(tempName,0,targetName,FILE_REWRITE)"))
        self.assertIn("verifiedGeneration!=nextGeneration", commit)
        self.assertIn("verifiedPayload!=payload", commit)

    def test_checksum_and_envelope_reject_torn_or_modified_slot(self):
        reader = self.block("bool ReadJournalSlot(", "bool CommitJournalPayload(")
        self.assertIn('"AXRJ2"', reader)
        self.assertIn("JournalChecksum(payload)", reader)
        self.assertIn("checksumText!=StringFormat", reader)
        self.assertIn("parsedGeneration<=0", reader)

    def test_recovery_ignores_temporary_files_and_selects_newest_valid_slot(self):
        loader = self.block("bool LoadPendingJournal(", "bool ClearPendingJournal(")
        self.assertIn('m_journalFile+".slot0"', loader)
        self.assertIn('m_journalFile+".slot1"', loader)
        self.assertIn("generation1>generation0", loader)
        self.assertIn("DISTRIBUTED_RISK_JOURNAL_CONFLICTING_COMMITTED_SLOTS", loader)
        self.assertNotIn('m_journalFile+".slot0.tmp"', loader)
        self.assertNotIn('m_journalFile+".slot1.tmp"', loader)

    def test_corrupt_slots_fail_closed_instead_of_becoming_an_empty_journal(self):
        loader = self.block("bool LoadPendingJournal(", "bool ClearPendingJournal(")
        self.assertIn("if(exists0 || exists1)", loader)
        self.assertIn("DISTRIBUTED_RISK_JOURNAL_NO_VALID_COMMITTED_SLOT", loader)
        self.assertLess(loader.index("if(exists0 || exists1)"), loader.index("if(!FileIsExist(m_journalFile)) return(true);"))

    def test_resolved_state_is_a_committed_tombstone_not_file_deletion(self):
        clear = self.block("bool ClearPendingJournal(", "string BuildInstanceId(")
        self.assertIn('CommitJournalPayload("R")', clear)
        self.assertNotIn("FileDelete", clear)
        self.assertIn("m_pendingIntentId=\"\";", clear)

    def test_tombstone_wins_over_an_older_pending_slot(self):
        payload = self.block("bool LoadPendingPayload(", "bool LoadLegacyPendingJournal(")
        loader = self.block("bool LoadPendingJournal(", "bool ClearPendingJournal(")
        self.assertIn('if(payload=="R")', payload)
        self.assertIn("m_journalPending=false;", payload)
        self.assertIn("return(LoadPendingPayload(payload1,error));", loader)
        self.assertIn("return(LoadPendingPayload(payload0,error));", loader)

    def test_legacy_single_file_journal_remains_readable_for_migration(self):
        loader = self.block("bool LoadLegacyPendingJournal(", "bool LoadPendingJournal(")
        self.assertIn("count==7", loader)
        self.assertIn("count==8", loader)
        self.assertIn("count==9", loader)
        self.assertIn("m_pendingIntentId=(count==9)?fields[8]:\"\";", loader)
        self.assertIn("return(LoadLegacyPendingJournal(error));", SOURCE)

    def test_pending_identity_and_uncertain_marker_survive_versioned_round_trip(self):
        save = self.block("bool SavePendingJournal(", "bool LoadPendingPayload(")
        load = self.block("bool LoadPendingPayload(", "bool LoadLegacyPendingJournal(")
        for field in ("m_pendingKey", "m_pendingInstance", "m_pendingReservationId",
                      "m_pendingIntentId", "m_pendingExecutionUncertain"):
            self.assertIn(field, save)
            self.assertIn(field, load)
        self.assertIn('fields[8]=="1"', load)
        self.assertIn("m_pendingIntentId=fields[9];", load)

    def test_initial_staging_failure_cannot_send_a_reservation(self):
        reserve = self.block("bool Reserve(", "bool Release(")
        self.assertLess(reserve.index("if(!SavePendingJournal())"),
                        reserve.index('Post("/risk/reserve",body,response,error)'))
        self.assertIn("m_journalPending=false;", reserve)


if __name__ == "__main__":
    unittest.main(verbosity=2)
