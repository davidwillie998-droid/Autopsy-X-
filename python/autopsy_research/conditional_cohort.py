"""Training-only conditional cohort selection with untouched chronological test.

This is a research evaluator, not an execution signal. It selects one
single-feature threshold from training observations and reports the
preselected cohort's outcomes on later sessions. It deliberately exposes
sample counts and makes no significance or profitability claim.
"""
from __future__ import annotations

import numpy as np
import pandas as pd

from .conditional_overnight import validate_conditional_sessions
from .statistical_validation import (
    block_bootstrap_mean_ci, block_bootstrap_one_sided_pvalue,
    effective_sample_size, holm_adjust,
)


def fit_single_feature_cohort(
    sessions: pd.DataFrame,
    feature_columns: list[str],
    train_fraction: float = 0.7,
    min_train_observations: int = 30,
    quantiles: tuple[float, ...] = (0.2, 0.3, 0.4, 0.6, 0.7, 0.8),
    bootstrap_repetitions: int = 500,
    minimum_effective_holdout: float = 20.0,
) -> dict:
    """Choose one feature/direction/cutoff using training data only.

    Selection maximizes training mean net return subject to minimum cohort
    count. Ties prefer the larger cohort. The returned rule is fixed before
    any holdout rows are scored.
    """
    if not 0.0 < train_fraction < 1.0:
        raise ValueError("train_fraction must be in (0, 1)")
    if min_train_observations < 2:
        raise ValueError("min_train_observations must be at least 2")
    if not quantiles or any(not 0.0 < q < 1.0 for q in quantiles):
        raise ValueError("quantiles must be strictly between zero and one")
    if bootstrap_repetitions < 200:
        raise ValueError("bootstrap_repetitions must be at least 200")
    if minimum_effective_holdout < 1:
        raise ValueError("minimum_effective_holdout must be positive")

    frame = validate_conditional_sessions(sessions, feature_columns)
    split = int(len(frame) * train_fraction)
    if split < min_train_observations or split >= len(frame):
        raise ValueError("insufficient rows for training and holdout")
    train = frame.iloc[:split].copy()
    holdout = frame.iloc[split:].copy()

    candidates = []
    for feature in feature_columns:
        values = train[feature]
        for q in quantiles:
            cutoff = float(values.quantile(q))
            for direction in ("above", "below"):
                mask = values >= cutoff if direction == "above" else values <= cutoff
                cohort = train.loc[mask, "net_return"]
                if len(cohort) < min_train_observations:
                    continue
                candidates.append({
                    "feature": feature,
                    "direction": direction,
                    "threshold": cutoff,
                    "train_count": int(len(cohort)),
                    "train_mean_net_return": float(cohort.mean()),
                    "train_median_net_return": float(cohort.median()),
                    "train_returns": cohort.to_numpy(dtype=float),
                })
    if not candidates:
        raise ValueError("no candidate cohort meets the training sample requirement")

    # Correct the full candidate family, not just the winning rule.
    p_values = []
    for index, candidate in enumerate(candidates):
        returns = candidate.pop("train_returns")
        block_length = max(1, min(5, len(returns) // 5))
        p_values.append(block_bootstrap_one_sided_pvalue(
            returns, block_length, repetitions=bootstrap_repetitions,
            seed=1729 + index,
        ))
    adjusted = holm_adjust(p_values)
    for candidate, raw_p, adjusted_p in zip(candidates, p_values, adjusted):
        candidate["train_bootstrap_p_value"] = raw_p
        candidate["train_holm_adjusted_p_value"] = adjusted_p
        candidate["train_familywise_significant"] = adjusted_p <= 0.05

    # Selection remains based on training mean, never on holdout outcomes.
    selected = sorted(
        candidates,
        key=lambda item: (-item["train_mean_net_return"],
                          -item["train_count"], item["feature"],
                          item["direction"], item["threshold"]),
    )[0]
    feature = selected["feature"]
    if selected["direction"] == "above":
        mask = holdout[feature] >= selected["threshold"]
    else:
        mask = holdout[feature] <= selected["threshold"]
    scored = holdout.loc[mask, "net_return"]
    selected["holdout_count"] = int(len(scored))
    selected["holdout_mean_net_return"] = (
        float(scored.mean()) if len(scored) else float("nan")
    )
    selected["holdout_median_net_return"] = (
        float(scored.median()) if len(scored) else float("nan")
    )
    selected["holdout_win_rate"] = (
        float((scored > 0).mean()) if len(scored) else float("nan")
    )
    selected["holdout_effective_sample_size"] = (
        effective_sample_size(scored.to_numpy(dtype=float)) if len(scored) else 0.0
    )
    selected["holdout_minimum_effective_sample_met"] = (
        selected["holdout_effective_sample_size"] >= minimum_effective_holdout
    )
    if len(scored) >= 2:
        block_length = max(1, min(5, len(scored) // 5))
        selected["holdout_mean_bootstrap_ci"] = block_bootstrap_mean_ci(
            scored.to_numpy(dtype=float), block_length,
            repetitions=bootstrap_repetitions, seed=2718,
        )
    else:
        selected["holdout_mean_bootstrap_ci"] = None
    selected["candidate_count"] = int(len(candidates))
    selected["train_sessions"] = int(len(train))
    selected["holdout_sessions"] = int(len(holdout))
    selected["selection_scope"] = "training_only_single_feature"
    return selected


def walk_forward_cohort_evaluation(
    sessions: pd.DataFrame,
    feature_columns: list[str],
    initial_train_sessions: int,
    test_sessions: int,
    min_train_observations: int = 30,
    bootstrap_repetitions: int = 500,
) -> list[dict]:
    """Run expanding-window fits followed by strictly later, non-overlapping tests.

    Each completed test segment becomes historical training data for the next
    fold. No fold uses observations from its own future test segment.
    """
    frame = validate_conditional_sessions(sessions, feature_columns)
    if initial_train_sessions < min_train_observations:
        raise ValueError("initial_train_sessions is below min_train_observations")
    if test_sessions < 1:
        raise ValueError("test_sessions must be positive")
    if initial_train_sessions >= len(frame):
        raise ValueError("no sessions remain for walk-forward testing")

    results = []
    train_end = initial_train_sessions
    fold = 0
    while train_end < len(frame):
        test_end = min(train_end + test_sessions, len(frame))
        window = frame.iloc[:test_end].copy()
        train_fraction = train_end / test_end
        result = fit_single_feature_cohort(
            window,
            feature_columns,
            train_fraction=train_fraction,
            min_train_observations=min_train_observations,
            bootstrap_repetitions=bootstrap_repetitions,
        )
        result["fold"] = fold
        result["train_end_utc"] = frame.iloc[train_end - 1]["entry_timestamp_utc"].isoformat()
        result["test_start_utc"] = frame.iloc[train_end]["entry_timestamp_utc"].isoformat()
        result["test_end_utc"] = frame.iloc[test_end - 1]["entry_timestamp_utc"].isoformat()
        results.append(result)
        fold += 1
        train_end = test_end
    return results



def evaluate_conditional_overnight(
    sessions: pd.DataFrame,
    feature_columns: list[str],
    train_fraction: float = 0.7,
    min_train_observations: int = 30,
    bootstrap_repetitions: int = 500,
    minimum_effective_holdout: float = 20.0,
) -> dict:
    """Evaluate one training-selected long-only cohort against its holdout baseline.

    This is a research classification only. It never emits an order or a
    production-ready BUY signal. A candidate requires a family-wise
    significant training rule, a positive holdout confidence bound, adequate
    effective holdout size, and a holdout mean above the unconditional
    holdout mean. Otherwise the result remains WATCH / NO_VERIFIED_EDGE.
    """
    frame = validate_conditional_sessions(sessions, feature_columns)
    result = fit_single_feature_cohort(
        frame,
        feature_columns,
        train_fraction=train_fraction,
        min_train_observations=min_train_observations,
        bootstrap_repetitions=bootstrap_repetitions,
        minimum_effective_holdout=minimum_effective_holdout,
    )

    split = int(len(frame) * train_fraction)
    holdout = frame.iloc[split:].copy()
    baseline_mean = float(holdout["net_return"].mean())
    selected_mean = result["holdout_mean_net_return"]
    lift = (
        float(selected_mean - baseline_mean)
        if np.isfinite(selected_mean) else float("nan")
    )
    ci = result["holdout_mean_bootstrap_ci"]
    holdout_ci_lower = ci["lower"] if ci is not None else float("nan")

    qualifies = (
        result["train_familywise_significant"]
        and result["holdout_minimum_effective_sample_met"]
        and np.isfinite(selected_mean)
        and np.isfinite(holdout_ci_lower)
        and holdout_ci_lower > 0.0
        and np.isfinite(lift)
        and lift > 0.0
    )
    result.update({
        "unconditional_holdout_mean_net_return": baseline_mean,
        "conditional_holdout_lift": lift,
        "research_status": "RESEARCH_CANDIDATE" if qualifies else "WATCH",
        "execution_authorized": False,
        "signal_direction": "LONG_ONLY",
        "decision_scope": "offline_research_not_live_execution",
    })
    return result
