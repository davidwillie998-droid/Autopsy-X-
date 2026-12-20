from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
PREFLIGHT = ROOT / "MQL5/Include/AutopsyX/MultiSymbolBrokerPreflight.mqh"
EA = ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"


def test_preflight_checks_symbol_specific_permissions_and_quote_freshness():
    source = PREFLIGHT.read_text(encoding="utf-8")
    assert "TERMINAL_CONNECTED" in source
    assert "TERMINAL_TRADE_ALLOWED" in source
    assert "MQL_TRADE_ALLOWED" in source
    assert "ACCOUNT_TRADE_ALLOWED" in source
    assert "SymbolInfoTick(symbol,tick)" in source
    assert "TimeTradeServer()-tick.time" in source


def test_preflight_checks_broker_volume_grid_and_protective_geometry():
    source = PREFLIGHT.read_text(encoding="utf-8")
    assert "SYMBOL_VOLUME_MIN" in source
    assert "SYMBOL_VOLUME_MAX" in source
    assert "SYMBOL_VOLUME_STEP" in source
    assert "SYMBOL_TRADE_STOPS_LEVEL" in source
    assert "PROTECTIVE_PRICE_NOT_TICK_ALIGNED" in source
    assert "BUY_PROTECTIVE_LEVEL_GEOMETRY_INVALID" in source
    assert "SELL_PROTECTIVE_LEVEL_GEOMETRY_INVALID" in source


def test_preflight_checks_margin_and_rejects_nontradable_direction():
    source = PREFLIGHT.read_text(encoding="utf-8")
    assert "SYMBOL_TRADE_MODE_CLOSEONLY" in source
    assert "SYMBOL_TRADE_MODE_LONGONLY" in source
    assert "SYMBOL_TRADE_MODE_SHORTONLY" in source
    assert "OrderCalcMargin" in source
    assert "ACCOUNT_MARGIN_FREE" in source
    assert "INSUFFICIENT_FREE_MARGIN" in source


def test_timer_plan_uses_preflight_and_remains_non_executing():
    source = EA.read_text(encoding="utf-8")
    assert '#include <AutopsyX/MultiSymbolBrokerPreflight.mqh>' in source
    assert "CMultiSymbolBrokerPreflight g_multiSymbolBrokerPreflight;" in source
    assert "g_multiSymbolBrokerPreflight.ValidateMarketEntry(" in source
    assert "action=PLAN_ONLY_UNRESERVED" in source
    assert "g_multiSymbolEntryController.Execute(" not in source
