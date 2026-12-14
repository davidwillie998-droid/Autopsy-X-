from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text()


def test_multi_leg_lifecycle_runs_thesis_exit_controller_before_new_entry_routes():
    assert "bool multiPositionLifecycleActive=false;" in EA
    assert "multiPositionLifecycleActive=true;" in EA
    branch = EA[EA.index("FLIPDEMON HEDGING MULTI-LEG MANAGEMENT:"):
                EA.index("// Rehydrate the legacy single-position controller")]
    assert "AxManageHedgingSignalExitTickets(hedgingCloseAttempted)" in branch
    assert "if(hedgingCloseAttempted)" in branch
    assert "return;" in branch


def test_each_leg_uses_its_own_durable_position_identity_and_direction():
    start = EA.index("bool AxManageHedgingSignalExitTickets(")
    end = EA.index("// Forward declaration: the exact-ticket close implementation follows", start)
    controller = EA[start:end]
    for required in (
        "FindByIdentifier(live.positionIdentifier,saved)",
        "saved.positionIdentifier!=live.positionIdentifier",
        "saved.ticket!=live.ticket",
        "saved.state.ticket!=live.ticket",
        "saved.symbol!=live.symbol",
        "saved.magic!=live.magic",
        "saved.state.dir!=live.direction",
        "saved.state.entryPrice-live.openPrice",
    ):
        assert required in controller


def test_campaign_exit_uses_only_the_position_thesis_not_score_or_vwap():
    start = EA.index("bool AxManageHedgingSignalExitTickets(")
    end = EA.index("// Forward declaration: the exact-ticket close implementation follows", start)
    controller = EA[start:end]
    assert "AxHoldingThesisInvalidated(live.direction)" in controller
    assert "g_exit.Evaluate(saved.state,structureThesisInvalidated)" in controller
    assert "EvaluateHoldingExit(" in controller
    assert "InpUseVWAPAlignmentBonus" not in controller
    assert "SAxScore" not in controller
    assert "vwapExitCheckDue" not in controller


def test_signal_exit_closes_the_entire_matching_campaign_and_blocks_new_entries():
    start = EA.index("bool AxManageHedgingSignalExitTickets(")
    end = EA.index("// Forward declaration: the exact-ticket close implementation follows", start)
    controller = EA[start:end]
    assert "while(true)" in controller
    assert "candidateState.state.campaignId!=exitCampaignId" in controller
    assert "AxCloseHedgingPositionByTicket(live)" in controller
    assert "fully closed at full volume" in controller
    controller_call = EA.index("AxManageHedgingSignalExitTickets(hedgingCloseAttempted)")
    tick = EA.rfind("if(multiPositionLifecycleActive)", EA.index("g_lastScore = score;"), controller_call)
    block = EA[tick:controller_call+500]
    assert "if(hedgingCloseAttempted)" in block
    assert "return;" in block
    assert "g_engineState=AX_ENGINE_PAUSED;" in block


def test_account_shutdown_routes_through_exact_ticket_closes_for_multi_leg_campaigns():
    start = EA.index("bool AxCloseOneHedgingPositionForRiskShutdown(")
    end = EA.index("// Exact-ticket full liquidation entry point", start)
    shutdown = EA[start:end]
    assert "g_hedgingPositionManager.RefreshAll(InpMagicNumber)" in shutdown
    assert "g_hedgingPositionManager.GetAt(0,live)" in shutdown
    assert "AxCloseHedgingPositionByTicket(live)" in shutdown
    kill = EA[EA.index('if(g_risk.IsKilled())'):EA.index("//--- RISK SHUTDOWN")]
    assert "multiPositionLifecycleActive && InpCloseAllOnKill" in kill
    daily = EA[EA.index("if(g_risk.DailyLossLimitBreached())"):EA.index("// Multi-leg signal exits run")]
    assert "if(multiPositionLifecycleActive)" in daily
    assert "AxCloseOneHedgingPositionForRiskShutdown()" in daily
