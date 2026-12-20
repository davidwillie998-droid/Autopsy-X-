from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HARNESS = (ROOT / "MQL5/Scripts/AutopsyX/PortfolioScenarioValuationHarness.mq5").read_text(encoding="utf-8-sig")
MODEL = (ROOT / "MQL5/Include/AutopsyX/PortfolioScenarioValuation.mqh").read_text(encoding="utf-8-sig")


def test_native_harness_calls_production_valuation_and_ordercalcprofit_reference():
    assert '#include <AutopsyX/PortfolioScenarioValuation.mqh>' in HARNESS
    assert 'EvaluateGrossAdverseLosses' in HARNESS
    assert HARNESS.count('OrderCalcProfit(') >= 1
    assert 'if(pnl<0.0) grossLoss+=MathAbs(pnl)' in HARNESS
    assert 'referenceLosses[scenario]=grossLoss' in HARNESS


def test_harness_covers_long_short_and_account_currency_tail_parity():
    for token in (
        'ORDER_TYPE_BUY',
        'ORDER_TYPE_SELL',
        'empiricalVaR95Money',
        'empiricalExpectedShortfall95Money',
        'worstScenarioLossMoney',
        'result.accountCurrency',
        'CloseEnough',
        'InpScenarioHarnessSecondSymbol',
        'ArrayResize(symbols,2)',
        'ArrayResize(legs,3)',
        'jointReturns[scenario*2+1]',
        'result.legCount!=3',
    ):
        assert token in HARNESS


def test_harness_is_repeatable_and_does_not_trade():
    assert 'InpScenarioHarnessCount=40' in HARNESS
    assert 'InpScenarioHarnessSecondSymbol="GBPJPY"' in HARNESS
    assert 'InpScenarioHarnessReturnStep=0.001' in HARNESS
    assert 'OrderSend(' not in HARNESS
    assert 'CTrade' not in HARNESS
    assert 'No broker orders submitted' in HARNESS


def test_production_scenario_matrix_contract_is_scenario_major():
    assert 'Joint returns are scenario-major rows: [scenario*symbolCount+symbol].' in MODEL
    assert 'jointReturns[scenario*symbolCount+symbolIndex[leg]]' in MODEL
