"""Dependence-aware validation helpers for conditional return research."""
from __future__ import annotations

import math

import numpy as np


def effective_sample_size(values: np.ndarray, max_lag: int | None = None) -> float:
    """Estimate effective n with a positive-sequence autocorrelation cutoff."""
    x = np.asarray(values, dtype=float)
    if x.ndim != 1 or not np.isfinite(x).all():
        raise ValueError("values must be a finite one-dimensional array")
    n = len(x)
    if n < 2:
        return float(n)
    centered = x - x.mean()
    variance = float(np.dot(centered, centered) / n)
    if variance <= 0.0:
        return float(n)
    limit = min(n // 2, 50) if max_lag is None else min(int(max_lag), n - 1)
    if limit < 1:
        return float(n)
    total = 0.0
    for lag in range(1, limit + 1):
        rho = float(np.dot(centered[:-lag], centered[lag:]) /
                    ((n - lag) * variance))
        if rho <= 0.0:
            break
        total += rho
    return float(max(1.0, min(float(n), n / (1.0 + 2.0 * total))))


def moving_block_bootstrap_mean_ci(
    values: np.ndarray,
    block_length: int,
    repetitions: int = 2000,
    confidence: float = 0.95,
    seed: int = 1729,
) -> dict:
    """Percentile CI for the mean using non-circular moving blocks."""
    x = np.asarray(values, dtype=float)
    if x.ndim != 1 or not np.isfinite(x).all():
        raise ValueError("values must be a finite one-dimensional array")
    n = len(x)
    if n < 2 or not 1 <= block_length <= n:
        raise ValueError("block_length must be between 1 and sample length")
    if repetitions < 200:
        raise ValueError("repetitions must be at least 200")
    if not 0.0 < confidence < 1.0:
        raise ValueError("confidence must be between zero and one")
    rng = np.random.default_rng(seed)
    blocks_needed = math.ceil(n / block_length)
    starts = np.arange(n - block_length + 1)
    means = np.empty(repetitions, dtype=float)
    offsets = np.arange(block_length)
    for i in range(repetitions):
        chosen = rng.choice(starts, size=blocks_needed, replace=True)
        sample = np.concatenate([x[start + offsets] for start in chosen])[:n]
        means[i] = sample.mean()
    tail = (1.0 - confidence) / 2.0
    return {
        "mean": float(x.mean()),
        "lower": float(np.quantile(means, tail)),
        "upper": float(np.quantile(means, 1.0 - tail)),
        "block_length": int(block_length),
        "bootstrap_repetitions": int(repetitions),
        "confidence": float(confidence),
    }


def holm_adjust(p_values: list[float]) -> list[float]:
    """Holm family-wise adjusted p-values, returned in original order."""
    p = np.asarray(p_values, dtype=float)
    if p.ndim != 1 or not np.isfinite(p).all() or ((p < 0) | (p > 1)).any():
        raise ValueError("p_values must be finite values between zero and one")
    m = len(p)
    order = np.argsort(p, kind="stable")
    adjusted = np.empty(m, dtype=float)
    running = 0.0
    for rank, index in enumerate(order):
        running = max(running, min(1.0, (m - rank) * p[index]))
        adjusted[index] = running
    return adjusted.tolist()


def block_bootstrap_one_sided_pvalue(
    values: np.ndarray,
    block_length: int,
    repetitions: int = 2000,
    seed: int = 1729,
) -> float:
    """Approximate one-sided null p-value for positive mean via centered blocks."""
    x = np.asarray(values, dtype=float)
    if x.ndim != 1 or not np.isfinite(x).all():
        raise ValueError("values must be a finite one-dimensional array")
    n = len(x)
    if n < 2 or not 1 <= block_length <= n:
        raise ValueError("invalid block length or sample size")
    if repetitions < 200:
        raise ValueError("repetitions must be at least 200")
    centered = x - x.mean()
    rng = np.random.default_rng(seed)
    starts = np.arange(n - block_length + 1)
    offsets = np.arange(block_length)
    count = 0
    blocks_needed = math.ceil(n / block_length)
    observed = float(x.mean())
    for _ in range(repetitions):
        chosen = rng.choice(starts, size=blocks_needed, replace=True)
        sample = np.concatenate([centered[start + offsets] for start in chosen])[:n]
        count += int(sample.mean() >= observed)
    return float((count + 1) / (repetitions + 1))



def block_bootstrap_mean_ci(
    values: np.ndarray,
    block_length: int,
    repetitions: int = 2000,
    confidence: float = 0.95,
    seed: int = 1729,
) -> dict:
    """Compatibility name used by conditional cohort research and tests."""
    return moving_block_bootstrap_mean_ci(
        values,
        block_length,
        repetitions=repetitions,
        confidence=confidence,
        seed=seed,
    )
