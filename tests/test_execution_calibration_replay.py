"""Chronological reference tests for durable execution calibration recovery.

This is a Python oracle for the journal's documented filtering and ring-buffer
semantics. It does not execute MQL5 FileOpen/FileReadString or replace MT5 tests.
"""
from __future__ import annotations

import csv
import io
import math
import unittest
from dataclasses import dataclass

HEADER = (
    "timestamp,symbol,magic,event,direction,bid,ask,spread_points,atr_points,"
    "regime,volatility_state,adverse_slippage_points,latency_ms"
)
CAPACITY = 512


@dataclass(frozen=True)
class Sample:
    timestamp: int
    value: float


def _number(token: str, integer: bool = False) -> bool:
    try:
        if integer:
            return str(int(token)) == token or (token.startswith("+") and str(int(token)) == token[1:])
        value = float(token)
        return math.isfinite(value)
    except (TypeError, ValueError, OverflowError):
        return False


def recover(text: str, symbol: str, magic: int, as_of: int, max_age: int):
    rows = csv.reader(io.StringIO(text))
    try:
        if next(rows) != HEADER.split(","):
            return None
    except StopIteration:
        return None

    cutoff = as_of - max_age
    entry: list[Sample] = []
    exit_: list[Sample] = []
    for row in rows:
        if len(row) != 13:
            continue
        if not all((
            _number(row[0], True), _number(row[2], True),
            _number(row[4], True), _number(row[5]), _number(row[6]),
            _number(row[7]), _number(row[8]), _number(row[11]),
            _number(row[12], True),
        )):
            continue
        stamp = int(row[0])
        direction = int(row[4])
        bid, ask = float(row[5]), float(row[6])
        spread, atr, adverse = float(row[7]), float(row[8]), float(row[11])
        latency = int(row[12])
        if (
            int(row[2]) != magic or row[1] != symbol
            or row[3] not in ("ENTRY", "EXIT")
            or direction not in (-1, 1)
            or stamp <= 0 or stamp < cutoff or stamp > as_of
            or bid <= 0 or ask < bid or spread < 0 or atr < 0
            or adverse < 0 or latency < 0
        ):
            continue
        target = entry if row[3] == "ENTRY" else exit_
        target.append(Sample(stamp, adverse))
        if len(target) > CAPACITY:
            del target[0]
    return entry, exit_


def percentile(samples: list[Sample], p: float) -> float:
    ordered = sorted(sample.value for sample in samples)
    if not ordered:
        raise ValueError("no samples")
    bounded = min(1.0, max(0.0, p))
    index = math.ceil((len(ordered) - 1) * bounded)
    return ordered[index]


def row(stamp, symbol="XAUUSD", magic="1500015", event="ENTRY",
        direction="1", bid="2000.0", ask="2000.2", spread="2.0",
        atr="100.0", regime="1", volatility="1", adverse="1.5", latency="25"):
    return ",".join(map(str, (
        stamp, symbol, magic, event, direction, bid, ask, spread,
        atr, regime, volatility, adverse, latency,
    )))


