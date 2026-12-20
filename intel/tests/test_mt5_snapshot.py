from __future__ import annotations

import csv
from pathlib import Path

import pytest

from autopsyx.mt5_snapshot import audit_snapshot


FIELDS = [
    "record_type", "sequence", "symbol", "magic", "time_msc",
    "bid", "ask", "spread_points", "dropped_before",
]


def write_snapshot(path, rows):
    with path.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=FIELDS + ["schema_version"])
        writer.writeheader()
        writer.writerows(rows)


def row(sequence, time_msc, *, bid="1.10000", ask="1.10010", dropped="0"):
    return {
        "record_type": "TICK",
        "sequence": str(sequence),
        "symbol": "EURUSD",
        "magic": "1500015",
        "time_msc": str(time_msc),
        "bid": bid,
        "ask": ask,
        "spread_points": "10",
        "dropped_before": dropped,
    }


def test_valid_snapshot_is_accepted_for_replay_import(tmp_path):
    path = tmp_path / "snapshot.csv"
    write_snapshot(path, [row(0, 1000), row(1, 1001), row(2, 1002)])

    audit = audit_snapshot(path)

    assert audit.valid_for_replay_import
    assert audit.rows == 3
    assert audit.symbol == "EURUSD"
    assert audit.first_time_msc == 1000
    assert audit.last_time_msc == 1002


def test_equal_millisecond_timestamps_are_reported_but_not_rejected(tmp_path):
    path = tmp_path / "snapshot.csv"
    write_snapshot(path, [row(0, 1000), row(1, 1000), row(2, 1001)])

    audit = audit_snapshot(path)

    assert audit.duplicate_timestamps == 1
    assert audit.timestamp_regressions == 0
    assert audit.valid_for_replay_import


def test_timestamp_regression_blocks_replay_import(tmp_path):
    path = tmp_path / "snapshot.csv"
    write_snapshot(path, [row(0, 1001), row(1, 1000)])

    audit = audit_snapshot(path)

    assert audit.timestamp_regressions == 1
    assert not audit.valid_for_replay_import


def test_dropped_snapshot_rows_are_reported_and_block_import(tmp_path):
    path = tmp_path / "snapshot.csv"
    write_snapshot(path, [row(0, 1000), row(1, 1001, dropped="3")])

    audit = audit_snapshot(path)

    assert audit.reported_dropped_rows == 3
    assert not audit.valid_for_replay_import


def test_invalid_quote_blocks_replay_import(tmp_path):
    path = tmp_path / "snapshot.csv"
    write_snapshot(path, [row(0, 1000, bid="1.2", ask="1.1")])

    audit = audit_snapshot(path)

    assert audit.invalid_quotes == 1
    assert not audit.valid_for_replay_import


def test_missing_schema_column_is_rejected(tmp_path):
    path = tmp_path / "snapshot.csv"
    path.write_text("sequence,symbol\n0,EURUSD\n", encoding="utf-8")

    with pytest.raises(ValueError, match="missing required columns"):
        audit_snapshot(path)


def test_terminal_footer_reports_trailing_drops(tmp_path):
    path = tmp_path / "snapshot.csv"
    write_snapshot(path, [row(0, 1000), {"record_type": "SUMMARY", "sequence": "4"}])

    audit = audit_snapshot(path)

    assert audit.rows == 1
    assert audit.reported_dropped_rows == 4
    assert not audit.valid_for_replay_import


def test_versioned_terminal_footer_uses_dropped_count_not_rows_written(tmp_path):
    path = tmp_path / "snapshot.csv"
    write_snapshot(path, [
        row(0, 1000),
        row(1, 1001),
        {
            "record_type": "SUMMARY",
            "schema_version": "2",
            "sequence": "2",
            "symbol": "4",
            "magic": "0",
            "time_msc": "1",
        },
    ])

    audit = audit_snapshot(path)

    assert audit.rows == 2
    assert audit.reported_dropped_rows == 4
    assert not audit.valid_for_replay_import


def test_versioned_terminal_footer_accepts_complete_capture(tmp_path):
    path = tmp_path / "snapshot.csv"
    write_snapshot(path, [
        row(0, 1000),
        row(1, 1001),
        {
            "record_type": "SUMMARY",
            "schema_version": "2",
            "sequence": "2",
            "symbol": "0",
            "magic": "0",
            "time_msc": "1",
        },
    ])

    audit = audit_snapshot(path)

    assert audit.rows == 2
    assert audit.reported_dropped_rows == 0
    assert audit.valid_for_replay_import


