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
    assert "CTrade" not in harness
