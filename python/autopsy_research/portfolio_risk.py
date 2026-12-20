"""Portfolio VaR and Expected Shortfall research utilities.

Offline research only. This module does not authorize orders, set lot sizes,
or impose account-level risk limits. Inputs are aligned instrument return
streams and explicit portfolio weights supplied by the researcher.

Methods:
- historical: empirical rolling compounded portfolio returns;
- parametric: covariance-based Gaussian approximation with an explicit
  square-root-of-time assumption for multi-period horizons;
- monte_carlo: synchronized circular block bootstrap across instruments,
  preserving cross-sectional dependence and short-range serial dependence.

All reported VaR/ES values are positive loss fractions. Results are invalid
when the supplied data cannot support the requested calculation.
"""
from __future__ import annotations

from dataclasses import dataclass
from typing import Literal

import numpy as np
import pandas as pd
from scipy.stats import norm


Method = Literal["historical", "parametric", "monte_carlo"]


@dataclass(frozen=True)
class PortfolioRiskReport:
    valid: bool
    method: str
    confidence: float
    horizon_periods: int
    observations: int
    var_loss: float
    expected_shortfall: float
    mean_horizon_return: float
    worst_horizon_return: float
    simulated_paths: int
    note: str


def _validate_inputs(
    returns: pd.DataFrame,
    weights: dict[str, float],
    confidence: float,
    horizon_periods: int,
) -> tuple[np.ndarray, np.ndarray]:
    if not isinstance(returns, pd.DataFrame) or returns.empty:
        raise ValueError("returns must be a non-empty DataFrame")
    if not isinstance(weights, dict):
        raise ValueError("weights must be a dictionary keyed by return column")
    if not returns.columns.is_unique:
        raise ValueError("returns columns must be unique")
    if set(weights) != set(returns.columns):
        raise ValueError("weights must contain exactly one value for every return column")
    if not 0.5 < confidence < 1.0:
        raise ValueError("confidence must be in (0.5, 1.0)")
    if isinstance(horizon_periods, bool) or not isinstance(horizon_periods, (int, np.integer)) or horizon_periods <= 0:
        raise ValueError("horizon_periods must be a positive integer")

    values = returns.to_numpy(dtype=float)
    weight_values = np.asarray([weights[column] for column in returns.columns], dtype=float)
    if values.ndim != 2 or values.shape[0] < max(20, horizon_periods + 1):
        raise ValueError("insufficient observations for the requested horizon")
    if not np.isfinite(values).all():
        raise ValueError("returns contain missing or non-finite observations")
    if not np.isfinite(weight_values).all():
        raise ValueError("weights must be finite")
    if np.any(values <= -1.0):
        raise ValueError("simple returns must be greater than -100%")
    if not np.any(weight_values != 0.0):
        raise ValueError("at least one portfolio weight must be non-zero")
    return values, weight_values


def _compound_horizon(portfolio_returns: np.ndarray, horizon: int) -> np.ndarray:
    if len(portfolio_returns) < horizon:
        return np.empty(0, dtype=float)
    return np.asarray(
        [np.prod(1.0 + portfolio_returns[start : start + horizon]) - 1.0
         for start in range(len(portfolio_returns) - horizon + 1)],
        dtype=float,
    )


def _tail_metrics(horizon_returns: np.ndarray, confidence: float) -> tuple[float, float]:
    """Return empirical VaR and exact-mass Expected Shortfall as loss fractions.

    VaR uses the linearly interpolated empirical quantile. ES integrates the
    worst (1-confidence) fraction of observations, applying fractional weight
    to the boundary observation when the requested tail mass is not an integer.
    This avoids overstating the tail sample when many observations tie at VaR.
    """
    losses = -np.asarray(horizon_returns, dtype=float)
    if losses.ndim != 1 or losses.size == 0 or not np.isfinite(losses).all():
        raise ValueError("horizon_returns must be a non-empty finite one-dimensional array")
    if not 0.5 < confidence < 1.0:
        raise ValueError("confidence must be in (0.5, 1.0)")

    threshold = float(np.quantile(losses, confidence, method="linear"))
    tail_mass = (1.0 - confidence) * losses.size
    if tail_mass <= 0.0:
        raise ValueError("tail sample is empty")

    descending = np.sort(losses)[::-1]
    whole = int(np.floor(tail_mass))
    fraction = tail_mass - whole
    tail_sum = float(descending[:whole].sum()) if whole else 0.0
    if fraction > 0.0:
        tail_sum += fraction * float(descending[whole])
    expected_shortfall = tail_sum / tail_mass

    return max(0.0, threshold), max(0.0, expected_shortfall)