class ExecutionCalibrationReplayTests(unittest.TestCase):
    def test_restores_recent_matching_samples_and_separates_entry_exit(self):
        journal = HEADER + "\n" + "\n".join((
            row(900, adverse="99"),                  # stale
            row(950, adverse="2.0"),                 # cutoff inclusive
            row(970, event="EXIT", adverse="4.0"),
            row(1001, adverse="88"),                 # future
            row(980, magic="999", adverse="77"),   # foreign magic
            row(980, symbol="GBPJPY", adverse="66"),
            row(980, direction="0", adverse="55"),
            row(980, bid="0", adverse="44"),
            row(980, adverse="nan"),
            "truncated,row",
        ))
        entry, exit_ = recover(journal, "XAUUSD", 1500015, 1000, 50)
        self.assertEqual(entry, [Sample(950, 2.0)])
        self.assertEqual(exit_, [Sample(970, 4.0)])

    def test_ring_buffer_keeps_latest_512_rows_per_event_in_file_order(self):
        lines = [HEADER]
        lines.extend(row(1000 + i, adverse=str(i)) for i in range(520))
        lines.extend(row(1000 + i, event="EXIT", adverse=str(i)) for i in range(515))
        entry, exit_ = recover("\n".join(lines), "XAUUSD", 1500015, 2000, 2000)
        self.assertEqual(len(entry), CAPACITY)
        self.assertEqual(entry[0], Sample(1008, 8.0))
        self.assertEqual(entry[-1], Sample(1519, 519.0))
        self.assertEqual(len(exit_), CAPACITY)
        self.assertEqual(exit_[0], Sample(1003, 3.0))
        self.assertEqual(exit_[-1], Sample(1514, 514.0))

    def test_percentile_after_recovery_uses_restored_values_not_row_order(self):
        journal = HEADER + "\n" + "\n".join(
            row(990 + i, adverse=str(value))
            for i, value in enumerate((9, 1, 7, 3, 5))
        )
        entry, _ = recover(journal, "XAUUSD", 1500015, 1000, 50)
        self.assertEqual(percentile(entry, 0.95), 9.0)
        self.assertEqual(percentile(entry, 0.50), 5.0)

    def test_bad_header_and_invalid_age_fail_closed(self):
        self.assertIsNone(recover("wrong,header\n" + row(990), "XAUUSD", 1500015, 1000, 50))
        entry, exit_ = recover(HEADER + "\n" + row(990), "XAUUSD", 1500015, 1000, 0)
        self.assertEqual(entry, [])
        self.assertEqual(exit_, [])

    def test_mql5_source_enforces_non_destructive_journal_size_ceiling(self):
        from pathlib import Path
        root = Path(__file__).resolve().parents[1]
        journal = (root / "MQL5/Include/AutopsyX/ExecutionQualityJournal.mqh").read_text(encoding="utf-8-sig")
        self.assertIn("#define AX_EXEC_QUALITY_MAX_BYTES (8*1024*1024)", journal)
        self.assertIn("existingBytes>AX_EXEC_QUALITY_MAX_BYTES", journal)
        self.assertIn("sizeBefore+(ulong)expected>AX_EXEC_QUALITY_MAX_BYTES", journal)
        self.assertIn("m_persistenceHealthy=false", journal)
        self.assertIn("existing data preserved", journal)

    def test_recovery_skips_corrupt_middle_and_incomplete_tail_rows(self):
        journal = HEADER + "\n" + "\n".join((
            row(990, adverse="1.0"),
            "990,XAUUSD,1500015,ENTRY,broken,nan",
            row(991, event="EXIT", adverse="3.0"),
            "992,XAUUSD,1500015,ENTRY,1,2000.0",
        ))
        entry, exit_ = recover(journal, "XAUUSD", 1500015, 1000, 50)
        self.assertEqual(entry, [Sample(990, 1.0)])
        self.assertEqual(exit_, [Sample(991, 3.0)])

    def test_tail_recovery_validates_complete_record_before_append(self):
        from pathlib import Path
        root = Path(__file__).resolve().parents[1]
        journal = (root / "MQL5/Include/AutopsyX/ExecutionQualityJournal.mqh").read_text(encoding="utf-8-sig")
        self.assertIn("bool IsValidJournalRow(const string &fields[]) const", journal)
        self.assertIn("lastNonEmptyValid=IsValidJournalRow(fields)", journal)
        self.assertIn("m_needsLineBreak=(!lastNonEmptyValid || !hasTrailingLineBreak)", journal)

    def test_journal_record_rejects_direction_zero_before_persisting(self):
        from pathlib import Path
        root = Path(__file__).resolve().parents[1]
        journal = (root / "MQL5/Include/AutopsyX/ExecutionQualityJournal.mqh").read_text(encoding="utf-8-sig")
        self.assertIn("(direction!=-1 && direction!=1)", journal)
        self.assertNotIn("direction< -1 || direction>1", journal)
    def test_tail_recovery_detects_missing_newline_after_valid_final_row(self):
        from pathlib import Path
        root = Path(__file__).resolve().parents[1]
        journal = (root / "MQL5/Include/AutopsyX/ExecutionQualityJournal.mqh").read_text(encoding="utf-8-sig")
        self.assertIn("FILE_READ|FILE_BIN|FILE_SHARE_READ|FILE_SHARE_WRITE", journal)
        self.assertIn("FileReadInteger(binaryReader,CHAR_VALUE)", journal)
        self.assertIn("m_needsLineBreak=(!lastNonEmptyValid || !hasTrailingLineBreak)", journal)
    def test_mql5_source_keeps_replay_observational_and_bounded(self):
        from pathlib import Path
        root = Path(__file__).resolve().parents[1]
        journal = (root / "MQL5/Include/AutopsyX/ExecutionQualityJournal.mqh").read_text(encoding="utf-8-sig")
        self.assertIn("entryHead=(entryHead+1)%AX_SCI_BUFFER_SIZE", journal)
        self.assertIn("exitHead=(exitHead+1)%AX_SCI_BUFFER_SIZE", journal)
        self.assertIn("target.ObserveFillSlippage(entryValues[index],entryTimes[index])", journal)
        self.assertIn("target.ObserveExitSlippage(exitValues[index],exitTimes[index])", journal)
        self.assertNotIn("OrderSend(", journal)
        self.assertNotIn("PositionOpen(", journal)


    def test_native_mql5_recovery_harness_exercises_production_journal(self):
        from pathlib import Path
        root = Path(__file__).resolve().parents[1]
        harness = (root / "MQL5/Scripts/AutopsyX/ExecutionQualityJournalRecoveryHarness.mq5").read_text(encoding="utf-8-sig")
        self.assertIn('#include <AutopsyX/ExecutionQualityJournal.mqh>', harness)
        self.assertIn('journal.Init(testSymbol,testMagic)', harness)
        self.assertIn('journal.RestoreRecentSamples', harness)
        self.assertIn('journal.Record(now,"ENTRY"', harness)
        self.assertIn('restarted.Init(testSymbol,testMagic)', harness)
        self.assertIn('entryCount==3 && exitCount==1', harness)
        self.assertIn('FileDelete(fileName)', harness)
        self.assertNotIn('OrderSend(', harness)
        self.assertNotIn('PositionOpen(', harness)


if __name__ == "__main__":
    unittest.main(verbosity=2)
