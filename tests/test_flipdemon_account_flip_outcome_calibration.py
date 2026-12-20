"""Account-flip outcome calibration must use completed, durable account episodes."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
TRACKER = (ROOT / "MQL5/Include/AutopsyX/AccountFlipOutcomeTracker.mqh").read_text(encoding="utf-8")
ENGINE = (ROOT / "MQL5/Include/AutopsyX/AccountFlipEngine.mqh").read_text(encoding="utf-8")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


class AccountFlipOutcomeCalibrationTests(unittest.TestCase):
    def test_episode_and_outcome_records_are_checksummed_and_sequenced(self):
        self.assertIn('AXFO|1|EP|', TRACKER)
        self.assertIn('AXFO|1|OUT|', TRACKER)
        self.assertIn('HashText(payload)', TRACKER)
        self.assertIn('sequence!=previous+1', TRACKER)
        self.assertIn('!m_active || f[4]!=m_activeId', TRACKER)

    def test_episode_records_realized_balance_and_fixed_target_window(self):
        self.assertIn('AccountInfoDouble(ACCOUNT_BALANCE)', TRACKER)
        self.assertIn('m_activeMaxDays', TRACKER)
        self.assertIn('(now-m_activeStart)>=(long)m_activeMaxDays*86400', TRACKER)
        self.assertIn('m_activeMinDays', TRACKER)

    def test_expiry_records_outcome_without_closing_positions(self):
        self.assertIn('Finish(false,now,balance)', TRACKER)
        self.assertNotIn('PositionClose', TRACKER)
        self.assertNotIn('OrderSend', TRACKER)

    def test_probability_is_unavailable_until_thirty_matching_real_outcomes(self):
        self.assertIn('if(samples<30) return(false);', TRACKER)
        self.assertIn('rate=(double)wins/(double)samples;', TRACKER)
        self.assertIn('targetMultipleBucket', TRACKER)
        self.assertIn('qualityBand', TRACKER)
        self.assertIn('horizonDays==horizonDays', TRACKER)
        self.assertIn('m_targetWindowMaxDays,', ENGINE)

    def test_active_episode_survives_restart_and_is_not_restarted_by_new_signal(self):
        self.assertIn('m_outcomes.HasActiveEpisode()', ENGINE)
        self.assertIn('candidateTarget=m_outcomes.ActiveTarget();', ENGINE)
        self.assertIn('m_outcomes.ActiveQuality()', ENGINE)
        self.assertIn('if(m_active) return(true);', TRACKER)

    def test_tracker_is_initialized_observed_and_deinitialized_by_account_engine(self):
        self.assertIn('m_outcomes.Init(magic)', ENGINE)
        self.assertIn('m_outcomes.Observe()', ENGINE)
        self.assertIn('m_outcomes.Deinit()', ENGINE)

    def test_target_completion_uses_realized_balance_not_unrealized_peak(self):
        self.assertIn('m_targetReached=(AccountInfoDouble(ACCOUNT_BALANCE)>=m_targetEquity);', ENGINE)
        self.assertIn('if(balance>=m_activeTarget)', TRACKER)

    def test_empirical_rate_is_reported_as_historical_not_forecast(self):
        self.assertIn('EmpiricalTargetRate', ENGINE)
        self.assertIn('Historical cohort frequency only, not a forecast.', EA)
        self.assertIn('probability unavailable', EA)


if __name__ == "__main__":
    unittest.main(verbosity=2)
