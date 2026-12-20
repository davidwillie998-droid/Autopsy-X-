from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text()
MONITOR = (ROOT / "MQL5/Include/AutopsyX/ExecutionAnomalyMonitor.mqh").read_text()


def test_execution_anomaly_monitor_is_wired_to_relevant_broker_request_callbacks():
    assert '#include <AutopsyX/ExecutionAnomalyMonitor.mqh>' in EA
    assert 'CExecutionAnomalyMonitor g_executionAnomalyMonitor;' in EA
    assert 'g_executionAnomalyMonitor.ObserveRequest(' in EA
    assert 'g_executionAnomalyMonitor.Report();' in EA


def test_monitor_uses_bounded_rolling_transport_failure_window():
    assert '#define AX_EXEC_ANOMALY_CAPACITY 64' in MONITOR
    assert '#define AX_EXEC_ANOMALY_WINDOW_SECONDS 60' in MONITOR
    assert '#define AX_EXEC_ANOMALY_QUARANTINE_THRESHOLD 3' in MONITOR
    assert 'TRADE_RETCODE_TIMEOUT' in MONITOR
    assert 'TRADE_RETCODE_CONNECTION' in MONITOR
    assert 'TRADE_RETCODE_TOO_MANY_REQUESTS' in MONITOR
    assert 'TRADE_RETCODE_LOCKED' in MONITOR
    assert 'CriticalEventsInWindow(observedAt)' in MONITOR


def test_anomaly_monitor_is_observational_and_has_no_order_authority():
    assert 'OrderSend(' not in MONITOR
    assert 'PositionOpen(' not in MONITOR
    assert 'PositionClose(' not in MONITOR
    assert 'CTrade' not in MONITOR
    assert 'observational_only=yes' in MONITOR
    assert 'not an independent trading permission gate' in MONITOR


def test_existing_analysis_only_default_is_preserved():
    assert 'InpExecutionMode = AX_EXEC_ANALYSIS_ONLY' in EA
