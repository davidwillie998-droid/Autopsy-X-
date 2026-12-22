#!/usr/bin/env python3
"""Static guardrails for AUTOPSY X FLIPDEMON EXTREME.

These checks catch regressions in critical source-level safety invariants. They do NOT
compile MQL5, emulate broker behavior, or replace MetaEditor and MT5 Strategy Tester.
"""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
MQL5_ROOT = ROOT / "MQL5"
EA = ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"
DEFS = ROOT / "MQL5/Include/AutopsyX/Defs.mqh"
RISK = ROOT / "MQL5/Include/AutopsyX/RiskEngine.mqh"
EXEC = ROOT / "MQL5/Include/AutopsyX/ExecutionEngine.mqh"
MULTI_EXEC = ROOT / "MQL5/Include/AutopsyX/MultiSymbolExecutionRouter.mqh"
PAPER_EXEC = ROOT / "MQL5/Include/AutopsyX/MultiSymbolPaperExecution.mqh"
EMERGENCY = ROOT / "MQL5/Include/AutopsyX/EmergencyControls.mqh"
MULTI_RISK = ROOT / "MQL5/Include/AutopsyX/MultiSymbolRiskRegistry.mqh"
RECOVERY = ROOT / "MQL5/Include/AutopsyX/RestartRecovery.mqh"
VIRTUAL_EXIT = ROOT / "MQL5/Include/AutopsyX/VirtualExitRegistry.mqh"
PYRAMID = ROOT / "MQL5/Include/AutopsyX/PyramidEngine.mqh"
PYRAMID_CAMPAIGN = ROOT / "MQL5/Include/AutopsyX/PyramidCampaignRegistry.mqh"
DISTRIBUTED = ROOT / "MQL5/Include/AutopsyX/DistributedRiskCoordinator.mqh"
REGIME = ROOT / "MQL5/Include/AutopsyX/Regime.mqh"
README = ROOT / "MQL5/README.md"
EXEC_ELIGIBILITY = ROOT / "MQL5/Include/AutopsyX/ExecutionEligibility.mqh"
AUTOPSY = ROOT / "MQL5/Include/AutopsyX/TradeAutopsy.mqh"
HYBRID = ROOT / "MQL5/Include/AutopsyX/HybridLotSizeIntelligence.mqh"
SURVIVAL = ROOT / "MQL5/Include/AutopsyX/AccountSurvivalBudget.mqh"

def require(condition: bool, message: str) -> None:
    if not condition:
        raise AssertionError(message)
    print(f"PASS: {message}")

require(MQL5_ROOT == ROOT / "MQL5", "MQL5 source root is declared once and resolves to the repository")

for path in (EA, DEFS, RISK, EXEC, MULTI_EXEC, PAPER_EXEC, MULTI_RISK, RECOVERY, VIRTUAL_EXIT, PYRAMID, PYRAMID_CAMPAIGN, DISTRIBUTED, REGIME, README, HYBRID, SURVIVAL):
    require(path.is_file(), f"required source exists: {path.relative_to(ROOT)}")

ea = EA.read_text(encoding="utf-8")
defs = DEFS.read_text(encoding="utf-8")
risk = RISK.read_text(encoding="utf-8")
execution = EXEC.read_text(encoding="utf-8")
multi_execution = MULTI_EXEC.read_text(encoding="utf-8")
paper_execution = PAPER_EXEC.read_text(encoding="utf-8")
emergency = EMERGENCY.read_text(encoding="utf-8")
multi_risk = MULTI_RISK.read_text(encoding="utf-8")
recovery = RECOVERY.read_text(encoding="utf-8")
virtual_exit = VIRTUAL_EXIT.read_text(encoding="utf-8")
pyramid = PYRAMID.read_text(encoding="utf-8")
pyramid_campaign = PYRAMID_CAMPAIGN.read_text(encoding="utf-8")
distributed = DISTRIBUTED.read_text(encoding="utf-8")
regime = REGIME.read_text(encoding="utf-8")
readme = README.read_text(encoding="utf-8")
execution_eligibility = EXEC_ELIGIBILITY.read_text(encoding="utf-8")
autopsy = AUTOPSY.read_text(encoding="utf-8")
hybrid = HYBRID.read_text(encoding="utf-8")
survival = SURVIVAL.read_text(encoding="utf-8")
account_risk = (ROOT / "MQL5/Include/AutopsyX/AccountRiskCalculator.mqh").read_text(encoding="utf-8")

require("ScanWithBudget(const double hardRiskBudgetMoney" in account_risk
        and "snapshot.hardRiskBudgetMoney=hardRiskBudgetMoney" in account_risk,
        "account risk scanner accepts a caller-approved monetary survival budget")
require("EvaluateMonetary(" in account_risk
        and "EvaluatePendingMonetary(" in account_risk
        and "EvaluateMonetaryAtEntry(" in account_risk,
        "market, pending and exact-entry risk checks expose monetary-only evaluation paths")
require("PROPOSED_ORDER_EXCEEDS_REMAINING_SURVIVAL_BUDGET" in account_risk
        and "snapshot.remainingRiskBudgetMoney+0.01" in account_risk,
        "monetary account-risk path blocks proposals exceeding remaining account survival capacity")
require("return(ScanExposure(snapshot));" in account_risk
        and "ScanWithBudget(0.0,snapshot)" in account_risk,
        "compatibility scans observe broker exposure without manufacturing an account-risk budget")
require("#property strict" in ea, "MQL5 strict mode is enabled")
require("#include <AutopsyX/MultiSymbolExecutionRouter.mqh>" in ea
        and "CMultiSymbolExecutionRouter g_multiSymbolExecutionRouter;" in ea,
        "EA owns the portfolio execution-adapter registry")
require("class CMultiSymbolExecutionRouter" in multi_execution
        and "CExecutionEngine m_engines[]" in multi_execution
        and "FindSymbol(const string symbol)" in multi_execution,
        "multi-symbol execution router owns an isolated execution engine for each symbol")
require("m_engines[m_count].Init(symbol,magic,deviationPoints,legacyRetries)" in multi_execution
        and "m_engines[index].OpenMarket(symbol,direction" in multi_execution
        and "m_engines[index].ClosePosition(symbol,ticket" in multi_execution
        and "m_engines[index].ModifyStopsByTicket(symbol,ticket" in multi_execution,
        "symbol-specific market entry, full close and ticket protection route through the matching adapter")
require("#include <AutopsyX/MultiSymbolPaperExecution.mqh>" in ea
        and "CMultiSymbolPaperExecution g_multiSymbolPaperExecution;" in ea
        and "g_multiSymbolPaperExecution.Init(portfolioSymbols,InpMagicNumber)" in ea
        and "AxExecutePortfolioPaperOpportunity(selectedOpportunity" in ea
        and "g_multiSymbolPaperExecution.Manage(" in ea,
        "multi-symbol PAPER initializes, opens and manages its independent virtual campaign engine")
require("class CMultiSymbolPaperExecution" in paper_execution
        and "FileWrite(m_file,event,record.id,record.symbol" in paper_execution
        and "FileFlush(m_file);" in paper_execution
        and "FILE_READ|FILE_WRITE|FILE_CSV" in paper_execution
        and "AutopsyX_Paper_%I64u_%I64u_%u.csv" in paper_execution
        and "SymbolSelect(m_campaigns[activeIndex].symbol,true)" in paper_execution
        and "ApplyEvent(event,record)" in paper_execution
        and "CONFIRMED_SIGNAL_REVERSAL" in paper_execution
        and "PAPER_CLOSE_COMMITTED_BUT_MEMORY_REGISTRY_UPDATE_FAILED" in paper_execution
        and "PAPER_MANAGEMENT_QUOTE_UNAVAILABLE_RESTART_REQUIRED" in paper_execution
        and "STOP_LOSS" in paper_execution and "TAKE_PROFIT" in paper_execution,
        "paper fills, full exits and restart recovery use a flushed append-only campaign journal")
require("OrderSend(" not in paper_execution
        and "CTrade" not in paper_execution
        and "PositionOpen(" not in paper_execution,
        "paper execution has no broker-order capability")
require("CanEnterPaperDirection(opportunity.direction,gateReason)" in ea
        and "bool              CanEnterPaperDirection(" in emergency
        and 'if(m_executionMode!=AX_EXEC_PAPER)' in emergency
        and "if(m_executionMode!=AX_EXEC_LIVE)" in emergency,
        "paper uses its own direction gate while real broker entry remains LIVE-only")
live_start = ea.index("bool AxExecutePortfolioOpportunity(")
live_end = ea.index("\n\n", live_start)
live_entry_gate = ea[live_start:live_end]
require("if(InpExecutionMode!=AX_EXEC_LIVE)" in live_entry_gate
        and "AccountInfoInteger(ACCOUNT_TRADE_MODE)!=ACCOUNT_TRADE_MODE_DEMO" in live_entry_gate
        and "FLIPDEMON PORTFOLIO LIVE BLOCKED: demo account required" in live_entry_gate,
        "multi-symbol LIVE broker orders remain restricted to demo accounts pending execution validation")
require("g_multiSymbolExecutionRouter.Init(portfolioSymbols" in ea
        and "g_multiSymbolExecutionRouter.IsReady()" in ea
        and "g_emergency.CanEnterDirection(direction,entryGateReason)" in ea
        and "g_multiSymbolPortfolio.SignalAllowsDirection(symbol,direction)" in ea
        and "AxExecutePortfolioOpportunity(selectedOpportunity);" in ea
        and "g_multiSymbolEntryController.Execute(" in ea,
        "multi-symbol LIVE retains per-symbol adapter, signal, emergency and lifecycle gates")

require("class CHybridLotSizeIntelligence" in hybrid
        and "struct SAxHybridLotRequest" in hybrid
        and "struct SAxHybridLotDecision" in hybrid,
        "hybrid lot allocator exposes a typed request and auditable decision")
require("request.survivalRiskBudgetMoney" in hybrid
        and "OrderCalcProfit(orderType,request.symbol" in hybrid
        and "SYMBOL_VOLUME_MIN" in hybrid and "SYMBOL_VOLUME_MAX" in hybrid
        and "SYMBOL_VOLUME_STEP" in hybrid,
        "hybrid sizing uses an externally approved monetary budget and live broker contract economics")
require("NormalizeDown(" in hybrid and "MathFloor((bounded/step)" in hybrid
        and "MINIMUM_BROKER_VOLUME_EXCEEDS_APPROVED_RISK" in hybrid,
        "hybrid sizing rounds down and rejects broker minimum volume when it exceeds approved risk")
require("decision.opportunityAllocationFactor=1.0;" in hybrid
        and "request.minimumOpportunityScore" in hybrid
        and "request.minimumConfidenceScore" in hybrid
        and "decision.rawLots=allocatedRiskMoney/decision.oneLotAllInRiskMoney;" in hybrid
        and "decision.projectedAllInRiskMoney>allocatedRiskMoney+0.01" in hybrid,
        "pre-allocated opportunity budget is not discounted twice and complete stop risk stays within capacity")
require("allInCostPerLotMoney" in hybrid
        and "projectedTradingCostMoney" in hybrid
        and "projectedExecutionStressMoney" in hybrid
        and "projectedNetRewardRisk=decision.projectedNetRewardMoney/" in hybrid
        and "decision.projectedAllInRiskMoney;" in hybrid
        and "NET_REWARD_RISK_BELOW_POLICY_THRESHOLD" in hybrid
        and "ALL_IN_COSTS_ERASE_EXPECTED_REWARD" in hybrid,
        "hybrid sizing includes trading costs and execution stress in both risk and net reward-to-risk")
require("OrderSend(" not in hybrid and "CTrade" not in hybrid
        and "PositionOpen(" not in hybrid,
        "hybrid lot allocator has no order execution authority")
require("class CAccountSurvivalBudget" in survival
        and "struct SAxSurvivalBudgetInput" in survival
        and "struct SAxSurvivalBudgetDecision" in survival,
        "account survival policy exposes typed monetary inputs and decision output")
require("MathMin" not in survival
        and "dailyLossCapacityMoney" in survival
        and "weeklyLossCapacityMoney" in survival
        and "peakDrawdownCapacityMoney" in survival
        and "stressedExecutionReserveMoney" in survival
        and "concentrationReserveMoney" in survival,
        "survival capacity is the live intersection of independent monetary loss envelopes, not a fixed risk percentage")
require("openStopRiskMoney" in survival and "pendingStopRiskMoney" in survival
        and "reservedStopRiskMoney" in survival
        and "decision.remainingNewRiskMoney=MathMax(0.0," in survival,
        "open, pending and unresolved reserved risk consume the same survival budget")
require("OrderSend(" not in survival and "CTrade" not in survival
        and "PositionOpen(" not in survival,
        "account survival budget has no order execution authority")
require(EXEC_ELIGIBILITY.is_file(), "execution eligibility source exists")
require("if(!MathIsValidNumber(thesis.expectedValueR))" in execution_eligibility
        and "return(AX_ELIGIBILITY_DATA_UNAVAILABLE);" in execution_eligibility,
        "non-finite or unavailable setup expectancy fails closed")
