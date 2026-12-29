"""Current FlipDemon source invariants.

These tests inspect the live MQL5 source. They are static checks, not a
MetaEditor compile, Strategy Tester run, or broker-execution validation.
"""
from __future__ import annotations

import re
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parents[2]
INCLUDE_DIR = REPO_ROOT / "MQL5" / "Include" / "AutopsyX"
EA_FILE = REPO_ROOT / "MQL5" / "Experts" / "AutopsyX" / "AutopsyX_FlipDemon_Extreme.mq5"

EXPECTED_LIVE_INCLUDES = {
    "AccountFlipEngine", "AccountFlipOutcomeTracker", "AccountRiskCalculator",
    "AdaptiveFlipEngine", "AdaptiveSurvivalCapacity", "AdvancedSessionORBEngine",
    "AdvancedTrendSuite", "AdvancedVWAPIntelligence", "AntiChop", "BrokenPegDetector",
    "BrokerCompatibility", "CampaignDealFillJournal", "CampaignSequenceRiskModel", "CompositeDirection",
    "ContinuationIntelligence", "D1InstitutionalLevels", "DailyExtremeProjectionEngine",
    "Dashboard", "Defs", "DistributedRiskCoordinator", "EmergencyControls",
    "EntryEngine", "EvidenceArbitrationEngine", "ExecutionAnomalyMonitor",
    "ExecutionEligibility", "ExecutionEngine", "ExecutionLatencyProfiler",
    "ExecutionMarkout", "ExecutionQualityJournal", "ExecutionStressEstimator",
    "ExitEngine", "FairValueGapEngine", "FlipEngine", "Footprint", "GapExecutionEngine",
    "GapIntelligenceEngine", "GapObservationJournal", "GapWindowAnalytics",
    "H4TrendBreakoutEngine", "HasbrouckImpact", "HawkesEventIntensity", "Heatmap",
    "HedgingCampaignLifecycle", "HedgingFullCloseLedger", "HedgingPartialCloseLedger",
    "HedgingPositionManager", "HedgingPyramidLegRegistrar", "HybridLotSizeIntelligence",
    "IQ200Telemetry", "InstitutionalEvidenceAdapter", "Liquidity", "MacroRegime",
    "MacroSwingBridgeAdapter", "MarginGuard", "MarketData", "MarketExecutionProfile",
    "MarketMakerModelEngine", "MarketSnapshotRecorder", "Microstructure", "Momentum",
    "MultiSymbolBrokerPreflight", "MultiSymbolCampaignIntentRegistry",
    "MultiSymbolEntryController", "MultiSymbolExecutionRouter",
    "MultiSymbolHedgingFullCloseLedger", "MultiSymbolHedgingPartialCloseLedger",
    "MultiSymbolMacroHoldingRegistry", "MultiSymbolPaperExecution",
    "MultiSymbolPortfolioContext", "MultiSymbolPositionStateRegistry",
    "MultiSymbolPyramidCampaignRegistry", "MultiSymbolPyramidEngineRegistry",
    "MultiSymbolRestartRecovery", "MultiSymbolRiskRegistry",
    "MultiSymbolVirtualExitRegistry", "MultiTimeframeMAEngine", "NewsDefense",
    "OnnxIntelligenceEngine", "OpportunityRiskAllocator", "OrderBlockEngine",
    "OrderFlow", "OrnsteinUhlenbeckResearch", "PositionStateRegistry",
    "PrecisionEntryEngine", "PremiumDiscountEngine", "Pulse", "PurePriceAction",
    "PyramidCampaignRegistry", "PyramidEngine", "ReflexiveMetrics", "Regime",
    "RegimeClassifierEngine", "RegimeIntelligenceEngine", "RegimeResearchJournal",
    "RestartRecovery", "RiskEngine", "ShadowRiverEngine", "SignalScore", "SniperEngine",
    "SpreadCostIntelligence", "Statistics", "StructureEngine", "TradeAutopsy",
    "TradeLifecycle", "TradeReconciliation", "VPMACD", "VWAPEngine",
    "VWAPResidualSampler", "VirtualExitRegistry", "VolatilityEngine", "VolumeProfile",
    "W1InstitutionalDirection",
}

