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
