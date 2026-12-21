"""Crash-point regression tests for the two-slot distributed-risk reservation journal.

The model deliberately treats staging files as non-committed and models slot
replacement as an operation that may leave the destination intact or torn.
These tests specify the recovery invariant independently of a Windows/MetaTrader
runtime; native terminal crash testing remains a separate requirement.
"""
from dataclasses import dataclass, field
from typing import Dict, Optional, Tuple

@dataclass
class Journal:
    slots: Dict[int, Optional[Tuple[int, str]]] = field(
        default_factory=lambda: {0: None, 1: None}
    )
    temp: Dict[int, Optional[Tuple[int, str]]] = field(
        default_factory=lambda: {0: None, 1: None}
    )
    active: int = -1
    generation: int = 0

    def recover(self):
        valid = [(g, slot, payload)
                 for slot, record in self.slots.items()
                 if record is not None
                 for g, payload in [record] if g > 0 and payload]
        if not valid:
            return None
        valid.sort()
        if len(valid) == 2 and valid[0][0] == valid[1][0]:
            if valid[0][2] != valid[1][2]:
                raise ValueError("conflicting committed generations")
        generation, slot, payload = valid[-1]
        self.active, self.generation = slot, generation
        return payload

    def commit(self, payload, crash_at=None, torn_replace=False):
        target = 1 if self.active == 0 else 0
        next_generation = self.generation + 1
        staged = (next_generation, payload)
        # FileOpen truncates the staging file. A crash here leaves no committed change.
        self.temp[target] = None
        if crash_at == "open":
            return False
        self.temp[target] = staged
        if crash_at == "write":
            return False
        if crash_at == "flush":
            return False
        if crash_at == "close":
            return False
        # Read-back validation is required before the replacement operation.
        if self.temp[target] != staged:
            return False
        if crash_at == "readback":
            return False
        if crash_at == "replace_before":
            return False
        if torn_replace:
            self.slots[target] = None
        else:
            self.slots[target] = staged
        if crash_at == "replace_after":
            return False
        self.active, self.generation = target, next_generation
        self.temp[target] = None
        return True


def test_every_precommit_crash_preserves_previous_committed_payload():
    for point in ("open", "write", "flush", "close", "readback",
                  "replace_before"):
        journal = Journal()
        assert journal.commit("pending-A")
        assert not journal.commit("pending-B", crash_at=point)
        assert journal.recover() == "pending-A"


def test_torn_inactive_slot_replacement_preserves_peer_slot():
    journal = Journal()
    assert journal.commit("pending-A")
    assert not journal.commit("pending-B", crash_at="replace_after",
                              torn_replace=True)
    assert journal.recover() == "pending-A"


def test_completed_replacement_recovers_new_generation():
    journal = Journal()
    assert journal.commit("pending-A")
    assert journal.commit("pending-B")
    assert journal.recover() == "pending-B"


def test_staging_file_is_never_a_recovery_candidate():
    journal = Journal()
    journal.temp[0] = (99, "uncommitted")
    assert journal.recover() is None


def test_torn_newer_slot_does_not_hide_valid_older_slot():
    journal = Journal()
    journal.slots[0] = (4, "pending-A")
    journal.slots[1] = None
    journal.temp[1] = (5, "pending-B")
    assert journal.recover() == "pending-A"


def test_same_generation_with_different_payloads_fails_closed():
    journal = Journal()
    journal.slots[0] = (7, "pending-A")
    journal.slots[1] = (7, "pending-B")
    try:
        journal.recover()
    except ValueError as exc:
        assert "conflicting" in str(exc)
    else:
        raise AssertionError("conflicting committed slots must fail closed")


def test_mql_source_keeps_readback_and_peer_slot_recovery_guards():
    from pathlib import Path
    source = Path("MQL5/Include/AutopsyX/DistributedRiskCoordinator.mqh").read_text(
        encoding="utf-8"
    )
    commit = source[source.index("bool CommitJournalPayload"):
                    source.index("bool SavePendingJournal")]
    loader = source[source.index("bool LoadPendingJournal"):
                    source.index("bool ClearPendingJournal")]
    assert "FileFlush(handle);" in commit
    assert '"AXRJ3|"' in commit
    assert 'generationText+"|"+payload' in commit
    assert "FileClose(handle);" in commit
    assert "ReadJournalSlot(tempName" in commit
    assert "verifiedGeneration!=nextGeneration" in commit
    assert "verifiedPayload!=payload" in commit
    assert 'format!="AXRJ2" && format!="AXRJ3"' in commit or 'format!="AXRJ2" && format!="AXRJ3"' in source
    assert "FileMove(tempName,0,targetName,FILE_REWRITE)" in commit
    assert "m_journalSlot=targetSlot;" in commit
    assert "DISTRIBUTED_RISK_JOURNAL_NO_VALID_COMMITTED_SLOT" in loader
    assert ".tmp" not in loader


def test_fill_slippage_calibration_never_divides_by_invalid_benchmark_point():
    from pathlib import Path
    source = Path("MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(
        encoding="utf-8"
    )
    assert source.count("MathIsValidNumber(fill.benchmarkPoint) && fill.benchmarkPoint>0.0") >= 2
    assert source.count("MathIsValidNumber(fill.price) && fill.price>0.0") >= 2
    assert source.count("MathIsValidNumber(signedSlippage)") >= 2
    assert source.count("(fill.price-fill.benchmarkAsk)/fill.benchmarkPoint") >= 2
    assert source.count("(fill.benchmarkBid-fill.price)/fill.benchmarkPoint") >= 2
