from pathlib import Path
import importlib.util
import math
import sys

MODULE_PATH = Path(__file__).resolve().parents[1] / "tools" / "ultrafast_cognition_replay.py"
SPEC = importlib.util.spec_from_file_location("ultrafast_cognition_replay", MODULE_PATH)
REPLAY = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = REPLAY
SPEC.loader.exec_module(REPLAY)


def test_replay_is_chronological_and_matches_live_ema_equations():
    engine = REPLAY.FastCognitionReplay()
    first = engine.observe(REPLAY.Tick(1000, 100.00, 100.02, 0.01))
    second = engine.observe(REPLAY.Tick(1100, 100.03, 100.05, 0.01))
    assert first.accepted_ticks == 1
    assert second.accepted_ticks == 2
    assert math.isclose(second.mid_price, 100.04, rel_tol=0.0, abs_tol=1e-12)
    assert math.isclose(second.velocity_points_per_second, 7.5, rel_tol=0.0, abs_tol=1e-12)
    assert second.directional_imbalance == 0.2
    assert second.tick_rate_per_second == 2.0


def test_replay_rejects_duplicate_or_out_of_order_timestamps():
    engine = REPLAY.FastCognitionReplay()
    engine.observe(REPLAY.Tick(2000, 1.0, 1.1, 0.01, observed_us=1000))
    for tick, expected in (
        (REPLAY.Tick(2000, 1.0, 1.1, 0.01, observed_us=1000), "same-millisecond"),
        (REPLAY.Tick(1999, 1.0, 1.1, 0.01, observed_us=2000), "moved backwards"),
    ):
        try:
            engine.observe(tick)
        except ValueError as exc:
            assert expected in str(exc)
        else:
            raise AssertionError("non-chronological tick was accepted")


def test_replay_accepts_same_millisecond_ticks_with_monotonic_observation_clock():
    engine = REPLAY.FastCognitionReplay()
    engine.observe(REPLAY.Tick(3000, 1.000, 1.010, 0.001, observed_us=900000))
    second = engine.observe(REPLAY.Tick(3000, 1.001, 1.011, 0.001, observed_us=900050))
    assert second.accepted_ticks == 2
    assert second.observed_us == 900050


def test_replay_rejects_invalid_quote_and_point():
    engine = REPLAY.FastCognitionReplay()
    invalid = (
        REPLAY.Tick(1, 0.0, 1.0, 0.01),
        REPLAY.Tick(1, 1.0, 0.9, 0.01),
        REPLAY.Tick(1, 1.0, 1.1, 0.0),
    )
    for tick in invalid:
        try:
            engine.observe(tick)
        except ValueError:
            pass
        else:
            raise AssertionError("invalid tick was accepted")


def test_replay_has_no_lookahead_or_trading_authority():
    source = MODULE_PATH.read_text(encoding="utf-8")
    forbidden = ("OrderSend(", "OrderSendAsync(", "PositionClose(", "WebRequest(")
    for token in forbidden:
        assert token not in source
    assert "same-millisecond ticks require increasing observed_us" in source
    assert "last_time_msc" in source



def test_market_snapshot_schema_captures_monotonic_observation_clock():
    recorder = MODULE_PATH.parents[1] / "MQL5" / "Include" / "AutopsyX" / "MarketSnapshotRecorder.mqh"
    source = recorder.read_text(encoding="utf-8")
    assert '"time_msc","observed_us"' in source
    assert 'm_rows[tail].observedUs=GetMicrosecondCount();' in source
    assert '"TICK",3,row.sequence,m_symbol,m_magic,row.tick.time_msc,row.observedUs' in source



def test_per_symbol_capture_replay_ignores_summary_footer(tmp_path):
    source = tmp_path / "ticks.csv"
    destination = tmp_path / "replay.csv"
    source.write_text(
        "record_type,schema_version,sequence,symbol,time_msc,observed_us,bid,ask,last,tick_volume,real_volume,flags,point,digits\n"
        "START,2,XAUUSD,123456,1500015,987654321\n"
        "TICK,2,0,XAUUSD,1000,1000000,2000.00,2000.10,2000.05,1,1.0,6,0.01,2\n"
        "TICK,2,1,XAUUSD,1100,1100000,2000.02,2000.12,2000.07,2,2.0,6,0.01,2\n"
        "SUMMARY,2,XAUUSD,2,0,0,1,\n",
        encoding="utf-8",
    )
    count, _ = REPLAY.replay_file(source, destination)
    assert count == 2
    rows = destination.read_text(encoding="utf-8").splitlines()
    assert len(rows) == 3
    import csv
    with destination.open(newline="", encoding="utf-8") as handle:
        replay_rows = list(csv.DictReader(handle))
    assert replay_rows[-1]["time_msc"] == "1100"
    assert replay_rows[-1]["accepted_ticks"] == "2"