require("if(thesis.expectedValueR<=m_minExpectedValueR)" in execution_eligibility
        and "return(AX_ELIGIBILITY_INSUFFICIENT_EVIDENCE);" in execution_eligibility,
        "zero or below-threshold setup expectancy cannot pass execution eligibility")
require("MathIsValidNumber(minExpectedValueR)" in execution_eligibility
        and "minExpectedValueR>=0.0" in execution_eligibility,
        "invalid or negative expectancy thresholds are normalized to a safe non-negative floor")
require("OrderCalcProfit(candidateRiskOrder,_Symbol,lots,marginPrice,slPrice,candidateStopPnl)" in ea
        and "CandidateExpectedValueR(_Symbol,dir,lots" in ea
        and "MathAbs(candidateStopPnl)" in ea,
        "setup EV is recalculated from final approved lots and broker-calculated stop-risk")
require("executionThesis.expectedValueR=EMPTY_VALUE;" in ea
        and "candidate cost or risk inputs unavailable" in ea,
        "unavailable candidate cost or stop-risk data blocks entry rather than becoming zero cost")
require("GetEntryModelStats(tag,(int)AxDetectProvenance()" in ea
        and "afeStats.totalTrades=0;" in ea,
        "adaptive outcome statistics are isolated by entry model and dataset provenance")
require("double campaignR=campaign.net/originalRiskMoney;" in autopsy
        and "finalRec.rMultiple==EMPTY_VALUE" in autopsy,
        "model-specific reward and loss averages use original-risk R and exclude unknown denominators")
require("CopyBuffer(m_atrHandle,0,1,need,atrBuf)" in regime
        and "int need = AX_REGIME_ATR_LOOKBACK+1" in regime,
        "regime ATR uses the latest completed bar and a separate prior-bar reference window")
require("CopyClose(m_symbol,m_tf,1,AX_REGIME_TREND_BARS,closes)" in regime,
        "regime trend regression uses completed closes rather than the forming bar")
require("CopyHigh(m_symbol,m_tf,1,n,high)" in regime
        and "CopyLow(m_symbol,m_tf,1,n,low)" in regime
        and "CopyClose(m_symbol,m_tf,1,n,close)" in regime,
        "breakout detection compares the latest completed OHLC bar with prior completed bars")
require("DetectBreakout(bool &dataAvailable)" in regime
        and "if(!breakoutDataAvailable)" in regime
        and "ResetUnavailable();" in regime,
        "incomplete or invalid regime history fails closed instead of reusing stale readings")
require("bool AxLogBrokerCompatibility(void)" in ea and "if(!AxLogBrokerCompatibility())" in ea,
        "EA inspects connected broker/symbol capabilities before module initialization")
require("ACCOUNT_COMPANY" in ea and "ACCOUNT_SERVER" in ea and "ACCOUNT_CURRENCY" in ea
        and "ACCOUNT_LEVERAGE" in ea and "TERMINAL_BUILD" in ea,
        "broker identity, account currency, leverage and terminal build are logged at runtime")
require("SYMBOL_TRADE_TICK_SIZE" in ea and "SYMBOL_TRADE_TICK_VALUE_PROFIT" in ea
        and "SYMBOL_TRADE_TICK_VALUE_LOSS" in ea and "SYMBOL_TRADE_CONTRACT_SIZE" in ea,
        "symbol tick economics and contract size are logged from live broker metadata")
require("SYMBOL_VOLUME_MIN" in ea and "SYMBOL_VOLUME_MAX" in ea and "SYMBOL_VOLUME_STEP" in ea
        and "SYMBOL_TRADE_STOPS_LEVEL" in ea and "SYMBOL_TRADE_FREEZE_LEVEL" in ea
        and "SYMBOL_TRADE_EXEMODE" in ea and "SYMBOL_FILLING_MODE" in ea,
        "broker volume, stop/freeze, execution and filling constraints are logged")
require("critical symbol metadata is invalid" in ea and "SYMBOL_TRADE_MODE_DISABLED" in ea
        and "SYMBOL_TRADE_MODE_CLOSEONLY" in ea and "does not permit new positions" in ea,
        "invalid, disabled or close-only broker symbols fail closed instead of guessing specifications")
require("broker-name allowlist" in ea and "broker names" in ea,
        "broker compatibility is metadata-driven rather than restricted to named providers")
require("OrderCalcMargin(marginOrderType,_Symbol,lots,marginPrice,requiredMargin)" in ea,
        "final order size receives broker-aware OrderCalcMargin preflight")
require("requiredMargin>additionalMarginBudget+0.01" in ea and "SELECTED_MARGIN_PROFILE_BUDGET_EXCEEDED" in ea
        and "budget=MathMin(freeMargin,profileBudget)" in ea,
        "entry is blocked when broker margin exceeds the selected profile budget or free margin")
require("FLIPDEMON MARGIN OK" in ea and "FLIPDEMON MARGIN BLOCK" in ea,
        "margin preflight outcome is auditable in the terminal Journal")
require(bool(re.search(r"InpExecutionMode\s*=\s*AX_EXEC_ANALYSIS_ONLY", ea)),
        "execution defaults to ANALYSIS_ONLY")
require("g_brokerSnapshot.positionManagementCapability!=AX_CAPABILITY_SUPPORTED" in ea
        and "g_brokerSnapshot.positionManagementReason" in ea
        and "return(INIT_FAILED)" in ea,
        "unsupported broker position lifecycles fail initialization through the UBCE capability gate")
require("bool AxHasForeignPositionOnSymbol(string &reasonOut)" in ea
        and "if(AxHasForeignPositionOnSymbol(gateReason))" in ea,
        "entries refuse to trade against a foreign position on the same netting symbol")
require("InpMaxOpenPositions" not in ea and "InpMaxPositionsPerSymbol" not in ea
        and "InpPyramidMaxTiers" not in ea
        and "m_maxOpenPositions" not in risk and "m_maxPositionsPerSymbol" not in risk
        and "Max open positions reached" not in risk
        and "Max positions for this symbol reached" not in risk
        and "PreTradeAllowed(g_md.CurrentSpreadPts(),gateReason)" in ea
        and "PreTradeAllowed(const double spreadPts,string &reason)" in risk,
        "no EA position-count ceiling exists; entries remain governed by exposure, stop-risk and margin controls")
require("snapshot.positionCount++" in account_risk
        and "decision.positionCount=snapshot.positionCount" in account_risk,
        "position counts remain observable in broker-confirmed account-risk snapshots")
require("InpMaxExposureLots" not in ea and "InpMaxDirectionalExposureLots" not in ea
        and "m_maxExposureLots" not in risk and "m_maxDirectionalExposureLots" not in risk,
        "no fixed EA gross-lot or directional-lot ceiling remains")
monetary_risk = risk[risk.index("CalculateLotSizeFromMoney("):risk.index("DailyLossLimitBreached")]
require("double lots=md.NormalizeVolume(decision.rawLots);" in monetary_risk
        and "LEGACY_PERCENT_SIZING_DISABLED_USE_MONETARY_ALLOWANCE" in risk
        and "m_riskPercent" not in risk
        and "InpExtremeRiskPercent" not in ea
        and "maximumRisk=2.0" not in ea,
        "adaptive monetary sizing is broker-normalized and all legacy percentage sizing is disabled")
require("SYMBOL_VOLUME_MIN" in ea and "SYMBOL_VOLUME_MAX" in ea
        and "SYMBOL_VOLUME_STEP" in ea and "SYMBOL_VOLUME_LIMIT" in ea
        and "BROKER_SYMBOL_DIRECTIONAL_VOLUME_LIMIT" in ea,
        "entry and pyramid volumes are constrained by live broker contract limits")
require("AxBrokerSymbolOrderPreflight(campaign.symbol,campaign.dir,requestedLots" in ea
        and "AxBrokerSymbolOrderPreflight(campaign.symbol,campaign.dir,approvedLots" in ea
        and "g_multiSymbolRiskRegistry.CalculateLotSizeFromMoney(" in ea
        and "g_accountRisk.EvaluateMonetaryWithReservations(" in ea
        and "g_accountRisk.Evaluate(_Symbol,campaign.dir,candidateLots" not in ea,
        "pyramid additions use broker preflight and adaptive monetary account-risk approval")

pyramid_execution_start = ea.index("bool AxAttemptPyramidNettingAdd(")
pyramid_execution_end = ea.index("//--- self-tuning:", pyramid_execution_start)
pyramid_execution = ea[pyramid_execution_start:pyramid_execution_end]
require("AccountInfoInteger(ACCOUNT_TRADE_MODE)!=ACCOUNT_TRADE_MODE_DEMO" in pyramid_execution
        and "campaign order execution is restricted to MT5 DEMO accounts" in pyramid_execution,
        "pyramid broker-order execution is hard-restricted to demo accounts")
require("g_accountRiskCoordinator.TryAcquire()" in pyramid_execution
        and "OrderCalcMargin(orderType,campaign.symbol,approvedLots,lockedOrderPrice,requiredMargin)" in pyramid_execution
        and "locked final margin recheck failed" in pyramid_execution,
        "pyramid margin is recalculated from a fresh quote while the account-risk mutex is held")
require("g_accountRisk.EvaluateMonetaryWithReservations(" in pyramid_execution
        and "g_multiSymbolRiskRegistry.CalculateLotSizeFromMoney(" in pyramid_execution
        and "bool symbolSizingReady=false;" in ea
        and "else if(!symbolSizingReady)" in ea
        and "g_distributedRiskCoordinator.Reserve(riskDecision,reserveSnapshot" in pyramid_execution
        and "g_distributedRiskCoordinator.Settle(reservationId,instanceId,postFill" in pyramid_execution,
        "pyramid additions require adaptive monetary approval, distributed reservation and post-fill settlement")
require(bool(re.search(r"InpEnablePyramidExecution\s*=\s*false", ea))
        and "InpExecutionMode!=AX_EXEC_LIVE" in pyramid_execution,
        "pyramid order execution remains opt-in and cannot run in ANALYSIS_ONLY or PAPER_EXECUTION")

require("g_multiSymbolRiskRegistry.CalculateLotSizeFromMoney(" in ea
        and "g_accountRisk.EvaluateMonetaryWithReservations(" in ea
        and "projectedRiskPct > g_risk.RiskPercent()+0.0001" not in ea,
        "initial entries use adaptive monetary sizing and final monetary approval without a legacy percentage gate")
legacy_sizing = risk[risk.index("CalculateLotSize(const CMarketData"):risk.index("CalculateLotSizeFromMoney(")]
require("LEGACY_PERCENT_SIZING_DISABLED_USE_MONETARY_ALLOWANCE" in legacy_sizing
        and "m_riskPercent" not in risk
        and "return(0.0);" in legacy_sizing,
        "risk engine permanently disables legacy percentage sizing and requires a monetary allowance")

market_data_path = ROOT / "MQL5/Include/AutopsyX/MarketData.mqh"
require(market_data_path.is_file(), "market data volume normalization source exists")
market_data = market_data_path.read_text(encoding="utf-8")
normalize_start = market_data.index("double            NormalizeVolume(")
normalize_end = market_data.index("double            NormalizePrice(", normalize_start)
normalize_volume = market_data[normalize_start:normalize_end]
require("if(rawLots+1e-12<m_volMin) return(0.0);" in normalize_volume,
        "risk-sized volume below broker minimum is rejected, never rounded up")
require("m_volMax<m_volMin || m_volStep<=0.0" in normalize_volume
        and "if(vol+1e-12<m_volMin || vol>m_volMax+1e-12) return(0.0);" in normalize_volume,
        "invalid broker volume metadata and out-of-range normalized lots fail closed")
require("DailyLossLimitBreached()" in risk and "WeeklyLossLimitBreached()" in risk,
        "daily and weekly loss locks are checked in the risk engine")
require("ConfirmMarketOrder(symbol,dir,lots,orderTicket,ticketOut" in execution
        and "DEAL_ORDER" in execution and "DEAL_POSITION_ID" in execution
        and "actualLotsOut=dealVolume" in execution,
        "market entries require exact broker order-deal and live-position confirmation")
require("retcode!=TRADE_RETCODE_DONE" in execution,
        "stop modifications require an accepted server retcode")
require("m_trade.PositionClose(positionTicket)" in execution
        and "HistoryDealGetInteger(resultDeal,DEAL_ORDER)!=orderTicket" in execution
        and "DEAL_ENTRY_OUT_BY" in execution
        and "closedVolume+tolerance<beforeVolume" in execution,
        "full closes require exact broker position, order-deal and closed-volume reconciliation")
require("Partial exits are intentionally disabled by FlipDemon policy." in execution
        and "Partial exits are disabled; use the full-position campaign exit." in execution
        and "m_trade.PositionClosePartial(" not in execution
        and '"AXFDX|PARTIAL"' not in execution,
        "execution engine rejects every legacy partial-exit request and exposes no scale-out order path")
require("void OnTradeTransaction(const MqlTradeTransaction &trans,const MqlTradeRequest &request" in ea
        and "trans.type==TRADE_TRANSACTION_DEAL_ADD" in ea
        and "trans.type==TRADE_TRANSACTION_HISTORY_ADD" in ea,
        "trade transaction observer handles confirmed deal additions and order-history additions")
