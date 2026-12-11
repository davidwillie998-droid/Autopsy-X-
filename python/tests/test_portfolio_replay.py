"""Chronological portfolio replay tests, including look-ahead boundaries."""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
import pandas as pd
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from autopsy_research.portfolio_replay import (\n    compare_portfolio_replays,\n    replay_portfolio,\n)


def test_decision_weights_apply_only_to_the_following_return():
    index = pd.date_range("2025-01-01", periods=4, freq="D")
    returns = pd.DataFrame({"asset": [0.90, 0.10, -0.20, 0.05]}, index=index)
    weights = pd.DataFrame({"asset": [0.0, 1.0, 0.5, 0.0]}, index=index)
    report = replay_portfolio(returns, weights)
    # The 90% first return is not captured by the decision made at row zero.
    # Row-one weight earns row-two return, row-two weight earns row-three return.
    np.testing.assert_allclose(report.period_returns.to_numpy(), [0.0, -0.20, 0.025])
    assert report.periods == 3


def test_turnover_costs_include_initial_entry_and_weight_changes():
    index = pd.date_range("2025-01-01", periods=4, freq="D")
    returns = pd.DataFrame({"a": [0.0, 0.01, 0.01, 0.01]}, index=index)
    weights = pd.DataFrame({"a": [1.0, 0.5, 0.5, 0.0]}, index=index)
    report = replay_portfolio(returns, weights, cost_per_unit_turnover=0.001)
    assert report.turnover == pytest.approx(1.5)
    assert report.transaction_costs == pytest.approx(0.0015)
    np.testing.assert_allclose(report.period_returns.to_numpy(), [0.009, 0.0045, 0.005])


def test_signed_unbounded_weight_vectors_are_preserved_without_fixed_caps():
    index = pd.date_range("2025-01-01", periods=3, freq="D")
    returns = pd.DataFrame({"long": [0.0, 0.01, 0.02], "short": [0.0, -0.01, 0.01]}, index=index)
    weights = pd.DataFrame({"long": [3.0, 3.0, 0.0], "short": [-2.0, -2.0, 0.0]}, index=index)
    report = replay_portfolio(returns, weights)
    assert report.peak_gross_exposure == pytest.approx(5.0)
    assert report.period_returns.iloc[0] == pytest.approx(0.05)


@pytest.mark.parametrize("bad", [
    pd.DataFrame({"asset": [0.0, np.nan, 0.0]}),
    pd.DataFrame({"asset": [0.0, np.inf, 0.0]}),
])
def test_nonfinite_decision_weights_fail_closed(bad):
    index = pd.date_range("2025-01-01", periods=3, freq="D")
    returns = pd.DataFrame({"asset": [0.0, 0.01, 0.01]}, index=index)
    bad.index = index
    with pytest.raises(ValueError, match="finite"):
        replay_portfolio(returns, bad)


def test_mismatched_or_nonchronological_timestamps_are_rejected():
    index = pd.date_range("2025-01-01", periods=3, freq="D")
    returns = pd.DataFrame({"asset": [0.0, 0.01, 0.01]}, index=index)
    weights = returns.copy()
    weights.index = weights.index + pd.Timedelta(hours=1)
    with pytest.raises(ValueError, match="identical timestamps"):
        replay_portfolio(returns, weights)

    reversed_returns = returns.iloc[::-1]
    with pytest.raises(ValueError, match="increasing"):
        replay_portfolio(reversed_returns, reversed_returns.copy())


def test_replay_rejects_insolvent_period_and_invalid_cost():
    index = pd.date_range("2025-01-01", periods=3, freq="D")
    returns = pd.DataFrame({"asset": [0.0, -0.6, 0.0]}, index=index)
    weights = pd.DataFrame({"asset": [2.0, 2.0, 0.0]}, index=index)
    with pytest.raises(ValueError, match="100%"):
        replay_portfolio(returns, weights)
    with pytest.raises(ValueError, match="non-negative"):
        replay_portfolio(returns, weights, cost_per_unit_turnover=-0.1)



def test_paired_comparison_uses_identical_returns_and_reports_differences():
    index = pd.date_range("2025-01-01", periods=5, freq="D")
    returns = pd.DataFrame(
        {"asset": [0.0, 0.10, -0.10, 0.05, 0.02]},
        index=index,
    )
    baseline = pd.DataFrame({"asset": [1.0, 1.0, 1.0, 1.0, 0.0]}, index=index)
    aware = pd.DataFrame({"asset": [0.0, 0.0, 1.0, 1.0, 0.0]}, index=index)

    result = compare_portfolio_replays(returns, baseline, aware)

    assert result.baseline.periods == result.correlation_aware.periods == 4
    assert result.total_return_difference == pytest.approx(
        result.correlation_aware.total_return - result.baseline.total_return
    )
    assert result.sharpe_difference == pytest.approx(
        result.correlation_aware.annualized_sharpe - result.baseline.annualized_sharpe
    )
    assert len(result.period_return_difference) == 4
    assert len(result.equity_difference) == 4


def test_identical_selectors_produce_zero_comparison_difference():
    index = pd.date_range("2025-01-01", periods=4, freq="D")
    returns = pd.DataFrame({"a": [0.0, 0.01, -0.02, 0.03]}, index=index)
    weights = pd.DataFrame({"a": [1.0, 0.5, 0.5, 0.0]}, index=index)

    result = compare_portfolio_replays(returns, weights, weights.copy())

    assert result.total_return_difference == pytest.approx(0.0)
    assert result.sharpe_difference == pytest.approx(0.0)
    assert result.max_drawdown_difference == pytest.approx(0.0)
    assert result.turnover_difference == pytest.approx(0.0)
    np.testing.assert_allclose(result.period_return_difference.to_numpy(), 0.0)
    np.testing.assert_allclose(result.equity_difference.to_numpy(), 0.0)


def test_comparison_rejects_different_selector_universes_or_clocks():
    index = pd.date_range("2025-01-01", periods=3, freq="D")
    returns = pd.DataFrame({"a": [0.0, 0.01, 0.02]}, index=index)
    baseline = returns.copy()
    wrong_assets = pd.DataFrame({"b": [1.0, 1.0, 0.0]}, index=index)
    with pytest.raises(ValueError, match="asset columns"):
        compare_portfolio_replays(returns, baseline, wrong_assets)

    wrong_clock = baseline.copy()
    wrong_clock.index = wrong_clock.index + pd.Timedelta(minutes=1)
    with pytest.raises(ValueError, match="timestamps"):
        compare_portfolio_replays(returns, baseline, wrong_clock)
