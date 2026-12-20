"""Source-contract tests for broker-confirmed hedging pyramid leg registration."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"
REGISTRAR = ROOT / "MQL5/Include/AutopsyX/HedgingPyramidLegRegistrar.mqh"


class HedgingPyramidLegRegistrarTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ea = EA.read_text(encoding="utf-8-sig")
        cls.source = REGISTRAR.read_text(encoding="utf-8-sig")

    def test_registrar_is_included_in_the_ea_dependency_graph(self):
        self.assertIn("#include <AutopsyX/HedgingPyramidLegRegistrar.mqh>", self.ea)

    def test_registrar_never_submits_or_modifies_broker_orders(self):
        self.assertIsNone(re.search(
            r"\b(?:OrderSend|PositionOpen|PositionClose|PositionModify|Buy|Sell)\s*\(",
            self.source,
        ))

    def test_exact_broker_ticket_and_protective_stop_are_verified_before_registration(self):
        identity = self.source.index("BROKER_TICKET_IDENTITY_NOT_CONFIRMED")
        stop_check = self.source.index("NEW_HEDGING_LEG_HAS_NO_VALID_PROTECTIVE_STOP")
        state_write = self.source.index("positionStates.Upsert(")
        self.assertLess(identity, state_write)
        self.assertLess(stop_check, state_write)
        self.assertIn("PositionSelectByTicket(ticket)", self.source)
        self.assertIn("POSITION_IDENTIFIER", self.source)
        self.assertIn("SYMBOL_TRADE_TICK_SIZE", self.source)

    def test_original_risk_anchor_is_preserved_separately_from_current_broker_stop(self):
        self.assertIn("double originalStop=stateFound?savedState.state.originalSlPrice:", self.source)
        self.assertIn("exitRecord.initialSlPrice=originalStop;", self.source)
        self.assertIn("exitRecord.emergencySlPrice=stop;", self.source)
        self.assertIn("exitRecord.virtualSlPrice=stop;", self.source)
        self.assertIn("ORIGINAL_RISK_STOP_CANNOT_BE_VERIFIED", self.source)

    def test_registration_requires_real_entry_deal_history(self):
        self.assertIn("HistorySelectByPosition((long)positionIdentifier)", self.source)
        self.assertIn("DEAL_ENTRY_IN", self.source)
        self.assertIn("DEAL_MAGIC", self.source)
        self.assertIn("BROKER_ENTRY_DEAL_HISTORY_NOT_RECONCILED", self.source)

    def test_all_three_durable_registries_are_written_and_verified(self):
        for call in ("positionStates.Upsert(", "virtualExits.Save(",
                     "campaigns.ReconcileLivePosition("):
            self.assertIn(call, self.source)
        self.assertIn("positionStates.FindByIdentifier(", self.source)
        self.assertIn("virtualExits.Find(", self.source)
        self.assertIn("campaigns.Find(", self.source)
        self.assertIn("POST_REGISTRATION_TICKET_BINDING_FAILED", self.source)

    def test_partial_registration_failure_is_reported_for_caller_quarantine(self):
        for reason in ("POSITION_STATE_DURABLE_REGISTRATION_FAILED",
                       "VIRTUAL_EXIT_DURABLE_REGISTRATION_FAILED",
                       "PYRAMID_CAMPAIGN_DEAL_HISTORY_RECONSTRUCTION_FAILED",
                       "POST_REGISTRATION_CAMPAIGN_AUDIT_FAILED"):
            self.assertIn(reason, self.source)
        self.assertIn("lifecycle.Evaluate(", self.source)
        self.assertIn("snapshot.valid", self.source)

    def test_existing_unresolved_exit_action_is_never_overwritten(self):
        self.assertIn("exitRecord.actionLocked", self.source)
        self.assertIn("EXISTING_VIRTUAL_EXIT_IDENTITY_OR_LIFECYCLE_CONFLICT", self.source)

    def test_new_leg_requires_a_real_unique_setup_identity(self):
        self.assertIn("NEW_HEDGING_LEG_REQUIRES_DISTINCT_SETUP_AND_PARENT_CAMPAIGN_IDS", self.source)
        self.assertIn('stateTemplate.setupId==""', self.source)
        self.assertIn('stateTemplate.setupId=="PYRAMID_CONTINUATION"', self.source)
        self.assertIn('stateTemplate.campaignId==""', self.source)
        self.assertIn("stateTemplate.setupId==stateTemplate.campaignId", self.source)
        self.assertIn("PARENT_CAMPAIGN_NOT_FOUND_AS_LIVE_SAME_DIRECTION_POSITION", self.source)
        self.assertNotIn('legState.setupId="PYRAMID_CONTINUATION"', self.source)

    def test_existing_leg_keeps_its_persisted_setup_identity_on_retry(self):
        self.assertIn("SAxPositionState legState=stateFound?savedState.state:stateTemplate;", self.source)
        self.assertIn("if(!stateFound)", self.source)

    def test_component_remains_observation_and_registration_only(self):
        self.assertIn("Call only after OpenMarket has confirmed", self.source)
        self.assertIn("No order submission", self.source)


if __name__ == "__main__":
    unittest.main(verbosity=2)
