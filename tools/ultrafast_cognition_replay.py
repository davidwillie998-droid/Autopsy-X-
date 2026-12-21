#!/usr/bin/env python3
"""Chronological offline replay for AUTOPSY X fast-cognition tick features.

Input CSV columns: time_msc,bid,ask,point
Rows must already be in broker arrival order. Optional observed_us carries the
terminal monotonic observation clock and permits distinct updates within one
broker millisecond, matching the live engine's elapsed-time fallback.
"""
from __future__ import annotations

import argparse
import csv
import math
import os
import tempfile
import time
from dataclasses import asdict, dataclass
from pathlib import Path
from typing import Iterable

EVENT_PRICE_ACCELERATION = 1
EVENT_SPREAD_SHOCK = 2
EVENT_TICK_BURST = 4
EVENT_DIRECTION_REVERSAL = 8


@dataclass(frozen=True)
class Tick:
    time_msc: int
    bid: float
    ask: float
    point: float
    observed_us: int = 0


@dataclass
class ReplayRow:
    time_msc: int
    observed_us: int
    mid_price: float
    spread_points: float
    velocity_points_per_second: float
    acceleration_points_per_second2: float
    directional_imbalance: float
    tick_rate_per_second: float
    spread_baseline_points: float
    event_flags: int
    accepted_ticks: int


class FastCognitionReplay:
    """O(1) feature replay matching the live MQL5 EMA/event equations."""

    def __init__(self) -> None:
        self.ready = False
        self.last_mid = 0.0
        self.last_velocity = 0.0
        self.velocity_ema = 0.0
        self.acceleration_ema = 0.0
        self.direction_ema = 0.0
        self.spread_ema = 0.0
        self.tick_rate_ema = 0.0
        self.last_time_msc = 0
        self.last_observed_us = 0
        self.tick_count = 0
        self.spread_samples = 0
        self.last_direction = 0

    @staticmethod
    def _finite_positive(value: float) -> bool:
        return math.isfinite(value) and value > 0.0

    def observe(self, tick: Tick) -> ReplayRow:
        if tick.time_msc <= 0:
            raise ValueError("time_msc must be positive")
        if not self._finite_positive(tick.point):
            raise ValueError("point must be finite and positive")
        if not self._finite_positive(tick.bid) or not math.isfinite(tick.ask) or tick.ask < tick.bid:
            raise ValueError("bid/ask must be finite, positive and non-crossed")

        mid = (tick.bid + tick.ask) * 0.5
        spread = (tick.ask - tick.bid) / tick.point
        if not math.isfinite(mid) or not math.isfinite(spread) or spread < 0.0:
            raise ValueError("derived quote values are invalid")

        if not self.ready:
            self.ready = True
            self.last_mid = mid
            self.last_time_msc = tick.time_msc
            self.last_observed_us = tick.observed_us
            self.spread_ema = spread
            self.spread_samples = 1
            self.tick_count = 1
            return self._row(tick.time_msc, mid, spread, 0)

        if tick.time_msc < self.last_time_msc:
            raise ValueError(
                f"broker timestamps moved backwards: {tick.time_msc} < {self.last_time_msc}"
            )
        if tick.time_msc > self.last_time_msc:
            elapsed_seconds = (tick.time_msc - self.last_time_msc) / 1000.0
        else:
            if tick.observed_us <= self.last_observed_us:
                raise ValueError("same-millisecond ticks require increasing observed_us")
            elapsed_seconds = (tick.observed_us - self.last_observed_us) / 1_000_000.0
        velocity = ((mid - self.last_mid) / tick.point) / elapsed_seconds
        acceleration = (velocity - self.last_velocity) / elapsed_seconds
        if not math.isfinite(velocity) or not math.isfinite(acceleration):
            raise ValueError("derived velocity or acceleration is non-finite")

        self.velocity_ema += (velocity - self.velocity_ema) * 0.25
        self.acceleration_ema += (acceleration - self.acceleration_ema) * 0.25
        direction = 1.0 if mid > self.last_mid else (-1.0 if mid < self.last_mid else 0.0)
        self.direction_ema += (direction - self.direction_ema) * 0.20
        instantaneous_rate = 1.0 / elapsed_seconds
        self.tick_rate_ema += (instantaneous_rate - self.tick_rate_ema) * 0.20

        prior_spread_baseline = self.spread_ema
        self.spread_ema += (spread - self.spread_ema) * 0.05
        self.spread_samples = min(self.spread_samples + 1, 1_000_000)

        flags = 0
        if self.spread_samples >= 20 and prior_spread_baseline > 0.0 and spread > prior_spread_baseline * 2.5:
            flags |= EVENT_SPREAD_SHOCK
        if abs(self.acceleration_ema) >= max(1.0, abs(self.velocity_ema) * 0.75):
            flags |= EVENT_PRICE_ACCELERATION
        if self.tick_rate_ema > 0.0 and instantaneous_rate > self.tick_rate_ema * 2.0:
            flags |= EVENT_TICK_BURST

        current_direction = 1 if direction > 0.0 else (-1 if direction < 0.0 else 0)
        if current_direction and self.last_direction and current_direction != self.last_direction:
            flags |= EVENT_DIRECTION_REVERSAL
        if current_direction:
            self.last_direction = current_direction

        self.last_mid = mid
        self.last_velocity = velocity
        self.last_time_msc = tick.time_msc
        self.last_observed_us = tick.observed_us
        self.tick_count += 1
        return self._row(tick.time_msc, mid, spread, flags)

    def _row(self, time_msc: int, mid: float, spread: float, flags: int) -> ReplayRow:
        return ReplayRow(
            time_msc=time_msc,
            observed_us=self.last_observed_us,
            mid_price=mid,
            spread_points=spread,
            velocity_points_per_second=self.velocity_ema,
            acceleration_points_per_second2=self.acceleration_ema,
            directional_imbalance=self.direction_ema,
            tick_rate_per_second=self.tick_rate_ema,
            spread_baseline_points=self.spread_ema,
            event_flags=flags,
            accepted_ticks=self.tick_count,
        )