require("HISTORY_ADD is an order-history lifecycle event, not proof of a fill" in ea
        and "HistoryDealGetInteger(trans.deal,DEAL_ENTRY)" in ea,
        "history additions only trigger reconciliation; campaign accounting remains deal-confirmed")
require("g_exec.ClosePosition(_Symbol,ticket,g_positionIdentifier,InpMagicNumber" in ea
        and "closeOutcomeUncertain" in ea
        and "g_recoveryReady=false;" in ea
        and "g_accountRiskReconciliationPending=true;" in ea,
        "ambiguous full closes quarantine the campaign and request account-risk reconciliation")
require("ModifyStopsByTicket(" not in ea
        and "RecordRecoveredProtectionStop(" in ea
        and "action lock retained, no retry" in ea
        and "g_hedgingLifecycleLock=true;" in ea
        and "g_engineState=AX_ENGINE_PAUSED;" in ea,
        "no post-entry stop modification path exists; legacy stop records are recovered without break-even or trailing")
require("not a martingale" in readme.lower() and "never averages down" in readme.lower(),
        "documentation explicitly prohibits martingale and averaging down")

require("if(FileIsExist(m_fileName))" in recovery
        and "registry exists but cannot be read" in recovery,
        "restart recovery refuses to overwrite an existing unreadable registry")
require("malformed registry row; refusing to rewrite" in recovery
        and "invalid registry record; refusing to rewrite" in recovery,
        "restart recovery fails closed on malformed or invalid records")

require('string tempName=m_fileName+".tmp";' in recovery
        and "FileMove(tempName,0,m_fileName,FILE_REWRITE)" in recovery,
        "registry is written to a staged file before replacing the active registry")
require("previous registry retained" in recovery
        and "could not replace registry" in recovery,
        "failed staged writes/replacement report failure without claiming persistence")
require("written!=expected" in recovery
        and "short registry write" in recovery,
        "short writes are detected before the staged registry can replace the active file")
require("SAxOpenSetupRecord snapshot[];" in recovery
        and "ArrayResize(snapshot,previousCount)!=previousCount" in recovery
        and "for(int i=0;i<previousCount;i++) snapshot[i]=m_records[i];" in recovery
        and "original registry restored in memory" in recovery
        and "staleRemovedOut=0;" in recovery,
        "failed stale-record cleanup restores the prior in-memory registry snapshot using a sized rollback copy")

require("metadata does not match broker state" in recovery
        and "liveMagic==magic" in recovery
        and "m_records[i].dir==liveDir" in recovery,
        "recovery validates saved ticket identity against live symbol, magic and direction")
require("A fresh successful reconciliation is required to clear that safety latch." in ea
        and "else if(g_recoveryInitialized)" not in ea,
        "trade-exit callbacks cannot accidentally clear a startup recovery block")
require("registry exceeds capacity" in recovery
        and "duplicate ticket" in recovery,
        "restart recovery rejects overflow and duplicate position tickets")
require("bool               RecordOpenSetup(" in recovery
        and "if(RewriteFile()) return(true);" in recovery
        and "m_count=previousCount;" in recovery,
        "failed open-record persistence is reported and in-memory state is rolled back")
require("bool               RemoveOpenSetup(" in recovery
        and "could not persist removal" in recovery,
        "failed record removal is reported to the caller")

require("#include <AutopsyX/RestartRecovery.mqh>" in ea
        and ("CRestartRecovery       g_restartRecovery;" in ea or
         "CMultiSymbolRestartRecovery g_restartRecovery;" in ea),
        "restart-recovery component is included and instantiated by the EA")
require("if(InpExecutionMode==AX_EXEC_PAPER)" in ea
        and "g_multiSymbolPaperExecution.Init(portfolioSymbols,InpMagicNumber)" in ea
        and "AxExecutePortfolioPaperOpportunity(selectedOpportunity" in ea
        and "AxExecutePortfolioOpportunity(selectedOpportunity);" in ea
        and "g_multiSymbolEntryController.Execute(" in ea
        and "FindByBrokerComment(" in ea
        and "PAPER_CAMPAIGN_EXCEEDS_REMAINING_MONETARY_CAPACITY" in paper_execution,
        "multi-symbol PAPER and LIVE each route through their own isolated execution lifecycle")

require("#define AX_ENABLE_PARTIAL_PROFIT_EXITS" not in ea
        and "void AxExecutePartialClose(" not in ea
        and "bool AxManageHedgingPartialCloseTickets(" not in ea
        and "g_exec.ClosePartial(" not in ea
        and "g_partialClosePending" not in ea
        and "g_pendingPartialCloseVolume" not in ea
        and "AxRecoverLockedPartialCloseActions()" in ea,
        "no EA-initiated partial close or dead single-position retry latch exists; broker partial fills remain recovery-only")

require("g_restartRecovery.Init(" in ea
        and ("g_restartRecovery.Reconcile(" in ea or
             "g_restartRecovery.ReconcileAll(" in ea)
        and "g_restartRecovery.IsPersisting()" in ea,
        "EA initializes the recovery registry and reconciles it against broker positions")
require("if(!g_recoveryReady)" in ea
        and "new entry blocked" in ea,
        "unverified recovery state hard-blocks new entries")
require("g_restartRecovery.RecordOpenSetup(" in ea
        and "g_recoveryReady = false;" in ea,
        "confirmed fills are persisted and persistence failure blocks subsequent entries")
require("g_restartRecovery.RemoveOpenSetup(g_posState.ticket)" in ea
        and "registry removal was not persisted" in ea,
        "closed positions clear recovery records and fail closed when removal cannot be persisted")
require("Existing positions will still be managed; new entries are blocked." in ea,
        "recovery failure preserves existing-position management while blocking new entries")

require("void AxExecutePartialClose(" not in ea
        and "g_exec.ClosePartial(" not in ea
        and "AxRetryPendingPartialClose(void)" not in ea
        and "AxRecoverLockedPartialCloseActions(void)" in ea
        and "AxCommitPartialClose(" in ea,
        "partial-close order submission and unused retry latch are absent while broker-deal accounting and restart recovery remain")

require("HistorySelectByPosition((long)positionId)" in ea
        and "HistorySelectByPosition((long)posTicket)" not in ea,
        "exit history selection uses POSITION_IDENTIFIER rather than assuming position ticket identity")
require("g_positionIdentifier          = (ulong)PositionGetInteger(POSITION_IDENTIFIER);" in ea
        and "g_positionIdentifier=(ulong)PositionGetInteger(POSITION_IDENTIFIER);" in ea,
        "position identifier is captured on restart reconciliation and fresh position initialization")
require("!LoadRiskHistory() || !LoadTradeRecords()" in autopsy
        and "LoadTradeRecordsFile(m_legacyFileName,true" in autopsy
        and "LoadTradeRecordsFile(m_v4FileName,false" in autopsy
        and "LoadTradeRecordsFile(m_fileName,false" in autopsy
        and "fieldCount!=44 && fieldCount!=50" in autopsy
        and "HasLoadedDeal(record)" in autopsy
        and "rec.isPartial=isPartial;" in autopsy,
        "restart restores validated v3/v4 trade records, preserves partial flags and deduplicates broker deal identity")
require("legacyV3 && rMultiple==0.0" in autopsy
        and "ParseBooleanField(fields[28],isPartial)" in autopsy
        and "ParseProvenanceField(fields[42])" in autopsy
        and "if(i!=n) return(false);" in autopsy,
        "journal recovery rejects malformed numeric/boolean fields and quarantines unknown provenance from learning datasets")
require("LastAccountedDealTicket(const ulong positionIdentifier)" in autopsy
        and "LastAccountedDealTicketInFile(m_legacyFileName,positionIdentifier)" in autopsy
        and "LastAccountedDealTicketInFile(m_v4FileName,positionIdentifier)" in autopsy
        and "TradeAutopsy_v3.csv" in autopsy
        and "TradeAutopsy_v4.csv" in autopsy
        and "WriteHeaderIfNew(void)" in autopsy
        and "ParseCsvField(const string line" in autopsy
        and "LoadRiskHistory" in autopsy
        and "RiskHistoryCount" in autopsy
        and "PositionIdentifier" in autopsy,
        "versioned trade journal restores deal boundaries and persistent risk history across upgrades")
require("ReadRiskHistoryFile(m_legacyFileName,true)" in autopsy
        and "ReadRiskHistoryFile(m_v4FileName,false)" in autopsy
        and "ReadRiskHistoryFile(m_fileName,false)" in autopsy
        and 'fields[25]=="NA"' in autopsy
        and '(rec.rMultiple==EMPTY_VALUE ? "NA" : DoubleToString(rec.rMultiple,3))' in autopsy
        and "legacyV3 && rMultiple==0.0" in autopsy,
        "journal migration preserves known v3 outcomes and explicitly encodes unavailable v4 R values")
require("rMultiple!=EMPTY_VALUE" in (ROOT / "MQL5/Include/AutopsyX/Statistics.mqh").read_text(encoding="utf-8")
        and "autopsy.RiskHistoryCount()" in (ROOT / "MQL5/Include/AutopsyX/Statistics.mqh").read_text(encoding="utf-8"),
        "loss streak and Expected Shortfall are rebuilt from persisted, provenance-filtered records")
require("rec.dealIdOut=lastDealTicket;" in ea and "rec.positionIdentifier = g_positionIdentifier;" in ea and "rLastTicket>journalBoundary" in ea and "g_autopsy.LastAccountedDealTicket(g_positionIdentifier)" in ea
        and "NEW ENTRIES BLOCKED pending accounting reconciliation" in ea,
        "restart compares broker exit history with journal boundary and blocks entries on an accounting gap")

require("LastAccountedRecord(const ulong positionIdentifier" in autopsy
        and "ParseCsvField(line,28)" in autopsy
        and "ParseCsvField(line,9)" in autopsy,
        "journal exposes the last durable row's partial/full status for restart recovery")
require("DoubleToString(rec.lots,8)" in autopsy,
        "trade journal preserves broker micro-lot precision instead of rounding lots to two decimals")
partial_recovery_start = ea.index("bool AxRecoverLockedPartialCloseActions(void)")
partial_recovery_end = ea.index("bool AxReconcilePyramidCampaignTickets", partial_recovery_start)
partial_recovery = ea[partial_recovery_start:partial_recovery_end]
require("g_autopsy.LastAccountedRecord(saved.positionIdentifier" in partial_recovery
        and "saved.partialLastDealTicket>journalHighWater" in partial_recovery,
        "partial-close restart recovery reconciles registry and durable journal deal cursors")
require("journalExitVolume+=volume" in partial_recovery
        and "unaccountedExitVolume+=volume" in partial_recovery
        and "AxRecoverFullyClosedPosition(saved,unaccountedExitVolume" in partial_recovery,
        "full-close recovery excludes exit deals already accounted by the partial journal")
require("journalAdvanced && !journalRowPartial" in partial_recovery
        and "AxRecoverFullyClosedPosition(saved,historyExitVolume" in partial_recovery,
        "already-journalled full closes perform cleanup without writing a duplicate trade")
require("ResolveAction(saved.positionIdentifier,3)" in partial_recovery
        and "AxFetchCloseFinancials(live.ticket,journalCursor" in partial_recovery,
        "partial action lock clears only after exact broker history and journal reconciliation")
require("ClosePartial(" not in partial_recovery
        and "ClosePosition(" not in partial_recovery,
        "restart recovery never resends a broker close request")

require('rec.entryReason="RESTART_RECOVERED | ENTRY_THESIS_UNAVAILABLE"' in ea
        and "rec.exitReason=AX_EXIT_NONE;" in ea
        and "Record NONE rather than falsely labelling" in ea,
        "recovered trade rows mark unavailable entry thesis and exit reason instead of inventing classifications")

require("struct SAxRiskSizingDecision" in risk
        and "rejectionReason" in risk and "projectedRiskPercent" in risk,
        "risk engine exposes an auditable sizing decision and explicit rejection reason")
require("OrderCalcProfit(orderType,md.Symbol(),1.0,entryPrice,stopPrice,oneLotProfit)" in risk
        and "OrderCalcProfit(orderType,md.Symbol(),lots,entryPrice,stopPrice,sizedProfit)" in risk,
        "one-lot and normalized-volume stop risk use broker-aware profit calculations")
require("class CMultiSymbolRiskRegistry" in multi_risk
        and "CRiskEngine m_engines[]" in multi_risk
        and "m_engines[m_count].Configure(" in multi_risk
        and "market.Symbol()!=symbol" in multi_risk
        and "m_engines[index].CalculateLotSizeFromMoney(" in multi_risk,
        "per-symbol risk registry owns separate configured risk engines and validates market-data ownership")
require("g_multiSymbolRiskRegistry.Init(portfolioSymbols" in ea
        and "g_multiSymbolRiskRegistry.OnTickHousekeepingAll();" in ea
        and "g_multiSymbolRiskRegistry.CalculateLotSizeFromMoney(" in ea,
        "EA initializes and uses symbol-owned risk contexts for entry and pyramid monetary sizing")
require("CalculateLotSizeFromMoney(" in ea
        and "sizingDecision.rejectionReason" in ea,
        "EA logs the adaptive monetary risk sizing decision at the entry evaluation point")
