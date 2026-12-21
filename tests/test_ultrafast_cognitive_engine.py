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
    assert "GetMicrosecondCount()" in observe_body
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
