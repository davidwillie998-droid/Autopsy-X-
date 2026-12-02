"""Descriptive audit of schema-v2 MT5 regime/SuperTrend evidence.

This is not a strategy-performance ablation. The snapshot schema contains no
counterfactual baseline decision or forward-return label, so this tool reports
coverage, freshness and directional alignment only.
"""
from __future__ import annotations

import argparse
import csv
import json
import math
from collections import Counter
from pathlib import Path
from typing import Any

from .mt5_snapshot import audit_snapshot

REQUIRED_V2 = {
    "record_type", "schema_version", "symbol", "time_msc", "score_updated",
    "regime_classification_available", "regime_classification_time",
    "regime_class", "regime_confidence", "supertrend_available",
    "supertrend_direction", "supertrend_value", "supertrend_multiplier",
    "supertrend_bar_time",
}
BULLISH_CLASSES = {1, 2}
BEARISH_CLASSES = {4, 5}


def _integer(row: dict[str, str], key: str) -> int:
    value = row.get(key, "")
    if value is None or value.strip() == "":
        raise ValueError(f"missing integer field: {key}")
    return int(value)


def _number(row: dict[str, str], key: str) -> float:
    value = row.get(key, "")
    if value is None or value.strip() == "":
        raise ValueError(f"missing numeric field: {key}")
    result = float(value)
    if not math.isfinite(result):
        raise ValueError(f"non-finite numeric field: {key}")
    return result


def _flag(row: dict[str, str], key: str) -> bool:
    value = _integer(row, key)
    if value not in (0, 1):
        raise ValueError(f"{key} must be 0 or 1")
    return bool(value)


def audit_regime_evidence(path: str | Path) -> dict[str, Any]:
    source = Path(path)
    integrity = audit_snapshot(source)
    if not integrity.valid_for_replay_import:
        raise ValueError("snapshot failed integrity preflight; evidence audit refused")

    with source.open("r", newline="", encoding="utf-8-sig") as handle:
        reader = csv.DictReader(handle)
        columns = set(reader.fieldnames or ())
        missing = REQUIRED_V2 - columns
        if missing:
            raise ValueError(f"schema-v2 evidence columns missing: {sorted(missing)}")

        symbol: str | None = None
        samples: dict[int, dict[str, Any]] = {}
        ignored_unscored = 0
        for row in reader:
            if row.get("record_type") == "SUMMARY":
                continue
            if row.get("record_type") != "TICK":
                raise ValueError("unexpected record type in snapshot")
            if _integer(row, "schema_version") != 2:
                raise ValueError("evidence audit requires schema version 2")
            row_symbol = row.get("symbol", "")
            if not row_symbol:
                raise ValueError("empty symbol in snapshot")
            if symbol is None:
                symbol = row_symbol
            elif row_symbol != symbol:
                raise ValueError("one evidence audit file must contain exactly one symbol")

            if not _flag(row, "score_updated"):
                ignored_unscored += 1
                continue

            class_time = _integer(row, "regime_classification_time")
            if class_time <= 0:
                continue
            # Multiple ticks can carry the same closed-bar classification.
            # Retain one record per classification timestamp, not one per tick.
            samples[class_time] = row

    counts: Counter[str] = Counter()
    class_counts: Counter[str] = Counter()
    aligned: list[tuple[int, int]] = []
    for class_time, row in sorted(samples.items()):
        regime_available = _flag(row, "regime_classification_available")
        supertrend_available = _flag(row, "supertrend_available")
        regime_class = _integer(row, "regime_class")
        class_counts[str(regime_class)] += 1

        if not regime_available or regime_class == 0:
            counts["regime_unavailable"] += 1
            continue
        if not supertrend_available:
            counts["supertrend_unavailable"] += 1
            continue

        supertrend_time = _integer(row, "supertrend_bar_time")
        if supertrend_time != class_time:
            counts["stale_timestamp"] += 1
            continue

        direction = _integer(row, "supertrend_direction")
        if direction not in (-1, 1):
            counts["invalid_direction"] += 1
            continue

        _number(row, "regime_confidence")
        _number(row, "supertrend_value")
        multiplier = _number(row, "supertrend_multiplier")
        if multiplier <= 0:
            counts["invalid_multiplier"] += 1
            continue

        regime_direction = 1 if regime_class in BULLISH_CLASSES else (
            -1 if regime_class in BEARISH_CLASSES else 0
        )
        if regime_direction == 0:
            counts["non_directional_regime"] += 1
            continue

        counts["valid_directional_pairs"] += 1
        aligned.append((regime_direction, direction))
        if regime_direction == direction:
            counts["directional_alignment"] += 1
        else:
            counts["directional_conflict"] += 1

    valid_pairs = counts["valid_directional_pairs"]
    directional_total = counts["directional_alignment"] + counts["directional_conflict"]
    return {
        "path": str(source),
        "symbol": symbol,
        "schema_version": 2,
        "integrity_preflight": integrity.to_dict(),
        "scored_classification_bars": len(samples),
        "ignored_unscored_ticks": ignored_unscored,
        "regime_class_counts": dict(sorted(class_counts.items())),
        "evidence_counts": dict(sorted(counts.items())),
        "directional_alignment_rate": (
            counts["directional_alignment"] / directional_total
            if directional_total else None
        ),
        "valid_pair_coverage": valid_pairs / len(samples) if samples else 0.0,
        "interpretation": (
            "Descriptive timestamped evidence audit only. No counterfactual baseline, "
            "forward-return labels, trade outcomes or predictive-performance estimate."
        ),
    }


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Audit MT5 schema-v2 regime and SuperTrend evidence (not performance)."
    )
    parser.add_argument("snapshot", type=Path)
    args = parser.parse_args()
    try:
        result = audit_regime_evidence(args.snapshot)
    except (OSError, ValueError) as exc:
        parser.error(str(exc))
    print(json.dumps(result, indent=2, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