require("AxRiskPercentForMode" not in ea
        and "InpExtremeRiskPercent" not in ea
        and "g_risk.Configure(InpDailyLossLimitPercent" in ea
        and "g_hybridLotSizer.Calculate(hybridRequest,hybridDecision)" in ea
        and "m_riskPercent" not in risk,
        "EA has no percentage-based risk configuration and routes entries through adaptive monetary lot sizing")


# Account-wide monetary risk calculator: this is a source guard, not an MQL5 compile.
ACCOUNT_RISK = ROOT / "MQL5/Include/AutopsyX/AccountRiskCalculator.mqh"
require(ACCOUNT_RISK.is_file(), "dedicated account-wide risk calculator exists")
account_risk = ACCOUNT_RISK.read_text(encoding="utf-8")
RISK_ENGINE = ROOT / "MQL5/Include/AutopsyX/RiskEngine.mqh"
require(RISK_ENGINE.is_file(), "strategy risk engine exists")
risk_engine = RISK_ENGINE.read_text(encoding="utf-8")
require("m_maxRiskPercent" not in risk_engine
        and "maximumRisk=2.0" not in ea
        and "InpExtremeRiskPercent<0.05" not in ea,
        "strategy sizing wrappers contain no fixed 2 percent ceiling")
require("return(ScanExposure(snapshot));" in account_risk
        and "EvaluateMonetary(" in account_risk
        and "EvaluatePendingMonetary(" in account_risk,
        "account risk calculator exposes observation-only scans and monetary entry approval")
RISK_LEDGER = ROOT / "server/risk-ledger.js"
require(RISK_LEDGER.is_file(), "persistent server-side account risk ledger exists")
risk_ledger = RISK_LEDGER.read_text(encoding="utf-8")
require("survivalBudgetMoney" in risk_ledger
        and "LEGACY_PERCENT_POLICY_REJECTED" in risk_ledger
        and "broker_risk_money,0,snapshot_at_ms" in risk_ledger
        and "IMMUTABLE_ACCOUNT_STOP_RISK_PERCENT" not in risk_ledger,
        "server accepts adaptive cash budgets, rejects legacy percentage fields and invalidates old caps on migration")
require("snapshot.hardRiskBudgetMoney" in distributed
        and "survivalBudgetMoney" in distributed
        and "maxStopRiskPercent" not in distributed
        and "2.0" not in distributed,
        "distributed reservations transmit the current monetary survival budget")

SURVIVAL_CAPACITY = MQL5_ROOT / "Include/AutopsyX/AdaptiveSurvivalCapacity.mqh"
require(SURVIVAL_CAPACITY.is_file(), "adaptive survival capacity source exists")
survival_capacity = SURVIVAL_CAPACITY.read_text(encoding="utf-8")
require("const bool requireCompletePolicy=false" in survival_capacity
        and "completeBudget.Calculate(input,completeDecision)" in survival_capacity
        and "COMPLETE_SURVIVAL_POLICY_REQUIRED:" in survival_capacity
        and "stressedExecutionReserveKnown=false" in survival_capacity
        and "concentrationReserveKnown=false" in survival_capacity
        and "CalculateKnownRemainingRiskMoney(" in ea
        and ea.count("CalculateKnownRemainingRiskMoney(")>=10
        and "(InpExecutionMode==AX_EXEC_LIVE)" in ea
        and "reservedRiskMoney,reason," in ea,
        "LIVE new exposure requires a complete survival budget; partial capture remains for reconciliation")

AFE_SOURCE = (MQL5_ROOT / "Include/AutopsyX/AdaptiveFlipEngine.mqh").read_text(encoding="utf-8")
require("SetAdaptiveRiskFraction(const double approvedRiskMoney" in AFE_SOURCE
        and "g_afe.SetAdaptiveRiskFraction(sizingDecision.projectedRiskMoney," in ea
        and "double riskFrac=ApprovedRiskFraction();" in AFE_SOURCE
        and "APPROVED_MONETARY_RISK_FRACTION_UNAVAILABLE" in AFE_SOURCE
        and "double riskAmountCurrency = equity*ApprovedRiskFraction();" in AFE_SOURCE
        and "stats.avgLoss" not in AFE_SOURCE[AFE_SOURCE.index("double            ApprovedRiskFraction(void) const"):],
        "AFE receives each approved monetary risk fraction and fails closed when it is unavailable")
require("PositionsTotal()" in account_risk and "PositionGetTicket(i)" in account_risk
        and "POSITION_SL" in account_risk and "POSITION_PRICE_OPEN" in account_risk,
        "all broker-confirmed open positions and protective stops are enumerated")
require("OrderCalcProfit(orderType,symbol,volume,entryPrice,stopPrice,result)" in account_risk,
        "existing exposure is valued with broker-aware OrderCalcProfit in account currency")
require("OrdersTotal()" in account_risk and "ORDER_VOLUME_CURRENT" in account_risk
        and "ORDER_SL" in account_risk,
        "active pending orders use remaining unfilled volume and their broker stop")
require("UNPROTECTED_POSITION" in account_risk and "UNPROTECTED_PENDING_ORDER" in account_risk
        and "exposureKnown=false" in account_risk,
        "missing protection is classified as unknown exposure and fails closed")
require("AMBIGUOUS_NETTING_DUPLICATE_SYMBOL" in account_risk
        and "ACCOUNT_MARGIN_MODE_RETAIL_HEDGING" in account_risk,
        "netting and hedging exposure reconciliation paths are distinguished")
require("PROPOSED_ORDER_EXCEEDS_CONFIGURED_ACCOUNT_STOP_RISK" in account_risk
        and "PROPOSED_ORDER_EXCEEDS_PER_ENTRY_RISK_LIMIT" in account_risk,
        "proposed order must pass both aggregate and configured per-entry monetary limits")
require("RISK_AUDIT_PERSISTENCE_FAILED" in account_risk
        and "WriteAudit(decision)" in account_risk,
        "new entries fail closed when the auditable decision row cannot be persisted")
require("#include <AutopsyX/AccountRiskCalculator.mqh>" in ea
        and "CAccountRiskCalculator g_accountRisk;" in ea,
        "account risk calculator is included and instantiated by the EA")
require("g_accountRisk.EvaluateMonetaryWithReservations(" in ea
        and "_Symbol,dir,lots,slPrice,deviationPts," in ea,
        "final broker exposure is re-scanned against the adaptive monetary budget before market order submission")
require("maxAdverseSlippagePoints*point" in account_risk
        and "tick.ask+slippageBuffer" in account_risk
        and "tick.bid-slippageBuffer" in account_risk,
        "proposed stop risk reserves adverse execution deviation for both directions")
require("adverseSlippagePoints" in account_risk and "worstCaseEntryPrice" in account_risk
        and "adverse_slippage_points" in account_risk and "worst_case_entry_price" in account_risk,
        "risk audit persists the slippage allowance and worst-case entry used for approval")

require("g_accountRisk.Scan(postFillRisk)" in ea
        and "AxAdaptiveSurvivalBudgetWithinCapacity(" in ea
        and "postFillCapacityOk" in ea,
        "broker-confirmed post-fill exposure is checked against fresh adaptive monetary capacity")
require("g_accountRiskIntegrityLock=true" in ea
        and "AxCloseAndRecord(AX_EXIT_EXECUTION_QUALITY)" in ea,
        "unknown or over-cap post-fill exposure locks new entries and triggers a defensive close attempt")
require("g_accountRiskIntegrityLock" in ea and "cleared after fresh monetary exposure reconciliation" in ea,
        "post-fill risk lock clears only after a clean adaptive monetary exposure rescan")

require("g_accountRiskReconciliationPending=true" in ea
        and "if(g_accountRiskReconciliationPending)" in ea,
        "every broker transaction dirties the account-wide exposure snapshot for tick-time reconciliation")
require("g_accountRisk.Scan(transactionRisk)" in ea
        and "AxStampAdaptiveSurvivalBudget(transactionRisk,transactionBudgetReason)" in ea
        and "transactionCapacityOk" in ea,
        "partial fills, pending-order changes and netting updates are reconciled against adaptive monetary capacity")

require("PositionRisk(const ulong ticket" in account_risk
        and "PositionGetDouble(POSITION_VOLUME)" in account_risk
        and "PositionGetDouble(POSITION_PRICE_OPEN)" in account_risk
        and "PositionGetDouble(POSITION_SL)" in account_risk,
        "live position risk uses broker-confirmed remaining volume, entry price and current stop")
require("POSITION_STOP_CROSSED_OR_INVALID" in account_risk
        and "stop>=tick.bid" in account_risk and "stop<=tick.ask" in account_risk,
        "removed, crossed or invalid live stops make account exposure unknown and block new entries")
require("ModifyStopsByTicket(" not in ea
        and "ComputeInitialStops" in ea
        and "AxReconcileVirtualExitTickets(false)" in ea,
        "initial protective stops are set at entry; no post-entry break-even or trailing stop modification path exists")

require("class CAccountRiskCoordinator" in account_risk
        and "GlobalVariableTemp(m_lockName)" in account_risk
        and "GlobalVariableSetOnCondition(m_lockName,m_ownerToken,0.0)" in account_risk,
        "account mutex uses an atomic terminal-global-variable compare-and-set")
require("g_accountRiskCoordinator.TryAcquire()" in ea
        and ea.index("g_accountRiskCoordinator.TryAcquire()") < ea.index("g_accountRisk.Evaluate")
        and "g_accountRiskCoordinator.Release()" in ea,
        "account mutex is acquired before final approval and released on entry outcomes")
require("g_accountRisk.Scan(postFillRisk)" in ea
        and ea.index("g_accountRisk.Scan(postFillRisk)") < ea.index("g_accountRiskCoordinator.Release()", ea.index("g_accountRisk.Scan(postFillRisk)")),
        "account mutex remains held through broker-confirmed post-fill risk reconciliation")
require('#include <AutopsyX/DistributedRiskCoordinator.mqh>' in ea
        and "CDistributedRiskCoordinator g_distributedRiskCoordinator;" in ea,
        "EA includes and instantiates the distributed coordinator adapter")
require("WebRequest(" in distributed and "x-risk-coordinator-key:" in distributed
        and 'StringFind(m_baseUrl,"https://")!=0' in distributed,
        "distributed adapter uses authenticated HTTPS WebRequest and rejects non-HTTPS endpoints")
require("TERMINAL_DATA_PATH" in distributed and "BuildInstanceId" in distributed
        and "g_distributedRiskCoordinator.InstanceId()" in ea,
        "reservation ownership and idempotency are scoped to a terminal-specific instance identity")
require("InpExecutionMode==AX_EXEC_LIVE" in ea
        and "g_distributedRiskCoordinator.Init" in ea
        and "startupRisk" in ea and "startupWithinCap" in ea,
        "LIVE mode requires coordinator credentials and a clean startup broker reconciliation")
require(ea.index("g_accountRiskCoordinator.TryAcquire()") < ea.index("g_accountRisk.Evaluate")
        and ea.index("g_accountRisk.Evaluate") < ea.index("g_distributedRiskCoordinator.Reserve")
        and ea.index("g_distributedRiskCoordinator.Reserve") < ea.index("g_exec.OpenMarket"),
        "LIVE order path acquires local mutex, passes local risk approval, reserves centrally, then submits")
require("g_distributedRiskCoordinator.Release(distributedReservationId" in ea
        and "failedOrderSnapshot" in ea,
        "failed or ambiguous order outcomes release reservations only after a fresh broker exposure scan")
require("g_distributedRiskCoordinator.Settle(distributedReservationId" in ea
        and ea.index("g_accountRisk.Scan(postFillRisk)") < ea.index("g_distributedRiskCoordinator.Settle")
        and ea.index("g_distributedRiskCoordinator.Settle") < ea.index("g_accountRiskCoordinator.Release()",ea.index("g_distributedRiskCoordinator.Settle")),
        "successful fills settle central reservations from broker-confirmed post-fill exposure while mutex remains held")
require("g_distributedRiskCoordinator.Reconcile(transactionRisk" in ea
        and "g_accountRiskReconciliationPending=false" in ea,
        "manual and external broker transactions are reconciled to the central ledger before clearing the dirty flag")
require("InpRiskCoordinatorKey" in ea and "PrintFormat" in ea
        and "InpRiskCoordinatorKey" not in ea[ea.find("void OnTick"):],
        "coordinator secret is not written into tick-path logs")
require("InpExecutionMode = AX_EXEC_ANALYSIS_ONLY" in ea,
        "distributed coordinator wiring preserves ANALYSIS_ONLY as the default execution mode")
require("g_accountRiskReconciliationPending=false" in ea
        and "exposure unknown; entries locked" in ea,
        "unknown transaction snapshots retain the retry flag and fail closed")


# Persistent virtual-exit state is deliberately a preparation phase. Broker emergency
# stops remain active; no virtual exit is allowed to replace broker protection yet.
require('#include <AutopsyX/VirtualExitRegistry.mqh>' in ea
        and ("CVirtualExitRegistry   g_virtualExitRegistry;" in ea
             or "CMultiSymbolVirtualExitRegistry g_virtualExitRegistry;" in ea),
        "virtual-exit registry is included and instantiated by the EA")