EXECUTION_AUTHORITY_PATTERN = re.compile(
    r"\bOrderSend\b|\bOrderSendAsync\b|\.Buy\(|\.Sell\(|"
    r"\.PositionOpen\(|\.PositionClose\(|\.PositionClosePartial\(|"
    r"\.PositionModify\(|\.BuyStop\(|\.SellStop\(|"
    r"\.BuyLimit\(|\.SellLimit\("
)


def _code_only(text: str) -> str:
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.DOTALL)
    return re.sub(r"//.*", "", text)


def _all_mqh_files() -> list[Path]:
    return sorted(INCLUDE_DIR.glob("*.mqh"))


def _direct_includes(path: Path) -> set[str]:
    text = path.read_text(errors="replace")
    names = re.findall(r'#include\s+[<"]AutopsyX/([A-Za-z0-9_]+)\.mqh[>"]', text)
    names += re.findall(r'#include\s+"([A-Za-z0-9_]+)\.mqh"', text)
    return set(names)


def _transitive_includes(start: Path) -> set[str]:
    seen: set[str] = set()
    frontier = [start]
    while frontier:
        current = frontier.pop()
        for name in _direct_includes(current):
            if name in seen:
                continue
            seen.add(name)
            candidate = INCLUDE_DIR / f"{name}.mqh"
            if candidate.exists():
                frontier.append(candidate)
    return seen


@pytest.mark.skipif(not EA_FILE.exists(), reason="live EA file not found")
def test_live_ea_direct_include_set_matches_current_layer():
    included = _direct_includes(EA_FILE)
    assert included == EXPECTED_LIVE_INCLUDES, (
        f"Live EA include set changed. Added: {included - EXPECTED_LIVE_INCLUDES}; "
        f"removed: {EXPECTED_LIVE_INCLUDES - included}"
    )
    missing = sorted(name for name in included if not (INCLUDE_DIR / f"{name}.mqh").is_file())
    assert not missing, f"Direct include files missing: {missing}"


@pytest.mark.skipif(not EA_FILE.exists(), reason="live EA file not found")
def test_transitive_live_include_closure_resolves():
    reachable = _transitive_includes(EA_FILE)
    missing = sorted(name for name in reachable if not (INCLUDE_DIR / f"{name}.mqh").is_file())
    assert not missing, f"Unresolved transitive AutopsyX includes: {missing}"


def test_unreachable_modules_have_no_execution_authority():
    reachable = _transitive_includes(EA_FILE)
    dormant = {p.stem: p for p in _all_mqh_files() if p.stem not in reachable}
    offenders = {}
    for name, path in dormant.items():
        hits = EXECUTION_AUTHORITY_PATTERN.findall(_code_only(path.read_text(errors="replace")))
        if hits:
            offenders[name] = hits
    assert not offenders, f"Unreachable modules contain execution calls: {offenders}"


def test_exactly_one_ctrade_instance_in_include_tree():
    declarations = []
    for path in _all_mqh_files():
        code = _code_only(path.read_text(errors="replace"))
        for match in re.finditer(r"\bCTrade\s+\w+\s*;", code):
            declarations.append((path.stem, match.group(0)))
    assert len(declarations) == 1, f"Expected one CTrade member, found: {declarations}"
    assert declarations[0][0] == "ExecutionEngine"


def test_risk_engine_has_no_percentage_sizing_or_two_percent_clamp():
    risk = (INCLUDE_DIR / "RiskEngine.mqh").read_text(errors="replace")
    assert "m_riskPercent" not in risk
    assert "m_maxRiskPercent" not in risk
    legacy_start = risk.index("CalculateLotSize(const CMarketData")
    monetary_start = risk.index("CalculateLotSizeFromMoney(", legacy_start)
    legacy = risk[legacy_start:monetary_start]
    monetary = risk[monetary_start:risk.index("//--- daily loss limit", monetary_start)]
    assert "LEGACY_PERCENT_SIZING_DISABLED_USE_MONETARY_ALLOWANCE" in legacy
    assert "return(0.0);" in legacy
    assert "availableRiskMoney" in monetary
    assert "OrderCalcProfit(" in monetary
    assert "NORMALIZED_VOLUME_EXCEEDS_MONETARY_ALLOWANCE" in monetary
    assert not re.search(r"0\.05\s*,\s*2\.0|maximumRisk\s*=\s*2\.0", risk)


