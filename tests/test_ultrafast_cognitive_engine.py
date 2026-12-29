from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ENGINE = (ROOT / "MQL5/Include/AutopsyX/UltraFastCognitiveEngine.mqh").read_text(encoding="utf-8")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
CONTEXT = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolTrendContext.mqh").read_text(encoding="utf-8")
PORTFOLIO = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolPortfolioContext.mqh").read_text(encoding="utf-8")
EA_SOURCE = EA


def test_ultrafast_engine_is_integrated_after_accepted_market_tick():
    assert '#include <AutopsyX/UltraFastCognitiveEngine.mqh>' in EA
    accepted_tick = 'if(!g_md.OnTickUpdate()) return;'
    observe = 'g_multiSymbolPortfolio.ObserveFastTick(_Symbol,fastCognitionTick,g_md.Point());'
    assert accepted_tick in EA
    assert observe in EA
    assert EA.index(accepted_tick) < EA.index(observe)


def test_ultrafast_update_is_incremental_and_allocation_free():
    observe_body = ENGINE.split("bool Observe(", 1)[1].split("bool GetState(", 1)[0]
    assert "ArrayResize" not in observe_body
    assert "CopyBuffer" not in observe_body
    assert "CopyRates" not in observe_body
    assert "WebRequest" not in observe_body
    assert "for(" not in observe_body
    assert "while(" not in observe_body
    assert "m_velocityEma" in observe_body
    assert "m_accelerationEma" in observe_body
    assert "m_directionEma" in observe_body
    assert "m_tickRateEma" in observe_body
    assert "const ulong observedUs" in ENGINE.split("bool Observe(", 1)[1].split("{", 1)[0]
    assert "m_lastObservedUs=observedUs;" in observe_body
    assert "long timeMsc=tick.time_msc;" in observe_body
    assert "timeMsc>m_lastTimeMsc" in observe_body
    assert "elapsedMsc" in observe_body
    assert "elapsedUs" in observe_body


def test_ultrafast_engine_has_no_execution_authority():
    forbidden = (
        "OrderSend(",
        "OrderSendAsync(",
        "PositionClose(",
        "PositionModify(",
        "Buy(",
        "Sell(",
        "WebRequest(",
    )
    for token in forbidden:
        assert token not in ENGINE
    assert "AX_FAST_EVENT_SPREAD_SHOCK" in ENGINE
    assert "AX_FAST_EVENT_PRICE_ACCELERATION" in ENGINE
    assert "AX_FAST_EVENT_TICK_BURST" in ENGINE
    assert "AX_FAST_EVENT_DIRECTION_REVERSAL" in ENGINE


def test_every_portfolio_symbol_owns_an_independent_fast_cognition_engine():
    assert '#include "UltraFastCognitiveEngine.mqh"' in CONTEXT
    assert "CUltraFastCognitiveEngine     m_fastCognition;" in CONTEXT
    assert "long                          m_lastFastPollTimeMsc;" in CONTEXT
    assert "SymbolInfoTick(m_symbol,symbolTick)" in CONTEXT
    assert "double symbolPoint=SymbolInfoDouble(m_symbol,SYMBOL_POINT);" in CONTEXT
    assert "ObserveFastTick(symbolTick,symbolPoint)" in CONTEXT
    assert "tick.bid==m_lastFastBid && tick.ask==m_lastFastAsk" in CONTEXT
    assert "tick.flags==m_lastFastFlags" in CONTEXT
    assert "m_fastCognition.Reset();" in CONTEXT
    assert "CFastTickCapture              m_fastTickCapture;" in CONTEXT
    assert "m_fastTickCapture.Enqueue(tick,point,observedUs);" in CONTEXT
    assert "m_fastTickCapture.Deinit();" in CONTEXT
    assert "bool ObserveFastTick(const MqlTick &tick,const double point)" in CONTEXT
    assert "GetFastCognitiveState" in CONTEXT
    assert "GetFastCognitiveState" in PORTFOLIO
    assert "SAxFastCognitiveState fastCognition;" in PORTFOLIO
    assert "m_contexts[index].GetFastCognitiveState(snapshot.fastCognition);" in PORTFOLIO
    assert "ZeroMemory(snapshot.fastCognition);" in PORTFOLIO