require("AX_VIRTUAL_EXIT_FIELD_COUNT 20" in virtual_exit
        and "AX_VIRTUAL_EXIT_LEGACY_FIELD_COUNT 12" in virtual_exit
        and "fieldCount!=AX_VIRTUAL_EXIT_FIELD_COUNT" in virtual_exit
        and "fieldCount!=21" in virtual_exit
        and "fieldCount!=23" in virtual_exit
        and "VirtualExits_v1.csv" in virtual_exit
        and "VirtualExits_v2.csv" in virtual_exit
        and "migratingLegacy" in virtual_exit
        and "v1 journal retained" in virtual_exit
        and "positionIdentifier" in virtual_exit
        and "FindIndex(record.positionIdentifier)" in virtual_exit,
        "virtual-exit persistence reads legacy 12/20/21/23-field rows and migrates them into a distinct v2 journal")
virtual_format = re.search(r'string line=StringFormat\("([^"]+)"', virtual_exit)
require(virtual_format is not None
        and len(re.findall(r"%I64u|%d|%s", virtual_format.group(1))) == 20
        and "Number(r.actionBaselineVolume)" in virtual_exit
        and "Number(r.entryPrice)" in virtual_exit
        and "Number(r.entryVolume)" in virtual_exit,
        "20-field v2 serializer persists action locks and original entry facts without break-even or trailing metadata")
require("BeginPartialCloseAction" in virtual_exit
        and "record.actionBaselineVolume=baselineVolume" in virtual_exit
        and "record.actionBaselineVolume=0.0" in virtual_exit,
        "partial-close action baseline is durably captured and cleared only with its action lock")
require("FileMove(tempName,0,m_fileName,FILE_REWRITE)" in virtual_exit
        and "written!=expected" in virtual_exit
        and "m_persistOk=false" in virtual_exit,
        "virtual-exit persistence detects short writes and failed staged-file replacement")
require("bool AxSaveVirtualExitState(const ulong expectedTicket,const bool isNewFill=false)" in ea
        and "expectedTicket==0 || !PositionSelectByTicket(expectedTicket)" in ea
        and "POSITION_IDENTIFIER" in ea
        and "POSITION_MAGIC" in ea,
        "EA state persistence binds the record to the exact broker ticket, stable position identifier and magic")
require("!isNewFill || !stopOnLossSide" in ea
        and "original risk cannot be reconstructed safely" in ea,
        "untracked pre-existing positions cannot receive an invented original-risk denominator")
require("existing.initialSlPrice" in ea
        and "existing.originalRiskDistance" in ea
        and "g_posState.originalSlPrice=existing.initialSlPrice" in ea,
        "restart restores the original stop and original risk distance instead of substituting a trailed stop")
require("AxSaveVirtualExitState(newTicket,true)" in ea
        and "PositionSelectByTicket(expectedTicket)" in ea
        and "RecordRecoveredProtectionStop" in ea
        and "g_virtualExitRegistry.RecordBreakEven(" not in ea
        and "RecordBreakEven(" not in virtual_exit
        and "record.breakEvenDone=true;" not in virtual_exit
        and "g_exit.CheckBreakEven(" not in ea
        and "AxManageHedgingBreakEvenTickets(" not in ea
        and "AxManageHedgingTrailingTickets(" not in ea
        and "g_exit.CheckTrailing(" not in ea
        and "InpTrailStartPoints" not in ea
        and "InpTrailDistancePoints" not in ea
        and "bool           breakEvenDone;" not in defs
        and "g_posState.breakEvenDone" not in ea
        and "state.breakEvenDone" not in ea
        and "record.trailingActive" not in ea
        and "record.trailingStopPrice" not in ea
        and "record.breakEvenDone" not in ea,
        "confirmed fills retain initial broker protection with no break-even or trailing-stop manager")
require("g_virtualExitRegistry.Remove(g_positionIdentifier)" in ea
        and "position closed but state removal failed" in ea,
        "virtual-exit state is removed only after the broker position has been finalized")
require("if(!g_virtualExitReady || !g_virtualExitRegistry.IsPersisting())" in ea
        and "if(!g_recoveryReady)" in ea,
        "unverified virtual-exit persistence blocks new entries without disabling existing-position management")
virtual_reconcile_start = ea.index("bool AxReconcileVirtualExitTickets(")
virtual_reconcile_end = ea.index("bool AxRecoverFullyClosedPosition(", virtual_reconcile_start)
virtual_reconcile = ea[virtual_reconcile_start:virtual_reconcile_end]
require("g_virtualExitRegistry.Init(" in ea
        and ea.index("g_virtualExitRegistry.Init(") < ea.index("AxReconcileExistingPosition();")
        and "AxReconcileVirtualExitTickets(true)" in ea
        and "g_hedgingPositionManager.IsComplete()" in virtual_reconcile
        and "if(removeStaleRecords)" in virtual_reconcile,
        "virtual-exit state loads before broker reconciliation and stale rows clear only after a complete broker snapshot")
require("AxManageHedgingVirtualExitTickets()" in ea
        and "AxCloseHedgingPositionByTicket(live)" in ea
        and "AxHoldingThesisInvalidated(live.direction)" in ea
        and "AX_EXIT_CHANDELIER_EXIT" not in ea
        and "ModifyStopsByTicket(" not in ea,
        "virtual exits use exact-ticket full liquidation on campaign thesis invalidation, without Chandelier, break-even or trailing-stop authority")


# Pyramid calculation module: no order submission here. Campaign execution is a
# separate integration phase and must retain the account-wide risk coordinator.
require('#include <AutopsyX/PyramidEngine.mqh>' in ea
        and "CPyramidEngine         g_pyramidEngine;" in ea,
        "pyramid calculation engine is compiled as part of the existing FlipDemon EA")
require("enum ENUM_AX_PYRAMID_TRIGGER" in pyramid
        and "AX_PYRAMID_FIXED_GAP" in pyramid
        and "AX_PYRAMID_ATR_GAP" in pyramid
        and "AX_PYRAMID_CLOSED_BAR" in pyramid,
        "pyramid engine exposes fixed-gap, ATR and completed-bar tier triggers")
require("iMA(symbol,timeframe,period,0,method,PRICE_CLOSE)" in pyramid
        and "close2<=ma[1] && close1>ma[2] && slopeUp" in pyramid
        and "close2>=ma[1] && close1<ma[2] && slopeDown" in pyramid,
        "first-tier MA cross requires completed-bar price crossing and aligned MA slope")
require("SYMBOL:PIPS:MIN:MAX" in pyramid
        and "PipSize(symbol)" in pyramid
        and "priceUnits?1.0:PipSize(symbol)" in pyramid,
        "per-symbol gap presets are input-parsed with explicit pips versus price units")
require("MathPow(1.0-shrink,tier-1)" in pyramid
        and "ClampShrink(shrinkPercent)" in pyramid,
        "tier spacing can shrink by a bounded percentage without negative gaps")
require("CalculateTierVolume" in pyramid
        and "AX_PYRAMID_MULTIPLIER" in pyramid
        and "AX_PYRAMID_INCREMENT" in pyramid
        and "AX_PYRAMID_CUSTOM" in pyramid,
        "pyramid engine calculates multiplier, fixed-increment and custom tier volumes")
require("TierTriggerReached" in pyramid
        and "lastClosedBarClose>lastTierEntry" in pyramid
        and "lastClosedBarClose<lastTierEntry" in pyramid,
        "closed-bar continuation trigger compares against the last tier fill price")
require("CTrade" not in pyramid and "PositionOpen" not in pyramid
        and "Buy(" not in pyramid and "Sell(" not in pyramid,
        "pyramid calculation module cannot bypass FlipDemon execution and risk controls")

# Persistent pyramid campaign state is groundwork only. Broker deal history remains
# the source of truth for tier fills; this registry stores stable campaign checkpoints.
require('#include <AutopsyX/PyramidCampaignRegistry.mqh>' in ea
        and ("CPyramidCampaignRegistry g_pyramidCampaignRegistry;" in ea
             or "CMultiSymbolPyramidCampaignRegistry g_pyramidCampaignRegistry;" in ea),
        "persistent campaign registry is compiled into the EA but not yet activated")
require("AX_PYRAMID_CAMPAIGN_FIELD_COUNT 17" in pyramid_campaign
        and "record.tierCount<1" in pyramid_campaign
        and "record.tierCount" in pyramid_campaign,
        "campaign persistence stores validated tier counts in its versioned 17-field schema without an obsolete hard-coded ten-tier ceiling")
require("positionIdentifier" in pyramid_campaign
        and "FindIndex(const ulong positionIdentifier)" in pyramid_campaign
        and "ACCOUNT_LOGIN" in pyramid_campaign
        and "m_magic" in pyramid_campaign,
        "campaign records are scoped to account, magic and stable broker position identity")
require("lastTierDealTicket" in pyramid_campaign
        and "lastTierFillPrice" in pyramid_campaign
        and "lastTierFilledLots" in pyramid_campaign
        and "lastTriggerBarTime" in pyramid_campaign,
        "campaign checkpoints retain broker-confirmed fill and duplicate-trigger boundaries")
require("FileMove(tempName,0,m_fileName,FILE_REWRITE)" in pyramid_campaign
        and "written!=expected" in pyramid_campaign
        and "FileFlush(handle)" in pyramid_campaign,
        "campaign registry uses staged writes, flush verification and replacement")
require("refusing to overwrite it" in pyramid_campaign
        and "malformed or mismatched campaign registry row" in pyramid_campaign
        and "duplicate position identifier" in pyramid_campaign,
        "corrupt, mismatched or duplicate campaign state fails closed instead of being silently reset")
require("record.tierCount<previous.tierCount" in pyramid_campaign
        and "record.lastTierDealTicket<previous.lastTierDealTicket" in pyramid_campaign,
        "campaign updates reject tier-count or confirmed-deal sequence regression")
require("CTrade" not in pyramid_campaign
        and "PositionOpen" not in pyramid_campaign
        and "Buy(" not in pyramid_campaign
        and "Sell(" not in pyramid_campaign,
        "campaign registry cannot submit orders or bypass execution and risk gates")

# Stable restart identity guardrails: broker position identifiers survive ticket changes.
require("AX_RECOVERY_FIELD_COUNT 14" in recovery,
        "restart registry schema includes stable position identity")
require("positionIdentifier" in recovery and "FindByPositionIdentifier" in recovery,
        "recovery matching is keyed by stable POSITION_IDENTIFIER rather than ticket alone")
require("POSITION_IDENTIFIER" in recovery and "OpenSetups_v2.csv" in recovery,
        "versioned registry avoids misreading the previous ticket-only schema")
require("RecordOpenSetup(newTicket,g_positionIdentifier,recoverySetupId" in ea,
        "confirmed fills persist the broker position identifier with the setup mapping")


# Volume Profile node classification: source-level regression checks only.
VOLUME_PROFILE = ROOT / "MQL5/Include/AutopsyX/VolumeProfile.mqh"
require(VOLUME_PROFILE.is_file(), "volume profile source exists")
volume_profile = VOLUME_PROFILE.read_text(encoding="utf-8")
# Strip comments and quoted strings before checking delimiter balance.
vp_code = re.sub(r'/\*.*?\*/|//[^\n]*|"(?:\\.|[^"\\])*"', '',
                 volume_profile, flags=re.S)
depth = 0
for char in vp_code:
    if char == "{":
        depth += 1
    elif char == "}":
        depth -= 1
        require(depth >= 0, "volume profile braces never close before opening")
require(depth == 0, "volume profile class and method braces are balanced")
require("MathAbs(m_binPrice[idx]-m_binPrice[order[pos-1]])<=m_binSize*1.5" in volume_profile
        and "MathAbs(m_binPrice[idx]-m_binPrice[order[pos+1]])<=m_binSize*1.5" in volume_profile,
        "HVN/LVN comparisons require genuinely adjacent occupied price bins")
require("bool localLow=(hasBelow && hasAbove" in volume_profile,
        "LVN classification requires occupied neighbors on both sides")
require("((hasBelow && vol>below) || (hasAbove && vol>above))" in volume_profile,
        "HVN classification requires a strict local maximum against at least one adjacent bin")
require("NearestHighVolumeNode" in volume_profile
        and "NearestLowVolumeNode" in volume_profile
        and "return(NearestNode(refPrice,true,nodePrice,distanceBins));" in volume_profile
        and "return(NearestNode(refPrice,false,nodePrice,distanceBins));" in volume_profile,
        "nearest HVN/LVN APIs share the validated node lookup path")

# Repository-wide MQL5 include and indicator-handle checks. These are source
# contracts only; MetaEditor remains the authority on compiler diagnostics.
mql_sources = list(MQL5_ROOT.rglob("*.mq5")) + list(MQL5_ROOT.rglob("*.mqh"))
source_text = {p.resolve(): p.read_text(encoding="utf-8") for p in mql_sources}
require(bool(mql_sources), "MQL5 source tree is present for repository-wide checks")

