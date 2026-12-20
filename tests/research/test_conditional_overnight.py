from __future__ import annotations

import numpy as np
import pandas as pd
import pytest

from python.autopsy_research.conditional_cohort import (
    evaluate_conditional_overnight,
    fit_single_feature_cohort,
    walk_forward_cohort_evaluation,
)
from python.autopsy_research.conditional_overnight import (
    split_conditional_sessions,
    validate_conditional_sessions,
)


def make_sessions(count: int = 500, strong_edge: bool = True) -> pd.DataFrame:
    rng = np.random.default_rng(20261215)
    feature = rng.uniform(0.0, 1.0, count)
    if strong_edge:
        returns = np.where(feature >= 0.8, 0.025, -0.004)
        returns = returns + rng.normal(0.0, 0.001, count)
    else:
        returns = rng.normal(0.0, 0.004, count)
    timestamps = pd.date_range(
        "2022-01-01T00:00:00Z", periods=count, freq="D"
    )
    return pd.DataFrame({
        "session_id": [f"session-{i}" for i in range(count)],
        "entry_timestamp_utc": timestamps,
        "feature_available_at_utc": timestamps - pd.Timedelta(minutes=1),
        "net_return": returns,
        "closing_imbalance": feature,
    })


def test_rejects_features_observed_after_entry() -> None:
    sessions = make_sessions(80)
    sessions.loc[10, "feature_available_at_utc"] = (
        sessions.loc[10, "entry_timestamp_utc"] + pd.Timedelta(seconds=1)
    )
    with pytest.raises(ValueError, match="after entry"):
        validate_conditional_sessions(sessions, ["closing_imbalance"])


def test_rejects_duplicate_session_ids() -> None:
    sessions = make_sessions(80)
    sessions.loc[1, "session_id"] = sessions.loc[0, "session_id"]
    with pytest.raises(ValueError, match="unique"):
        validate_conditional_sessions(sessions, ["closing_imbalance"])


def test_rejects_naive_timestamps() -> None:
    sessions = make_sessions(80)
    sessions["entry_timestamp_utc"] = (
        sessions["entry_timestamp_utc"].dt.tz_localize(None)
    )
    with pytest.raises(ValueError, match="timezone-aware"):
        validate_conditional_sessions(sessions, ["closing_imbalance"])


def test_chronological_split_never_shuffles() -> None:
    sessions = make_sessions(100).sample(frac=1.0, random_state=7)
    train, holdout = split_conditional_sessions(
        sessions, ["closing_imbalance"], train_fraction=0.7
    )
    assert train["entry_timestamp_utc"].max() < holdout["entry_timestamp_utc"].min()
    assert len(train) == 70
    assert len(holdout) == 30


def test_training_rule_is_scored_on_later_holdout_only() -> None:
    result = fit_single_feature_cohort(
        make_sessions(), ["closing_imbalance"],
        min_train_observations=30, bootstrap_repetitions=200,
        minimum_effective_holdout=10,
    )
    assert result["train_sessions"] == 350
    assert result["holdout_sessions"] == 150
    assert result["selection_scope"] == "training_only_single_feature"
    assert result["holdout_count"] > 0
    assert result["candidate_count"] > 0


def test_evaluator_reports_long_only_research_candidate_not_execution() -> None:
    result = evaluate_conditional_overnight(
        make_sessions(), ["closing_imbalance"],
        min_train_observations=30, bootstrap_repetitions=500,
        minimum_effective_holdout=10,
    )
    assert result["signal_direction"] == "LONG_ONLY"
    assert result["execution_authorized"] is False
    assert result["decision_scope"] == "offline_research_not_live_execution"
    assert result["conditional_holdout_lift"] > 0
    assert result["research_status"] in {"RESEARCH_CANDIDATE", "WATCH"}


def test_no_edge_data_never_authorizes_execution() -> None:
    result = evaluate_conditional_overnight(
        make_sessions(strong_edge=False), ["closing_imbalance"],
        min_train_observations=30, bootstrap_repetitions=200,
        minimum_effective_holdout=10,
    )
    assert result["execution_authorized"] is False
    assert result["research_status"] == "WATCH"


def test_walk_forward_folds_are_strictly_chronological() -> None:
    sessions = make_sessions(420)
    folds = walk_forward_cohort_evaluation(
        sessions, ["closing_imbalance"],
        initial_train_sessions=210, test_sessions=70,
        min_train_observations=30, bootstrap_repetitions=200,
    )
    assert len(folds) == 3
    for left, right in zip(folds, folds[1:]):
        assert left["test_end_utc"] < right["test_start_utc"]
    assert all(fold["selection_scope"] == "training_only_single_feature"
               for fold in folds)


def test_rejects_non_finite_feature_values() -> None:
    sessions = make_sessions(80)
    sessions.loc[4, "closing_imbalance"] = np.inf
    with pytest.raises(ValueError, match="finite numeric"):
        validate_conditional_sessions(sessions, ["closing_imbalance"])
