from pathlib import Path


SOURCE = (
    Path(__file__).resolve().parents[1]
    / "MQL5"
    / "Include"
    / "AutopsyX"
    / "ElliottWaveMatrix.mqh"
)


def source_text() -> str:
    return SOURCE.read_text(encoding="utf-8")


def test_elliott_matrix_is_observational_and_uses_closed_bars():
    source = source_text()
    assert "CopyRates(symbol, timeframe, 1, lookback, rates)" in source
    assert "OrderSend" not in source
    assert "CTrade" not in source
    assert "PositionOpen" not in source
    assert "AX_EW_UNCERTAIN" in source


def test_impulse_classifier_checks_the_three_primary_wave_rules():
    source = source_text()
    assert "p2.price>p0.price" in source
    assert "p3.price>p1.price" in source
    assert "p4.price>p1.price" in source
    assert "w3>=MathMin(w1,w5)" in source
    assert "p2.price<p0.price" in source
    assert "p3.price<p1.price" in source
    assert "p4.price<p1.price" in source


def test_abc_candidate_is_bounded_and_not_overstated():
    source = source_text()
    assert "ClassifyCorrection" in source
    assert "AX_EW_CORRECTIVE_CANDIDATE" in source
    assert "bRetracement<0.10 || bRetracement>1.20" in source
    assert "cExtension<0.25 || cExtension>3.00" in source
    assert "subtype and larger-degree context remain unconfirmed" in source


def test_wave_confidence_is_described_as_structural_quality_not_probability():
    source = source_text()
    assert "Confidence is a transparent structural-quality score, not a probability" in source



def test_pivot_detection_rejects_tied_and_ambiguous_bars():
    source = source_text()
    assert "rates[i].high<=rates[i-w].high" in source
    assert "rates[i].low>=rates[i-w].low" in source
    assert "if(swingHigh==swingLow)" in source


def test_failed_impulse_paths_attempt_bounded_abc_classification():
    source = source_text()
    assert source.count("if(ClassifyCorrection(out))") >= 4
    assert "no plausible ABC candidate was confirmed" in source



def mtf_source_text() -> str:
    path = (
        Path(__file__).resolve().parents[1]
        / "MQL5"
        / "Include"
        / "AutopsyX"
        / "ElliottWaveMultiTimeframe.mqh"
    )
    return path.read_text(encoding="utf-8")


def test_mtf_aggregator_covers_required_timeframes_without_hidden_io():
    source = mtf_source_text()
    for timeframe in ("w1", "d1", "h4", "h1", "m15"):
        assert f"{timeframe}Rates[]" in source
        assert f"out.{timeframe}" in source
    assert "CopyRates(" not in source
    assert "OrderSend" not in source
    assert "CTrade" not in source


def test_mtf_conflicts_reduce_confidence_and_never_grant_trade_authority():
    source = mtf_source_text()
    assert "AX_EW_MTF_CONFLICT" in source
    assert "out.aggregateConfidence*=out.directionalAgreement/100.0" in source
    assert "no trade authority granted" in source
    assert "Directional impulse agreement is descriptive evidence only" in source


def test_mtf_missing_and_corrective_frames_do_not_cast_directional_votes():
    source = mtf_source_text()
    assert "data unavailable or insufficient" in source
    assert "if(!frame.structurallyValid)" in source
    assert "AX_EW_CORRECTIVE_CANDIDATE" not in source
    assert "No confirmed directional impulse" in source


def test_mtf_coverage_counts_structurally_valid_frames_not_nonempty_buffers():
    source = mtf_source_text()
    for frame in ("w1Valid", "d1Valid", "h4Valid", "h1Valid", "m15Valid"):
        assert f"if({frame}) out.availableFrames++;" in source
    assert "if(w1Count>0) out.availableFrames++;" not in source


def test_classifier_enforces_series_indexing_and_array_bounds():
    source = source_text()
    assert "if(!ArrayGetAsSeries(rates))" in source
    assert "count>ArraySize(rates)" in source
    assert "newest closed bar at index zero" in source
    assert "requested count exceeds supplied array bounds" in source


def test_native_mql5_harness_contains_controlled_impulse_and_correction_fixtures():
    harness = (
        Path(__file__).resolve().parents[1]
        / "MQL5"
        / "Scripts"
        / "AutopsyX"
        / "ElliottWaveMatrixHarness.mq5"
    ).read_text(encoding="utf-8")
    assert "Bullish five-wave fixture" in harness
    assert "Bearish five-wave fixture" in harness
    assert "ABC corrective candidate fixture" in harness
    assert "Chronological array rejected" in harness
    assert "Out-of-range rates count rejected" in harness
    assert "OrderSend" not in harness
    assert "CTrade" not in harness
