from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
MATRIX = ROOT / "MQL5" / "Include" / "AutopsyX" / "TradePermissionMatrix.mqh"
HARNESS = ROOT / "MQL5" / "Scripts" / "AutopsyX" / "TradePermissionMatrixHarness.mq5"


def test_permission_matrix_defines_explicit_hard_and_soft_gate_contract():
    source = MATRIX.read_text(encoding="utf-8")
    assert "#define AX_GATE_COUNT      15" in source
    assert "#define AX_HARD_GATE_COUNT 8" in source
    assert "isHaltTier" in source
    assert "AX_DECISION_HALT" in source
    assert "AX_DECISION_NO_TRADE" in source
    assert "AX_DECISION_REDUCE_RISK" in source
    assert "AX_DECISION_WAIT" in source


def test_systemic_hard_failures_precede_trade_level_and_soft_verdicts():
    source = MATRIX.read_text(encoding="utf-8")
    assert "if(hardFailedHalt>0)" in source
    assert "else if(hardFailedNoTrade>0)" in source
    assert "else if(softFailed<=m_softFailReduceRiskCeiling)" in source
    assert "else if(softFailed<=m_softFailWaitCeiling)" in source


def test_all_fifteen_permission_inputs_are_assigned_to_named_gates():
    source = MATRIX.read_text(encoding="utf-8")
    for gate in (
        "DataIntegrity", "CrisisBlackSwan", "DrawdownHalt",
        "ConsecutiveLossBreach", "ExecutionFailureBreach",
        "VolatilityShock", "CompositeDirectionTradeable",
        "ExecutionEligibility", "Liquidity", "ExecutionCost",
        "PriceImpact", "AlphaQuality", "Capacity", "Crowding",
        "HiddenRisk",
    ):
        assert f'.name="{gate}"' in source


def test_native_harness_exercises_veto_precedence_and_soft_failure_ladder():
    harness = HARNESS.read_text(encoding="utf-8")
    for case in (
        "All controls clear grants TRADE",
        "Data integrity failure has HALT authority",
        "Black swan condition has HALT authority",
        "Drawdown halt has HALT authority",
        "Consecutive-loss breach has HALT authority",
        "Execution-failure breach has HALT authority",
        "Volatility shock blocks this trade",
        "Neutral composite direction blocks this trade",
        "Execution ineligibility blocks this trade",
        "One soft failure reduces risk",
        "Three soft failures require WAIT",
        "Five soft failures block the trade",
        "Systemic HALT outranks trade-level NO_TRADE",
    ):
        assert case in harness
    assert "OrderSend" not in harness
    assert "#include <Trade/Trade.mqh>" not in harness
    assert "CTrade trade" not in harness


def test_invalid_or_non_finite_permission_inputs_fail_closed_as_data_integrity():
    source = MATRIX.read_text(encoding="utf-8")
    assert "bool InputsValid(const SAxPermissionInputs &in) const" in source
    assert "MathIsValidNumber(in.liquidityScore)" in source
    assert "in.executionCostScore<0.0 || in.executionCostScore>100.0" in source
    assert "in.priceImpactScore<0.0 || in.priceImpactScore>100.0" in source
    assert "in.alphaScore<0.0 || in.alphaScore>100.0" in source
    assert "in.capacityScore<0.0 || in.capacityScore>100.0" in source
    assert "in.crowdingProxyScore<0.0 || in.crowdingProxyScore>100.0" in source
    assert "in.hiddenRiskScore<0.0 || in.hiddenRiskScore>100.0" in source
    assert "bool inputsValid=InputsValid(in);" in source
    assert "(in.dataIntegrityOk && inputsValid)" in source


def test_native_harness_covers_invalid_score_and_enum_inputs():
    harness = HARNESS.read_text(encoding="utf-8")
    assert "Out-of-range score is a data-integrity HALT" in harness
    assert "Negative hidden-risk score is rejected" in harness
    assert "Invalid crisis enum is rejected" in harness
