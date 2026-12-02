from __future__ import annotations

import csv

import pytest

from autopsyx.mt5_regime_evidence import audit_regime_evidence

FIELDS = [
    "record_type", "schema_version", "sequence", "symbol", "magic", "time_msc",
    "bid", "ask", "spread_points", "dropped_before", "score_updated",
    "regime_classification_available", "regime_classification_time", "regime_class",
    "regime_confidence", "supertrend_available", "supertrend_direction",
    "supertrend_value", "supertrend_multiplier", "supertrend_bar_time",
]


def tick(seq: int, bar_time: int, *, regime_class: int = 1, st_direction: int = 1,
         class_available: int = 1, st_available: int = 1, st_time: int | None = None,
         score_updated: int = 1) -> dict[str, str]:
    return {
        "record_type": "TICK", "schema_version": "2", "sequence": str(seq),
        "symbol": "XAUUSD", "magic": "1500015", "time_msc": str(100000 + seq),
        "bid": "2000.0", "ask": "2000.2", "spread_points": "20",
        "dropped_before": "0", "score_updated": str(score_updated),
        "regime_classification_available": str(class_available),
        "regime_classification_time": str(bar_time), "regime_class": str(regime_class),
        "regime_confidence": "75.0", "supertrend_available": str(st_available),
        "supertrend_direction": str(st_direction), "supertrend_value": "2000.0",
        "supertrend_multiplier": "3.0",
        "supertrend_bar_time": str(bar_time if st_time is None else st_time),
    }


def write_csv(path, rows):
    with path.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=FIELDS)
        writer.writeheader()
        writer.writerows(rows)


def test_counts_unique_scored_bars_and_directional_alignment(tmp_path):
    path = tmp_path / "snapshot.csv"
    write_csv(path, [
        tick(0, 1000),
        tick(1, 1000),  # duplicate tick on the same classifier bar
        tick(2, 2000, regime_class=4, st_direction=1),  # conflict
        tick(3, 3000, regime_class=3),  # non-directional class
        tick(4, 4000, class_available=0),
        tick(5, 5000, st_time=4999),  # stale evidence
        tick(6, 6000, st_available=0),
        tick(7, 7000, score_updated=0),
    ])

    result = audit_regime_evidence(path)

    assert result["scored_classification_bars"] == 6
    assert result["ignored_unscored_ticks"] == 1
    assert result["evidence_counts"]["valid_directional_pairs"] == 2
    assert result["evidence_counts"]["directional_alignment"] == 1
    assert result["evidence_counts"]["directional_conflict"] == 1
    assert result["evidence_counts"]["stale_timestamp"] == 1
    assert result["directional_alignment_rate"] == 0.5


def test_schema_v1_is_rejected_for_evidence_audit(tmp_path):
    path = tmp_path / "legacy.csv"
    legacy_fields = ["record_type", "sequence", "symbol", "magic", "time_msc",
                     "bid", "ask", "spread_points", "dropped_before"]
    with path.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=legacy_fields)
        writer.writeheader()
        writer.writerow({
            "record_type": "TICK", "sequence": "0", "symbol": "XAUUSD",
            "magic": "1500015", "time_msc": "1000", "bid": "2000",
            "ask": "2000.2", "spread_points": "20", "dropped_before": "0",
        })
    with pytest.raises(ValueError, match="schema-v2 evidence columns missing"):
        audit_regime_evidence(path)


def test_snapshot_with_dropped_rows_is_rejected(tmp_path):
    path = tmp_path / "dropped.csv"
    row = tick(0, 1000)
    row["dropped_before"] = "1"
    write_csv(path, [row])
    with pytest.raises(ValueError, match="integrity preflight"):
        audit_regime_evidence(path)


def test_empty_directional_sample_has_no_alignment_rate(tmp_path):
    path = tmp_path / "empty_directional.csv"
    write_csv(path, [tick(0, 1000, regime_class=3)])
    result = audit_regime_evidence(path)
    assert result["directional_alignment_rate"] is None
    assert result["valid_pair_coverage"] == 0.0
