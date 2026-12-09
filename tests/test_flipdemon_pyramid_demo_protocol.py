"""Demo protocol must match the current adaptive-risk and lifecycle contract."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROTOCOL = (ROOT / "docs/FLIPDEMON_PYRAMID_DEMO_FORWARD_TEST.md").read_text(encoding="utf-8")


def test_protocol_does_not_reintroduce_fixed_account_risk_or_tier_caps():
    assert "There is no fixed 2% account-wide stop-risk ceiling" in PROTOCOL
    assert "There is no EA-imposed maximum open-position count or arbitrary campaign tier" in PROTOCOL
    assert "2% account-wide monetary stop-risk ceiling" not in PROTOCOL
    assert "five-tier ceiling" not in PROTOCOL


def test_protocol_preserves_analysis_only_default_and_demo_only_validation():
    assert "`AX_EXEC_ANALYSIS_ONLY`" in PROTOCOL
    assert "does not authorize real-account trading" in PROTOCOL
    assert "confirmed as DEMO" in PROTOCOL


def test_protocol_does_not_claim_multi_ticket_pyramiding_is_complete():
    assert "campaign-grouped multi-ticket pyramid execution is **not yet validated or enabled**" in PROTOCOL
    assert "Stage 3: multi-ticket campaign validation" in PROTOCOL


def test_protocol_preserves_full_position_exits_and_no_trailing_stops():
    assert "No partial-profit closing and no trailing-stop management" in PROTOCOL
    assert "close the full remaining position volume" in PROTOCOL
    assert "Manual broker-side closing remains permitted" in PROTOCOL


def test_protocol_separates_static_tests_from_native_and_broker_validation():
    assert "Native MetaEditor" in PROTOCOL
    assert "MT5 Strategy Tester" in PROTOCOL
    assert "connected demo broker evidence" in PROTOCOL
    assert "NOT RUN" in PROTOCOL
