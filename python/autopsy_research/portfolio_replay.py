"""Chronological portfolio replay with decision-time weights.

Research-only. A weight row stamped at t is applied to the NEXT return row,
so a decision cannot consume the return that was used to make it. Weights
are signed exposure units supplied by the researcher, not risk percentages,
caps, or lot-sizing instructions.
"""
from __future__ import annotations

from dataclasses import dataclass

import numpy as np
import pandas as pd


@dataclass(frozen=True)
class PortfolioReplayReport:
    periods: int
    total_return: float
    annualized_sharpe: float
    max_drawdown: float
    turnover: float
    transaction_costs: float
    mean_gross_exposure: float
    peak_gross_exposure: float
    period_returns: pd.Series
    equity_curve: pd.Series


def replay_portfolio(
    asset_returns: pd.DataFrame,
    decision_weights: pd.DataFrame,
    *,
    cost_per_unit_turnover: float = 0.0,
    periods_per_year: float = 252.0,
) -> PortfolioReplayReport:
    """Replay timestamped positions without look-ahead.

    decision_weights.loc[t] is the signed exposure selected after observing
    information available at t. It is applied to asset_returns at the next
    timestamp. A turnover cost is charged on the change from the prior
    decision weight, including initial entry. The final row's decision has no following return in this sample and is not charged.

    Inputs must already be aligned to a common completed-bar clock. No
    missing bars are forward-filled and no weights are inferred.
    """
    if not isinstance(asset_returns, pd.DataFrame) or asset_returns.empty:
        raise ValueError("asset_returns must be a non-empty DataFrame")
    if not isinstance(decision_weights, pd.DataFrame) or decision_weights.empty:
        raise ValueError("decision_weights must be a non-empty DataFrame")
    if not asset_returns.columns.is_unique or not decision_weights.columns.is_unique:
        raise ValueError("asset columns must be unique")
    if list(asset_returns.columns) != list(decision_weights.columns):
        raise ValueError("return and weight columns must match in the same order")
    if not asset_returns.index.equals(decision_weights.index):
        raise ValueError("returns and decision weights must have identical timestamps")
    if not asset_returns.index.is_monotonic_increasing or not asset_returns.index.is_unique:
        raise ValueError("timestamps must be strictly increasing and unique")
    if len(asset_returns) < 2:
        raise ValueError("at least two timestamps are required")
    if not np.isfinite(cost_per_unit_turnover) or cost_per_unit_turnover < 0:
        raise ValueError("cost_per_unit_turnover must be finite and non-negative")
    if not np.isfinite(periods_per_year) or periods_per_year <= 0:
        raise ValueError("periods_per_year must be finite and positive")

    returns = asset_returns.to_numpy(dtype=float)
    weights = decision_weights.to_numpy(dtype=float)
    if not np.isfinite(returns).all() or not np.isfinite(weights).all():
        raise ValueError("returns and weights must contain only finite values")
    if np.any(returns <= -1.0):
        raise ValueError("asset simple returns must be greater than -100%")

    # Decision at row t-1 controls return at row t. The first row is warm-up.
    applied = weights[:-1]
    next_returns = returns[1:]
    gross_returns = np.einsum("ij,ij->i", applied, next_returns)

    changes = np.abs(weights[1:] - weights[:-1]).sum(axis=1)
    # Charge initial entry, then each subsequent decision that governs a
    # realized return interval. The final row has no following return here.
    turnover_by_period = np.concatenate([
        np.asarray([np.abs(weights[0]).sum()]),
        changes[:-1],
    ])
    if len(turnover_by_period) != len(gross_returns):
        raise ValueError("internal turnover alignment failure")

    costs = turnover_by_period * cost_per_unit_turnover
    net_returns = gross_returns - costs
    if np.any(net_returns <= -1.0):
        raise ValueError("replayed portfolio period loss reaches or exceeds 100%")

    series = pd.Series(net_returns, index=asset_returns.index[1:], name="net_return")
    equity = (1.0 + series).cumprod()
    peak = equity.cummax()
    drawdown = (peak - equity) / peak
    std = float(series.std(ddof=1)) if len(series) > 1 else 0.0
    sharpe = 0.0 if not np.isfinite(std) or std == 0.0 else float(
        series.mean() / std * np.sqrt(periods_per_year)
    )
    gross_exposure = np.abs(applied).sum(axis=1)
    return PortfolioReplayReport(
        periods=len(series),
        total_return=float(equity.iloc[-1] - 1.0),
        annualized_sharpe=sharpe,
        max_drawdown=float(drawdown.max()),
        turnover=float(turnover_by_period.sum()),
        transaction_costs=float(costs.sum()),
        mean_gross_exposure=float(gross_exposure.mean()),
        peak_gross_exposure=float(gross_exposure.max()),
        period_returns=series,
        equity_curve=equity.rename("equity"),
    )



@dataclass(frozen=True)
class PortfolioReplayComparison:
    baseline: PortfolioReplayReport
    correlation_aware: PortfolioReplayReport
    total_return_difference: float
    sharpe_difference: float
    max_drawdown_difference: float
    turnover_difference: float
    period_return_difference: pd.Series
    equity_difference: pd.Series


def compare_portfolio_replays(
    asset_returns: pd.DataFrame,
    baseline_weights: pd.DataFrame,
    correlation_aware_weights: pd.DataFrame,
    *,
    cost_per_unit_turnover: float = 0.0,
    periods_per_year: float = 252.0,
) -> PortfolioReplayComparison:
    """Compare two independently generated selectors on identical market data.

    This function deliberately does not create a correlation penalty or
    alter either selector's weights. The caller supplies both decision
    streams. Both are replayed with identical timestamps, returns, costs,
    and annualization assumptions.
    """
    if not isinstance(baseline_weights, pd.DataFrame):
        raise ValueError("baseline_weights must be a DataFrame")
    if not isinstance(correlation_aware_weights, pd.DataFrame):
        raise ValueError("correlation_aware_weights must be a DataFrame")
    if not baseline_weights.index.equals(correlation_aware_weights.index):
        raise ValueError("selector timestamps must be identical")
    if list(baseline_weights.columns) != list(correlation_aware_weights.columns):
        raise ValueError("selector asset columns must match in the same order")

    baseline = replay_portfolio(
        asset_returns,
        baseline_weights,
        cost_per_unit_turnover=cost_per_unit_turnover,
        periods_per_year=periods_per_year,
    )
    aware = replay_portfolio(
        asset_returns,
        correlation_aware_weights,
        cost_per_unit_turnover=cost_per_unit_turnover,
        periods_per_year=periods_per_year,
    )
    return PortfolioReplayComparison(
        baseline=baseline,
        correlation_aware=aware,
        total_return_difference=aware.total_return - baseline.total_return,
        sharpe_difference=aware.annualized_sharpe - baseline.annualized_sharpe,
        max_drawdown_difference=aware.max_drawdown - baseline.max_drawdown,
        turnover_difference=aware.turnover - baseline.turnover,
        period_return_difference=(
            aware.period_returns - baseline.period_returns
        ).rename("correlation_aware_minus_baseline"),
        equity_difference=(
            aware.equity_curve - baseline.equity_curve
        ).rename("correlation_aware_minus_baseline_equity"),
    )
