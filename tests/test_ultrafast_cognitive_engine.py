from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ENGINE = (ROOT / "MQL5/Include/AutopsyX/UltraFastCognitiveEngine.mqh").read_text(encoding="utf-8")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


def test_ultrafast_engine_is_integrated_after_accepted_market_tick():
    assert '#include <AutopsyX/UltraFastCognitiveEngine.mqh>' in EA
    assert 'g_multiSymbolPortfolio.ObserveFastTick(_Symbol,fastCognitionTick,g_md.Point());' in EA
    accepted_tick = 'if(!g_md.OnTickUpdate()) return;'
    observe = 'g_fastCognition.Observe(fastCognitionTick,g_md.Point());'
    assert accepted_tick in EA
    assert observe in EA
    assert EA.index(accepted_tick) < EA.index(observe)


def test_ultrafast_update_is_incremental_and_allocation_free():
    observe_body = ENGINE.split("bool Observe(", 1)[1].split("\n   bool GetState(", 1)[0]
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
    context = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolTrendContext.mqh").read_text(encoding="utf-8")
    portfolio = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolPortfolioContext.mqh").read_text(encoding="utf-8")
    assert '#include "UltraFastCognitiveEngine.mqh"' in context
    assert "CUltraFastCognitiveEngine     m_fastCognition;" in context
    assert "ulong                         m_lastFastPollTimeMsc;" in context
    assert "SymbolInfoTick(m_symbol,symbolTick)" in context
    assert "symbolTick.time_msc>m_lastFastPollTimeMsc" in context
    assert "m_fastCognition.Observe(symbolTick,symbolPoint)" in context
    assert "m_fastCognition.Reset();" in context
    assert "GetFastCognitiveState" in context
    assert "GetFastCognitiveState" in portfolio


def test_off_chart_cognition_uses_symbol_owned_quotes_not_chart_quote():
    context = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolTrendContext.mqh").read_text(encoding="utf-8")
    update_body = context.split("bool Update(const bool force=false)", 1)[1].split("\n   ", 1)[0]
    assert "SymbolInfoTick(m_symbol,symbolTick)" in context
    assert "SymbolInfoDouble(m_symbol,SYMBOL_POINT)" in context
    assert "_Symbol" not in update_body