def test_mql5_snapshot_capture_precedes_downstream_gates_and_attaches_decision():
    root = Path(__file__).resolve().parents[2]
    ea = (root / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text()
    recorder = (root / "MQL5/Include/AutopsyX/MarketSnapshotRecorder.mqh").read_text()

    raw_capture = ea.index("snapshotCaptured=g_marketSnapshotRecorder.Record")
    first_downstream_update = ea.index("g_w1Institutional.Update();", raw_capture)
    score_assignment = ea.index("g_lastScore = score")
    decision_attach = ea.index("g_marketSnapshotRecorder.UpdateLastDecision", score_assignment)

    assert raw_capture < first_downstream_update
    assert score_assignment < decision_attach
    assert '"score_updated"' in recorder
    assert 'FileWrite(m_file,"SUMMARY",2,m_rowsWritten,m_dropped,m_count' in recorder


from autopsyx.mt5_regime_evidence import audit_regime_evidence
from autopsyx.mt5_regime_ablation import evaluate_regime_ablation


EVIDENCE_FIELDS = FIELDS + [
    "schema_version", "score_updated", "regime_classification_available",
    "regime_classification_time", "regime_class", "regime_confidence",
    "supertrend_available", "supertrend_direction", "supertrend_value",
    "supertrend_multiplier", "supertrend_bar_time",
]


def evidence_row(sequence, time_msc, *, class_time=100, regime_class=1,
                 regime_available=1, supertrend_available=1, direction=1,
                 supertrend_time=100, symbol="EURUSD", score_updated=1):
    item = row(sequence, time_msc)
    item.update({
        "schema_version": "2",
        "score_updated": str(score_updated),
        "regime_classification_available": str(regime_available),
        "regime_classification_time": str(class_time),
        "regime_class": str(regime_class),
        "regime_confidence": "75.0",
        "supertrend_available": str(supertrend_available),
        "supertrend_direction": str(direction),
        "supertrend_value": "1.10100",
        "supertrend_multiplier": "3.0",
        "supertrend_bar_time": str(supertrend_time),
        "symbol": symbol,
    })
    return item


def write_evidence_snapshot(path, rows):
    with path.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=EVIDENCE_FIELDS)
        writer.writeheader()
        writer.writerows(rows)


def test_regime_evidence_deduplicates_ticks_by_classification_bar(tmp_path):
    path = tmp_path / "evidence.csv"
    write_evidence_snapshot(path, [
        evidence_row(0, 100000),
        evidence_row(1, 100050, direction=-1),
        evidence_row(2, 200000, class_time=200, supertrend_time=200),
    ])

    result = audit_regime_evidence(path)

    assert result["scored_classification_bars"] == 2
    assert result["evidence_counts"]["valid_directional_pairs"] == 2
    assert result["evidence_counts"]["directional_alignment"] == 1
    assert result["evidence_counts"]["directional_conflict"] == 1
    assert result["directional_alignment_rate"] == 0.5


def test_regime_evidence_rejects_stale_supertrend_timestamp(tmp_path):
    path = tmp_path / "evidence.csv"
    write_evidence_snapshot(path, [
        evidence_row(0, 100000, class_time=100, supertrend_time=99),
    ])

    result = audit_regime_evidence(path)

    assert result["evidence_counts"]["stale_timestamp"] == 1
    assert result["evidence_counts"].get("valid_directional_pairs", 0) == 0


def test_regime_evidence_counts_unavailable_and_non_directional_states(tmp_path):
    path = tmp_path / "evidence.csv"
    write_evidence_snapshot(path, [
        evidence_row(0, 100000, class_time=100, regime_available=0, regime_class=0),
        evidence_row(1, 200000, class_time=200, regime_class=3, supertrend_time=200),
    ])

    result = audit_regime_evidence(path)

    assert result["evidence_counts"]["regime_unavailable"] == 1
    assert result["evidence_counts"]["non_directional_regime"] == 1
    assert result["valid_pair_coverage"] == 0.0


