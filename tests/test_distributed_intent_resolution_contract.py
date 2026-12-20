"""Source contracts for restart-safe distributed reservation reconciliation.

These checks guard the evidence chain used before a reservation is settled.
They do not replace native MT5 crash, hedging, netting, or broker-history tests.
"""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]


class DistributedIntentResolutionContract(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ea = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
        cls.coordinator = (ROOT / "MQL5/Include/AutopsyX/DistributedRiskCoordinator.mqh").read_text(encoding="utf-8")
        start = cls.ea.index("bool AxResolveDistributedPendingIntent(")
        end = cls.ea.index("void OnTimer(", start)
        cls.resolver = cls.ea[start:end]

    def test_reservation_must_match_exact_durable_intent(self):
        self.assertIn("PendingIntentId()", self.resolver)
        self.assertIn("PendingReservationId()", self.resolver)
        self.assertIn("FindByIntentIdAny(intentId,intent)", self.resolver)
        self.assertIn("intent.reservationId!=reservationId", self.resolver)

    def test_broker_order_identity_is_fully_bound(self):
        self.assertIn("FindByBrokerComment(", self.resolver)
        self.assertIn("orderMagic!=(long)InpMagicNumber", self.resolver)
        self.assertIn("orderSymbol!=intent.symbol", self.resolver)
        self.assertIn("requestTicketMatches", self.resolver)
        self.assertIn("DISTRIBUTED_RISK_EXACT_ORDER_METADATA_MISMATCH", self.resolver)

    def test_only_terminal_historical_orders_can_settle(self):
        self.assertIn("HistoryOrderSelect(intent.orderTicket)", self.resolver)
        self.assertIn("ORDER_STATE_FILLED", self.resolver)
        self.assertIn("ORDER_STATE_CANCELED", self.resolver)
        self.assertIn("ORDER_STATE_REJECTED", self.resolver)
        self.assertIn("ORDER_STATE_EXPIRED", self.resolver)
        self.assertIn("OrderSelect(intent.orderTicket)", self.resolver)
        self.assertIn("DISTRIBUTED_RISK_EXACT_ORDER_STILL_ACTIVE_OR_NONTERMINAL", self.resolver)

    def test_every_opening_deal_must_match_order_symbol_magic_and_direction(self):
        self.assertIn("DEAL_ENTRY)!=DEAL_ENTRY_IN", self.resolver)
        self.assertIn("DEAL_MAGIC)!=(long)InpMagicNumber", self.resolver)
        self.assertIn("DEAL_SYMBOL)!=intent.symbol", self.resolver)
        self.assertIn("DEAL_TYPE)!=expectedDealType", self.resolver)
        self.assertIn("historyFillVolume+=dealVolume", self.resolver)
        self.assertIn("positionIdentifier!=dealPosition", self.resolver)

    def test_deal_journal_must_match_broker_history_before_settlement(self):
        self.assertIn("g_campaignDealFillJournal.Record(fill)", self.resolver)
        self.assertIn("g_campaignDealFillJournal.AggregateOrder(", self.resolver)
        self.assertIn("journalDealCount!=historyDealCount", self.resolver)
        self.assertIn("DISTRIBUTED_RISK_EXACT_ORDER_DEAL_LEDGER_MISMATCH", self.resolver)

    def test_rejection_and_zero_fill_are_distinct_exact_outcomes(self):
        self.assertIn("ResolveExactIntentRejection(", self.resolver)
        self.assertIn("zeroFillTerminal", self.resolver)
        self.assertIn("ResolveExactIntentOutcome(", self.resolver)

    def test_live_policy_does_not_treat_unknown_stress_as_zero_capacity(self):
        budget = (ROOT / "MQL5/Include/AutopsyX/AccountSurvivalBudget.mqh").read_text(encoding="utf-8")
        capacity = (ROOT / "MQL5/Include/AutopsyX/AdaptiveSurvivalCapacity.mqh").read_text(encoding="utf-8")
        self.assertIn("bool     stressedExecutionReserveKnown;", budget)
        self.assertIn("bool     concentrationReserveKnown;", budget)
        self.assertIn("!input.stressedExecutionReserveKnown", budget)
        self.assertIn("!input.concentrationReserveKnown", budget)
        self.assertIn("input.stressedExecutionReserveKnown=false", capacity)
        self.assertIn("input.concentrationReserveKnown=false", capacity)


    def test_live_capacity_wrapper_requires_complete_survival_policy(self):
        ea = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
        start = ea.index("bool AxAdaptiveSurvivalBudgetWithinCapacity(")
        end = ea.index("// Attach the current gross adaptive monetary allowance", start)
        wrapper = ea[start:end]
        self.assertIn("(InpExecutionMode==AX_EXEC_LIVE)));", wrapper)
        self.assertIn("CalculateKnownRemainingRiskMoney(", wrapper)


    def test_live_distributed_snapshot_uses_complete_remaining_allowance(self):
        ea = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
        start = ea.index("bool AxStampAdaptiveSurvivalBudget(")
        end = ea.index("// Resolve the opaque broker comment token", start)
        stamp = ea[start:end]
        self.assertIn("CalculateKnownRemainingRiskMoney(", stamp)
        self.assertIn("requireCompletePolicy,maximumAge", stamp)
        self.assertIn("if(requireCompletePolicy)", stamp)
        self.assertIn("snapshot.remainingRiskBudgetMoney=remainingNewRiskMoney;", stamp)
        self.assertNotIn("grossCapacityMoney-snapshot.existingRiskMoney", stamp.split("if(requireCompletePolicy)", 1)[1].split("return(true);", 1)[0])


    def test_concentration_producer_is_connected_to_survival_capture(self):
        capacity = (ROOT / "MQL5/Include/AutopsyX/AdaptiveSurvivalCapacity.mqh").read_text(encoding="utf-8")
        self.assertIn("CaptureMonetaryConcentrationStress(", capacity)
        self.assertIn("input.concentrationReserveMoney=worstConcentrationLossMoney;", capacity)
        self.assertIn("input.concentrationReserveKnown=true;", capacity)
        self.assertIn("input.concentrationReserveKnown=false;", capacity)
        self.assertIn("concentrationSamples>=concentrationMinimumSamples", capacity)
        self.assertIn("PARTIAL_SURVIVAL_INPUTS_CAPTURED_EXECUTION_STRESS_UNAVAILABLE", capacity)

    def test_flat_verified_account_has_zero_concentration_claim(self):
        capacity = (ROOT / "MQL5/Include/AutopsyX/AdaptiveSurvivalCapacity.mqh").read_text(encoding="utf-8")
        self.assertIn("bool flatBrokerExposure=(initialExposureRead", capacity)
        self.assertIn("exposure.positionCount==0 && exposure.pendingOrderCount==0", capacity)
        self.assertIn("input.reservedStopRiskKnown && input.reservedStopRiskMoney<=0.01", capacity)
        self.assertIn("concentrationMeasured=true;", capacity)
        self.assertIn("worstConcentrationLossMoney=0.0;", capacity)


    def test_survival_capture_uses_configured_correlation_scenario_policy(self):
        ea = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
        capacity = (ROOT / "MQL5/Include/AutopsyX/AdaptiveSurvivalCapacity.mqh").read_text(encoding="utf-8")
        self.assertIn("InpPortfolioCorrelationTimeframe,InpPortfolioCorrelationLookback,InpPortfolioCorrelationMinimumSamples", ea)
        self.assertIn("const ENUM_TIMEFRAMES concentrationTimeframe", capacity)
        self.assertIn("concentrationLookbackBars", capacity)
        self.assertIn("concentrationMinimumSamples", capacity)


    def test_final_volume_execution_stress_is_deducted_before_portfolio_approval(self):
        ea = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
        start = ea.index('failureReason="ACCOUNT_PORTFOLIO_EXECUTION_STRESS:"')
        end = ea.index('string directionText=(direction==AX_DIR_BUY)', start)
        entry = ea[start:end]
        self.assertIn("AxEstimateAccountPortfolioExecutionStress(", entry)
        self.assertIn("requireReservations,capacityAge,completeGross", entry)
        self.assertIn("InpPortfolioCorrelationMinimumSamples,true,", entry)
        self.assertIn("portfolioExecutionStressMoney,stressCurrency)", entry)
        self.assertIn("opportunityBudget=remainingCapacity*opportunityAllocation;", entry)
        self.assertLess(entry.index("portfolioExecutionStressMoney,stressCurrency)"),
                        entry.index("opportunityBudget=remainingCapacity*opportunityAllocation;"))

    def test_dispatch_remeasures_same_volume_before_reservation_and_stamps_it(self):
        ea = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
        start = ea.index("double reservationExecutionStressMoney=0.0;")
        end = ea.index("failureReason=\"DISTRIBUTED_RISK_RESERVATION_FAILED:", start)
        dispatch = ea[start:end]
        self.assertIn("symbol,reservationStressType,lots", dispatch)
        self.assertIn("AxStampAdaptiveSurvivalBudget(reservationSnapshot,reservationError,true,", dispatch)
        self.assertIn("reservationExecutionStressMoney,reservationStressCurrency", dispatch)
        self.assertIn("g_distributedRiskCoordinator.Reserve(", dispatch)

    def test_complete_survival_api_binds_execution_reserve_to_account_currency(self):
        capacity = (ROOT / "MQL5/Include/AutopsyX/AdaptiveSurvivalCapacity.mqh").read_text(encoding="utf-8")
        start = capacity.index("bool CalculateKnownRemainingRiskMoney(")
        end = capacity.index("  };", start)
        method = capacity[start:end]
        self.assertIn("executionReserveCurrency!=input.accountCurrency", method)
        self.assertIn("input.stressedExecutionReserveMoney=executionReserveMoney;", method)
        self.assertIn("input.stressedExecutionReserveKnown=true;", method)
        self.assertIn("input.stressedExecutionReserveKnown=false;", method)

    def test_execution_stress_is_not_falsely_marked_as_known(self):
        capacity = (ROOT / "MQL5/Include/AutopsyX/AdaptiveSurvivalCapacity.mqh").read_text(encoding="utf-8")
        self.assertIn("Execution stress stays unknown until exact final candidate volume is", capacity)
        self.assertIn("input.stressedExecutionReserveKnown=false", capacity)


    def test_execution_and_concentration_are_deducted_as_reserves_not_capacity_limits(self):
        budget = (ROOT / "MQL5/Include/AutopsyX/AccountSurvivalBudget.mqh").read_text(encoding="utf-8")
        self.assertIn("input.stressedExecutionReserveMoney+", budget)
        self.assertIn("input.concentrationReserveMoney;", budget)
        self.assertNotIn("input.stressedExecutionReserveMoney<capacity", budget)
        self.assertNotIn("input.concentrationReserveMoney<capacity", budget)


if __name__ == "__main__":
    unittest.main()