for source_path, source in source_text.items():
    relative = source_path.relative_to(ROOT)
    if source_path.suffix.lower() == ".mqh":
        guard = re.search(
            r"^\s*#ifndef\s+([A-Za-z_]\w*)\s*$[\s\S]*?"
            r"^\s*#define\s+\1\s*$",
            source, flags=re.M
        )
        require(guard is not None,
                f"include guard exists and matches: {relative}")

    for match in re.finditer(
            r'^\s*#include\s+([<"])([^>"]+)[>"]',
            source, flags=re.M):
        delimiter, include_name = match.groups()
        if delimiter == '"':
            target = (source_path.parent / include_name).resolve()
            require(target in source_text or target.is_file(),
                    f"quoted include resolves: {relative} -> {include_name}")
        elif include_name.startswith("AutopsyX/"):
            target = (MQL5_ROOT / "Include" / include_name).resolve()
            require(target in source_text or target.is_file(),
                    f"project angle include resolves: {relative} -> {include_name}")

    iMA_calls = len(re.findall(r"\biMA\s*\(", source))
    if iMA_calls:
        require(re.search(r"=\s*iMA\s*\(", source) is not None,
                f"iMA calls are assigned to indicator handles: {relative}")
        require("CopyBuffer(" in source,
                f"iMA handle is read through CopyBuffer: {relative}")
        require("IndicatorRelease(" in source,
                f"iMA handle has an IndicatorRelease lifecycle: {relative}")


# Isolated MQL5 journal recovery harness: source contract only. The script
# itself must be run in a MetaTrader 5 terminal to exercise FileOpen/FileRead.
JOURNAL_HARNESS = ROOT / "MQL5/Scripts/AutopsyX/JournalRecoveryTest.mq5"
require(JOURNAL_HARNESS.is_file(), "standalone MQL5 journal recovery harness exists")
journal_harness = JOURNAL_HARNESS.read_text(encoding="utf-8")
require('#include <AutopsyX/TradeAutopsy.mqh>' in journal_harness
        and "CTradeAutopsy autopsy;" in journal_harness
        and "autopsy.Init(eaName,symbol)" in journal_harness,
        "journal harness exercises the production CTradeAutopsy loader")
# Dedicated R1-R8 journal recovery harness: source contract only.
REGIME_JOURNAL_HARNESS = ROOT / "MQL5/Scripts/AutopsyX/RegimeResearchJournalTest.mq5"
require(REGIME_JOURNAL_HARNESS.is_file(), "standalone regime research journal harness exists")
regime_journal_harness = REGIME_JOURNAL_HARNESS.read_text(encoding="utf-8")
require("#define AX_REGIME_JOURNAL_TESTING" in regime_journal_harness
        and '#include <AutopsyX/RegimeResearchJournal.mqh>' in regime_journal_harness
        and "CRegimeResearchJournal journal;" in regime_journal_harness
        and "journal.Init(symbol,timeframe)" in regime_journal_harness,
        "regime journal harness exercises the production research journal")
require("TestForcePersistenceFailure()" in regime_journal_harness
        and "injected persistence failure latches unhealthy" in regime_journal_harness
        and "beforeFailedAppend==afterFailedAppend" in regime_journal_harness,
        "regime journal harness injects a persistence failure and asserts writes remain blocked")
require("truncated-tail fixture created" in regime_journal_harness
        and "malformed-middle-row fixture created" in regime_journal_harness
        and "malformed-final-row fixture created" in regime_journal_harness,
        "regime journal harness covers truncated tail and malformed middle/final rows")
require("journal.LastTimestamp()==(datetime)t1" in regime_journal_harness
        and "recovered.LastTimestamp()==(datetime)t2" in regime_journal_harness
        and "middleRecovery.LastTimestamp()==(datetime)t3" in regime_journal_harness
        and "finalRecovery.LastTimestamp()==(datetime)t1" in regime_journal_harness,
        "regime journal harness asserts valid-row recovery and rejects incomplete records")
require("duplicateAccepted && beforeDuplicate==afterDuplicate" in regime_journal_harness
        and "replayed bar is idempotent" in regime_journal_harness,
        "regime journal harness asserts restart replay does not append a duplicate bar")
require("OrderSend(" not in regime_journal_harness
        and "PositionOpen(" not in regime_journal_harness
        and "PositionClose(" not in regime_journal_harness,
        "regime research journal harness cannot submit or manage broker orders")

require("TradeAutopsy_v3.csv" in journal_harness
        and "TradeAutopsy_v5.csv" in journal_harness
        and "MakeTradeRow(1001,7001" in journal_harness,
        "journal harness covers legacy v3 and current v5 schemas with cross-version deal duplication")
require("MakeTradeRow(1002,7001,\"FORWARD_DEMO\",true" in journal_harness
        and "MakeTradeRow(1003,7002,\"UNKNOWN\",false" in journal_harness
        and "MakeTradeRow(1004,7003,\"FORWARD_DEMO\",false,\"1.000\",\"BROKEN\")" in journal_harness,
        "journal fixtures include partial, unknown-provenance and malformed numeric rows")
require("autopsy.Count()==3" in journal_harness
        and "record.rMultiple==EMPTY_VALUE" in journal_harness
        and "record.isPartial" in journal_harness
        and "forwardCount==1" in journal_harness,
        "journal harness asserts recovery count, legacy zero-R, partial preservation and dataset exclusion")
require("CTrade" not in journal_harness.replace("CTradeAutopsy","")
        and "OrderSend(" not in journal_harness
        and "PositionOpen(" not in journal_harness,
        "journal recovery harness contains no broker order-submission path")


# Trade journal durability: persistence must precede memory/learning admission.
AUTOPSY_SOURCE = (MQL5_ROOT / "Include/AutopsyX/TradeAutopsy.mqh").read_text(encoding="utf-8")
RECORD_METHOD_START = AUTOPSY_SOURCE.index("ENUM_AX_TRADE_CLASS RecordTrade")
RECORD_METHOD_END = AUTOPSY_SOURCE.index("ulong             LastAccountedDealTicket", RECORD_METHOD_START)
RECORD_METHOD = AUTOPSY_SOURCE[RECORD_METHOD_START:RECORD_METHOD_END]
require("bool              m_persistenceHealthy;" in AUTOPSY_SOURCE
        and "bool              IsPersisting(void) const" in AUTOPSY_SOURCE,
        "trade autopsy exposes an explicit journal persistence health latch")
require("bool              WriteHeaderIfNew(void)" in AUTOPSY_SOURCE
        and "headerWrite>0 && FileSize(m_fileHandle)>0" in AUTOPSY_SOURCE,
        "new journal header creation must be verified")
require("if(!m_persistenceHealthy || m_fileHandle==INVALID_HANDLE)" in RECORD_METHOD
        and "FileWrite(m_fileHandle" in RECORD_METHOD
        and "FileFlush(m_fileHandle)" in RECORD_METHOD
        and "fileSizeAfter<=fileSizeBefore" in RECORD_METHOD,
        "trade journal append and flush are checked before accepting the record")
require(RECORD_METHOD.index("FileWrite(m_fileHandle")
        < RECORD_METHOD.index("m_records[m_count]=rec")
        and RECORD_METHOD.index("FileFlush(m_fileHandle)")
        < RECORD_METHOD.index("m_records[m_count]=rec")
        and RECORD_METHOD.index("FileFlush(m_fileHandle)")
        < RECORD_METHOD.index("AddRiskHistory("),
        "in-memory and risk-history datasets update only after verified journal append")