def test_position_count_caps_are_absent_and_optional_frequency_caps_default_off():
    ea = EA_FILE.read_text(errors="replace")
    risk = (INCLUDE_DIR / "RiskEngine.mqh").read_text(errors="replace")
    for forbidden in ("InpMaxOpenPositions", "InpMaxPositionsPerSymbol",
                      "m_maxOpenPositions", "m_maxPositionsPerSymbol",
                      "m_maxExposureLots", "InpMaxExposureLots"):
        assert forbidden not in ea and forbidden not in risk, forbidden
    assert re.search(r"InpMaxFlipsPerDay\s*=\s*0\s*;", ea)
    assert re.search(r"InpMaxTradesPerRollingPeriod\s*=\s*0\s*;", ea)
    pretrade_start = risk.index("bool              PreTradeAllowed(")
    pretrade_end = risk.index("bool              SlippageAcceptable(", pretrade_start)
    pretrade = risk[pretrade_start:pretrade_end]
    assert "m_maxFlipsPerDay>0" in pretrade
    assert "m_maxTradesPerRollingPeriod>0" in pretrade
    assert "m_maxOpenPositions" not in pretrade
    assert "m_maxPositionsPerSymbol" not in pretrade


def test_monetary_sizing_is_used_by_entry_and_pyramid_paths():
    ea = EA_FILE.read_text(errors="replace")
    risk_registry = (INCLUDE_DIR / "MultiSymbolRiskRegistry.mqh").read_text(errors="replace")
    assert "g_multiSymbolRiskRegistry.CalculateLotSizeFromMoney(" in ea
    assert "g_multiSymbolPortfolio.CalculateLotSizeFromMoney(" in ea
    assert "m_engines[index].CalculateLotSizeFromMoney(" in risk_registry
    assert "g_accountRisk.EvaluateMonetaryWithReservations(" in ea
    assert "g_adaptiveSurvivalCapacity.CalculateKnownRemainingRiskMoney(" in ea


def test_partial_exit_order_submission_is_disabled_and_recovery_is_legacy_only():
    ea = EA_FILE.read_text(errors="replace")
    execution = (INCLUDE_DIR / "ExecutionEngine.mqh").read_text(errors="replace")
    assert "g_exec.ClosePartial(" not in ea
    assert ".PositionClosePartial(" not in _code_only(execution)
    stub_start = execution.index("bool              ClosePartial(")
    stub_end = execution.index("//--- flip = close", stub_start)
    stub = execution[stub_start:stub_end]
    assert "Partial exits are disabled" in stub
    assert "return(false);" in stub
    assert "void AxExecutePartialClose(" not in ea
    assert "AxRecoverLockedPartialCloseActions(void)" in ea
    assert "AxCommitPartialClose(" in ea
    assert "AxRetryPendingPartialClose();" in ea


def test_no_active_break_even_or_trailing_stop_manager():
    ea = EA_FILE.read_text(errors="replace")
    assert "g_exec.ModifyStops(" not in ea
    assert "g_exec.PositionModify(" not in ea
    assert not re.search(r"breakEvenDone\s*=\s*true", ea)
    assert not re.search(r"trailingActive\s*=\s*true", ea)


def test_pretrade_allowed_retains_non_count_safety_gates():
    risk = (INCLUDE_DIR / "RiskEngine.mqh").read_text(errors="replace")
    start = risk.index("bool              PreTradeAllowed(")
    end = risk.index("bool              SlippageAcceptable(", start)
    body = risk[start:end]
    for required in ("m_killed", "DailyLossLimitBreached", "WeeklyLossLimitBreached",
                     "ExecutionFailureLimitBreached", "m_maxSpreadPts",
                     "ACCOUNT_MARGIN_FREE", "ACCOUNT_MARGIN_LEVEL"):
        assert required in body, f"PreTradeAllowed missing {required}"


def test_no_import_or_webrequest_anywhere_in_mql5():
    offenders = []
    mql5_dir = REPO_ROOT / "MQL5"
    for path in list(mql5_dir.rglob("*.mqh")) + list(mql5_dir.rglob("*.mq5")):
        text = path.read_text(errors="replace")
        if re.search(r"#import\b", text) or re.search(r"\bWebRequest\s*\(", text):
            offenders.append(str(path.relative_to(REPO_ROOT)))
    assert not offenders, f"Found #import/WebRequest in: {offenders}"


