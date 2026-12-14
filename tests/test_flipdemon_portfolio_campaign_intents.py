"""Regression contracts for portfolio-scoped durable campaign intents."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
REGISTRY = (ROOT / "MQL5/Include/AutopsyX/MultiSymbolCampaignIntentRegistry.mqh").read_text(encoding="utf-8")
JOURNAL = (ROOT / "MQL5/Include/AutopsyX/CampaignIntentJournal.mqh").read_text(encoding="utf-8")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")


class PortfolioCampaignIntentTests(unittest.TestCase):
    def test_each_symbol_owns_a_separate_durable_journal(self):
        self.assertIn('CCampaignIntentJournal m_journals[];', REGISTRY)
        self.assertIn('m_journals[m_count].Init(magic,symbol)', REGISTRY)
        self.assertIn('FindSymbol(intent.symbol)', REGISTRY)
        self.assertIn('m_journals[index].CreateIntent(intent)', REGISTRY)
        self.assertIn('m_journals[index].BuildBrokerComment(intentId,fullMargin)', REGISTRY)
        self.assertIn('m_journals[index].BindOrder(intentId,orderTicket)', REGISTRY)

    def test_intent_journal_requires_prepared_record_and_exact_broker_binding(self):
        self.assertIn('WriteEvent(item,"PREPARE")', JOURNAL)
        self.assertIn('WriteEvent(item,"BIND")', JOURNAL)
        self.assertIn('ORDER_COMMENT', JOURNAL)
        self.assertIn('ORDER_MAGIC', JOURNAL)
        self.assertIn('ORDER_SYMBOL', JOURNAL)
        self.assertIn('ORDER_VOLUME_INITIAL', JOURNAL)
        self.assertIn('ORDER_SL', JOURNAL)
        self.assertIn('tokenMatches!=1', JOURNAL)

    def test_trade_request_callback_correlates_durable_async_request_ids(self):
        callback = EA[EA.index("void OnTradeTransaction("):]
        self.assertIn("result.request_id>0", callback)
        self.assertIn("FindByRequestId(result.request_id", callback)
        self.assertIn("requestIntent.symbol==request.symbol", callback)
        self.assertIn("requestIntent.requestId==result.request_id", callback)
        self.assertIn("requestIntent.requestedVolume", callback)
        self.assertIn("AttachRequestResponse(", callback)
        self.assertIn("request.response", callback) if "request.response" in callback else self.assertIn("REQUEST RESPONSE PERSISTENCE FAILED", callback)
        self.assertIn("Fill and protection verification remain pending", callback)
        self.assertIn("g_campaignIntentRecoveryBlocked=true;", callback)

    def test_order_submission_is_bracketed_by_prepare_and_broker_binding(self):
        prepare = EA.index("g_multiSymbolCampaignIntentRegistry.CreateIntent(preparedCampaignIntent)")
        submit = EA.index("g_exec.OpenMarket(_Symbol,dir,lots,slPrice,tpPrice,brokerIntentComment")
        bind = EA.index("g_multiSymbolCampaignIntentRegistry.ReconcilePreparedOrders(", submit)
        self.assertLess(prepare, submit)
        self.assertLess(submit, bind)
        self.assertIn("FindByIntentId(", EA)
        self.assertIn('confirmedCampaignIntent.status=="BOUND"', EA)
        self.assertIn("confirmedCampaignIntent.orderTicket>0", EA)
        self.assertIn("confirmedCampaignIntent.campaignId==lifecycleSetupId", EA)
        self.assertIn("confirmedCampaignIntent.symbol==_Symbol", EA)
        self.assertIn("confirmedCampaignIntent.requestedVolume-lots", EA)
        self.assertIn("confirmedCampaignIntent.intendedStop-slPrice", EA)
        self.assertIn('preparedCampaignIntent.status="PREPARED";', EA)
        self.assertIn("preparedCampaignIntent.riskBudgetMoney=accountRiskDecision.proposedRiskMoney;", EA)

    def test_transient_post_fill_binding_failure_can_clear_without_restart(self):
        start = EA.index("bool intentBoundConfirmed=")
        end = EA.index("g_consecutiveExecFailures = 0;", start)
        post_fill = EA[start:end]
        self.assertIn("g_campaignIntentRecoveryBlocked=!intentBoundConfirmed;", post_fill)
        self.assertNotIn("g_recoveryReady=false;", post_fill)
        self.assertIn("g_campaignIntentRecoveryBlocked=(!intentReconciled || unresolvedIntent);", EA)

    def test_uncertain_submission_retains_intent_and_definitive_failure_rejects_it(self):
        self.assertIn("if(entryOutcomeUncertain)", EA)
        self.assertIn("g_campaignIntentRecoveryBlocked=true;", EA)
        self.assertIn('RejectIntent(_Symbol,lifecycleSetupId)', EA)

    def test_broker_comment_keeps_legacy_prefix_and_contains_bounded_token(self):
        self.assertIn('string comment=(fullMargin ? "AXFDX|"+token+"|FM" : "AXFDX|"+token);', JOURNAL)
        self.assertIn("CommentContainsToken(brokerComment,token)", JOURNAL)
        self.assertIn("bool leftBoundary=", JOURNAL)
        self.assertIn("bool rightBoundary=", JOURNAL)
        self.assertIn("StringFind(comment,token,offset+StringLen(token))>=0", JOURNAL)
        self.assertIn("if(StringLen(comment)>31)", JOURNAL)

    def test_timer_hydrates_confirmed_fills_into_all_symbol_owned_ledgers(self):
        helper = EA[EA.index("bool AxPersistConfirmedPortfolioPosition"):
                    EA.index("void OnTimer(void)")]
        timer = EA[EA.index("void OnTimer(void)"):]
        self.assertIn("HistorySelectByPosition(positionId)", helper)
        self.assertIn("FindByOrderTicket(openingOrder,intent)", helper)
        self.assertIn('intent.status!="BOUND"', helper)
        self.assertIn("g_positionStateRegistry.Upsert(positionId,liveTicket,symbol,magic,state)", helper)
        self.assertIn("g_restartRecovery.RecordOpenSetup(", helper)
        self.assertIn("g_virtualExitRegistry.Save(exitRecord)", helper)
        self.assertIn("AxReconcileConfirmedPortfolioFills();", timer)

    def test_fill_hydration_rejects_ambiguous_netting_campaigns_and_unprotected_positions(self):
        helper = EA[EA.index("bool AxPersistConfirmedPortfolioPosition"):
                    EA.index("void OnTimer(void)")]
        self.assertIn("openingOrder!=dealOrder", helper)
        self.assertIn("dealEntry==DEAL_ENTRY_INOUT", helper)
        self.assertIn("brokerStop<=0.0", helper)
        self.assertIn("intent.intendedStop", helper)
        self.assertIn("entryVolume>intent.requestedVolume", helper)
        self.assertIn("MathAbs(brokerStop-intent.intendedStop)", helper)

    def test_off_chart_full_close_uses_the_matching_symbol_execution_adapter(self):
        start = EA.index("bool AxCloseHedgingPositionByTicket")
        close = EA.index("bool AxManageHedgingVirtualExitTickets", start)
        block = EA[start:close]
        self.assertIn("if(live.symbol==_Symbol)", block)
        self.assertIn("g_multiSymbolExecutionRouter.Contains(live.symbol)", block)
        self.assertIn("g_multiSymbolExecutionRouter.ClosePosition(", block)
        self.assertIn("SYMBOL_SPECIFIC_EXECUTION_ADAPTER_NOT_READY", block)

    def test_fill_hydration_is_idempotent_and_preserves_existing_thesis(self):
        helper = EA[EA.index("bool AxPersistConfirmedPortfolioPosition"):
                    EA.index("void OnTimer(void)")]
        self.assertIn("Continue through all three ledgers", helper)
        self.assertIn("state=existingState.state;", helper)
        self.assertIn("bool haveSetup=", helper)
        self.assertIn("bool haveExit=", helper)
        self.assertIn("exitRecord.initialSlPrice-originalStop", helper)
        self.assertIn("existingState.state.campaignId!=intent.campaignId", helper)
        self.assertIn("exitRecord.entryVolume-entryVolume", helper)
        self.assertIn("exitRecord.breakEvenDone=state.breakEvenDone;", helper)
        self.assertIn("exitRecord.trailingActive=false;", helper)

    def test_ea_initializes_and_retries_unresolved_portfolio_intents(self):
        self.assertIn('g_multiSymbolCampaignIntentRegistry.Init(portfolioSymbols,InpMagicNumber)', EA)
        self.assertIn('g_multiSymbolCampaignIntentRegistry.ReconcilePreparedOrders(', EA)
        self.assertIn('g_multiSymbolCampaignIntentRegistry.HasUnresolvedIntent()', EA)
        self.assertIn('g_multiSymbolCampaignIntentRegistry.Deinit();', EA)
        timer = EA[EA.index('void OnTimer(void)'):]
        self.assertIn('g_multiSymbolCampaignIntentReady &&', timer)
        self.assertIn('g_recoveryReady=false;', timer)


if __name__ == "__main__":
    unittest.main(verbosity=2)
