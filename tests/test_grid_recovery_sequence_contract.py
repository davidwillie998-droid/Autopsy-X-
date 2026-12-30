"""Source contracts for adaptive, sequence-based grid/recovery risk evaluation."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
MODEL = (ROOT / "MQL5/Include/AutopsyX/CampaignSequenceRiskModel.mqh").read_text(encoding="utf-8")
GRID = (ROOT / "MQL5/Include/AutopsyX/GridMartingaleIntelligence.mqh").read_text(encoding="utf-8")


class GridRecoverySequenceTests(unittest.TestCase):
    def test_sequence_has_no_arbitrary_position_or_depth_ceiling(self):
        self.assertNotIn("maximumApprovedDepth", MODEL)
        self.assertIn("ArraySize(levels)<=0", MODEL)
        self.assertNotIn("ArraySize(levels)>", MODEL)

    def test_every_level_is_validated_and_aggregated(self):
        self.assertIn("for(int i=0;i<ArraySize(levels);i++)", MODEL)
        self.assertIn("level.levelIndex!=i", MODEL)
        self.assertIn("cumulativeVolume+=level.volume", MODEL)
        self.assertIn("adverseLoss+=level.adverseLossMoney", MODEL)
        self.assertIn("executionCost+=level.executionCostMoney", MODEL)

    def test_unknown_models_fail_closed(self):
        for field in ("marketSnapshotKnown", "contractMetadataKnown",
                      "adverseLossModelKnown", "executionCostModelKnown",
                      "stressedMarginModelKnown", "exposureModelKnown"):
            self.assertIn(field, MODEL)
        self.assertIn("CAMPAIGN_SEQUENCE_INPUT_UNKNOWN", MODEL)

    def test_money_margin_and_exposure_remain_authoritative(self):
        self.assertIn("totalLoss>riskCeiling", MODEL)
        self.assertIn("peakExposure>exposureCeiling", MODEL)
        self.assertIn("peakMargin>usableMargin", MODEL)

    def test_recovery_requires_durable_reservation_and_antiblow_approval(self):
        self.assertIn("if(!reservationPersisted)", GRID)
        self.assertIn("if(!antiBlowAuthorityReady)", GRID)
        self.assertIn("RECOVERY_SEQUENCE_NOT_RESERVED", GRID)
        self.assertIn("RECOVERY_ANTIBLOW_VETO_OR_NOT_APPROVED", GRID)

    def test_recovery_volume_must_fit_all_dynamic_and_broker_ceilings(self):
        self.assertIn("input.survivalVolumeCeiling", GRID)
        self.assertIn("input.campaignRemainingVolume", GRID)
        self.assertIn("input.portfolioRemainingVolume", GRID)
        self.assertIn("input.brokerVolumeMaximum", GRID)
        self.assertIn("normalizedVolume>limitingVolume", GRID)


if __name__ == "__main__":
    unittest.main(verbosity=2)