def test_no_python_mql5_ipc_bridge():
    offenders = []
    self_path = Path(__file__).resolve()
    for base in ("MQL5", "python", "research"):
        directory = REPO_ROOT / base
        if not directory.exists():
            continue
        for path in directory.rglob("*"):
            if path.suffix not in (".mqh", ".mq5", ".py") or "__pycache__" in path.parts:
                continue
            if path.resolve() == self_path:
                continue
            text = path.read_text(errors="replace")
            if re.search(r"\bsocket\.|named.?pipe|DllImport|zmq|subprocess\.|os\.system\(", text, re.IGNORECASE):
                offenders.append(str(path.relative_to(REPO_ROOT)))
    assert not offenders, f"Potential Python<->MQL5 IPC bridge found: {offenders}"


def test_adaptive_flip_uses_the_current_approved_monetary_risk_fraction():
    afe = (INCLUDE_DIR / "AdaptiveFlipEngine.mqh").read_text(errors="replace")
    assert "SetAdaptiveRiskFraction(const double approvedRiskMoney" in afe
    assert "approvedRiskMoney/accountEquity" in afe
    assert "double riskFrac=ApprovedRiskFraction();" in afe
    assert "APPROVED_MONETARY_RISK_FRACTION_UNAVAILABLE" in afe
    helper_start = afe.index("double            ApprovedRiskFraction(void) const")
    helper_end = afe.index("\n     }", helper_start)
    helper = afe[helper_start:helper_end]
    assert "return(m_configuredRiskFrac);" in helper
    assert "stats.avgLoss" not in helper
    assert "0.01" not in helper and "0.0001" not in helper
    assert "double costR = CostInR(costCurrency);" in afe


def test_live_entry_and_pyramid_paths_require_complete_survival_policy():
    ea = EA_FILE.read_text(errors="replace")
    capacity = (INCLUDE_DIR / "AdaptiveSurvivalCapacity.mqh").read_text(errors="replace")
    assert "const bool requireCompletePolicy=false" in capacity
    assert "if(requireCompletePolicy)" in capacity
    assert "completeBudget.Calculate(input,completeDecision)" in capacity
    assert "COMPLETE_SURVIVAL_POLICY_REQUIRED:" in capacity
    assert "stressedExecutionCapacityKnown" in capacity
    assert "concentrationCapacityKnown" in capacity
    strict_call_tails = (
        "reservedSurvivalRiskMoney,survivalCapacityReason,\n          (InpExecutionMode==AX_EXEC_LIVE)))",
        "finalReservedSurvivalRiskMoney,finalSurvivalCapacityReason,\n          (InpExecutionMode==AX_EXEC_LIVE)))",
        "remainingNewRiskMoney,reservedSurvivalRiskMoney,survivalCapacityReason,\n          (InpExecutionMode==AX_EXEC_LIVE)))",
        "remainingCapacity,reservedCapacity,capacityReason,\n             (InpExecutionMode==AX_EXEC_LIVE)))",
        "reservedSurvivalRiskMoney,pyramidRiskReason,\n                      (InpExecutionMode==AX_EXEC_LIVE));",
        "reservedCapacity,failureReason,\n                  (InpExecutionMode==AX_EXEC_LIVE)))",
        "remainingCapacity,reservedCapacity,capacityReason,\n                (InpExecutionMode==AX_EXEC_LIVE)))",
    )
    for tail in strict_call_tails:
        assert tail in ea, f"Live sizing path missing complete-survival gate: {tail}"
    assert "reservedRiskMoney,reason));" in ea  # reconciliation keeps its non-entry partial snapshot path