def _block_bootstrap_paths(
    values: np.ndarray,
    n_sims: int,
    horizon: int,
    block_size: int,
    rng: np.random.Generator,
) -> np.ndarray:
    """Return (n_sims, horizon, n_assets), sampling whole synchronized rows."""
    n_obs, n_assets = values.shape
    if n_sims <= 0 or block_size <= 0:
        raise ValueError("n_sims and block_size must be positive")
    blocks_needed = int(np.ceil(horizon / block_size))
    paths = np.empty((n_sims, horizon, n_assets), dtype=float)
    offsets = np.arange(block_size)
    for sim in range(n_sims):
        starts = rng.integers(0, n_obs, size=blocks_needed)
        path = np.concatenate(
            [values[(start + offsets) % n_obs] for start in starts], axis=0
        )
        paths[sim] = path[:horizon]
    return paths


def calculate_portfolio_var(
    returns: pd.DataFrame,
    weights: dict[str, float],
    *,
    method: Method = "historical",
    confidence: float = 0.95,
    horizon_periods: int = 1,
    n_sims: int = 10000,
    block_size: int = 5,
    random_seed: int | None = 42,
) -> PortfolioRiskReport:
    """Calculate portfolio VaR and ES as positive loss fractions.

    Weights are explicit portfolio exposures, not percentages or risk caps.
    The caller is responsible for supplying returns at a consistent frequency
    and weights expressed on a consistent exposure basis.
    """
    values, weight_values = _validate_inputs(
        returns, weights, confidence, horizon_periods
    )
    if method not in ("historical", "parametric", "monte_carlo"):
        raise ValueError("method must be historical, parametric, or monte_carlo")

    portfolio_returns = values @ weight_values
    simulated_paths = 0

    if method == "historical":
        if np.any(portfolio_returns <= -1.0):
            raise ValueError(
                "portfolio period loss reaches or exceeds 100%; compounded return is insolvent"
            )
        horizon_returns = _compound_horizon(portfolio_returns, horizon_periods)
        if horizon_returns.size < 20:
            raise ValueError("insufficient non-overlapping horizon observations for VaR")
        note = "Historical rolling horizon distribution; overlapping windows are dependent."

    elif method == "parametric":
        if len(portfolio_returns) < 20:
            raise ValueError("at least 20 observations are required")
        mean = float(np.mean(portfolio_returns))
        sigma = float(np.std(portfolio_returns, ddof=1))
        horizon_mean = mean * horizon_periods
        horizon_sigma = sigma * np.sqrt(horizon_periods)
        z_score = float(norm.ppf(confidence))
        var_loss = max(0.0, -(horizon_mean - z_score * horizon_sigma))
        # Gaussian ES for the loss distribution, with the same iid horizon assumption.
        expected_shortfall = max(
            0.0,
            -horizon_mean + horizon_sigma * float(norm.pdf(z_score) / (1.0 - confidence)),
        )
        horizon_returns = np.asarray([horizon_mean], dtype=float)
        note = (
            "Gaussian covariance-equivalent portfolio approximation; "
            "multi-period horizon assumes independent increments and square-root-of-time scaling."
        )
        return PortfolioRiskReport(
            valid=True,
            method=method,
            confidence=confidence,
            horizon_periods=horizon_periods,
            observations=len(values),
            var_loss=var_loss,
            expected_shortfall=expected_shortfall,
            mean_horizon_return=horizon_mean,
            worst_horizon_return=float(horizon_mean - z_score * horizon_sigma),
            simulated_paths=0,
            note=note,
        )

    else:
        if isinstance(n_sims, bool) or not isinstance(n_sims, (int, np.integer)) or n_sims < 100:
            raise ValueError("n_sims must be an integer of at least 100")
        if isinstance(block_size, bool) or not isinstance(block_size, (int, np.integer)) or block_size <= 0:
            raise ValueError("block_size must be a positive integer")
        if block_size > len(values):
            raise ValueError("block_size cannot exceed the number of observations")
        if random_seed is not None and (
            isinstance(random_seed, bool)
            or not isinstance(random_seed, (int, np.integer))
            or random_seed < 0
        ):
            raise ValueError("random_seed must be a non-negative integer or None")
        rng = np.random.default_rng(random_seed)
        paths = _block_bootstrap_paths(
            values, int(n_sims), horizon_periods, int(block_size), rng
        )
        portfolio_paths = paths @ weight_values
        if np.any(portfolio_paths <= -1.0):
            raise ValueError(
                "a simulated portfolio period loss reaches or exceeds 100%; path is insolvent"
            )
        horizon_returns = np.prod(1.0 + portfolio_paths, axis=1) - 1.0
        simulated_paths = n_sims
        note = (
            "Synchronized circular block bootstrap preserves contemporaneous "
            "cross-asset dependence and short-range serial dependence."
        )

    var_loss, expected_shortfall = _tail_metrics(horizon_returns, confidence)
    return PortfolioRiskReport(
        valid=True,
        method=method,
        confidence=confidence,
        horizon_periods=horizon_periods,
        observations=len(values),
        var_loss=var_loss,
        expected_shortfall=expected_shortfall,
        mean_horizon_return=float(np.mean(horizon_returns)),
        worst_horizon_return=float(np.min(horizon_returns)),
        simulated_paths=simulated_paths,
        note=note,
    )
