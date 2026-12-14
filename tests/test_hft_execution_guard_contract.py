from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
EA = ROOT / "MQL5" / "Experts" / "AutopsyX" / "AutopsyX_FlipDemon_Extreme.mq5"
MONITOR = ROOT / "MQL5" / "Include" / "AutopsyX" / "ExecutionAnomalyMonitor.mqh"


def test_execution_transport_guard_is_configurable_and_time_bounded():
    source = MONITOR.read_text(encoding="utf-8")
    assert "bool Configure(const bool enabled,const int threshold,const int windowSeconds)" in source
    assert "m_quarantineThreshold=threshold;" in source
    assert "m_windowSeconds=windowSeconds;" in source
    assert "now-eventTime<=m_windowSeconds" in source
    assert "return(m_enabled && CriticalEventsInWindow(now)>=m_quarantineThreshold);" in source
    assert "TRADE_RETCODE_TIMEOUT" in source
    assert "TRADE_RETCODE_CONNECTION" in source
    assert "TRADE_RETCODE_TOO_MANY_REQUESTS" in source
    assert "TRADE_RETCODE_LOCKED" in source


def test_transport_events_cover_chart_and_configured_portfolio_symbols():
    source = EA.read_text(encoding="utf-8")
    assert "bool ownedExecutionRequest=(magic==InpMagicNumber &&" in source
    assert "(symbol==_Symbol || g_multiSymbolPortfolio.ContainsSymbol(symbol))" in source
    assert "g_executionAnomalyMonitor.ObserveRequest(" in source


def test_transport_guard_blocks_new_chart_portfolio_and_pyramid_orders():
    source = EA.read_text(encoding="utf-8")
    assert source.count("g_executionAnomalyMonitor.CanSubmitNewEntry(") >= 3
    chart_entry = source[source.index("bool AxAttemptEntry("):source.index("void AxProcessTick(")]
    portfolio_entry = source[source.index("bool AxExecutePortfolioOpportunity("):source.index("void AxReconcileAccountRiskOnTimer(")]
    pyramid_entry = source[source.index("bool AxAttemptPyramidNettingAdd("):source.index("bool AxExecutePortfolioPaperOpportunity(")]
    assert "CanSubmitNewEntry(" in chart_entry
    assert "CanSubmitNewEntry(" in portfolio_entry
    assert "CanSubmitNewEntry(" in pyramid_entry


def test_transport_guard_is_entry_only_and_does_not_disable_campaign_exit_management():
    monitor = MONITOR.read_text(encoding="utf-8")
    source = EA.read_text(encoding="utf-8")
    assert "Entry-only circuit breaker" in monitor
    assert "Existing positions and protective exits are" in monitor
    assert "g_executionAnomalyMonitor.CanSubmitNewEntry(" not in source[
        source.index("void AxProcessTick("):source.index("void OnTick(")
    ]


def test_execution_latency_and_fill_quality_telemetry_remain_wired():
    source = EA.read_text(encoding="utf-8")
    assert "g_executionLatency.RecordTick(" in source
    assert "g_executionLatency.RecordOrderCall(" in source
    assert 'g_executionQualityJournal.Record(TimeCurrent(),"ENTRY"' in source
    assert 'g_executionQualityJournal.Record(TimeCurrent(),"EXIT"' in source