def test_chart_ticks_and_off_chart_polling_share_the_symbol_owned_engine():
    assert "g_multiSymbolPortfolio.ObserveFastTick(_Symbol,fastCognitionTick,g_md.Point());" in EA
    assert "bool ObserveFastTick(const string symbol,const MqlTick &tick," in PORTFOLIO
    assert "m_contexts[index].ObserveFastTick(tick,point)" in PORTFOLIO
    assert "symbolTick.time_msc>m_lastFastPollTimeMsc" not in CONTEXT
    assert "m_lastFastPollTimeMsc=tick.time_msc;" in CONTEXT


def test_portfolio_scan_reports_fast_cognition_as_observation_only():
    assert "fast_ready=%s velocity=%.2f acceleration=%.2f tick_rate=%.2f fast_events=%d" in EA_SOURCE
    assert "symbolSnapshot.fastCognition.available" in EA_SOURCE
    assert "symbolSnapshot.fastCognition.velocityPointsPerSecond" in EA_SOURCE
    assert "symbolSnapshot.fastCognition.accelerationPointsPerSecond2" in EA_SOURCE
    assert "symbolSnapshot.fastCognition.eventFlags" in EA_SOURCE
    assert "execution=OBSERVATION_ONLY" in EA_SOURCE


def test_off_chart_fast_polling_is_separated_from_slow_portfolio_maintenance():
    assert "int PollFastCognitionAll(void)" in PORTFOLIO
    assert "m_contexts[i].PollFastCognition()" in PORTFOLIO
    assert "bool PollFastCognition(void)" in CONTEXT
    poll_body = CONTEXT.split("bool PollFastCognition(void)", 1)[1].split("bool ObserveFastTick(", 1)[0]
    assert "SymbolInfoTick(m_symbol,symbolTick)" in poll_body
    assert "ObserveFastTick(symbolTick,symbolPoint)" in poll_body
    assert "CopyBuffer" not in poll_body
    assert "CopyRates" not in poll_body
    assert "EventSetMillisecondTimer(100)" in EA
    assert "EventSetTimer(1)" not in EA
    timer_body = EA.split("void OnTimer(void)", 1)[1]
    assert timer_body.index("g_multiSymbolPortfolio.PollFastCognitionAll();") < timer_body.index("g_multiSymbolPortfolio.UpdateAll(false);")
    assert "timerNowUs-g_lastPortfolioSlowTimerUs<1000000" in timer_body



def test_fast_tick_capture_is_per_symbol_bounded_and_timer_flushed():
    capture = (ROOT / "MQL5/Include/AutopsyX/FastTickCapture.mqh").read_text(encoding="utf-8")
    enqueue_body = capture.split("bool Enqueue(", 1)[1].split("int Flush(", 1)[0]
    assert "AX_FAST_TICK_CAPTURE_CAPACITY 2048" in capture
    assert "m_count>=AX_FAST_TICK_CAPTURE_CAPACITY" in enqueue_body
    assert "long chartId=ChartID();" in capture
    assert "ulong sessionNonce=GetMicrosecondCount();" in capture
    assert "chartId,sessionNonce,stamp" in capture
    assert "m_dropped++;" in enqueue_body
    assert "FileWrite" not in enqueue_body
    assert "FileOpen" not in enqueue_body
    assert "GetMicrosecondCount" not in enqueue_body
    assert "int Flush(const int maxRows=128)" in capture
    assert "m_contexts[i].FlushFastTickCapture(maxRowsPerSymbol)" in PORTFOLIO
    assert "g_multiSymbolPortfolio.FlushFastTickCaptureAll(128);" in EA
    assert "m_enabled=false;" in capture.split("FILE_FLUSH_FAILED", 1)[0]
    write_failure = capture.split("ROW_WRITE_FAILED", 1)[0].split("if(result==0 || writeError!=0)", 1)[1]
    assert "m_enabled=false;" in write_failure
    assert EA.index("g_multiSymbolPortfolio.PollFastCognitionAll();") < EA.index("g_multiSymbolPortfolio.FlushFastTickCaptureAll(128);")


def test_engine_and_capture_share_one_observation_timestamp():
    assert "bool Observe(const MqlTick &tick,const double point,const ulong observedUs)" in ENGINE
    assert "ulong observedUs=GetMicrosecondCount();" in CONTEXT
    assert "m_fastCognition.Observe(tick,point,observedUs)" in CONTEXT
    assert "m_fastTickCapture.Enqueue(tick,point,observedUs);" in CONTEXT
    assert "const bool captureFastTicks=false" in CONTEXT
    assert "InpEnableMarketSnapshots,InpMagicNumber,\n                                   InpEnableStructuralMomentumIntelligence,\n                                   InpStructuralMomentumScoreWeight))" in EA
