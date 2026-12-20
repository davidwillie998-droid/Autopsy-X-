"""Cross-asset factor exposure and variance attribution research.

Offline research only. Factors and asset returns must be supplied by the
researcher at a common frequency. This is a linear factor-risk diagnostic,
not a return forecast, trade signal, or live sizing authority.

Specific-risk aggregation uses the estimated full cross-asset residual
covariance matrix, preserving correlated idiosyncratic shocks.
"""
from __future__ import annotations

from dataclasses import dataclass

import numpy as np
import pandas as pd


@dataclass(frozen=True)
class FactorRiskReport:
    valid: bool
    observations: int
    asset_betas: pd.DataFrame
    factor_covariance: pd.DataFrame
    portfolio_factor_exposure: pd.Series
    factor_variance_contribution: pd.Series
    factor_variance_share: pd.Series
    residual_covariance: pd.DataFrame
    specific_variance: float
    systematic_variance: float
    total_variance: float
    portfolio_volatility: float
    note: str


def estimate_factor_risk(
    asset_returns: pd.DataFrame,
    factor_returns: pd.DataFrame,
    weights: dict[str, float],
    *,
    annualization_periods: int = 1,
) -> FactorRiskReport:
    """Estimate OLS factor loadings and portfolio variance contributions.

    Inputs are simple returns at the same frequency. The intercept is
    estimated separately and excluded from variance attribution. Weights
    represent signed portfolio exposure units and need not sum to one.
    """
    if not isinstance(asset_returns, pd.DataFrame) or asset_returns.empty:
        raise ValueError("asset_returns must be a non-empty DataFrame")
    if not isinstance(factor_returns, pd.DataFrame) or factor_returns.empty:
        raise ValueError("factor_returns must be a non-empty DataFrame")
    if not asset_returns.columns.is_unique or not factor_returns.columns.is_unique:
        raise ValueError("asset and factor column names must be unique")
    if not asset_returns.index.is_unique or not factor_returns.index.is_unique:
        raise ValueError("asset and factor return indexes must be unique; duplicate timestamps are ambiguous")
    if len(factor_returns.columns) == 0:
        raise ValueError("at least one factor is required")
    if set(weights) != set(asset_returns.columns):
        raise ValueError("weights must contain exactly one value for every asset")
    if not isinstance(annualization_periods, int) or annualization_periods <= 0:
        raise ValueError("annualization_periods must be a positive integer")

    aligned_assets, aligned_factors = asset_returns.align(
        factor_returns, join="inner", axis=0
    )
    if len(aligned_assets) < max(30, 5 * (len(aligned_factors.columns) + 1)):
        raise ValueError("insufficient aligned observations for factor estimation")

    y = aligned_assets.to_numpy(dtype=float)
    x_factors = aligned_factors.to_numpy(dtype=float)
    w = np.asarray([weights[name] for name in aligned_assets.columns], dtype=float)
    if not np.isfinite(y).all() or not np.isfinite(x_factors).all():
        raise ValueError("aligned returns contain missing or non-finite values")
    if not np.isfinite(w).all() or not np.any(w != 0.0):
        raise ValueError("weights must be finite and at least one must be non-zero")
    if np.any(y <= -1.0) or np.any(x_factors <= -1.0):
        raise ValueError("simple returns must be greater than -100%")

    design = np.column_stack((np.ones(len(x_factors)), x_factors))
    if np.linalg.matrix_rank(design) != design.shape[1]:
        raise ValueError("factor design is rank deficient; remove duplicate or collinear factors")
    condition_number = float(np.linalg.cond(design))
    if not np.isfinite(condition_number) or condition_number > 1e10:
        raise ValueError(
            "factor design is ill-conditioned; rescale inputs or remove near-collinear factors"
        )

    coefficients, _, _, _ = np.linalg.lstsq(design, y, rcond=None)
    betas = coefficients[1:, :].T
    residuals = y - design @ coefficients
    if len(residuals) <= design.shape[1]:
        raise ValueError("insufficient residual degrees of freedom")

    factor_cov = np.cov(x_factors, rowvar=False, ddof=1)
    factor_cov = np.atleast_2d(factor_cov)
    if not np.isfinite(factor_cov).all():
        raise ValueError("factor covariance is non-finite")
    factor_cov = (factor_cov + factor_cov.T) * 0.5
    eigenvalues = np.linalg.eigvalsh(factor_cov)
    if eigenvalues.min() < -1e-10:
        raise ValueError("factor covariance is not positive semidefinite")

    residual_cov = np.atleast_2d(
        np.cov(residuals, rowvar=False, ddof=design.shape[1])
    )
    if residual_cov.shape != (y.shape[1], y.shape[1]) or not np.isfinite(residual_cov).all():
        raise ValueError("residual covariance is invalid")
    residual_cov = (residual_cov + residual_cov.T) * 0.5
    residual_eigenvalues = np.linalg.eigvalsh(residual_cov)
    if residual_eigenvalues.min() < -1e-10:
        raise ValueError("residual covariance is not positive semidefinite")

    portfolio_beta = w @ betas
    factor_variance = float(portfolio_beta @ factor_cov @ portfolio_beta)
    specific_variance = float(w @ residual_cov @ w)
    if factor_variance < -1e-10 or specific_variance < -1e-10:
        raise ValueError("estimated variance is materially negative")
    factor_variance = max(0.0, factor_variance)
    specific_variance = max(0.0, specific_variance)
    total_variance = factor_variance + specific_variance

    factor_component = portfolio_beta * (factor_cov @ portfolio_beta)
    factor_share = (
        factor_component / factor_variance
        if factor_variance > 0.0
        else np.zeros_like(factor_component)
    )
    scale = float(annualization_periods)
    factor_cov *= scale
    factor_component *= scale
    residual_cov *= scale
    specific_variance *= scale
    factor_variance *= scale
    total_variance *= scale

    factor_names = list(aligned_factors.columns)
    asset_names = list(aligned_assets.columns)
    return FactorRiskReport(
        valid=True,
        observations=len(aligned_assets),
        asset_betas=pd.DataFrame(betas, index=asset_names, columns=factor_names),
        factor_covariance=pd.DataFrame(factor_cov, index=factor_names, columns=factor_names),
        portfolio_factor_exposure=pd.Series(portfolio_beta, index=factor_names),
        factor_variance_contribution=pd.Series(factor_component, index=factor_names),
        factor_variance_share=pd.Series(factor_share, index=factor_names),
        residual_covariance=pd.DataFrame(
            residual_cov, index=asset_names, columns=asset_names
        ),
        specific_variance=specific_variance,
        systematic_variance=factor_variance,
        total_variance=total_variance,
        portfolio_volatility=float(np.sqrt(total_variance)),
        note=(
            "OLS factor attribution, not a forecast. Specific variance uses the "
            "full estimated cross-asset residual covariance. Factor contributions may be "
            "negative when exposures hedge one another. Annualization scales "
            "variance linearly and assumes stable per-period covariance."
        ),
    )