def test_capture_replay_rejects_sequence_gaps_and_unverified_footer(tmp_path):
    header = "record_type,schema_version,sequence,symbol,time_msc,observed_us,bid,ask,last,tick_volume,real_volume,flags,point,digits\n"
    start = "START,2,XAUUSD,123456,1500015,987654321\n"
    first = "TICK,2,0,XAUUSD,1000,1000000,2000.00,2000.10,2000.05,1,1.0,6,0.01,2\n"
    valid_footer = "SUMMARY,2,XAUUSD,1,0,0,1,\n"
    cases = (
        (start + first.replace("TICK,2,0,", "TICK,2,1,") + valid_footer, "sequence gap"),
        ("START,2,XAUUSD,123456,1500015,987654321\n" + first, "SUMMARY footer missing"),
        (start + first + "SUMMARY,2,XAUUSD,1,1,0,0,RING_BUFFER_OVERFLOW\n", "capture integrity failed"),
    )
    for index, (records, expected) in enumerate(cases):
        source = tmp_path / f"bad-{index}.csv"
        destination = tmp_path / f"bad-{index}-replay.csv"
        source.write_text(header + records, encoding="utf-8")
        try:
            REPLAY.replay_file(source, destination)
        except ValueError as exc:
            assert expected in str(exc)
        else:
            raise AssertionError("invalid capture integrity was accepted")


def test_capture_replay_rejects_missing_duplicate_and_unsupported_start(tmp_path):
    header = "record_type,schema_version,sequence,symbol,time_msc,observed_us,bid,ask,last,tick_volume,real_volume,flags,point,digits\n"
    start = "START,2,XAUUSD,123456,1500015,987654321\n"
    tick = "TICK,2,0,XAUUSD,1000,1000000,2000.00,2000.10,2000.05,1,1.0,6,0.01,2\n"
    footer = "SUMMARY,2,XAUUSD,1,0,0,1,\n"
    cases = (
        (tick + footer, "before START"),
        (start + start + tick + footer, "duplicated or out of order"),
        (start.replace("START,2,", "START,1,") + tick + footer, "START metadata is invalid"),
        (start + tick[:-5], "point must be finite and positive"),
    )
    for index, (records, expected) in enumerate(cases):
        source = tmp_path / f"session-invalid-{index}.csv"
        destination = tmp_path / f"session-invalid-{index}-replay.csv"
        source.write_text(header + records, encoding="utf-8")
        try:
            REPLAY.replay_file(source, destination)
        except ValueError as exc:
            assert expected in str(exc)
        else:
            raise AssertionError("invalid session metadata or row was accepted")


def test_capture_replay_rejects_mixed_symbol_stream(tmp_path):
    source = tmp_path / "mixed.csv"
    destination = tmp_path / "mixed-replay.csv"
    source.write_text(
        "record_type,schema_version,sequence,symbol,time_msc,observed_us,bid,ask,last,tick_volume,real_volume,flags,point,digits\n"
        "START,2,XAUUSD,123456,1500015,987654321\n"
        "TICK,2,0,XAUUSD,1000,1000000,2000.00,2000.10,2000.05,1,1.0,6,0.01,2\n"
        "TICK,2,1,EURUSD,1100,1100000,1.10,1.11,1.105,2,2.0,6,0.0001,4\n"
        "SUMMARY,2,XAUUSD,2,0,0,1,\n",
        encoding="utf-8",
    )
    try:
        REPLAY.replay_file(source, destination)
    except ValueError as exc:
        assert "mixes multiple symbols" in str(exc)
    else:
        raise AssertionError("mixed-symbol capture was accepted")



def test_failed_capture_replay_preserves_existing_output_and_removes_partial_file(tmp_path):
    source = tmp_path / "interrupted.csv"
    destination = tmp_path / "replay.csv"
    source.write_text(
        "record_type,schema_version,sequence,symbol,time_msc,observed_us,bid,ask,last,tick_volume,real_volume,flags,point,digits\n"
        "START,2,XAUUSD,123456,1500015,987654321\n"
        "TICK,2,0,XAUUSD,1000,1000000,2000.00,2000.10,2000.05,1,1.0,6,0.01,2\n",
        encoding="utf-8",
    )
    destination.write_text("previous-valid-result\n", encoding="utf-8")

    try:
        REPLAY.replay_file(source, destination)
    except ValueError as exc:
        assert "SUMMARY footer missing" in str(exc)
    else:
        raise AssertionError("interrupted capture was replayed as complete")

    assert destination.read_text(encoding="utf-8") == "previous-valid-result\n"
    assert list(tmp_path.glob(".replay.csv.*.partial")) == []
