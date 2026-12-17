import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HEADER = ROOT / "MQL5/Include/AutopsyX/HawkesEventIntensity.mqh"
EA = ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"


def intensity(times, mu, alpha, beta, t):
    """Exponential univariate Hawkes conditional intensity."""
    return mu + sum(alpha * math.exp(-beta * (t - ti))
                    for ti in times if ti < t)


def log_likelihood(events, mu, alpha, beta, horizon):
    """Exact exponential-Hawkes log likelihood on [0, horizon]."""
    if mu <= 0 or alpha < 0 or beta <= 0 or alpha >= beta:
        raise ValueError("Parameters must define a stationary Hawkes process")
    if horizon <= 0 or any(t < 0 or t > horizon for t in events):
        raise ValueError("Invalid observation window")
    if any(events[i] <= events[i - 1] for i in range(1, len(events))):
        raise ValueError("Event times must be strictly increasing")
    event_term = sum(math.log(intensity(events[:i], mu, alpha, beta, t))
                     for i, t in enumerate(events))
    compensator = mu * horizon
    compensator += (alpha / beta) * sum(
        1.0 - math.exp(-beta * (horizon - ti)) for ti in events
    )
    return event_term - compensator


def test_hawkes_header_has_online_sample_and_stale_contract():
    source = HEADER.read_text()
    assert "class CHawkesEventIntensityEngine" in source
    assert "bool UpdateSample(" in source
    assert "bool Evaluate(" in source
    assert "AX_HAWKES_STALE" in source
    assert "m_snapshot.status=AX_HAWKES_INVALID" in source
    assert "MathIsValidNumber" in source


def test_hawkes_is_observationally_wired_to_accepted_chart_ticks():
    source = EA.read_text()
    assert '#include <AutopsyX/HawkesEventIntensity.mqh>' in source
    assert "CHawkesEventIntensityEngine g_hawkesEventIntensity;" in source
    assert "g_hawkesEventIntensity.Update(g_md);" in source
    assert "g_hawkesEventIntensity.Snapshot(g_hawkesSnapshot);" in source
    update = source.index("g_hawkesEventIntensity.Update(g_md);")
    tick_accept = source.index("if(!g_md.OnTickUpdate()) return;")
    assert update > tick_accept
    # No Hawkes output is allowed to be a direct order/execution authority.
    for forbidden in ("OrderSend(", "OrderSendAsync(", "PositionClose("):
        assert forbidden not in source[source.index("g_hawkesEventIntensity.Update(g_md);")-300:
                                       source.index("g_hawkesEventIntensity.Snapshot(g_hawkesSnapshot);")+200]


def test_conditional_intensity_decays_and_is_excited_by_events():
    mu, alpha, beta = 0.8, 0.6, 1.0
    before = intensity([1.0], mu, alpha, beta, 2.0)
    later = intensity([1.0], mu, alpha, beta, 3.0)
    assert before > later > mu
    assert math.isclose(intensity([], mu, alpha, beta, 2.0), mu)


def test_log_likelihood_matches_single_event_closed_form():
    mu, alpha, beta, horizon = 0.8, 0.6, 1.0, 2.0
    event = 0.5
    expected = math.log(mu) - mu * horizon - (alpha / beta) * (
        1.0 - math.exp(-beta * (horizon - event))
    )
    assert math.isclose(log_likelihood([event], mu, alpha, beta, horizon),
                        expected, rel_tol=1e-12, abs_tol=1e-12)


def test_likelihood_rejects_nonstationary_or_unordered_samples():
    for params in ((0.8, 1.0, 1.0), (0.8, -0.1, 1.0), (0.0, 0.1, 1.0)):
        try:
            log_likelihood([0.2], *params, 1.0)
        except ValueError:
            pass
        else:
            raise AssertionError("Invalid parameters were accepted")
    try:
        log_likelihood([0.7, 0.2], 0.8, 0.2, 1.0, 1.0)
    except ValueError:
        pass
    else:
        raise AssertionError("Unordered events were accepted")
