"""Known-property tests for portfolio VaR and Expected Shortfall."""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
import pandas as pd
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from autopsy_research.portfolio_risk import (
    _block_bootstrap_paths,
    calculate_portfolio_var,
)


def _sample_returns(seed: int = 17, n: int = 500) -> pd.DataFrame:
    rng = np.random.default_rng(seed)
    common = rng.normal(0.0002, 0.01, n)
    noise = rng.normal(0.0, 0.004, n)
    return pd.DataFrame({"gold": common, "index": common * 0.7 + noise})


def test_historical_var_and_es_are_positive_tail_losses():
    returns = pd.DataFrame({"asset": np.tile([0.01, 0.005, -0.01, -0.03], 50)})
    report = calculate_portfolio_var(
        returns, {"asset": 1.0}, method="historical", confidence=0.95
    )
    assert report.valid
    assert report.var_loss > 0
    assert report.expected_shortfall >= report.var_loss
    assert report.observations == 200
    assert report.simulated_paths == 0


def test_expected_shortfall_uses_exact_tail_mass_with_tied_losses():
    # 20 observations at 90% confidence produce a two-observation tail.
    # Three observations meet/exceed VaR because the boundary is tied at 9%.
    losses = np.array([0.10, 0.09, 0.09] + [0.0] * 17)
    returns = pd.DataFrame({"asset": -losses})
    report = calculate_portfolio_var(
        returns, {"asset": 1.0}, method="historical", confidence=0.90
    )
    assert report.var_loss == pytest.approx(0.09)
    assert report.expected_shortfall == pytest.approx((0.10 + 0.09) / 2.0)
    assert report.expected_shortfall >= report.var_loss


def test_expected_shortfall_fractionally_weights_non_integer_tail_mass():
    # 21 observations at 95% confidence give a 1.05-observation tail.
    losses = np.arange(21, dtype=float) / 100.0
    returns = pd.DataFrame({"asset": -losses})
    report = calculate_portfolio_var(
        returns, {"asset": 1.0}, method="historical", confidence=0.95
    )
    expected_es = (20.0 + 0.05 * 19.0) / 1.05 / 100.0
    assert report.var_loss == pytest.approx(0.19)
    assert report.expected_shortfall == pytest.approx(expected_es)


def test_parametric_var_responds_to_exposure_and_volatility():
    returns = _sample_returns()
    low = calculate_portfolio_var(
        returns, {"gold": 0.5, "index": 0.5}, method="parametric"
    )
    high = calculate_portfolio_var(
        returns, {"gold": 1.0, "index": 1.0}, method="parametric"
    )
    assert high.var_loss > low.var_loss
    assert high.expected_shortfall >= high.var_loss
    assert "square-root-of-time" in high.note


def test_monte_carlo_is_reproducible_and_reports_requested_paths():
    returns = _sample_returns()
    kwargs = dict(
        weights={"gold": 0.6, "index": 0.4},
        method="monte_carlo",
        confidence=0.95,
        horizon_periods=5,
        n_sims=1200,
        block_size=4,
        random_seed=1234,
    )
    first = calculate_portfolio_var(returns, **kwargs)
    second = calculate_portfolio_var(returns, **kwargs)
    assert first == second
    assert first.simulated_paths == 1200
    assert first.var_loss >= 0
    assert first.expected_shortfall >= first.var_loss


def test_synchronized_bootstrap_preserves_cross_asset_relationship():
    base = np.arange(100, dtype=float)
    values = np.column_stack([base, base * 3.0 + 7.0])
    paths = _block_bootstrap_paths(
        values, n_sims=50, horizon=40, block_size=5,
        rng=np.random.default_rng(8),
    )
    np.testing.assert_allclose(paths[:, :, 1], paths[:, :, 0] * 3.0 + 7.0)


def test_rejects_missing_data_and_mismatched_weights():
    returns = _sample_returns(n=100)
    broken = returns.copy()
    broken.iloc[3, 0] = np.nan
    with pytest.raises(ValueError, match="non-finite"):
        calculate_portfolio_var(broken, {"gold": 1.0, "index": 1.0})
    with pytest.raises(ValueError, match="exactly"):
        calculate_portfolio_var(returns, {"gold": 1.0})


@pytest.mark.parametrize(
    "kwargs",
    [
        {"confidence": 0.5},
        {"horizon_periods": 0},
        {"method": "unknown"},
        {"method": "monte_carlo", "n_sims": 99},
    ],
)
def test_rejects_invalid_model_configuration(kwargs):
    returns = _sample_returns(n=100)
    base = {"weights": {"gold": 1.0, "index": 1.0}}
    with pytest.raises(ValueError):
        calculate_portfolio_var(returns, **(base | kwargs))


def test_rejects_non_integer_monte_carlo_controls():
    returns = _sample_returns(n=100)
    with pytest.raises(ValueError, match="n_sims must be an integer"):
        calculate_portfolio_var(
            returns, {"gold": 1.0, "index": 1.0},
            method="monte_carlo", n_sims=100.5,
        )
    with pytest.raises(ValueError, match="block_size must be a positive integer"):
        calculate_portfolio_var(
            returns, {"gold": 1.0, "index": 1.0},
            method="monte_carlo", block_size=2.5,
        )
    with pytest.raises(ValueError, match="block_size cannot exceed"):
        calculate_portfolio_var(
            returns, {"gold": 1.0, "index": 1.0},
            method="monte_carlo", block_size=101,
        )


@pytest.mark.parametrize("method", ["historical", "monte_carlo"])
def test_rejects_portfolio_period_loss_at_or_above_total_equity(method):
    # The underlying asset return is valid, but 2x exposure loses 120% of
    # portfolio equity. Compounding beyond zero equity is not meaningful.
    returns = pd.DataFrame({"leveraged_asset": np.full(100, -0.60)})
    kwargs = {"method": method}
    if method == "monte_carlo":
        kwargs["n_sims"] = 200
    with pytest.raises(ValueError, match="insolvent"):
        calculate_portfolio_var(
            returns, {"leveraged_asset": 2.0}, **kwargs
        )


def test_rejects_insufficient_history_and_nonfinite_weights():
    with pytest.raises(ValueError, match="insufficient"):
        calculate_portfolio_var(
            _sample_returns(n=10), {"gold": 1.0, "index": 1.0}
        )
    with pytest.raises(ValueError, match="finite"):
        calculate_portfolio_var(
            _sample_returns(), {"gold": np.inf, "index": 1.0}
        )
