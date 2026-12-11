"""Chronological portfolio replay tests, including look-ahead boundaries."""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
import pandas as pd
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from autopsy_research.portfolio_replay import replay_portfolio


def test_decision_weights_apply_only_to_the_following_return():
    index = pd.date_range("2025-01-01", periods=4, freq="D")
    returns = pd.DataFrame({"asset": [0.90, 0.10, -0.20, 0.05]}, index=index)
    weights = pd.DataFrame({"asset": [0.0, 1.0, 0.5, 0.0]}, index=index)
    report = replay_portfolio(returns, weights)
    # The 90% first return is not captured by the decision made at row zero.
    # Row-one weight earns row-two return, row-two weight earns row-three return.
    np.testing.assert_allclose(report.period_returns.to_numpy(), [0.10, -0.10, 0.025])
    assert report.periods == 3


def test_turnover_costs_include_initial_entry_and_weight_changes():
    index = pd.date_range("2025-01-01", periods=4, freq="D")
    returns = pd.DataFrame({"a": [0.0, 0.01, 0.01, 0.01]}, index=index)
    weights = pd.DataFrame({"a": [1.0, 0.5, 0.5, 0.0]}, index=index)
    report = replay_portfolio(returns, weights, cost_per_unit_turnover=0.001)
    assert report.turnover == pytest.approx(1.5)
    assert report.transaction_costs == pytest.approx(0.0015)
    np.testing.assert_allclose(report.period_returns.to_numpy(), [0.0095, 0.0045, 0.0045])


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