def read_ticks(path: Path) -> Iterable[Tick]:
    with path.open("r", newline="", encoding="utf-8-sig") as handle:
        reader = csv.reader(handle)
        try:
            header = next(reader)
        except StopIteration:
            raise ValueError("CSV is empty")
        columns = {name: index for index, name in enumerate(header)}
        required = {"time_msc", "bid", "ask", "point"}
        if not required.issubset(columns):
            raise ValueError("CSV must contain time_msc,bid,ask,point columns")
        is_capture = "record_type" in columns
        expected_sequence = 0
        capture_symbol: str | None = None
        saw_start = False
        saw_summary = False
        for line_number, values in enumerate(reader, start=2):
            if not values:
                continue
            record_type = values[columns["record_type"]] if is_capture and len(values) > columns["record_type"] else ""
            if is_capture and record_type == "START":
                if saw_start or expected_sequence != 0 or saw_summary:
                    raise ValueError("capture START record is duplicated or out of order")
                try:
                    schema_version = int(values[1])
                    symbol = values[2]
                    session_nonce = int(values[3])
                    magic = int(values[4])
                    chart_id = int(values[5])
                except (IndexError, TypeError, ValueError) as exc:
                    raise ValueError(f"invalid capture START at CSV line {line_number}") from exc
                if schema_version != 2 or not symbol or session_nonce <= 0 or chart_id <= 0:
                    raise ValueError("capture START metadata is invalid or unsupported")
                capture_symbol = symbol
                saw_start = True
                continue
            if is_capture and record_type == "SUMMARY":
                if saw_summary:
                    raise ValueError("capture contains duplicate SUMMARY footer")
                try:
                    symbol = values[2]
                    written = int(values[3])
                    dropped = int(values[4])
                    pending = int(values[5])
                    integrity = int(values[6])
                except (IndexError, TypeError, ValueError) as exc:
                    raise ValueError(f"invalid capture SUMMARY at CSV line {line_number}") from exc
                if not saw_start:
                    raise ValueError("capture SUMMARY found without START record")
                if int(values[1]) != 2:
                    raise ValueError("unsupported capture SUMMARY schema version")
                if capture_symbol is not None and symbol != capture_symbol:
                    raise ValueError("capture SUMMARY symbol does not match tick stream")
                if written != expected_sequence or dropped != 0 or pending != 0 or integrity != 1:
                    raise ValueError(
                        f"capture integrity failed: written={written}, expected={expected_sequence}, "
                        f"dropped={dropped}, pending={pending}, integrity={integrity}"
                    )
                saw_summary = True
                continue
            if is_capture and record_type != "TICK":
                raise ValueError(f"unknown capture record type at CSV line {line_number}: {record_type}")
            if is_capture and not saw_start:
                raise ValueError("capture TICK found before START record")
            if saw_summary:
                raise ValueError("tick record found after capture SUMMARY footer")
            try:
                if is_capture:
                    if int(values[columns["schema_version"]]) != 2:
                        raise ValueError("unsupported capture TICK schema version")
                    sequence = int(values[columns["sequence"]])
                    symbol = values[columns["symbol"]]
                    if sequence != expected_sequence:
                        raise ValueError(
                            f"capture sequence gap at CSV line {line_number}: "
                            f"expected {expected_sequence}, got {sequence}"
                        )
                    if capture_symbol is None:
                        capture_symbol = symbol
                    elif symbol != capture_symbol:
                        raise ValueError("capture file mixes multiple symbols")
                    expected_sequence += 1
                yield Tick(
                    time_msc=int(values[columns["time_msc"]]),
                    bid=float(values[columns["bid"]]),
                    ask=float(values[columns["ask"]]),
                    point=float(values[columns["point"]]),
                    observed_us=int(values[columns["observed_us"]])
                    if "observed_us" in columns and values[columns["observed_us"]]
                    else 0,
                )
            except (IndexError, TypeError, ValueError) as exc:
                raise ValueError(f"invalid tick at CSV line {line_number}: {exc}") from exc
        if is_capture and not saw_start:
            raise ValueError("capture START record missing; session identity is unverified")
        if is_capture and not saw_summary:
            raise ValueError("capture SUMMARY footer missing; session is incomplete")