def test_operator_kill_latch_is_persistent_and_fail_closed():
    emergency = (INCLUDE_DIR / "EmergencyControls.mqh").read_text(errors="replace")
    ea = EA_FILE.read_text(errors="replace")
    assert "FileOpen(tempName,FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_COMMON)" in emergency
    assert "FileMove(tempName,FILE_COMMON,m_killLatchKey,FILE_COMMON|FILE_REWRITE)" in emergency
    assert "FileIsExist(m_killLatchKey,FILE_COMMON)" in emergency
    assert "ValidatePersistedKillLatch()" in emergency
    assert "AXKILL1" in emergency
    assert "PERSISTED_OPERATOR_KILL_LATCH_ACTIVE" in emergency
    assert "KILL_LATCH_IDENTITY_OR_PERSISTENCE_UNVERIFIED" in emergency
    assert "bool              ResetEmergencyStop(void)" in emergency
    reset_start = emergency.index("bool              ResetEmergencyStop(void)")
    reset_end = emergency.index("bool              IsEmergencyStopActive", reset_start)
    reset_body = emergency[reset_start:reset_end]
    assert "FileDelete(m_killLatchKey,FILE_COMMON)" in reset_body
    assert "FileIsExist(m_killLatchKey,FILE_COMMON)" in reset_body
    assert "m_emergencyStopActive=false" in reset_body
    for gate in ("CanEnterDirection(", "CanEnterPaperDirection("):
        start = emergency.index(gate)
        body = emergency[start:emergency.index("\n     }", start)]
        assert "if(!m_persistenceReady)" in body
    assert "AccountInfoInteger(ACCOUNT_LOGIN),InpMagicNumber" in ea
    assert "persistent emergency kill-latch could not be verified" in ea
    assert 'g_emergency.TriggerEmergencyStop("Manual KILL ENGINE button")' in ea


def test_campaign_sequence_risk_model_requires_complete_full_sequence_inputs():
    model = (INCLUDE_DIR / "CampaignSequenceRiskModel.mqh").read_text(errors="replace")
    assert "struct SAxCampaignSequenceLevel" in model
    assert "struct SAxCampaignSequencePolicy" in model
    assert "class CCampaignSequenceRiskModel" in model
    assert "ArraySize(levels)>policy.maximumApprovedDepth" in model
    assert "CAMPAIGN_SEQUENCE_INPUT_UNKNOWN" in model
    assert "CAMPAIGN_SEQUENCE_EXCEEDS_ANTIBLOW_RISK_CAPACITY" in model
    assert "CAMPAIGN_SEQUENCE_EXCEEDS_EXPOSURE_CEILING" in model
    assert "CAMPAIGN_SEQUENCE_EXCEEDS_STRESSED_MARGIN_CAPACITY" in model
    assert "OrderSend" not in model
    assert "CTrade" not in model
    assert "martingaleMultiplier" not in model


def test_grid_martingale_intelligence_is_bounded_and_proposal_only():
    module = (INCLUDE_DIR / "GridMartingaleIntelligence.mqh").read_text(errors="replace")
    assert "class CGridMartingaleIntelligence" in module
    assert "CalculateGridSpacing(" in module
    assert "CalculateRecoveryVolume(" in module
    assert "GRID_SPACING_SOURCE_UNKNOWN" in module
    assert "RECOVERY_SEQUENCE_NOT_RESERVED" in module
    assert "RECOVERY_ANTIBLOW_VETO_OR_NOT_APPROVED" in module
    assert "MathMax(input.volatilityDistance" in module
    assert "MathMin(input.survivalVolumeCeiling" in module
    assert "MathFloor(boundedVolume/input.brokerVolumeStep)" in module
    assert "OrderSend" not in module
    assert "OrderSendAsync" not in module
    assert "CTrade" not in module
    assert "martingaleMultiplier" not in module


def test_grid_martingale_requires_persisted_full_sequence_and_antiblow():
    module = (INCLUDE_DIR / "GridMartingaleIntelligence.mqh").read_text(errors="replace")
    assert '#include "CampaignSequenceRiskModel.mqh"' in module
    assert "EvaluateReservedSequence(" in module
    assert "reservationPersisted" in module
    assert "antiBlowAuthorityReady" in module
    assert "GRID_MARTINGALE_SEQUENCE_RESERVATION_NOT_PERSISTED" in module
    assert "GRID_MARTINGALE_ANTIBLOW_AUTHORITY_UNAVAILABLE" in module
    assert "CCampaignSequenceRiskModel riskModel" in module
    assert "riskModel.Evaluate(policy,levels,decision)" in module


def test_grid_recovery_volume_cannot_be_approved_below_modeled_deficit():
    module = (INCLUDE_DIR / "GridMartingaleIntelligence.mqh").read_text(errors="replace")
    assert "RECOVERY_VOLUME_EXCEEDS_APPROVED_CAPACITY" in module
    assert "RECOVERY_VOLUME_CANNOT_COVER_MODELED_DEFICIT" in module
    assert "MathCeil(stepsAboveMinimum-1e-10)" in module
    assert "input.brokerVolumeMinimum+\n                              stepCount*input.brokerVolumeStep" in module
    assert "normalizedVolume+1e-10<recoveryVolume" in module
