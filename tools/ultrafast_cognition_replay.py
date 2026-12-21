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
        reader = csv.DictReader(handle)
        required = {"time_msc", "bid", "ask", "point"}
        if not reader.fieldnames or not required.issubset(reader.fieldnames):
            raise ValueError("CSV must contain time_msc,bid,ask,point columns")
        for line_number, row in enumerate(reader, start=2):
            if row.get("record_type") not in (None, "", "TICK"):
                continue
            try:
                yield Tick(
                    time_msc=int(row["time_msc"]),
                    bid=float(row["bid"]),
                    ask=float(row["ask"]),
                    point=float(row["point"]),
                    observed_us=int(row.get("observed_us") or 0),
                )
            except (TypeError, ValueError) as exc:
                raise ValueError(f"invalid tick at CSV line {line_number}: {exc}") from exc


def replay_file(source: Path, destination: Path) -> tuple[int, float]:
    engine = FastCognitionReplay()
    count = 0
    started = time.perf_counter()
    with destination.open("w", newline="", encoding="utf-8") as handle:
        writer = None
        for tick in read_ticks(source):
            result = asdict(engine.observe(tick))
            if writer is None:
                writer = csv.DictWriter(handle, fieldnames=list(result))
                writer.writeheader()
            writer.writerow(result)
            count += 1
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