def replay_file(source: Path, destination: Path) -> tuple[int, float]:
    """Replay into a sibling temporary file and publish only after full validation.

    A crash-truncated capture or malformed late row must never leave a partial
    replay looking like a complete result, nor destroy a previous good output.
    """
    engine = FastCognitionReplay()
    count = 0
    started = time.perf_counter()
    destination.parent.mkdir(parents=True, exist_ok=True)
    temp_path: Path | None = None
    try:
        with tempfile.NamedTemporaryFile(
            mode="w",
            newline="",
            encoding="utf-8",
            dir=destination.parent,
            prefix=f".{destination.name}.",
            suffix=".partial",
            delete=False,
        ) as handle:
            temp_path = Path(handle.name)
            writer = None
            for tick in read_ticks(source):
                result = asdict(engine.observe(tick))
                if writer is None:
                    writer = csv.DictWriter(handle, fieldnames=list(result))
                    writer.writeheader()
                writer.writerow(result)
                count += 1
            handle.flush()
            os.fsync(handle.fileno())
        os.replace(temp_path, destination)
        temp_path = None
    finally:
        if temp_path is not None:
            try:
                temp_path.unlink(missing_ok=True)
            except OSError:
                pass
    elapsed = time.perf_counter() - started
    return count, elapsed


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input_csv", type=Path)
    parser.add_argument("output_csv", type=Path)
    args = parser.parse_args()
    try:
        count, elapsed = replay_file(args.input_csv, args.output_csv)
    except (OSError, ValueError) as exc:
        parser.error(str(exc))
    rate = count / elapsed if elapsed > 0.0 else 0.0
    mean_us = elapsed * 1_000_000.0 / count if count else 0.0
    print(f"ticks={count} replay_rows={count} end_to_end_ticks_per_second={rate:.1f} end_to_end_wall_us_per_tick={mean_us:.2f}")
    print("NOTE: Python replay throughput is not MetaTrader tick-to-decision latency.")
    print("NOTE: same-millisecond updates require the optional observed_us column from schema-version-3 market snapshots.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