EA_SOURCE = (MQL5_ROOT / "Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
ENTRY_METHOD_START = EA_SOURCE.index("bool AxAttemptEntry(")
ENTRY_METHOD_END = EA_SOURCE.find("\nbool ", ENTRY_METHOD_START + 10)
ENTRY_METHOD = EA_SOURCE[ENTRY_METHOD_START:ENTRY_METHOD_END if ENTRY_METHOD_END >= 0 else len(EA_SOURCE)]
require("if(!g_autopsy.IsPersisting())" in ENTRY_METHOD,
        "entry funnel blocks new exposure when trade journal persistence is unhealthy")
require("if(!g_autopsy.IsPersisting() ||" in EA_SOURCE
        and "final exit persistence is unverified" in EA_SOURCE,
        "finalization latches recovery when durable journal confirmation fails")


VOLATILITY = MQL5_ROOT / "Include/AutopsyX/VolatilityEngine.mqh"
REGIME_INTEL = MQL5_ROOT / "Include/AutopsyX/RegimeIntelligenceEngine.mqh"
REGIME_CLASSIFIER = MQL5_ROOT / "Include/AutopsyX/RegimeClassifierEngine.mqh"
for path in (VOLATILITY, REGIME_INTEL, REGIME_CLASSIFIER):
    require(path.is_file(), f"regime research source exists: {path.relative_to(ROOT)}")
VOLATILITY_SOURCE = VOLATILITY.read_text(encoding="utf-8")
REGIME_INTEL_SOURCE = REGIME_INTEL.read_text(encoding="utf-8")
REGIME_CLASSIFIER_SOURCE = REGIME_CLASSIFIER.read_text(encoding="utf-8")
require("CopyBuffer(m_atrHandle,0,1,need,atrBuf)" in VOLATILITY_SOURCE,
        "volatility percentile and shock calculations use completed ATR bars only")
require("#include <AutopsyX/RegimeClassifierEngine.mqh>" in EA_SOURCE
        and bool(re.search(r"CRegimeClassifierEngine\s+g_regimeClassifier;", EA_SOURCE))
        and bool(re.search(r"CVolatilityEngine\s+g_volatility;", EA_SOURCE)),
        "existing volatility and directional regime engines are connected to the EA")
require("g_regimeIntelligence.Sample(" in EA_SOURCE
        and "g_regimeClassifier.Sample(" in EA_SOURCE
        and "g_regime.Update();" in EA_SOURCE,
        "regime intelligence is sampled after the base regime update on the new-bar path")
ENTRY_METHOD_START = EA_SOURCE.index("bool AxAttemptEntry(")
ENTRY_METHOD_END = EA_SOURCE.find("\nbool ", ENTRY_METHOD_START + 10)
REGIME_ENTRY_METHOD = EA_SOURCE[ENTRY_METHOD_START:ENTRY_METHOD_END if ENTRY_METHOD_END >= 0 else len(EA_SOURCE)]
require("InpEnableRegimeClassificationAnalysis" in EA_SOURCE
        and "never gates orders" in EA_SOURCE
        and "g_regimeClassification" not in REGIME_ENTRY_METHOD,
        "new regime classifier remains analysis-only and cannot alter the order-entry decision")
require("g_volatilityReady && g_volatility.CurrentAtr()>0.0" in EA_SOURCE
        and "g_regimeClassification.dataQualityOk" in EA_SOURCE,
        "missing volatility history marks the research classification unavailable")
require("g_volatility.Deinit();" in EA_SOURCE and "g_macroRegime.Deinit();" in EA_SOURCE,
        "new regime research resources are released during deinitialization")


# Durable regime research journal: append only on a fresh completed-bar classification.
REGIME_JOURNAL = MQL5_ROOT / "Include/AutopsyX/RegimeResearchJournal.mqh"
require(REGIME_JOURNAL.is_file(), "durable regime research journal source exists")
REGIME_JOURNAL_SOURCE = REGIME_JOURNAL.read_text(encoding="utf-8")
require("#include <AutopsyX/RegimeResearchJournal.mqh>" in EA_SOURCE
        and "CRegimeResearchJournal g_regimeJournal;" in EA_SOURCE,
        "EA owns one dedicated regime research journal")
require("g_regimeJournal.Init(_Symbol,InpRegimeTimeframe)" in EA_SOURCE
        and "g_regimeJournal.Deinit();" in EA_SOURCE
        and "InpEnableRegimeResearchJournal" in EA_SOURCE,
        "regime journal has an explicit analysis-only lifecycle and operator switch")
require("g_regimeJournal.Record(g_regimeClassification,g_regimeIntelSnapshot,g_regime,g_volatility)" in EA_SOURCE
        and EA_SOURCE.index("g_regimeClassifier.Sample(") < EA_SOURCE.index("g_regimeJournal.Record("),
        "journal records the classifier output after a completed-bar classification")
require("FileWriteString(m_handle,payload)" in REGIME_JOURNAL_SOURCE
        and "FileFlush(m_handle);" in REGIME_JOURNAL_SOURCE
        and "written!=expected" in REGIME_JOURNAL_SOURCE
        and "sizeAfter<=sizeBefore" in REGIME_JOURNAL_SOURCE,
        "journal append requires full write and post-flush file growth confirmation")
require("#ifdef AX_REGIME_JOURNAL_TESTING" in REGIME_JOURNAL_SOURCE
        and "TestForcePersistenceFailure(void)" in REGIME_JOURNAL_SOURCE,
        "journal fault injection is compiled only when the dedicated test macro is defined")
require("IsIntegerToken(const string value)" in REGIME_JOURNAL_SOURCE
        and "IsDecimalToken(const string value)" in REGIME_JOURNAL_SOURCE
        and "if(!IsIntegerToken(fields[integerFields[i]])) return(false);" in REGIME_JOURNAL_SOURCE
        and "if(!IsDecimalToken(fields[decimalFields[i]])) return(false);" in REGIME_JOURNAL_SOURCE,
        "journal recovery rejects malformed numeric tokens instead of accepting StringToDouble zero fallbacks")
require("RecoverTail()" in REGIME_JOURNAL_SOURCE
        and "ValidateRow(line,rowTime)" in REGIME_JOURNAL_SOURCE
        and "m_needsLineBreak=!lastNonEmptyValid" in REGIME_JOURNAL_SOURCE
        and "rowTime>m_lastTimestamp" in REGIME_JOURNAL_SOURCE,
        "restart recovery accepts complete rows, rejects malformed tails and prevents duplicate bars")
require("if(!m_persistenceHealthy || m_handle==INVALID_HANDLE)" in REGIME_JOURNAL_SOURCE
        and "classification.timestamp<=m_lastTimestamp" in REGIME_JOURNAL_SOURCE
        and "CTrade" not in REGIME_JOURNAL_SOURCE
        and "OrderSend(" not in REGIME_JOURNAL_SOURCE,
        "journal fails closed on persistence loss, deduplicates bars and has no execution capability")
require("Trading decisions remain unchanged" in EA_SOURCE
        and "g_regimeJournalReady=g_regimeJournal.IsPersisting();" in EA_SOURCE,
        "journal failure disables research persistence only and does not gate trading")

NATIVE_VALIDATION = ROOT / "scripts/mt5_native_validation.ps1"
require(NATIVE_VALIDATION.is_file(), "native MetaEditor validation runner exists")
NATIVE_VALIDATION_SOURCE = NATIVE_VALIDATION.read_text(encoding="utf-8")
require('metaeditor64.exe' in NATIVE_VALIDATION_SOURCE
        and '/compile:' in NATIVE_VALIDATION_SOURCE
        and 'native-mt5-build-summary.json' in NATIVE_VALIDATION_SOURCE
        and '0 errors' not in NATIVE_VALIDATION_SOURCE,
        "native validation runner invokes MetaEditor and persists compiler evidence")

# Campaign intent schema v6: durable request acknowledgement state is added while fresh entries and pyramid additions have distinct,
# immutable parent identity. Legacy unresolved rows fail closed because v1-v3
# did not persist enough information to distinguish the two lifecycles.
INTENT_JOURNAL = MQL5_ROOT / "Include/AutopsyX/CampaignIntentJournal.mqh"
require(INTENT_JOURNAL.is_file(), "durable campaign intent journal exists")
INTENT_JOURNAL_SOURCE = INTENT_JOURNAL.read_text(encoding="utf-8")
require("#define AX_CAMPAIGN_INTENT_SCHEMA 6" in INTENT_JOURNAL_SOURCE
        and "parentCampaignId" in INTENT_JOURNAL_SOURCE
        and "parentPositionIdentifier" in INTENT_JOURNAL_SOURCE
        and "intentKind" in INTENT_JOURNAL_SOURCE,
        "campaign intent schema persists intent kind and stable parent campaign identity")
require("(recordSchema==3 && fieldCount!=23)" in INTENT_JOURNAL_SOURCE
        and "(recordSchema==4 && fieldCount!=26)" in INTENT_JOURNAL_SOURCE
        and "(recordSchema==5 && fieldCount!=31)" in INTENT_JOURNAL_SOURCE
        and "(recordSchema==6 && fieldCount!=32)" in INTENT_JOURNAL_SOURCE
        and "fileHeader!=Header(3)" in INTENT_JOURNAL_SOURCE
        and "fileHeader!=Header(4)" in INTENT_JOURNAL_SOURCE,
        "campaign intent journal accepts legacy schemas and validates schema 6 acknowledgement row width")
require('?f[22]:"LEGACY_UNCLASSIFIED"' in INTENT_JOURNAL_SOURCE
        and 'intent.intentKind=="LEGACY_UNCLASSIFIED"' in INTENT_JOURNAL_SOURCE,
        "ambiguous legacy pending intents remain unresolved instead of being guessed as fresh entries")
require('item.intentKind!="LEGACY_UNCLASSIFIED") ||' in INTENT_JOURNAL_SOURCE,
        "schema v6 can append and replay legacy unclassified intent events without reclassifying them")
EXECUTION_ENGINE = MQL5_ROOT / "Include/AutopsyX/ExecutionEngine.mqh"
EXECUTION_ENGINE_SOURCE = EXECUTION_ENGINE.read_text(encoding="utf-8")
require(all(field in INTENT_JOURNAL_SOURCE for field in
            ("benchmarkBid", "benchmarkAsk", "benchmarkPoint",
             "benchmarkTimeMsc", "benchmarkExecutablePrice"))
        and 'eventType=="BENCHMARK"' in INTENT_JOURNAL_SOURCE
        and "AttachExecutionBenchmark" in INTENT_JOURNAL_SOURCE,
        "campaign intent journal persists the pre-send executable quote and timestamp")
require("intentRegistry.AttachExecutionBenchmark(" in EXECUTION_ENGINE_SOURCE
        and "ASYNC_EXECUTION_BENCHMARK_NOT_DURABLE; ORDER_NOT_SENT" in EXECUTION_ENGINE_SOURCE
        and EXECUTION_ENGINE_SOURCE.index("intentRegistry.AttachExecutionBenchmark(")
            < EXECUTION_ENGINE_SOURCE.index("OrderSendAsync(request,result)"),
        "async broker dispatch cannot occur before durable execution benchmark persistence")

require('item.intentKind=="PYRAMID_ADD"' in INTENT_JOURNAL_SOURCE
        and "item.parentPositionIdentifier==0" in INTENT_JOURNAL_SOURCE
        and "old.parentPositionIdentifier!=item.parentPositionIdentifier" in INTENT_JOURNAL_SOURCE,
        "pyramid intents require a stable parent position and cannot change parent identity")
require('pyramidIntent.intentKind="PYRAMID_ADD"' in EA_SOURCE
        and "pyramidIntent.parentPositionIdentifier=campaign.positionIdentifier" in EA_SOURCE
        and 'preparedCampaignIntent.intentKind="FRESH_ENTRY"' in EA_SOURCE
        and 'intent.intentKind="FRESH_ENTRY"' in EA_SOURCE,
        "EA classifies pyramid additions separately from fresh-entry intents")

# Netting pyramid additions share one broker position identifier but have
# separate opening orders. Recovery must bind every order to its own durable intent.
require("bool AxPersistConfirmedNettingPyramidFills(" in EA_SOURCE
        and "intent.parentPositionIdentifier!=positionId" in EA_SOURCE
        and "intent.parentCampaignId!=existingState.state.campaignId" in EA_SOURCE,
        "netting pyramid recovery verifies each add against its exact parent campaign and position identifier")
require("MathAbs(totalEntryVolume-totalExitVolume-liveVolume)>tolerance" in EA_SOURCE
        and "AggregateOrder(orderTickets[n]" in EA_SOURCE
        and "g_campaignDealFillJournal.Record(fill)" in EA_SOURCE,
        "netting pyramid recovery reconciles broker volume and idempotent per-order deal fills")
require("existingState.state.dir!=direction" in EA_SOURCE
        and "baseIntent.intentId!=existingState.state.setupId" in EA_SOURCE
        and "g_pyramidCampaignRegistry.ReconcileLivePosition(liveTicket,campaignRecovered)" in EA_SOURCE,
        "netting pyramid recovery preserves original campaign identity and rebuilds tier history")
require("const bool haveExistingState" in EA_SOURCE
        and "if(!haveExistingState && baseIntent.campaignId==\"\")" in EA_SOURCE
        and "NETTING_PYRAMID_RECOVERED" in EA_SOURCE,
        "netting pyramid recovery can reconstruct missing base lifecycle state after a partial persistence crash")
require("if(intent.intentKind==\"FRESH_ENTRY\" || isPersistedLegacyBase)" in EA_SOURCE
        and "if(orderIndex<0)" in EA_SOURCE
        and "baseOrderCount++" in EA_SOURCE,
        "netting recovery counts the base order once while accepting multiple partial-fill deals")
require("item.parentCampaignId!=item.campaignId" in INTENT_JOURNAL_SOURCE
        and "intent.parentCampaignId!=intent.campaignId" in EA_SOURCE,
        "pyramid intent parent campaign must match the campaign being extended")
require('string legSetupId=pyramidIntentId;' in EA_SOURCE
        and 'AccountInfoInteger(ACCOUNT_MARGIN_MODE)==ACCOUNT_MARGIN_MODE_RETAIL_HEDGING &&' in EA_SOURCE
        and 'intent.parentPositionIdentifier==positionId' in EA_SOURCE,
        "hedging pyramid legs retain the durable add-intent identity and reject parent/child position identity collisions")
require('pyramidIntent.campaignId=pyramidParentCampaignId' in EA_SOURCE
        and 'pyramidIntent.parentCampaignId=pyramidParentCampaignId' in EA_SOURCE
        and 'FindByIdentifier(campaign.positionIdentifier,' in EA_SOURCE
        and 'existingState.state.setupId!=intent.intentId' in EA_SOURCE
        and 'intent.intentKind!="PYRAMID_ADD"' in EA_SOURCE,
        "pyramid intents preserve the original strategy campaign ID separately from the parent broker position ID")
require('FindByIdentifier(\n               intent.parentPositionIdentifier,parentLifecycle)' in EA_SOURCE
        and 'parentLifecycle.state.campaignId!=intent.parentCampaignId' in EA_SOURCE
        and 'parentLifecycle.state.dir!=direction' in EA_SOURCE,
        "hedging pyramid fill recovery verifies the live parent position, symbol, direction and campaign identity")
legacy_pyramid_start = EA_SOURCE.index("symbolSizingReady=g_multiSymbolRiskRegistry.CalculateLotSizeFromMoney")
legacy_pyramid_end = EA_SOURCE.index("candidateLots=MathMin(candidateLots,survivalAllowedLots)", legacy_pyramid_start)
legacy_pyramid_sizing = EA_SOURCE[legacy_pyramid_start:legacy_pyramid_end]
require("campaign.symbol," in legacy_pyramid_sizing
        and "_Symbol,g_md" not in legacy_pyramid_sizing,
        "legacy pyramid monetary sizing uses the campaign-owned symbol, not chart-symbol market data")
require("g_accountRisk.EvaluateMonetaryWithReservations(\n                     campaign.symbol," in EA_SOURCE,
        "legacy pyramid account-wide monetary gate evaluates the campaign's actual broker symbol")
chart_pyramid_start = EA_SOURCE.index("if(g_pyramidCampaignRegistry.Find(g_positionIdentifier,campaign)")
chart_pyramid_end = EA_SOURCE.index("double basketProfit=", chart_pyramid_start)
chart_pyramid_guard = EA_SOURCE[chart_pyramid_start:chart_pyramid_end]
require("campaign.positionIdentifier==g_positionIdentifier" in chart_pyramid_guard
        and "campaign.symbol==_Symbol" in chart_pyramid_guard
        and "POSITION_IDENTIFIER)==g_positionIdentifier" in chart_pyramid_guard
        and "POSITION_SYMBOL)==campaign.symbol" in chart_pyramid_guard
        and "POSITION_MAGIC)==InpMagicNumber" in chart_pyramid_guard,
        "chart pyramid preflight confirms the selected broker ticket is the exact chart campaign position")

# Authenticated dashboard telemetry is an observation-only projection of broker state.
TELEMETRY = MQL5_ROOT / "Include/AutopsyX/DashboardTelemetryPublisher.mqh"
SERVER_SOURCE_PATH = ROOT / "server/server.js"
DASHBOARD_SOURCE_PATH = ROOT / "index.html"
require(TELEMETRY.is_file(), "read-only dashboard telemetry publisher exists")
TELEMETRY_SOURCE = TELEMETRY.read_text(encoding="utf-8")
SERVER_SOURCE = SERVER_SOURCE_PATH.read_text(encoding="utf-8")
DASHBOARD_SOURCE = DASHBOARD_SOURCE_PATH.read_text(encoding="utf-8")
require('#include <AutopsyX/DashboardTelemetryPublisher.mqh>' in EA_SOURCE
        and 'CDashboardTelemetryPublisher g_dashboardTelemetry;' in EA_SOURCE
        and 'g_dashboardTelemetry.Publish(g_multiSymbolPortfolio,g_positionStateRegistry)' in EA_SOURCE
        and 'g_dashboardTelemetry.Release();' in EA_SOURCE,
        "EA initializes, timer-publishes and releases the dashboard telemetry adapter")
require('WebRequest("POST",m_baseUrl+"/ingest/portfolio"' in TELEMETRY_SOURCE
        and 'x-bridge-key:' in TELEMETRY_SOURCE
        and 'StringFind(baseUrl,"https://")!=0' in TELEMETRY_SOURCE
        and 'POSITION_IDENTIFIER' in TELEMETRY_SOURCE
        and 'TELEMETRY_POSITION_SYMBOL_QUOTE_UNAVAILABLE' in TELEMETRY_SOURCE,
        "publisher sends authenticated HTTPS account, symbol and exact broker-position snapshots and fails closed on incomplete position quotes")
require('OrderSend(' not in TELEMETRY_SOURCE and 'OrderSendAsync(' not in TELEMETRY_SOURCE
        and 'CTrade' not in TELEMETRY_SOURCE,
        "dashboard telemetry publisher has no broker order execution capability")
require("app.post('/ingest/portfolio', requireBridgeKey" in SERVER_SOURCE
        and 'publishedAtMs' in SERVER_SOURCE
        and 'Duplicate POSITION_IDENTIFIER' in SERVER_SOURCE
        and 'state.portfolio = snapshot;' in SERVER_SOURCE,
        "bridge authenticates and validates atomic account-wide portfolio snapshots before publishing state")
require('state.portfolio' in DASHBOARD_SOURCE
        and 'BROKER-CONFIRMED OPEN POSITIONS' in DASHBOARD_SOURCE
        and 'portfolio.publishedAtMs' in DASHBOARD_SOURCE,
        "dashboard renders broker-confirmed positions and exposes snapshot freshness")

PORTFOLIO_TELEMETRY_TEST = ROOT / "server/test/bridge-auth.test.js"
require(PORTFOLIO_TELEMETRY_TEST.is_file(), "portfolio telemetry HTTP integration test exists")
PORTFOLIO_TELEMETRY_TEST_SOURCE = PORTFOLIO_TELEMETRY_TEST.read_text(encoding="utf-8")
require("18446744073709551614" in PORTFOLIO_TELEMETRY_TEST_SOURCE
        and "positionIdentifier" in PORTFOLIO_TELEMETRY_TEST_SOURCE
        and "portfolioDenied.status, 401" in PORTFOLIO_TELEMETRY_TEST_SOURCE
        and "staleResponse.status, 400" in PORTFOLIO_TELEMETRY_TEST_SOURCE
        and "duplicateResponse.status, 400" in PORTFOLIO_TELEMETRY_TEST_SOURCE,
        "portfolio telemetry HTTP tests cover auth, stale snapshots, duplicate identifiers and full-width broker tickets")
require('seenSymbols.has(item.symbol.toUpperCase())' in SERVER_SOURCE
        and 'seenSymbols.add(item.symbol.toUpperCase())' in SERVER_SOURCE
        and '/^[A-Za-z0-9._-]{2,32}$/' in SERVER_SOURCE
        and 'state.symbols[item.symbol.toUpperCase()]' in SERVER_SOURCE,
        "telemetry validation preserves broker suffix casing while normalizing quote-cache keys")
require('InpDashboardTelemetryTimeoutMs = 1000' in EA_SOURCE
        and EA_SOURCE.index('g_dashboardTelemetry.Publish(g_multiSymbolPortfolio,g_positionStateRegistry)')
            > EA_SOURCE.index('g_iq200Telemetry.Flush(1024)'),
        "synchronous dashboard publishing is short-timeout and ordered after timer-side campaign work")
require("app.use(express.json({ limit: '1mb' }))" in SERVER_SOURCE
        and "positions.length > 500" not in SERVER_SOURCE,
        "portfolio telemetry has a payload-size guard without an arbitrary open-position count cap")
require("new URL('../server.js', import.meta.url)" in PORTFOLIO_TELEMETRY_TEST_SOURCE
        and "async function startBridge({" in PORTFOLIO_TELEMETRY_TEST_SOURCE
        and "stdio: ['ignore', 'pipe', 'pipe']" in PORTFOLIO_TELEMETRY_TEST_SOURCE,
        "portfolio integration harness uses the repository's established child-server lifecycle and captures startup diagnostics")
require('CMultiSymbolPositionStateRegistry &positionRegistry' in TELEMETRY_SOURCE
        and 'positionRegistry.FindByIdentifier(positionIdentifier,lifecycle)' in TELEMETRY_SOURCE
        and 'lifecycle.state.campaignId!=""' in TELEMETRY_SOURCE
        and 'lifecycle.state.setupId!=""' in TELEMETRY_SOURCE
        and 'g_dashboardTelemetry.Publish(g_multiSymbolPortfolio,g_positionStateRegistry)' in EA_SOURCE,
        "portfolio telemetry attaches campaign identity only from matching durable POSITION_IDENTIFIER state")
require("typeof item.lifecycleKnown !== 'boolean'" in SERVER_SOURCE
        and 'Unverified broker positions cannot claim campaign or setup identity.' in SERVER_SOURCE
        and "campaignId, 'campaign-001'" in PORTFOLIO_TELEMETRY_TEST_SOURCE,
        "bridge validates campaign metadata and tests verified campaign identity without synthesizing unknown lifecycle state")
require("CAMPAIGN STATE UNVERIFIED" in DASHBOARD_SOURCE,
        "dashboard distinguishes broker positions with no verified durable campaign link")
require("startBridge({ bridgeKey: key })" in PORTFOLIO_TELEMETRY_TEST_SOURCE,
        "portfolio telemetry test passes the bridge key through the established test helper contract")
require("MQLInfoInteger(MQL_TESTER)!=0" in EA_SOURCE
        and "MQLInfoInteger(MQL_OPTIMIZATION)!=0" in EA_SOURCE
        and "simulated positions must never enter the live broker dashboard" in EA_SOURCE,
        "Strategy Tester and optimization data cannot be published as live broker telemetry")
require("TELEMETRY_POSITION_OPEN_TIME_INVALID" in TELEMETRY_SOURCE
        and "Never silently omit a broker-selected open position." in TELEMETRY_SOURCE,
        "publisher refuses snapshots that cannot account for every selected open broker position")
# The dashboard event stream tails the durable IQ200 journal. Its cursor is
# committed only after the authenticated bridge confirms a batch; replay after
# a crash is safe because the server deduplicates terminal/session/event IDs.
IQ200_SOURCE_PATH = MQL5_ROOT / "Include/AutopsyX/IQ200Telemetry.mqh"
IQ200_SOURCE = IQ200_SOURCE_PATH.read_text(encoding="utf-8")
require("BuildDashboardBatch" in IQ200_SOURCE
        and "SplitCsvRow" in IQ200_SOURCE
        and "FileOpen(m_fileName,FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ|FILE_SHARE_WRITE)" in IQ200_SOURCE,
        "dashboard event reader tails the existing durable IQ200 CSV without creating a second event journal")
require("PublishEvents(CAxIQ200Telemetry &journal)" in TELEMETRY_SOURCE
        and 'm_baseUrl+"/ingest/events"' in TELEMETRY_SOURCE
        and "GlobalVariableSet(cursorKey,(double)nextCursor)" in TELEMETRY_SOURCE
        and "GlobalVariablesFlush()" in TELEMETRY_SOURCE
        and "TRADE_EVENT_BRIDGE_ACK_INVALID" in TELEMETRY_SOURCE,
        "EA publishes persisted IQ200 batches and advances its terminal-persistent cursor only after a valid bridge acknowledgement")
require("g_dashboardTelemetry.PublishEvents(g_iq200Telemetry)" in EA_SOURCE
        and EA_SOURCE.index("g_dashboardTelemetry.PublishEvents(g_iq200Telemetry)")
            > EA_SOURCE.index("g_iq200Telemetry.Flush(1024)"),
        "EA sends only flushed durable IQ200 events from the timer, never from transaction callbacks")
require("app.post('/ingest/events', requireBridgeKey" in SERVER_SOURCE
        and "app.get('/events', requireBridgeKey" in SERVER_SOURCE
        and "candidate.sessionId" in SERVER_SOURCE
        and "candidate.eventId" in SERVER_SOURCE,
        "event bridge authenticates ingress and replay reads and deduplicates by terminal/session/event identity")
TRADE_EVENT_TEST = ROOT / "server/test/trade-events.test.js"
require(TRADE_EVENT_TEST.is_file(), "trade-event ingestion integration tests exist")
TRADE_EVENT_TEST_SOURCE = TRADE_EVENT_TEST.read_text(encoding="utf-8")
require("duplicates: 2" in TRADE_EVENT_TEST_SOURCE
        and "afterRestart" in TRADE_EVENT_TEST_SOURCE
        and "denied.status, 401" in TRADE_EVENT_TEST_SOURCE
        and "response.status, 503" in TRADE_EVENT_TEST_SOURCE,
        "trade-event integration tests cover authentication, duplicate replay, restart recovery and disabled persistence")

require('id="bridgeEventTimeline"' in DASHBOARD_SOURCE
        and "async function pollBridgeEvents(activeBridge)" in DASHBOARD_SOURCE
        and "activeBridge.url+'/events?offset='" in DASHBOARD_SOURCE
        and "function renderBridgeEvents(total)" in DASHBOARD_SOURCE
        and "BROKER EXECUTION EVENT JOURNAL" in DASHBOARD_SOURCE,
        "dashboard polls authenticated event pages and renders the persisted execution journal as read-only history")
require('"modelVersion\\":"+JsonString(f[32])' in IQ200_SOURCE
        and '"missingMask\\":"+f[36]' in IQ200_SOURCE
        and '"positionIdentifier\\":"+JsonString(f[11])' in IQ200_SOURCE,
        "IQ200 event serialization preserves exact broker identifiers and the complete execution-evidence payload")

require('AX_IQ200_%s_%I64d_%08X_%I64u.csv' in IQ200_SOURCE
        and "AccountServerHash" in TELEMETRY_SOURCE
        and "MT5-%08X-%I64d-%08X" in TELEMETRY_SOURCE,
        "IQ200 journals and bridge terminal identities are isolated by broker server and account login")

require("let tradeEventWriteQueue = Promise.resolve()" in SERVER_SOURCE
        and "tradeEventWriteQueue.then(commitBatch, commitBatch)" in SERVER_SOURCE
        and "tradeEventWriteQueue = pendingCommit.then" in SERVER_SOURCE,
        "concurrent event batches are serialized before atomic journal replacement")
require("concurrent event batches serialize" in TRADE_EVENT_TEST_SOURCE
        and "Promise.all([send(11), send(12)])" in TRADE_EVENT_TEST_SOURCE,
        "trade-event integration tests exercise concurrent writer serialization")
require("(long)TimeGMT()*1000" in IQ200_SOURCE
        and "maxFutureSkewMs" in SERVER_SOURCE
        and "2 * 60 * 60 * 1000" in TRADE_EVENT_TEST_SOURCE
        and "timeSource: 2" in TRADE_EVENT_TEST_SOURCE,
        "event timestamps use UTC for terminal events and tolerate bounded broker-clock offsets without trusting estimated future times")

require(len(re.findall(r'^MQL5_ROOT = ROOT / "MQL5"$', Path(__file__).read_text(encoding="utf-8"), re.MULTILINE)) == 1,
        "static audit declares the MQL5 source root exactly once")
require("await file.sync()" in SERVER_SOURCE
        and "await rename(temporaryPath, TRADE_EVENT_JOURNAL_PATH)" in SERVER_SOURCE
        and "await directory.sync()" in SERVER_SOURCE,
        "trade-event journal flushes file contents and directory metadata before acknowledgement")
require("pollInFlight" in DASHBOARD_SOURCE
        and "if(!bridge.connected || bridge.pollInFlight) return;" in DASHBOARD_SOURCE
        and "if(bridge!==activeBridge || !activeBridge.connected) return;" in DASHBOARD_SOURCE,
        "dashboard prevents overlapping polls and ignores responses from stale bridge sessions")
require('"receivedAtMs":0' not in IQ200_SOURCE,
        "EA does not fabricate a bridge receipt timestamp before server ingestion")



require("CSpreadCostIntelligence g_portfolioSpreadCostStreams[]" in ea
        and "AxInitPortfolioSpreadCostRegistry(portfolioSymbols)" in ea
        and "AxObservePortfolioSpreadCosts();" in ea,
        "portfolio execution calibration owns independently symbol-bound spread streams fed by unique broker ticks")
require("AxObservePortfolioEntryFill(confirmedFill)" in ea
        and "confirmedFill.symbol==_Symbol" in ea
        and "AxPortfolioSpreadCostIndex(confirmedFill.symbol)>=0" in ea,
        "confirmed entry fills train only their exact registered symbol stream; chart-only context remains isolated")
require("AxEstimatePortfolioExecutionStress(" in ea
        and "SYMBOL_MATCHED_EXECUTION_STRESS_CALIBRATION_UNAVAILABLE" not in ea,
        "portfolio stress estimation uses the candidate symbol's own execution evidence rather than chart-symbol data")
require("quote.time_msc<=g_portfolioSpreadLastTickMsc[i]" in ea,
        "spread samples are admitted once per distinct broker tick, preventing timer polling from fabricating sample depth")


require("AxCapturePortfolioExitBenchmark(live)" in ea
        and "GlobalVariablesFlush();" in ea
        and "AxRecordPortfolioExitCalibration(verified)" in ea,
        "portfolio exit benchmark is persisted before full-close submission and reconciled after broker-confirmed liquidation")
require("HistoryDealSelect(closed.finalDealTicket)" in ea
        and "DEAL_POSITION_ID" in ea
        and "DEAL_MAGIC" in ea
        and "brokerClosePrice" in ea
        and "AxObservePortfolioExitSlippage(closed.symbol" in ea,
        "per-symbol exit calibration uses the exact final broker deal and its own symbol-bound stream")

print("Static safety audit passed. This is not an MQL5 compile or runtime test.")
