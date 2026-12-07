"""Synthetic-ground-truth tests for cross-asset factor risk attribution."""
from __future__ import annotations

import numpy as np
import pandas as pd
import pytest

from python.autopsy_research.factor_model import estimate_factor_risk


def _synthetic(seed: int = 19):
    rng = np.random.default_rng(seed)
    n = 2000
    factors = pd.DataFrame(
        rng.normal(0.0, [0.01, 0.006], size=(n, 2)),
        columns=["market", "fx"],
    )
    betas = np.array([[1.4, 0.2], [0.6, -0.8], [-0.3, 1.1]])
    noise = rng.normal(0.0, [0.002, 0.003, 0.0025], size=(n, 3))
    assets = pd.DataFrame(
        factors.to_numpy() @ betas.T + noise,
        columns=["gold", "yen", "index"],
    )
    return assets, factors, betas


def test_recovers_known_factor_loadings():
    assets, factors, expected = _synthetic()
    report = estimate_factor_risk(
        assets, factors, {"gold": 1.0, "yen": 0.5, "index": -0.25}
    )
    assert report.valid
    np.testing.assert_allclose(report.asset_betas.to_numpy(), expected, atol=0.025)
    assert report.observations == len(assets)


def test_factor_contributions_sum_to_systematic_variance():
    assets, factors, _ = _synthetic()
    report = estimate_factor_risk(
        assets, factors, {"gold": 1.0, "yen": 0.5, "index": -0.25}
    )
    assert np.isclose(report.factor_variance_contribution.sum(),
                      report.systematic_variance, rtol=1e-10)
    assert np.isclose(report.factor_variance_share.sum(), 1.0, atol=1e-10)


def test_hedge_exposure_changes_portfolio_factor_loading():
    assets, factors, _ = _synthetic()
    base = estimate_factor_risk(
        assets, factors, {"gold": 1.0, "yen": 0.0, "index": 0.0}
    )
    hedged = estimate_factor_risk(
        assets, factors, {"gold": 1.0, "yen": -1.0, "index": 0.0}
    )
    assert not np.allclose(
        base.portfolio_factor_exposure.to_numpy(),
        hedged.portfolio_factor_exposure.to_numpy(),
    )


def test_annualization_scales_variance_not_beta():
    assets, factors, _ = _synthetic()
    daily = estimate_factor_risk(
        assets, factors, {"gold": 1.0, "yen": 0.5, "index": -0.25}
    )
    annual = estimate_factor_risk(
        assets, factors, {"gold": 1.0, "yen": 0.5, "index": -0.25},
        annualization_periods=252,
    )
    np.testing.assert_allclose(annual.asset_betas, daily.asset_betas)
    assert np.isclose(annual.total_variance, daily.total_variance * 252)
    assert np.isclose(annual.portfolio_volatility,
                      daily.portfolio_volatility * np.sqrt(252))


def test_rejects_duplicate_timestamp_indexes():
    assets, factors, _ = _synthetic()
    duplicated_assets = assets.copy()
    duplicated_factors = factors.copy()
    duplicated_assets.index = [0] * len(assets)
    with pytest.raises(ValueError, match="indexes must be unique"):
        estimate_factor_risk(
            duplicated_assets, factors,
            {"gold": 1.0, "yen": 0.5, "index": -0.25},
        )
    duplicated_factors.index = [0] * len(factors)
    with pytest.raises(ValueError, match="indexes must be unique"):
        estimate_factor_risk(
            assets, duplicated_factors,
            {"gold": 1.0, "yen": 0.5, "index": -0.25},
        )


def test_rejects_near_collinear_factor_design():
    rng = np.random.default_rng(77)
    base = rng.normal(scale=0.01, size=500)
    factors = pd.DataFrame({
        "factor_a": base,
        "factor_b": base + rng.normal(scale=1e-14, size=500),
    })
    assets = pd.DataFrame({
        "asset": 0.4 * base + rng.normal(scale=0.0001, size=500)
    })
    with pytest.raises(ValueError, match="ill-conditioned"):
        estimate_factor_risk(assets, factors, {"asset": 1.0})


def test_rejects_collinear_factors():
    rng = np.random.default_rng(3)
    factor = rng.normal(scale=0.01, size=100)
    factors = pd.DataFrame({"f1": factor, "f2": factor * 2.0})
    assets = pd.DataFrame({"asset": 0.5 * factor + rng.normal(size=100) * 0.0001})
    with pytest.raises(ValueError, match="rank deficient"):
        estimate_factor_risk(assets, factors, {"asset": 1.0})


def test_rejects_insufficient_or_nonfinite_data():
    assets, factors, _ = _synthetic()
    with pytest.raises(ValueError, match="insufficient"):
        estimate_factor_risk(assets.iloc[:20], factors.iloc[:20],
                             {"gold": 1.0, "yen": 0.5, "index": -0.25})
    broken = factors.copy()
    broken.iloc[0, 0] = np.nan
    with pytest.raises(ValueError, match="non-finite"):
        estimate_factor_risk(assets, broken,
                             {"gold": 1.0, "yen": 0.5, "index": -0.25})



def test_specific_risk_includes_cross_asset_residual_covariance():
    rng = np.random.default_rng(91)
    n = 900
    factors = pd.DataFrame({"market": rng.normal(0.0, 0.01, n)})
    shared_residual = rng.normal(0.0, 0.004, n)
    independent = rng.normal(0.0, 0.001, n)
    assets = pd.DataFrame({
        "gold": 1.2 * factors["market"] + shared_residual,
        "index": 0.8 * factors["market"] + shared_residual + independent,
    })
    report = estimate_factor_risk(
        assets, factors, {"gold": 1.0, "index": 1.0}
    )
    covariance = report.residual_covariance.to_numpy()
    assert covariance[0, 1] > 0.0
    expected_specific = np.array([1.0, 1.0]) @ covariance @ np.array([1.0, 1.0])
    assert np.isclose(report.specific_variance, expected_specific)
    independent_only = float(np.trace(covariance))
    assert report.specific_variance > independent_only
