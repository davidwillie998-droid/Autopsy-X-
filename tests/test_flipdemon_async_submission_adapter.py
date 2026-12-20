"""Contracts for the gated asynchronous market-order submission adapter."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EXECUTION = (ROOT / "MQL5/Include/AutopsyX/ExecutionEngine.mqh").read_text(encoding="utf-8")
ROUTER = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolExecutionRouter.mqh").read_text(encoding="utf-8")
INTENTS = (ROOT / "MQL5/Include/AutopsyX/CampaignIntentJournal.mqh").read_text(encoding="utf-8")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


class AsyncSubmissionAdapterTests(unittest.TestCase):
    def test_adapter_uses_native_async_order_submission(self):
        self.assertIn("OrderSendAsync(request,result)", EXECUTION)
        self.assertIn("request.action=TRADE_ACTION_DEAL", EXECUTION)
        self.assertIn("request.type_filling=filling", EXECUTION)
        self.assertIn("request.deviation=(ulong)m_deviationPoints", EXECUTION)

    def test_adapter_requires_exact_prepared_durable_intent_before_send(self):
        self.assertIn("FindByIntentId(symbol,intentId,intent)", EXECUTION)
        self.assertIn('intent.status!="PREPARED"', EXECUTION)
        self.assertIn("intent.requestId!=0", EXECUTION)
        self.assertIn("ASYNC_SUBMISSION_DURABLE_INTENT_MISMATCH", EXECUTION)

    def test_request_id_is_persisted_after_queue_and_before_adapter_returns(self):
        send = EXECUTION.index("bool queued=OrderSendAsync(request,result)")
        persist = EXECUTION.index("intentRegistry.AttachRequestId(symbol,intentId,result.request_id)")
        returned = EXECUTION.index("return(true);", persist)
        self.assertLess(send, persist)
        self.assertLess(persist, returned)
        self.assertIn('outcomeUncertain=true;', EXECUTION[persist-250:persist+500])

    def test_queued_request_is_never_reported_as_a_confirmed_fill(self):
        method = EXECUTION[EXECUTION.index("bool              SubmitMarketAsync"):EXECUTION.index("// Verify broker-retained protection")]
        self.assertIn("FLIPDEMON ASYNC SUBMISSION QUEUED", method)
        self.assertIn("No order ticket, deal ticket, fill price or position is inferred", method)
        self.assertNotIn("ConfirmMarketOrder", method)
        self.assertNotIn("EnsurePostFillProtection", method)

    def test_async_adapter_is_exposed_through_per_symbol_router(self):
        self.assertIn("SubmitMarketAsync(", ROUTER)
        self.assertIn("m_engines[index].SubmitMarketAsync(", ROUTER)

    def test_request_response_callback_is_correlated_and_fail_closed_on_race(self):
        self.assertIn("FindByRequestId(result.request_id", EA)
        self.assertIn("AttachRequestResponse(", EA)
        self.assertIn("ASYNC REQUEST ID NOT YET DURABLE", EA)
        self.assertIn("g_accountRiskIntegrityLock=true;", EA)

    def test_recovery_binds_only_after_exact_opening_deals_and_deal_ledger_reconciles(self):
        self.assertIn("exactOpeningFill", INTENTS)
        self.assertIn("BindOrder(intent.intentId,matchedTicket)", INTENTS)
        self.assertIn("FindByOrderTicket(openingOrder,intent)", EA)
        self.assertIn("g_campaignDealFillJournal.Record(fill)", EA)
        self.assertIn("AggregateOrder(openingOrder,intent.intentId", EA)
        self.assertIn("EnsurePostFillProtection(", EA)
        self.assertIn("CONFIRMED_FILL_LIFECYCLE_PERSISTENCE_PENDING", EA)

    def test_existing_synchronous_path_remains_explicitly_synchronous(self):
        self.assertIn("m_trade.SetAsyncMode(false)", EXECUTION)
        self.assertIn("bool sent=(dir==AX_DIR_BUY)", EXECUTION)


if __name__ == "__main__":
    unittest.main(verbosity=2)