def test_regime_evidence_rejects_legacy_schema_version(tmp_path):
    path = tmp_path / "evidence.csv"
    item = evidence_row(0, 100000)
    item["schema_version"] = "1"
    write_evidence_snapshot(path, [item])

    with pytest.raises(ValueError, match="requires schema version 2"):
        audit_regime_evidence(path)


def test_regime_evidence_rejects_missing_v2_columns(tmp_path):
    path = tmp_path / "evidence.csv"
    with path.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=FIELDS)
        writer.writeheader()
        writer.writerow(row(0, 100000))

    with pytest.raises(ValueError, match="schema-v2 evidence columns missing"):
        audit_regime_evidence(path)


def test_regime_evidence_rejects_mixed_symbols(tmp_path):
    path = tmp_path / "evidence.csv"
    write_evidence_snapshot(path, [
        evidence_row(0, 100000, symbol="EURUSD"),
        evidence_row(1, 200000, class_time=200, symbol="XAUUSD"),
    ])

    with pytest.raises(ValueError, match="failed integrity preflight"):
        audit_regime_evidence(path)


def test_unscored_ticks_are_excluded_from_evidence_samples(tmp_path):
    path = tmp_path / "evidence.csv"
    write_evidence_snapshot(path, [
        evidence_row(0, 100000, score_updated=0),
        evidence_row(1, 200000, class_time=200, score_updated=1),
    ])

    result = audit_regime_evidence(path)

    assert result["ignored_unscored_ticks"] == 1
    assert result["scored_classification_bars"] == 1


def test_forward_ablation_uses_spread_aware_quotes_and_chronological_splits(tmp_path):
    path = tmp_path / "forward.csv"
    rows = []
    sequence = 0
    for index in range(20):
        timestamp = 1_000 + index * 1_000
        entry = evidence_row(sequence, timestamp, class_time=index + 1,
                             regime_class=1, direction=1, supertrend_time=index + 1)
        entry["bid"], entry["ask"] = "1.10000", "1.10010"
        rows.append(entry)
        sequence += 1
        exit_tick = evidence_row(sequence, timestamp + 100, class_time=index + 1,
                                 regime_class=1, direction=1, supertrend_time=index + 1,
                                 score_updated=0)
        exit_tick["bid"], exit_tick["ask"] = "1.10100", "1.10110"
        rows.append(exit_tick)
        sequence += 1
    write_evidence_snapshot(path, rows)

    report = evaluate_regime_ablation(
        path, horizon_ms=100, max_label_lag_ms=0, minimum_samples=1
    )

    assert report["splits"]["development"]["baseline_regime"]["samples"] == 11
    assert report["splits"]["validation"]["baseline_regime"]["samples"] == 3
    assert report["splits"]["holdout"]["baseline_regime"]["samples"] == 3
    assert report["splits"]["holdout"]["supertrend_agreement_filter"]["win_rate"] == 1.0
    assert report["splits"]["holdout"]["baseline_regime"]["mean_net_bps"] > 0
    assert report["splits"]["holdout"]["enhanced_sample_coverage"] == 1.0
    assert report["observation_counts"]["label_crosses_split_boundary"] == 3


def test_forward_ablation_does_not_label_when_future_quote_is_too_late(tmp_path):
    path = tmp_path / "late.csv"
    rows = [
        evidence_row(index, 1_000 + index * 1_000, class_time=index + 1,
                     regime_class=1, direction=1, supertrend_time=index + 1)
        for index in range(5)
    ]
    write_evidence_snapshot(path, rows)

    report = evaluate_regime_ablation(
        path, horizon_ms=100, max_label_lag_ms=0, minimum_samples=1
    )

    assert report["observation_counts"]["future_quote_outside_tolerance"] >= 1
    assert report["splits"]["development"]["baseline_regime"]["samples"] == 0


def test_forward_ablation_rejects_invalid_horizon_and_mixed_symbols(tmp_path):
    path = tmp_path / "invalid.csv"
    write_evidence_snapshot(path, [
        evidence_row(0, 1_000, class_time=1),
        evidence_row(1, 2_000, class_time=2, symbol="XAUUSD"),
    ])
    with pytest.raises(ValueError, match="failed integrity preflight"):
        evaluate_regime_ablation(path, horizon_ms=100)
    with pytest.raises(ValueError, match="horizon must be positive"):
        evaluate_regime_ablation(path, horizon_ms=0)
