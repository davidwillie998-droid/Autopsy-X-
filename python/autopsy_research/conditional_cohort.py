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


def fit_single_feature_cohort(
    sessions: pd.DataFrame,
    feature_columns: list[str],
    train_fraction: float = 0.7,
    min_train_observations: int = 30,
    quantiles: tuple[float, ...] = (0.2, 0.3, 0.4, 0.6, 0.7, 0.8),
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
                })
    if not candidates:
        raise ValueError("no candidate cohort meets the training sample requirement")

    # Deterministic tie-break: higher mean, then larger sample, then feature name.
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
    selected["train_sessions"] = int(len(train))
    selected["holdout_sessions"] = int(len(holdout))
    selected["selection_scope"] = "training_only_single_feature"
    return selected
