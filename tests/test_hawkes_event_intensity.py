"""Reference and source-contract tests for the research-only Hawkes estimator."""
from pathlib import Path
import math
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"
ENGINE = ROOT / "MQL5/Include/AutopsyX/HawkesEventIntensity.mqh"
JOURNAL = ROOT / "MQL5/Include/AutopsyX/HawkesEventJournal.mqh"

def intensity(mu, alpha, beta, event_times, t):
    return mu + sum(alpha * math.exp(-beta * (t-ti))
                    for ti in event_times if ti < t)

def branching_ratio(alpha, beta):
    if beta <= 0 or alpha < 0:
        raise ValueError("invalid Hawkes parameters")
    return alpha / beta

def log_likelihood(mu, alpha, beta, event_times, horizon):
    if mu <= 0 or alpha < 0 or beta <= 0 or alpha >= beta:
        raise ValueError("stationary Hawkes parameters required")
    if horizon <= 0 or any(t < 0 or t > horizon for t in event_times):
        raise ValueError("event outside observation window")
    if any(b <= a for a, b in zip(event_times, event_times[1:])):
        raise ValueError("event times must be strictly increasing")
    event_term = sum(math.log(intensity(mu, alpha, beta, event_times, t))
                     for t in event_times)
    compensator = mu*horizon + (alpha/beta)*sum(
        1.0-math.exp(-beta*(horizon-t)) for t in event_times)
    return event_term-compensator

class HawkesReferenceTests(unittest.TestCase):
    def test_intensity_decays_after_single_event(self):
        near = intensity(0.5, 0.4, 2.0, [1.0], 1.000001)
        later = intensity(0.5, 0.4, 2.0, [1.0], 2.0)
        self.assertGreater(near, later)
        self.assertGreater(later, 0.5)

    def test_branching_ratio_and_stationarity_boundary(self):
        self.assertAlmostEqual(branching_ratio(0.6, 1.0), 0.6)
        with self.assertRaises(ValueError):
            log_likelihood(0.5, 1.0, 1.0, [0.2], 1.0)

    def test_likelihood_is_finite_for_valid_sample(self):
        self.assertTrue(math.isfinite(
            log_likelihood(0.5, 0.3, 1.0, [0.2, 0.7, 1.1], 2.0)))

    def test_likelihood_rejects_unsorted_events(self):
        with self.assertRaises(ValueError):
            log_likelihood(0.5, 0.3, 1.0, [0.7, 0.2], 1.0)

    def test_source_contract_and_research_only_wiring(self):
        engine = ENGINE.read_text(encoding="utf-8")
        journal = JOURNAL.read_text(encoding="utf-8")
        ea = EA.read_text(encoding="utf-8-sig")
        self.assertIn("class CHawkesEventIntensityEngine", engine)
        self.assertIn("class CHawkesEventJournal", journal)
        self.assertIn("g_hawkesEventIntensity.Update(g_md)", ea)
        self.assertIn("g_hawkesEventJournal.Record(g_hawkesSnapshot)", ea)
        self.assertIn("g_hawkesEventJournal.Deinit()", ea)
        self.assertIn("InpHawkesBeta", ea)
        for source in (engine, journal):
            for forbidden in ("OrderSend(", "OrderSendAsync(", "PositionOpen(",
                              "PositionClose(", "ClosePartial(", "CalculateLotSize"):
                self.assertNotIn(forbidden, source)

if __name__ == "__main__":
    unittest.main(verbosity=2)
