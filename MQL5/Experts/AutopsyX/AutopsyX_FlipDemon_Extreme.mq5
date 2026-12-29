//+------------------------------------------------------------------+
//|                                  FlipDemon_Extreme_HFT.mq5        |
//|                         FLIPDEMON EXTREME HFT                     |
//|        Ultra-aggressive MT5 HFT flipping & scalping engine        |
//|                                                                    |
//|  SCAN -> SCORE -> ATTACK -> MANAGE -> FLIP -> EXIT -> REASSESS     |
//|                                                                    |
//|  No martingale. No averaging down. No unlimited risk, ever.       |
//|  This EA does not promise profitability - see README.md for the   |
//|  required multi-phase validation workflow before risking capital. |
//+------------------------------------------------------------------+
#property copyright "FlipDemon Extreme HFT"
#property link      ""
#property version   "1.01"
#property strict

#include <AutopsyX/Defs.mqh>
#include <AutopsyX/MarketData.mqh>
#include <AutopsyX/MultiSymbolPortfolioContext.mqh>
#include <AutopsyX/MarketSnapshotRecorder.mqh>
#include <AutopsyX/BrokerCompatibility.mqh>
#include <AutopsyX/MarketExecutionProfile.mqh>
#include <AutopsyX/SpreadCostIntelligence.mqh>
#include <AutopsyX/ExecutionStressEstimator.mqh>
#include <AutopsyX/GapIntelligenceEngine.mqh>
#include <AutopsyX/GapExecutionEngine.mqh>
#include <AutopsyX/GapObservationJournal.mqh>
#include <AutopsyX/GapWindowAnalytics.mqh>
#include <AutopsyX/Momentum.mqh>
#include <AutopsyX/Microstructure.mqh>
#include <AutopsyX/HawkesEventIntensity.mqh>
#include <AutopsyX/Liquidity.mqh>
#include <AutopsyX/Regime.mqh>
#include <AutopsyX/MacroRegime.mqh>
#include <AutopsyX/MacroSwingBridgeAdapter.mqh>
#include <AutopsyX/MultiSymbolMacroHoldingRegistry.mqh>
#include <AutopsyX/VolatilityEngine.mqh>
#include <AutopsyX/RegimeIntelligenceEngine.mqh>
#include <AutopsyX/RegimeClassifierEngine.mqh>
#include <AutopsyX/RegimeResearchJournal.mqh>
#include <AutopsyX/StructureEngine.mqh>
#include <AutopsyX/StructuralMomentumIntelligence.mqh>
#include <AutopsyX/PurePriceAction.mqh>
#include <AutopsyX/W1InstitutionalDirection.mqh>
#include <AutopsyX/D1InstitutionalLevels.mqh>
#include <AutopsyX/PremiumDiscountEngine.mqh>
#include <AutopsyX/FairValueGapEngine.mqh>
#include <AutopsyX/OrderBlockEngine.mqh>
#include <AutopsyX/MarketMakerModelEngine.mqh>
#include <AutopsyX/OnnxIntelligenceEngine.mqh>
#include <AutopsyX/OpenAIIntelligenceBridge.mqh>
#include <AutopsyX/UltraFastCognitiveEngine.mqh>
#include <AutopsyX/DailyExtremeProjectionEngine.mqh>
#include <AutopsyX/H4TrendBreakoutEngine.mqh>
#include <AutopsyX/ShadowRiverEngine.mqh>
#include <AutopsyX/AdvancedTrendSuite.mqh>
#include <AutopsyX/MultiTimeframeMAEngine.mqh>
#include <AutopsyX/CompositeDirection.mqh>
#include <AutopsyX/VPMACD.mqh>
#include <AutopsyX/NewsDefense.mqh>
#include <AutopsyX/SignalScore.mqh>
#include <AutopsyX/EvidenceArbitrationEngine.mqh> // Supervisory evidence contract; observational until explicitly wired
#include <AutopsyX/InstitutionalEvidenceAdapter.mqh>
#include <AutopsyX/FlipEngine.mqh>
#include <AutopsyX/AntiChop.mqh>
#include <AutopsyX/RiskEngine.mqh>
#include <AutopsyX/MultiSymbolRiskRegistry.mqh>
#include <AutopsyX/AccountRiskCalculator.mqh>
#include <AutopsyX/OpportunityRiskAllocator.mqh>
#include <AutopsyX/HybridLotSizeIntelligence.mqh>
#include <AutopsyX/AdaptiveSurvivalCapacity.mqh>
#include <AutopsyX/CampaignSequenceRiskModel.mqh>
#include <AutopsyX/MarginGuard.mqh>
#include <AutopsyX/DistributedRiskCoordinator.mqh>
#include <AutopsyX/DashboardTelemetryPublisher.mqh>
#include <AutopsyX/EntryEngine.mqh>
#include <AutopsyX/ExecutionEligibility.mqh>
#include <AutopsyX/TradeLifecycle.mqh>
#include <AutopsyX/ExecutionEngine.mqh>
#include <AutopsyX/MultiSymbolExecutionRouter.mqh>
#include <AutopsyX/MultiSymbolPaperExecution.mqh>
#include <AutopsyX/MultiSymbolEntryController.mqh>
#include <AutopsyX/MultiSymbolBrokerPreflight.mqh>
#include <AutopsyX/ExecutionLatencyProfiler.mqh>
#include <AutopsyX/ExecutionQualityJournal.mqh>
#include <AutopsyX/ExecutionMarkout.mqh> // Broker-confirmed fill markouts; observational only
#include <AutopsyX/ExecutionAnomalyMonitor.mqh>
#include <AutopsyX/IQ200Telemetry.mqh>
#include <AutopsyX/ExitEngine.mqh>
#include <AutopsyX/SniperEngine.mqh>
#include <AutopsyX/PrecisionEntryEngine.mqh>
#include <AutopsyX/OrderFlow.mqh>
#include <AutopsyX/HasbrouckImpact.mqh> // Hasbrouck-style VAR; observational until replay validation
#include <AutopsyX/ReflexiveMetrics.mqh>
#include <AutopsyX/BrokenPegDetector.mqh>
#include <AutopsyX/VolumeProfile.mqh>
#include <AutopsyX/Footprint.mqh>
#include <AutopsyX/Pulse.mqh>
#include <AutopsyX/Heatmap.mqh>
#include <AutopsyX/TradeAutopsy.mqh>
#include <AutopsyX/Statistics.mqh>
#include <AutopsyX/AdaptiveFlipEngine.mqh>
#include <AutopsyX/AccountFlipEngine.mqh>
#include <AutopsyX/AccountFlipCapitalLedger.mqh>
#include <AutopsyX/AccountFlipCapitalLedgerV2.mqh>
#include <AutopsyX/AccountFlipOutcomeTracker.mqh>
#include <AutopsyX/VWAPEngine.mqh>
#include <AutopsyX/AdvancedVWAPIntelligence.mqh>
#include <AutopsyX/VWAPResidualSampler.mqh>
#include <AutopsyX/OrnsteinUhlenbeckResearch.mqh>
#include <AutopsyX/ContinuationIntelligence.mqh>
#include <AutopsyX/EmergencyControls.mqh>
#include <AutopsyX/TradeReconciliation.mqh>
#include <AutopsyX/RestartRecovery.mqh>
#include <AutopsyX/MultiSymbolRestartRecovery.mqh>
#include <AutopsyX/VirtualExitRegistry.mqh>
#include <AutopsyX/MultiSymbolVirtualExitRegistry.mqh>
#include <AutopsyX/HedgingPartialCloseLedger.mqh>
#include <AutopsyX/MultiSymbolHedgingPartialCloseLedger.mqh>
#include <AutopsyX/HedgingFullCloseLedger.mqh>
#include <AutopsyX/MultiSymbolHedgingFullCloseLedger.mqh>
#include <AutopsyX/PyramidEngine.mqh>
#include <AutopsyX/MultiSymbolPyramidEngineRegistry.mqh>
#include <AutopsyX/PyramidCampaignRegistry.mqh>
#include <AutopsyX/MultiSymbolPyramidCampaignRegistry.mqh>
#include <AutopsyX/HedgingPositionManager.mqh>
#include <AutopsyX/HedgingCampaignLifecycle.mqh>
#include <AutopsyX/HedgingPyramidLegRegistrar.mqh>
#include <AutopsyX/PositionStateRegistry.mqh>
#include <AutopsyX/MultiSymbolPositionStateRegistry.mqh>
#include <AutopsyX/MultiSymbolCampaignIntentRegistry.mqh>
#include <AutopsyX/CampaignDealFillJournal.mqh>
#include <AutopsyX/AdvancedSessionORBEngine.mqh>
#include <AutopsyX/Dashboard.mqh>

//====================================================================
// INPUTS
//====================================================================
input group "=== MODE ===";
input bool InpEnableOnnxShadowInference = false; // Requires a validated model file; shadow inference only
input string InpOnnxModelFile = "AutopsyX_Directional_v3.onnx"; // Trained [1,12]->[1,2] model in MQL5\\Files
input group "=== OPENAI MARKET INTELLIGENCE (ADVISORY ONLY) ===";
input bool InpEnableOpenAIAdvisory = false; // GPT analysis only; never grants execution permission
input string InpOpenAIBridgeUrl = ""; // HTTPS AUTOPSY X bridge URL, not the OpenAI API URL
input string InpOpenAIBridgeKey = ""; // Bridge authentication key only; OpenAI API key stays server-side
input int InpOpenAIRefreshSeconds = 60; // Minimum interval between completed-bar advisory submissions
input int InpOpenAIPollSeconds = 5; // Poll asynchronous AI jobs outside OnTick and OnTradeTransaction
input int InpOpenAIRequestTimeoutMs = 1000; // Bounded bridge request timeout

input string InpPortfolioSymbols = ""; // Comma-separated MT5 symbols; blank uses the chart symbol. Multi-symbol universe is chart-independent and routes through per-symbol execution.
input group "=== PORTFOLIO CORRELATION OBSERVATION ===";
input ENUM_TIMEFRAMES InpPortfolioCorrelationTimeframe = PERIOD_M15; // Completed-bar synchronized returns, observation only
input int InpPortfolioCorrelationLookback = 64; // Historical bars requested per instrument
input int InpPortfolioCorrelationMinimumSamples = 32; // Minimum timestamp-matched returns required
input bool          InpEnableMarketSnapshots = true; // Export timestamped market/decision rows for deterministic replay; observational only
input ENUM_AX_MODE   InpMode                    = AX_MODE_AGGRESSIVE; // Strategy aggression only; never a fixed risk percentage
input ENUM_AX_MARGIN_PROFILE InpMarginProfile = AX_MARGIN_MEDIUM; // Independent account margin utilisation profile
input group "=== MARKET-CLASS EXECUTION POLICY ===";
input double InpForexMaxSpreadToAtr = 0.10; // Initial configurable threshold, requires broker-specific replay calibration
input double InpMetalsMaxSpreadToAtr = 0.15;
input double InpCryptoMaxSpreadToAtr = 0.30;
input double InpStockIndexMaxSpreadToAtr = 0.15;
input double InpSyntheticIndexMaxSpreadToAtr = 0.20;

input group "=== ACCOUNT FLIP GROWTH ===";
input bool            InpEnableAccountFlipEngine = true;   // Equity milestones adapt sizing within configured stop-risk and broker limits
input double          InpAccountFlipStartingEquity = 100.0; // Starting account equity, in deposit currency
input double          InpAccountFlipTargetEquity = 10000.0; // Initial target; compounding may continue beyond this level
input int             InpAccountFlipTargetWindowMinDays = 2; // Objective horizon, not a forced close timer
input int             InpAccountFlipTargetWindowMaxDays = 14; // Objective horizon, not a forced close timer

input group "=== PYRAMID CAMPAIGN (DECISION LAYER) ===";
input bool            InpEnablePyramidDecision    = true;   // Evaluate profitable continuation adds; order execution remains separately gated
input double          InpPyramidLotMultiplier     = 1.5;    // Each tier must exceed the prior tier; anti-martingale only
input double          InpPyramidAtrGapMultiplier  = 0.75;   // Minimum favorable continuation distance from the last confirmed tier fill
input double          InpPyramidMinProfitMoney    = 0.01;   // Require positive broker-reported floating P/L plus swap before considering an add
input bool            InpEnablePyramidExecution    = false;  // Explicit opt-in; ANALYSIS_ONLY remains the default

input group "=== SWING OU RESEARCH (OBSERVATIONAL ONLY) ===";
input bool   InpEnableSwingOUResearch = true; // Closed-bar close-minus-existing-VWAP residual diagnostics only
input int    InpSwingOUResearchSamples = 128; // Bounded chronological sample window
input double InpSwingOUMaxBetaDrift = 0.20; // Maximum absolute AR(1) coefficient drift between chronological sample halves

input group "=== REFLEXIVE METRICS (BOUNDED SCORE EVIDENCE) ===";
input double InpReflexiveScoreWeight = 3.0;
input int    InpReflexiveVelocityWindowMs = 5000;
input double InpReflexiveMinEfficiency = 0.35;
input double InpReflexiveEquilibriumEfficiency = 0.20;
input double InpReflexiveMinAtrAcceleration = 1.20;
input double InpReflexiveMinVelocityAtrPerSecond = 0.01;
input double InpReflexiveMinFlowPersistencePct = 70.0;
input double InpReflexiveMinAbsImbalance = 0.20;
input double InpReflexiveMinDirectionalCoveragePct = 50.0;
input double InpReflexiveMaxSpreadToAtr = 0.15;
input int    InpReflexiveRangeLookback = 10;
input double InpReflexiveMinRangeExpansion = 1.35;
input group "=== BROKEN PEG DETECTOR (BOUNDED SCORE EVIDENCE) ===";
input bool   InpEnableBrokenPegAnalysis = true; // Closed-bar compression and liquidity-breakout evidence
input double InpBrokenPegScoreWeight = 3.0;
input int    InpBrokenPegCompressionBars = 10;
input double InpBrokenPegMaxCompressionAtr = 1.0;
input double InpBrokenPegBoundaryToleranceAtr = 0.10;
input double InpBrokenPegBreakoutBufferAtr = 0.10;
input double InpBrokenPegMinTickVolumeRatio = 1.80;
input double InpBrokenPegMinBodyRatio = 0.65;

input group "=== STRUCTURAL MOMENTUM INTELLIGENCE ===";
input bool InpEnableStructuralMomentumIntelligence = true; // Three closed-bar structural/momentum engines, confirmation only
input bool InpStructuralMomentumAlerts = false; // Alerts are off by default; never used as execution permission
input ENUM_TIMEFRAMES InpStructuralMomentumTimeframe = PERIOD_M15; // Independent closed-bar clock for RSI/trendline/divergence confirmation
input double InpStructuralMomentumScoreWeight = 6.0; // Maximum bounded confirmation bonus, only after a base direction exists

input group "=== PURE PRICE ACTION DIAGNOSTICS (SHADOW ONLY) ===";
input bool InpEnablePurePriceActionDiagnostics = true; // OHLC-only candle and impulse diagnostics; never affects entries or scores
input int InpPurePriceActionLookback = 5;
input bool InpEnablePurePriceActionJournal = true; // Append one OHLC-only observation per completed bar to MQL5/Files

input group "=== M15 PRECISION DISPLACEMENT CONFIRMATION ===";
input ENUM_TIMEFRAMES InpPrecisionTimeframe = PERIOD_M15;
input double InpPrecisionMinBodyRatio = 0.45;
input double InpPrecisionMinRangeAtr = 0.35;
input double InpPrecisionCloseLocation = 0.72;

input group "=== SNIPER ENTRY (PRECISION TIMING) ===";
input bool            InpUseSniperEntry           = false; // Aggressive default: use the normal confirmed-entry path; score, spread, HTF, risk, margin and broker checks remain mandatory
input double          InpSniperPullbackPoints     = 15;   // Pullback required from the local extreme to arm the resume-watch, points
input double          InpSniperResumePoints       = 8;    // Resumption required from the pullback point to actually trigger entry, points
input int             InpSniperMaxWaitSeconds     = 8;     // Give up waiting for the retest after this long, seconds
input double          InpSniperMaxChasePoints     = 40;    // Abandon if price runs this far in our favor without ever pulling back
input bool            InpSniperUseStructureStop   = true;  // Prefer a stop just beyond the nearest liquidity level when it's tighter than ATR/fixed
input double          InpSniperStructureBufferPts = 10;    // Buffer placed beyond the structural level, points

input group "=== NEWS DEFENSE / VP-MACD ===";
input int             InpNewsMinutesBefore        = 20;
input int             InpNewsMinutesAfter         = 15;
input int             InpNewsRefreshSeconds       = 30;
input int             InpVPMACDFastPeriod         = 12;
input int             InpVPMACDSlowPeriod         = 26;
input int             InpVPMACDSignalPeriod       = 9;

input group "=== ORDER FLOW / VOLUME PROFILE / FOOTPRINT / HEATMAP / PULSE ===";
input bool            InpUseOrderFlow             = true;  // Blend order-flow/footprint/volume-profile into the score (advisory, not a hard gate)
input bool            InpUseCvdDivergence         = true;  // Include normalized two-window CVD divergence as an advisory order-flow score component
input double          InpOrderFlowScoreWeight     = 15.0;  // Max points each of order flow / footprint / volume profile can add to a side's score
input group "=== PREMIUM / EQUILIBRIUM / DISCOUNT LOCATION ===";
input bool            InpUsePremiumDiscountEngine = true;  // Advisory multi-timeframe dealing-range location; never an independent entry trigger
input double          InpPremiumDiscountScoreWeight = 12.0; // Maximum score contribution from confirmed H4/H1 premium-discount alignment
input group "=== ICT FAIR VALUE GAP RETRACEMENT ===";
input bool InpUseFvgRetestEngine = true; // Closed-bar FVG lifecycle, retest evidence only, never an independent entry trigger
input ENUM_TIMEFRAMES InpFvgTimeframe = PERIOD_M5;
input int InpFvgLookbackBars = 120;
input int InpFvgMaxAgeBars = 36;
input double InpFvgMinGapAtr = 0.05;
input double InpFvgMinDisplacementBodyRatio = 0.55;
input double InpFvgScoreWeight = 6.0; // Bounded score bonus, hard-capped at 8 points
input group "=== ICT ORDER BLOCK AND BREAKER ===";
input bool InpUseOrderBlockEngine = true; // Structure-confirmed OB and breaker lifecycle, advisory only
input int InpOrderBlockLookbackBars = 160;
input int InpOrderBlockMaxAgeBars = 48;
input int InpOrderBlockOriginSearchBars = 8;
input double InpOrderBlockMinDisplacementBodyRatio = 0.55;
input double InpOrderBlockScoreWeight = 6.0; // Bounded score bonus, hard-capped at 8 points

input group "=== ICT MARKET MAKER BUY/SELL MODEL (MMBM / MMSM) ===";
input bool InpEnableMarketMakerModel = true; // H4 origin/curve, H4 premium-discount terminal, M15 reversal; observational model
input ENUM_TIMEFRAMES InpMMXMConfirmationTimeframe = PERIOD_M15;
input int InpMMXMMaxOriginAgeBars = 36; // Maximum age of the original H4 consolidation
input int InpMMXMMinConsolidationBars = 3;
input int InpMMXMMaxConsolidationBars = 8;
input double InpMMXMMaxConsolidationAtr = 1.75; // Origin range width / H4 ATR(14)
input double InpMMXMBreakoutBufferAtr = 0.10; // Closed H4 breakout buffer
input int InpMMXMReversalLookbackBars = 5; // M15 MSS reference window
input double InpMMXMMinDisplacementAtr = 0.75;
input double InpMMXMMinBodyRatio = 0.55;
input double InpMMXMTerminalZonePercent = 61.8; // Premium for MMSM, mirrored discount for MMBM
input double InpMMXMScoreWeight = 0.0; // Keep at zero until chronological replay proves incremental edge; max 8 points

input group "=== DAILY HIGH / LOW PROJECTION (ASIA + CBDR + FLOUT) ===";
input bool InpEnableDailyExtremeProjection = true; // Observational projection zones only, never an independent entry trigger
input int InpDailyExtremeAsiaStartNewYorkHour = 20; // New York local time, prior evening Asia range start
input int InpDailyExtremeAsiaEndNewYorkHour = 0; // New York local time, midnight exclusive end
input int InpDailyExtremeCBDRStartNewYorkHour = 14; // New York local time, CBDR start
input int InpDailyExtremeCBDREndNewYorkHour = 20; // New York local time, CBDR end
input int InpDailyExtremeBrokerUtcOffsetMinutes = 9999; // 9999=auto live broker offset; tester/replay requires explicit server UTC offset in minutes
input double InpDailyExtremeConfluenceToleranceADR = 0.05; // Projection overlap tolerance as fraction of prior 20-day ADR
input int             InpVolumeProfileBars        = 120;   // Rolling lookback for the volume profile, bars
input double          InpVolumeProfileBinPoints   = 5.0;    // Volume profile bin width, points
input double          InpFootprintBinPoints       = 3.0;    // Footprint level width, points (finer than the volume profile)
input double          InpFootprintImbalanceRatio  = 0.70;   // Buy-or-sell share at a level that counts as "imbalanced"
input int             InpFootprintStackedLevels   = 3;      // Consecutive imbalanced levels required to call it "stacked"
input ENUM_TIMEFRAMES InpFootprintTimeframe       = PERIOD_M1; // Bar clock the footprint grid snapshots on
input bool            InpUseHeatmap               = true;   // Attempt to subscribe to broker market depth (silently unavailable if the broker doesn't provide it)
input double          InpHeatmapRangePoints       = 50.0;   // How far from the touch price DOM levels are considered, points
input bool            InpUseImpactCostSizing      = true;   // Cap position size to what the order book can actually absorb within budget (needs broker depth - no-op otherwise)
input double          InpMaxImpactCostPct         = 0.15;   // Max acceptable order-book impact cost for the full position size, %

input group "=== ADAPTIVE FLIP ENGINE (CAPITAL PROTECTION) ===";
input bool            InpUseAdaptiveFlipEngine    = true;   // Enable the AFE capital-protection layer (applies to fresh entries AND flips)
input double          InpAfeCautionDdPct          = 8.0;    // Peak-equity drawdown % that enters CAUTION (risk scaled down)
input double          InpAfeDefensiveDdPct        = 15.0;   // Peak-equity drawdown % that enters DEFENSIVE (risk scaled down further)
input double          InpAfeLockedDdPct           = 25.0;   // Peak-equity drawdown % that enters LOCKED (new entries hard-blocked)
input double          InpAfeCautionMultiplier     = 0.65;   // Risk multiplier applied in CAUTION
input double          InpAfeDefensiveMultiplier   = 0.30;   // Risk multiplier applied in DEFENSIVE
input double          InpAfeMaxRiskOfRuinPct      = 5.0;    // Block entries once estimated risk of ruin exceeds this, %
input double          InpAfeRuinThresholdPct      = 50.0;   // The peak-equity drawdown % that "ruin" means for that estimate
input double          InpAfeMinExpectedValueR     = 0.0;    // Block entries whose expected value, in R-multiples, is below this
input double          InpAfeMinAccountHealth      = 25.0;   // Block entries when the blended 0-100 account-health score is below this
input int             InpAfeMinTradesForStats     = 20;     // Trades required before trailing stats blend into the probability/EV estimate
input double          InpAfeAssumedRewardRisk     = 1.5;    // Cold-start reward:risk assumption before enough trade history exists
input double          InpCommissionPerLot         = 0.0;    // Broker's real commission per lot, round trip, account currency - get this from your broker, never guessed
input double          InpSlippageToleranceBufferPts = 0.0;  // Worst-case slippage buffer folded into the EV cost estimate, points
input double          InpImpactCoefficientK       = 1.0;    // Square-root price-impact model coefficient (Bouchaud et al.) - only used above InpImpactRelevanceThresholdLots
input double          InpImpactRelevanceThresholdLots = 50.0; // Institutional-scale size threshold before price impact is even computed - this EA's own sizing is never expected to reach it

input group "=== VWAP TREND ENGINE (Zarattini & Aziz, SSRN 4631351, 2023) ===";
input ENUM_AX_VWAP_MODE InpVWAPMode          = AX_VWAP_ROLLING; // Rolling trailing window, or anchored to the most recent FX session open
input int             InpVWAPRollingBars     = 240;    // Rolling VWAP window, bars (240 = 4 hours on M1 - adjust proportionally on other timeframes)
input int             InpVWAPSydneyHour      = 22;     // Sydney session open, broker SERVER time hour (0-23) - verify against your broker, not a universal clock
input int             InpVWAPTokyoHour       = 0;      // Tokyo session open, broker server time hour
input int             InpVWAPLondonHour      = 8;      // London session open, broker server time hour
input int             InpVWAPNewYorkHour     = 13;      // New York session open, broker server time hour
input double          InpVWAPDeadbandATRMult = 0.1;    // Deadband around VWAP, as a multiple of ATR, before a trend read is BULLISH/BEARISH rather than NEUTRAL
input bool            InpRequireVWAPDirection = true;   // Paper rule: only enter BUY above VWAP and SELL below VWAP; unavailable/neutral VWAP blocks fresh entries
input bool            InpUseVWAPAlignmentBonus         = false;  // Enable VWAP direction alignment as an optional entry-sizing bonus only
input double          InpVWAPAlignmentBonus  = 1.15;   // Sizing bonus applied ONLY when InpUseVWAPAlignmentBonus is on and this signal agrees with VWAP trend - see AdaptiveFlipEngine.mqh for how this is bounded
input double          InpAdvancedVWAPScoreWeight = 8.0; // Maximum directional score contribution from the five-engine VWAP confluence

input group "=== VWAP / ADX / OVERNIGHT / TWIN CONTINUATION INTELLIGENCE ===";
input bool InpUseContinuationIntelligence = true; // Bounded confirmation evidence only
input int InpContinuationADXPeriod = 14;
input double InpContinuationADXTrendThreshold = 25.0; // Require a confirmed trend, not the 20-25 transition zone
input int InpOvernightStartServerHour = 22; // Broker server time, verify DST
input int InpOvernightEndServerHour = 7;
input double InpVWAPPullbackScoreWeight = 5.0;
input double InpOvernightBiasScoreWeight = 3.0;
input double InpTwinContinuationScoreWeight = 5.0;

input group "=== ADVANCED MULTI-SESSION ORB ===";
input bool            InpEnableAdvancedSessionORB = false; // Opt in only after broker-server session hours are verified
input int             InpORBRangeMinutes = 15;             // Opening range duration
input ENUM_TIMEFRAMES InpORBBreakoutTimeframe = PERIOD_M5; // Closed-bar breakout/retest confirmation timeframe
input int             InpORBAsiaServerHour = 0;            // Broker server time, not local or exchange time
input int             InpORBLondonServerHour = 8;           // Adjust for broker/DST session mapping
input int             InpORBNewYorkServerHour = 13;         // Adjust for broker/DST session mapping
input double          InpORBBufferPoints = 5.0;             // Close must clear the range boundary by this buffer
input double          InpORBMinBodyRatio = 0.45;            // Minimum breakout candle body/range
input double          InpORBMinCloseLocation = 0.72;        // Bull close near high; bear close near low
input double          InpORBMinVolumeRatio = 1.20;          // Breakout tick volume / preceding 20-bar average
input double          InpORBMinRangePoints = 0.0;           // 0 disables minimum range filter
input double          InpORBMaxRangePoints = 0.0;           // 0 disables maximum range filter
input double          InpORBMinRoomToHTFLevelPoints = 0.0;   // 0 disables prior D1/W1 level proximity filter
input double          InpORBScoreBonus = 8.0;               // Bounded directional evidence bonus, not an independent entry

input group "=== SPREAD COST INTELLIGENCE ===";
input bool   InpUseSpreadCostIntelligence = true;
input int    InpSpreadCostMinSamples       = 20;
input int    InpExecutionStressMaxSampleAgeSeconds = 86400; // Maximum age for empirical entry/exit slippage samples
input double InpSpreadCostMaxCostToGross  = 0.25;
input double InpSpreadCostMaxSpreadToAtr  = 0.15;

input group "=== GAP HOUR CONTINUOUS EXECUTION ===";
input bool   InpGapContinuousExecutionEnabled = true; // Continuously classify spread conditions; all entries use the adaptive market-state gate
input int    InpGapContinuousMinSpreadSamples = 20; // Valid rolling observations required before new entries are permitted
input double InpGapContinuousNormalizationMultiple = 1.5; // Current spread must remain within this multiple of the rolling baseline
input group "=== GAP HOUR OBSERVATION ===";
input bool   InpGapUnlimitedLeverageVerified = false; // Enable only after verifying broker policy for this account and symbol
input bool   InpGapLeverageEligibilityVerified = false; // Enable only after confirming this account meets broker eligibility
input bool   InpGapCommissionScheduleVerified = false; // Enable only after confirming round-trip commission from broker tariff
input int    InpGapReopenStaleSeconds = 3600; // Quote outage duration required before classifying a market reopening
input int    InpGapReopenObservationSeconds = 3600; // Observation window after a detected reopening
input int    InpGapQuoteFreshnessMs = 2000; // Maximum quote age for a valid live observation
input int    InpGapObservationIntervalSeconds = 5; // Persist one observation at this interval
input int    InpGapAnalyticsSummaryIntervalSeconds = 900; // Refresh time-of-week summary every 15 minutes
input group "=== GAP HOUR POST-GAP QUALIFICATION (SIGNAL ONLY) ===";
input bool   InpGapPostGapSignalEnabled = false; // Qualify post-gap continuation; no order is sent by this module
input double InpGapPostGapMinPoints = 0.0; // Symbol-specific M1 open gap threshold; zero disables qualification
input int    InpGapPostGapWaitSeconds = 90; // Monotonic wait after the M1 gap is detected
input int    InpGapPostGapMaxAgeSeconds = 300; // Expire stale post-gap candidates
input double InpGapPostGapMaxSpreadPoints = 15.0; // Absolute spread ceiling after the wait
input double InpGapSpreadNormalizationMultiple = 1.5; // Current spread must also normalize to rolling 100-tick baseline
input double InpGapPostGapMinFollowThroughPoints = 5.0; // Minimum price displacement beyond prior close in gap direction
input double InpGapPostGapMinSweepPenetrationPoints = 5.0; // Minimum penetration beyond prior close to classify a failed gap
input bool   InpGapPostGapAllowSweepReversal = true; // Expose a separately labelled sweep-reversal candidate
input bool   InpGapRolloverSignalEnabled = false; // Observe rollover spread spikes; direction is not inferred from spread
input int    InpGapRolloverStartMinute = 0; // Broker-server minute of day, 0-1439; equal start/end disables window
input int    InpGapRolloverEndMinute = 0; // Broker-server minute of day, 0-1439
input double InpGapRolloverSpikeMultiple = 3.0; // Current spread / prior rolling baseline

input group "=== RISK ENGINE ===";
input double         InpDailyLossLimitPercent   = 8.0;    // Daily loss limit (%) - stops session when hit
input int            InpMaxConsecutiveLosses    = 0;      // 0 disables the arbitrary loss-streak trade-count lockout; survival and execution controls remain active
input int            InpMaxFlipsPerDay          = 0;       // 0 = no fixed daily flip-count cap; every opportunity must still pass all risk gates
input int            InpMaxTradesPerRollingPeriod = 0;       // 0 = no fixed rolling trade-count cap; safety controls remain active
input int            InpRollingPeriodSeconds    = 300;     // Rolling window length, seconds
input double         InpMaxSpreadPoints         = 250;     // Max acceptable spread, points
input double         InpMaxSlippagePoints       = 30;      // Max acceptable slippage, points
input double         InpMinFreeMarginPercent    = 150.0;   // Existing minimum margin-level gate
input double         InpEmergencyMarginLevel     = 150.0;   // Close this EA's managed position below this broker margin level
input double         InpWeeklyLossLimitPercent  = 15.0;    // Weekly loss limit (%), Monday-anchored - stops the week when hit
input double         InpBrokerStopOutBufferPercent = 100.0; // Keep projected margin level this many percentage points above broker call/stop-out thresholds
input int            InpMaxExecutionFailures    = 5;        // Max consecutive order-send failures before blocking new entries

input group "=== EXECUTION MODE & EMERGENCY CONTROLS ===";
input ENUM_AX_EXECUTION_MODE InpExecutionMode = AX_EXEC_ANALYSIS_ONLY; // ANALYSIS_ONLY sends no orders at all - see EmergencyControls.mqh
input bool InpEnableAsyncPortfolioSubmission = false; // Diagnostic override for non-live execution only. LIVE always uses asynchronous submission.
input group "=== MACRO SWING HOLDING (ADVISORY ONLY) ===";
input string InpMacroBridgeUrl = ""; // HTTPS bridge base URL; add exact host to MT5 WebRequest allowlist
input string InpMacroBridgeKey = ""; // Dedicated x-bridge-key, never reuse the risk-coordinator key
input int InpMacroRefreshSeconds = 300; // Poll outside the tick path
input int InpMacroRequestTimeoutMs = 5000;
input bool InpEnableDashboardTelemetry = true; // Authenticated, read-only portfolio snapshots to the dashboard bridge
input int InpDashboardTelemetryRefreshSeconds = 5; // Timer-side publish interval; never runs in OnTick
input int InpDashboardTelemetryTimeoutMs = 1000; // Short bounded timeout; publisher runs after campaign management
input int InpMacroEvidenceMaxAgeSeconds = 1209600; // 14 days
input int InpMacroMinimumHistorySamples = 8;
input double InpMacroMinimumConfidence = 50.0;

input group "=== DISTRIBUTED ACCOUNT RISK COORDINATOR ===";
input string InpRiskCoordinatorUrl = ""; // HTTPS base URL for the persistent risk service
input string InpRiskCoordinatorKey = ""; // Secret from the server environment; never share .set files containing this value
input int    InpRiskCoordinatorTimeoutMs = 3000; // Fail-closed request timeout, milliseconds
input bool           InpEnableTrading           = true;    // Master trading switch - false blocks ALL new entries (existing positions still managed)
input bool           InpEnableLong              = true;    // false blocks new BUY entries specifically
input bool           InpEnableShort             = true;    // false blocks new SELL entries specifically

input group "=== SIGNAL SCORE ===";
input double         InpMinScoreToAct           = 60.0;    // Min BUY/SELL score required to act
input double         InpMinGapToAct             = 15.0;    // Min BUY-SELL gap required to act

input group "=== ENTRY ===";
input double         InpMinConfidenceToEnter    = 65.0;    // Min confidence % to open a new position

input group "=== FLIPDEMON REVERSAL ===";
input int            InpFlipRequiredConfirmations = 3;     // Consecutive confirming ticks required to flip
input double         InpFlipMinConfidence       = 70.0;    // Min confidence % required to confirm a flip

input group "=== ANTI-CHOP ===";
input int            InpAntiChopBaseCooldownSec = 20;      // Base cooldown after a chop-triggering event
input int            InpAntiChopMaxCooldownSec  = 1800;    // Max cooldown ceiling, seconds

input group "=== EXIT / PROFIT MANAGEMENT ===";
input double         InpEmergencySlPoints       = 300;     // Emergency stop-loss distance, points
input int            InpMaxHoldSeconds          = 0;       // Expected holding horizon for execution-quality modelling only, never a timed exit
input bool           InpUseAtrStops             = true;    // Widen the emergency SL by ATR when volatility warrants it
input double          InpAtrStopMultiplier      = 1.8;     // ATR multiple compared against the fixed SL floor

input group "=== HIGHER-TIMEFRAME CONFLUENCE ===";
input ENUM_TIMEFRAMES InpHtfTimeframe           = PERIOD_H1; // Higher timeframe used for the confluence filter
input bool            InpRequireHtfConfluence   = true;      // Block entries that fight a clear HTF trend
input double          InpHtfMinR2ToBlock        = 0.35;      // HTF R^2 below this = no clear HTF opinion, don't block
input bool            InpRequireH4TrendFilter    = true;      // Require closed H4 price/EMA400 slope agreement with W1/D1
input double          InpH4BreakoutScoreBonus     = 8.0;       // Bounded score bonus for a confirmed H4 20-bar range breakout

input group "=== SESSION / ROLLOVER FILTER ===";
input int             InpSessionStartHour       = 0;   // Broker-time session start hour (0-23); equal to end = no restriction
input int             InpSessionEndHour         = 0;   // Broker-time session end hour (0-23)
input int             InpAvoidRolloverMinutes   = 5;   // Minutes around broker midnight to avoid (spread spikes)
input bool            InpGapHourBypassSessionHours = false; // Let qualified Gap Hour setups ignore the ordinary session-hour window
input bool            InpGapHourAllowRollover      = false; // Explicitly permit Gap Hour entries inside the rollover avoidance window

input group "=== ADAPTIVE TUNING ===";
input bool            InpAdaptiveTuning         = true;   // Nudge the confidence bar from trailing live performance
input int             InpAdaptiveLookbackTrades = 20;     // Trades considered for the adaptive read
input double          InpAdaptiveMinMultiplier  = 0.85;   // Floor on the adaptive confidence multiplier
input double          InpAdaptiveMaxMultiplier  = 1.25;   // Ceiling on the adaptive confidence multiplier

input group "=== EXECUTION ===";
input ulong          InpMagicNumber             = 24091500; // Magic number
input int            InpDeviationPoints         = 20;       // Min allowed price deviation, points (floor)
input double          InpDeviationSpreadMultiplier = 1.5;   // Deviation also scales to spread*this, whichever is larger
input group "=== HFT EXECUTION TRANSPORT GUARD ===";
input bool InpEnableExecutionTransportGuard = true; // Block new orders during repeated broker transport failures; never blocks exits
input int InpExecutionCriticalFailureThreshold = 3; // Critical broker failures required inside the rolling window
input int InpExecutionAnomalyWindowSeconds = 60; // Rolling broker transport failure window
input int InpHftLatencyMinimumSamples = 20; // Minimum completed execution calls before tail-latency feedback is active
input double InpHftLatencyDegradationMultiple = 3.0; // P95-to-P50 deterioration ratio
input ulong InpHftLatencyMinimumExcessMicroseconds = 500000; // Required P95 excess above median, microseconds
input int InpHftLatencyRecoveryProbeSeconds = 15; // Half-open retry window after a slow execution call
input int            InpMaxExecRetries          = 2;        // Legacy compatibility; in-call retries disabled

input group "=== LIVE EXECUTION QUALITY ===";
input int             InpMaxFillLatencyMs        = 800;     // Fill considered "slow" past this, ms
input int             InpMaxConsecutivePoorFills = 4;       // Kill switch after this many consecutive slow/high-slippage fills

input group "=== STATISTICS / GATE ===";
input int            InpMinTradesForGateSignal  = 20;      // Min trades before the gate reports anything but INSUFFICIENT_DATA
input int            InpMinTradesForValidation  = 100;     // Min trades before VALIDATED is possible
input double         InpMaxAcceptableDrawdownPct= 15.0;    // Max drawdown % still compatible with VALIDATED

input group "=== MISC ===";
input ENUM_TIMEFRAMES InpRegimeTimeframe        = PERIOD_M1; // Timeframe used for regime/liquidity structure
input bool            InpShowDashboard          = true;      // Show on-chart dashboard
input bool            InpCloseAllOnKill         = true;      // Close open position when kill switch activates
input bool            InpVerboseLogging         = false;     // Verbose diagnostic logging (keep off live)
input int             InpMaxConsecutiveExecFailures = 3;     // Consecutive execution failures before auto-kill

input group "=== REGIME INTELLIGENCE (ANALYSIS ONLY) ===";
input bool            InpEnableRegimeClassificationAnalysis = true; // Observe R1-R8 classifications; never gates orders
input bool            InpEnableRegimeResearchJournal = true; // Persist one research row per completed regime bar; never gates orders
input string          InpMacroReferenceSymbol = ""; // Optional broker-specific cross-asset symbol; blank means unavailable
input int             InpRegimePersistenceBars = 5; // Completed bars required before a trend is called persistent
input double          InpRegimePersistenceStability = 70.0; // Direction-sign stability floor, percent
input double          InpRegimePersistenceMomentum = 0.70; // Existing momentum persistence floor
input double          InpRegimeShockAccelPct = 60.0; // ATR acceleration threshold for volatility-shock classification

input group "=== ADVANCED TREND SUITE (ANALYSIS ONLY) ===";
input bool            InpEnableAdvancedTrendSuite = true;
input ENUM_TIMEFRAMES InpAdvancedSignalTimeframe = PERIOD_H1;
input int             InpAlphaTrendPeriod = 14;
input double          InpAlphaTrendMultiplier = 1.0;
input int             InpMfiPeriod = 14;
input int             InpSlingshotFastEMA = 38;
input int             InpSlingshotSlowEMA = 62;
input int             InpChandelierLookback = 22;
input int             InpChandelierAtrPeriod = 22;
input double          InpChandelierAtrMultiplier = 3.0;
input double          InpShadowRiverSensitivityPoints = 100.0;
input double          InpShadowRiverReversalMultiplier = 2.0;
input group "=== MULTI-TIMEFRAME MOVING AVERAGE CONSENSUS ===";
input bool            InpEnableMultiTimeframeMA = true;
input int             InpMultiTimeframeMAPeriod = 20;
input int             InpMultiTimeframeMAHistoryBars = 160;
input double          InpUltimateMFIBuyThreshold = 20.0;
input double          InpUltimateMFIOverboughtThreshold = 80.0;
input double          InpUltimateMFIAlertScoreWeight = 4.0;
input ENUM_TIMEFRAMES InpOpenCloseCrossTimeframe = PERIOD_H2;
input int             InpOpenCloseCrossPeriod = 14;
input double          InpOpenCloseCrossScoreWeight = 4.0;

//====================================================================
// GLOBAL ENGINE OBJECTS
//====================================================================
CMultiSymbolPortfolioContext g_multiSymbolPortfolio;
ulong g_lastPortfolioSlowTimerUs=0;
CMultiSymbolExecutionRouter g_multiSymbolExecutionRouter;
CMultiSymbolPaperExecution g_multiSymbolPaperExecution;
datetime g_multiSymbolLastScanReport=0;
CBrokerCompatibility  g_brokerCompatibility;
SAxBrokerCompatibilitySnapshot g_brokerSnapshot;
CMarketExecutionProfile g_marketExecutionProfile;
CMarketData          g_md;
CMarketSnapshotRecorder g_marketSnapshotRecorder;
CSpreadCostIntelligence g_spreadCost;
CSpreadCostIntelligence g_portfolioSpreadCostStreams[];
string g_portfolioSpreadCostSymbols[];
long g_portfolioSpreadLastTickMsc[];
int g_portfolioSpreadCostCount=0;
CExecutionQualityJournal g_portfolioExecutionQualityJournals[];
bool g_portfolioExecutionQualityJournalReady[];
CExecutionStressEstimator g_executionStressEstimator;
CGapIntelligenceEngine g_gapIntelligence;
CGapExecutionEngine g_gapExecution;
SAxGapExecutionSignal g_gapExecutionSignal;
SAxGapMarketCondition g_gapMarketCondition;
ENUM_AX_GAP_MARKET_STATE g_gapMarketLastState=AX_GAP_MARKET_INVALID;
ENUM_AX_GAP_EXEC_STATE g_gapExecutionLastState=AX_GAP_EXEC_IDLE;
CGapObservationJournal g_gapJournal;
CGapWindowAnalytics g_gapAnalytics;
bool g_gapAnalyticsReady=false;
datetime g_gapLastAnalysisTime=0;
datetime g_gapLastSummaryTime=0;
bool g_gapJournalReady=false;
datetime g_gapLastJournalTime=0;
SAxGapSnapshot g_gapSnapshot;
long g_gapLastQuoteTimeMsc=0;
datetime g_gapReopenUntil=0;
bool g_gapObservationInitialized=false;
CMomentumEngine       g_mom;
CMicrostructureEngine g_micro;
CHawkesEventIntensityEngine g_hawkesEventIntensity;
SAxHawkesSnapshot g_hawkesSnapshot;
CLiquidityEngine      g_liq;
CRegimeEngine         g_regime;
CRegimeEngine         g_regimeHtf;
CMacroRegimeEngine    g_macroRegime;
CVolatilityEngine     g_volatility;
CRegimeIntelligenceEngine g_regimeIntelligence;
CRegimeClassifierEngine g_regimeClassifier;
CShadowRiverEngine g_shadowRiver;
CAlphaTrendEngine g_alphaTrend;
CMFIEngine g_mfi;
CSlingshotEMAEngine g_slingshot;
CChandelierExitEngine g_chandelier;
COpenCloseCrossEngine g_openCloseCross;
CUltimateTrendAlphaEngine g_ultimateTrendAlpha;
CMultiTimeframeMAEngine g_multiTimeframeMA;
CAdaptiveMarketRegimeEngine g_adaptiveMarketRegime;
CExecutionFeedbackEngine g_executionFeedback;
SAxRegimeIntelligence g_regimeIntelSnapshot;
SAxRegimeClassification g_regimeClassification;
CRegimeResearchJournal g_regimeJournal;
bool                  g_regimeJournalReady = false;
bool                  g_volatilityReady = false;
bool                  g_regimeClassificationAvailable = false;
CStructureEngine      g_structure;
CStructuralMomentumIntelligence g_structuralMomentum;
bool g_structuralMomentumReady=false;
CStructureEngine      g_holdingStructureW1;
CStructureEngine      g_holdingStructureD1;
CStructureEngine      g_holdingStructureH4;
CStructureEngine      g_holdingStructureH1;
CMultiSymbolMacroHoldingRegistry g_multiSymbolMacroHolding;
SAxMacroSwingAssessment g_macroHoldingAssessment;
bool g_macroHoldingAssessmentReady=false;
int g_macroHoldingDirection=AX_MACRO_SWING_DIR_NEUTRAL;
string g_macroHoldingLastLoggedReason="";
datetime g_holdingW1Bar=0;
datetime g_holdingD1Bar=0;
datetime g_holdingH4Bar=0;
datetime g_holdingH1Bar=0;
CPurePriceAction      g_purePriceAction;
bool                  g_purePriceActionReady = false;
CW1InstitutionalDirection g_w1Institutional;
CD1InstitutionalLevels g_d1Institutional;
CInstitutionalEvidenceAdapter g_institutionalEvidenceAdapter;
CEvidenceArbitrationEngine g_evidenceArbitrator;
CPremiumDiscountEngine g_premiumDiscount;
CMarketMakerModelEngine g_marketMakerModel;
CAxOnnxIntelligenceEngine g_onnxIntelligence;
COpenAIIntelligenceBridge g_openAiBridge;
bool g_openAiReady=false;
datetime g_openAiLastSubmitAt=0;
datetime g_openAiLastPollAt=0;
int g_openAiNextSymbolIndex=0;
string g_openAiSubmittedSymbols[];
datetime g_openAiSubmittedBars[];
CFairValueGapEngine g_fvg;
COrderBlockEngine g_orderBlock;
CDailyExtremeProjectionEngine g_dailyExtremeProjection;
CH4TrendBreakoutEngine g_h4TrendBreakout;
CCompositeDirectionEngine g_compositeDirection;
CVPMACDEngine         g_vpMacd;
CNewsDefenseEngine    g_newsDefense;
CSignalScorer         g_scorer;
CFlipEngine           g_flip;
CAntiChopEngine       g_chop;
CRiskEngine           g_risk;
CMultiSymbolRiskRegistry g_multiSymbolRiskRegistry;
CMarginGuard           g_marginGuard;
CAccountRiskCalculator g_accountRisk;
CAccountRiskCoordinator g_accountRiskCoordinator;
CDistributedRiskCoordinator g_distributedRiskCoordinator;
CEmergencyControls    g_emergency;
CEntryEngine          g_entryEngine;
CExecutionEligibility g_executionEligibility;
CTradeLifecycle        g_tradeLifecycle;
CExecutionEngine      g_exec;
CExecutionLatencyProfiler g_executionLatency;
CExecutionQualityJournal g_executionQualityJournal;
CExecutionMarkout       g_executionMarkout;
CExecutionAnomalyMonitor g_executionAnomalyMonitor;
bool g_executionQualityJournalReady=false;
CAxIQ200Telemetry g_iq200Telemetry;
bool g_iq200TelemetryReady=false;
CDashboardTelemetryPublisher g_dashboardTelemetry;
bool g_dashboardTelemetryReady=false;
CExitEngine           g_exit;
CSniperEngine         g_sniper;
CPrecisionEntryEngine g_precisionEntry;
bool g_precisionEntryReady=false;
COrderFlowEngine      g_orderFlow;
CHasbrouckImpact     g_hasbrouckImpact; // Bounded quote-return/signed-flow VAR; no trade authority
CReflexiveMetrics     g_reflexiveMetrics;
SAxReflexiveSnapshot  g_reflexiveSnapshot;
bool                  g_reflexiveMetricsReady=false;
MqlRates              g_reflexiveRates[];
bool                  g_reflexiveRatesReady=false;
CBrokenPegDetector    g_brokenPegDetector;
SAxBrokenPegSnapshot  g_brokenPegSnapshot;
bool                  g_brokenPegDetectorReady=false;
MqlRates              g_brokenPegRates[];
bool                  g_brokenPegRatesReady=false;
CVolumeProfileEngine  g_volProfile;
CFootprintEngine      g_footprint;
CPulseEngine          g_pulse;
CHeatmapEngine        g_heatmap;
CAdaptiveFlipEngine   g_afe;
CAdaptiveSurvivalCapacity g_adaptiveSurvivalCapacity;
CAccountFlipEngine    g_accountFlip;
CAccountFlipCapitalLedger g_accountFlipCapitalLedger;
CAccountFlipCapitalLedgerV2 g_accountFlipCapitalLedgerV2;
bool g_accountFlipCapitalLedgerV2ShadowReady=false;
COpportunityRiskAllocator g_opportunityRiskAllocator;
CHybridLotSizeIntelligence g_hybridLotSizer;
CVWAPEngine           g_vwap;
CMultiSymbolVWAPRegistry g_multiSymbolVwap; // independent closed-bar VWAP authority for every portfolio symbol
CMultiSymbolAdvancedVWAPRegistry g_multiSymbolAdvancedVwap;
SAxAdvancedVwapSnapshot g_advancedVwapSnapshot;
bool g_advancedVwapReady=false;
CVWAPResidualSampler  g_vwapResidualSampler;
COrnsteinUhlenbeckResearch g_ouResearch;
SAxOUResult           g_ouResearchResult;
ENUM_AX_OU_STATE      g_lastOuResearchState = AX_OU_INSUFFICIENT_DATA;
bool                  g_ouResearchReady = false;
CContinuationIntelligence g_continuationIntelligence;
datetime g_lastContinuationDiagnosticBar=0;
CAdvancedSessionORBEngine g_advancedSessionOrb;
datetime g_lastOrbDiagnosticBar=0;
CTradeAutopsy         g_autopsy;
CStatistics           g_stats;
CAccuracyEngine       g_accuracy;
CDashboard            g_dash;
CTradeReconciler       g_tradeReconciler;
CMultiSymbolRestartRecovery g_restartRecovery;
CMultiSymbolCampaignIntentRegistry g_multiSymbolCampaignIntentRegistry;
CCampaignDealFillJournal g_campaignDealFillJournal;
CMultiSymbolEntryController g_multiSymbolEntryController;
CMultiSymbolBrokerPreflight g_multiSymbolBrokerPreflight;
bool g_multiSymbolCampaignIntentReady=false;
bool g_campaignIntentRecoveryBlocked=true;
CMultiSymbolVirtualExitRegistry g_virtualExitRegistry;
CMultiSymbolHedgingPartialCloseLedger g_hedgingPartialCloseLedger;
bool g_hedgingPartialLedgerReady=false;
CMultiSymbolHedgingFullCloseLedger g_hedgingFullCloseLedger;
bool g_hedgingFullCloseLedgerReady=false;
CPyramidEngine         g_pyramidEngine; // calculation engine; pyramid add execution remains separately opt-in and disabled by default
CMultiSymbolPyramidEngineRegistry g_multiSymbolPyramidEngines; // one H1 trend/ATR engine per configured symbol
bool g_multiSymbolPyramidEnginesReady=false;
CMultiSymbolPyramidCampaignRegistry g_pyramidCampaignRegistry; // portfolio-owned symbol-partitioned durable campaign state
CHedgingPositionManager g_hedgingPositionManager;
CHedgingCampaignLifecycle g_hedgingCampaignLifecycle;
CHedgingPyramidLegRegistrar g_hedgingPyramidLegRegistrar;
CMultiSymbolPositionStateRegistry g_positionStateRegistry; // portfolio-owned symbol-partitioned durable state keyed by broker POSITION_IDENTIFIER
bool g_positionStateRegistryReady=false;
bool g_hedgingLifecycleLock=false; // sticky fail-closed lock after multiple live legs are detected
bool                   g_virtualExitInitialized = false;
bool                   g_virtualExitReady = false; // persistence and broker-state reconciliation must both be verified
bool                   g_recoveryInitialized = false;
bool                   g_recoveryReady = false; // false means new entries are blocked; existing positions remain managed
bool                   g_nettingReversalQuarantined = false; // broker reversed the net position; stale campaign state must never manage the new side
bool                   g_accountRiskIntegrityLock = false; // post-fill breach/unknown exposure; cleared only by a clean broker rescan
bool                   g_distributedRecoveryPending = false;
bool                   g_distributedNoSendPending = false;
bool                   g_portfolioFillReconciliationBlocked = false;
bool                   g_distributedRejectedCallbackPending = false; // matching definitive request rejection waits for timer-side broker snapshot // unresolved terminal reservation or startup snapshot; timer retries while all new entries stay blocked
bool                   g_accountRiskReconciliationPending = false;
ulong                  g_unmanagedPortfolioOrderTickets[]; // deferred broker cancellation queue, never a fixed position cap
 // any broker transaction dirties the account-wide exposure snapshot
bool                   g_pyramidReady = false; // broker history and durable campaign registry must reconcile before any future scale-in path
bool                   g_pyramidReconcilePending = false; // a confirmed entry deal waits for live-position and protective-stop reconciliation
datetime               g_lastPyramidDecisionBar = 0; // one evaluation per completed H1 bar, never one per tick
datetime               g_lastAdvancedSignalBar = 0;

SAxPositionState      g_posState;
bool                  g_haveOpenPosition = false;
ulong                 g_positionIdentifier = 0; // POSITION_IDENTIFIER retained for history lookup

ENUM_AX_ENGINE_STATE  g_engineState = AX_ENGINE_ACTIVE;
datetime              g_lastBarTime = 0;
datetime              g_lastHtfBarTime = 0;
int                   g_consecutiveExecFailures = 0;
double                g_adaptiveConfMultiplier = 1.0;
// the score actually acted on this tick, AFTER AxApplyOrderFlowBonus - CSignalScorer's own Last()
// only ever holds the PRE-bonus reading, so the dashboard reads this instead to show what really
// drove the decision rather than a stale, lower-confidence number that silently diverges from it
SAxScore              g_lastScore;

// VWAP Trend Engine readings, refreshed once per new bar (same cadence as regime/liquidity) -
// g_vwapValue is -1 when unavailable, g_vwapTrend is "NEUTRAL" in that case (never fabricated)
double                g_vwapValue = -1.0;
double                g_lastApprovedRiskPercent = 0.0; // Sizing telemetry only, never a risk ceiling.
string                g_vwapTrend = "NEUTRAL";
double                g_lastClosedBarClose = 0.0;

//--- live execution-quality tracking: a demo feed rarely shows meaningful slippage or fill    ---
//--- latency, so these only really start to matter once running on a live account. Tracked    ---
//--- separately from g_consecutiveExecFailures (hard broker errors) because a "successful" but ---
//--- badly-slipped or slow fill is its own live-only warning sign that a fresh entry gets past. ---
int                   g_consecutivePoorFills = 0;
bool                  g_isLiveAccount = false;
double                g_sumSlippagePts = 0;
double                g_sumLatencyMs = 0;
int                   g_fillCount = 0;
int                   g_poorFillsToday = 0;
datetime              g_lastStatsDay = 0;

//--- pending entry intent: decision made on tick N, re-verified and executed on a later tick ---
bool                  g_pendingActive = false;
SAxScore              g_pendingScore;
datetime              g_pendingTime = 0;
#define AX_PENDING_MAX_AGE_SEC 2

//--- accuracy-engine registration throttle: sample at most once per direction-state or once ---
//--- per second, rather than every tick a decisive signal persists (avoids saturating the    ---
//--- accuracy ring buffer on fast-ticking symbols before longer horizons can resolve)         ---
ENUM_AX_DIR           g_lastAccSignalDir = AX_DIR_NONE;
datetime              g_lastAccSignalTime = 0;

//====================================================================
// SWING HOLDING AUTHORITY
//====================================================================
// Independent readers consume completed bars. W1, D1 and H4 jointly
// govern campaign invalidation. H1 is supporting evidence only.
// M15/tick momentum, microstructure, VWAP and score changes cannot
// independently terminate a swing campaign.
void AxUpdateHoldingStructures(void)
  {
   datetime bar=iTime(_Symbol,PERIOD_W1,0);
   if(bar>0 && bar!=g_holdingW1Bar)
     { g_holdingW1Bar=bar; g_holdingStructureW1.Update(); }
   bar=iTime(_Symbol,PERIOD_D1,0);
   if(bar>0 && bar!=g_holdingD1Bar)
     { g_holdingD1Bar=bar; g_holdingStructureD1.Update(); }
   bar=iTime(_Symbol,PERIOD_H4,0);
   if(bar>0 && bar!=g_holdingH4Bar)
     { g_holdingH4Bar=bar; g_holdingStructureH4.Update(); }
   bar=iTime(_Symbol,PERIOD_H1,0);
   if(bar>0 && bar!=g_holdingH1Bar)
     { g_holdingH1Bar=bar; g_holdingStructureH1.Update(); }
  }

void AxUpdateMacroHoldingAssessment(const string symbol,const ENUM_AX_DIR heldDirection)
  {
   // Clear the previous symbol's result before every lookup. A missing adapter
   // or failed refresh must never let another symbol inherit stale macro evidence.
   g_macroHoldingAssessment.advisoryDirection=AX_MACRO_SWING_DIR_NEUTRAL;
   g_macroHoldingAssessment.supportingCount=0;
   g_macroHoldingAssessment.opposingCount=0;
   g_macroHoldingAssessment.supportingScore=0.0;
   g_macroHoldingAssessment.opposingScore=0.0;
   g_macroHoldingAssessment.macroAligned=false;
   g_macroHoldingAssessment.macroOpposed=false;
   g_macroHoldingAssessment.dataQualified=false;
   g_macroHoldingAssessment.latestPublicationTime=0;
   g_macroHoldingAssessment.reason="MACRO_EVIDENCE_UNAVAILABLE_OR_STALE";
   g_macroHoldingAssessmentReady=false;
   g_macroHoldingDirection=AX_MACRO_SWING_DIR_NEUTRAL;
   if(heldDirection!=AX_DIR_BUY && heldDirection!=AX_DIR_SELL)
      return;
   int direction=(heldDirection==AX_DIR_BUY)?AX_MACRO_SWING_DIR_BULLISH:
                                                AX_MACRO_SWING_DIR_BEARISH;
   g_macroHoldingDirection=direction;
   SAxMacroSwingAssessment assessment;
   if(!g_multiSymbolMacroHolding.Evaluate(symbol,direction,TimeCurrent(),assessment))
      return;
   g_macroHoldingAssessment=assessment;
   g_macroHoldingAssessmentReady=assessment.dataQualified;
   g_macroHoldingDirection=direction;
   if(assessment.reason!=g_macroHoldingLastLoggedReason)
     {
      PrintFormat("AUTOPSY X MACRO HOLDING: symbol=%s direction=%s qualified=%s aligned=%s opposed=%s support=%d/%.2f oppose=%d/%.2f publication=%s reason=%s. Advisory only; W1/D1/H4 retain exit authority.",
         symbol,heldDirection==AX_DIR_BUY?"BUY":"SELL",
         assessment.dataQualified?"yes":"no",
         assessment.macroAligned?"yes":"no",
         assessment.macroOpposed?"yes":"no",
         assessment.supportingCount,assessment.supportingScore,
         assessment.opposingCount,assessment.opposingScore,
         assessment.latestPublicationTime>0?
            TimeToString(assessment.latestPublicationTime,TIME_DATE|TIME_MINUTES):"NONE",
         assessment.reason);
      g_macroHoldingLastLoggedReason=assessment.reason;
     }
  }

bool AxHoldingThesisInvalidated(const ENUM_AX_DIR heldDirection)
  {
   AxUpdateMacroHoldingAssessment(_Symbol,heldDirection);
   // Missing history is not a trading signal. Valid neutral/mixed reads are.
   if(!g_holdingStructureW1.SnapshotValid() ||
      !g_holdingStructureD1.SnapshotValid() ||
      !g_holdingStructureH4.SnapshotValid())
      return(false);
   ENUM_AX_STRUCT_TREND w1=g_holdingStructureW1.Trend();
   ENUM_AX_STRUCT_TREND d1=g_holdingStructureD1.Trend();
   ENUM_AX_STRUCT_TREND h4=g_holdingStructureH4.Trend();
   int alignedStructureCount=0;
   int opposingStructureCount=0;
   if(heldDirection==AX_DIR_BUY)
     {
      if(w1==AX_STRUCT_TREND_BULLISH) alignedStructureCount++;
      else if(w1==AX_STRUCT_TREND_BEARISH) opposingStructureCount++;
      if(d1==AX_STRUCT_TREND_BULLISH) alignedStructureCount++;
      else if(d1==AX_STRUCT_TREND_BEARISH) opposingStructureCount++;
      if(h4==AX_STRUCT_TREND_BULLISH) alignedStructureCount++;
      else if(h4==AX_STRUCT_TREND_BEARISH) opposingStructureCount++;
     }
   else if(heldDirection==AX_DIR_SELL)
     {
      if(w1==AX_STRUCT_TREND_BEARISH) alignedStructureCount++;
      else if(w1==AX_STRUCT_TREND_BULLISH) opposingStructureCount++;
      if(d1==AX_STRUCT_TREND_BEARISH) alignedStructureCount++;
      else if(d1==AX_STRUCT_TREND_BULLISH) opposingStructureCount++;
      if(h4==AX_STRUCT_TREND_BEARISH) alignedStructureCount++;
      else if(h4==AX_STRUCT_TREND_BULLISH) opposingStructureCount++;
     }
   else
      return(false);

   // Two aligned structures preserve the thesis. Fewer than two aligned and
   // fewer than two opposing means the original trend has died. A two-of-three
   // reversal is held for macro confirmation; unanimous opposition exits now.
   if(alignedStructureCount<2 && opposingStructureCount<2)
      return(true);
   return(opposingStructureCount==3);
  }

bool AxMacroConfirmedStructureExit(const ENUM_AX_DIR heldDirection)
  {
   int opposingStructureCount=0;
   int availableStructureCount=0;
   if(!g_holdingStructureW1.SnapshotValid() ||
      !g_holdingStructureD1.SnapshotValid() ||
      !g_holdingStructureH4.SnapshotValid())
      return(false);
   ENUM_AX_STRUCT_TREND w1=g_holdingStructureW1.Trend();
   ENUM_AX_STRUCT_TREND d1=g_holdingStructureD1.Trend();
   ENUM_AX_STRUCT_TREND h4=g_holdingStructureH4.Trend();
   if(w1!=AX_STRUCT_TREND_UNDEFINED) availableStructureCount++;
   if(d1!=AX_STRUCT_TREND_UNDEFINED) availableStructureCount++;
   if(h4!=AX_STRUCT_TREND_UNDEFINED) availableStructureCount++;
   // A missing timeframe is unavailable, not an opposing vote.
   if(availableStructureCount<2)
      return(false);
   if(heldDirection==AX_DIR_BUY)
     {
      if(w1==AX_STRUCT_TREND_BEARISH) opposingStructureCount++;
      if(d1==AX_STRUCT_TREND_BEARISH) opposingStructureCount++;
      if(h4==AX_STRUCT_TREND_BEARISH) opposingStructureCount++;
     }
   else if(heldDirection==AX_DIR_SELL)
     {
      if(w1==AX_STRUCT_TREND_BULLISH) opposingStructureCount++;
      if(d1==AX_STRUCT_TREND_BULLISH) opposingStructureCount++;
      if(h4==AX_STRUCT_TREND_BULLISH) opposingStructureCount++;
     }
   else
      return(false);
   return(AxMacroConfirmsStructuralReversal(g_macroHoldingAssessment,
                                             opposingStructureCount));
  }

// Margin utilisation is selected independently from strategy aggression and stop-loss risk.
double AxMarginUsageLimitForProfile(void)
  {
   if(InpMarginProfile==AX_MARGIN_LOW)      return(5.0);
   if(InpMarginProfile==AX_MARGIN_MEDIUM)   return(50.0);
   if(InpMarginProfile==AX_MARGIN_MAXIMUM)  return(100.0);
   return(0.0); // invalid profile fails closed
  }

// Maximum additional margin permitted by the selected account utilisation profile.
// The budget is capped by actual free margin and never assumes leverage.
bool AxAdditionalMarginBudgetMoney(double &budget,string &reason)
  {
   budget=0.0;
   reason="";
   double equity=AccountInfoDouble(ACCOUNT_EQUITY);
   double usedMargin=AccountInfoDouble(ACCOUNT_MARGIN);
   double freeMargin=AccountInfoDouble(ACCOUNT_MARGIN_FREE);
   double limitPct=AxMarginUsageLimitForProfile();
   if(!MathIsValidNumber(equity) || equity<=0.0 ||
      !MathIsValidNumber(usedMargin) || usedMargin<0.0 ||
      !MathIsValidNumber(freeMargin) || freeMargin<0.0 ||
      !MathIsValidNumber(limitPct) || limitPct<=0.0 || limitPct>100.0)
     {
      reason="MARGIN_PROFILE_OR_ACCOUNT_SNAPSHOT_INVALID";
      return(false);
     }
   double profileBudget=equity*limitPct/100.0-usedMargin;
   budget=MathMin(freeMargin,profileBudget);
   if(!MathIsValidNumber(budget) || budget<=0.0)
     {
      budget=0.0;
      reason="MARGIN_PROFILE_BUDGET_EXHAUSTED";
      return(false);
     }
   return(true);
  }

 // Uses broker-reported stop-out settings, not a guessed universal threshold.
 // Money-based stop-out modes are rejected because their thresholds are not
 // directly comparable with a projected margin-level percentage.
bool AxBrokerMarginPreflight(const double requiredMargin,
                             double &projectedUsage,
                             double &projectedLevel,
                             string &reason)
  {
   projectedUsage=1000000.0;
   projectedLevel=0.0;
   reason="";
   double equity=AccountInfoDouble(ACCOUNT_EQUITY);
   double usedMargin=AccountInfoDouble(ACCOUNT_MARGIN);
   double freeMargin=AccountInfoDouble(ACCOUNT_MARGIN_FREE);
   if(!MathIsValidNumber(requiredMargin) || requiredMargin<=0.0 ||
      !MathIsValidNumber(equity) || equity<=0.0 ||
      !MathIsValidNumber(usedMargin) || usedMargin<0.0 ||
      !MathIsValidNumber(freeMargin) || freeMargin<0.0)
     {
      reason="BROKER_MARGIN_ACCOUNT_VALUES_INVALID";
      return(false);
     }
   double additionalMarginBudget=0.0;
   string budgetReason="";
   if(!AxAdditionalMarginBudgetMoney(additionalMarginBudget,budgetReason))
     {
      reason=budgetReason;
      return(false);
     }
   if(requiredMargin>additionalMarginBudget+0.01)
     {
      reason="SELECTED_MARGIN_PROFILE_BUDGET_EXCEEDED";
      return(false);
     }
   ENUM_ACCOUNT_STOPOUT_MODE stopoutMode=(ENUM_ACCOUNT_STOPOUT_MODE)AccountInfoInteger(ACCOUNT_MARGIN_SO_MODE);
   if(stopoutMode!=ACCOUNT_STOPOUT_MODE_PERCENT)
     {
      reason="BROKER_MONEY_BASED_STOPOUT_UNSUPPORTED_FAIL_CLOSED";
      return(false);
     }
   double marginCall=AccountInfoDouble(ACCOUNT_MARGIN_SO_CALL);
   double stopout=AccountInfoDouble(ACCOUNT_MARGIN_SO_SO);
   if(!MathIsValidNumber(marginCall) || !MathIsValidNumber(stopout) ||
      marginCall<0.0 || stopout<0.0 ||
      !MathIsValidNumber(InpBrokerStopOutBufferPercent) || InpBrokerStopOutBufferPercent<0.0)
     {
      reason="BROKER_STOPOUT_THRESHOLDS_INVALID";
      return(false);
     }
   double projectedMargin=usedMargin+requiredMargin;
   projectedUsage=projectedMargin/equity*100.0;
   projectedLevel=(projectedMargin>0.0)?equity/projectedMargin*100.0:1000000.0;
   double brokerFloor=MathMax(marginCall,stopout)+InpBrokerStopOutBufferPercent;
   double requiredLevel=MathMax(InpMinFreeMarginPercent,brokerFloor);
   if(projectedLevel<requiredLevel)
     {
      reason="BROKER_MARGIN_LEVEL_BUFFER_NOT_MET";
      return(false);
     }
   return(true);
  }

//--- sums only OUT deals with a ticket strictly greater than sinceTicketExclusive - lets partial ---
//--- closes and the eventual final close each claim their own slice of a position's deal history ---
//--- with no double count. Filtering by ticket (not DEAL_TIME) matters: MT5 deal time only has    ---
//--- 1-second resolution, so a fast scalper's entry-to-exit could land in the same wall-clock      ---
//--- second - deal tickets are strictly increasing in chronological order regardless.              ---
// Position-scoped close history reader. Unlike the legacy single-campaign wrapper,
// this function has no dependency on g_posState or g_positionIdentifier and can
// reconcile each hedging/pyramid leg independently by stable broker identity.
bool AxFetchCloseFinancialsByIdentifier(const ulong positionIdentifier,
                                        const string expectedSymbol,const ulong expectedMagic,
                                        const ENUM_AX_DIR expectedDirection,
                                        const ulong sinceTicketExclusive,
                                        double &closePrice,double &grossProfit,
                                        double &commission,double &swap,double &fees,
                                        datetime &closeTime,ulong &lastDealTicketOut,
                                        double &closedVolumeOut)
  {
   closePrice=0.0;
   grossProfit=0.0;
   commission=0.0;
   swap=0.0;
   fees=0.0;
   closeTime=0;
   lastDealTicketOut=sinceTicketExclusive;
   closedVolumeOut=0.0;
   if(positionIdentifier==0 || expectedSymbol=="" || expectedMagic==0 ||
      (expectedDirection!=AX_DIR_BUY && expectedDirection!=AX_DIR_SELL) ||
      !HistorySelectByPosition((long)positionIdentifier))
      return(false);

   const long expectedCloseType=(expectedDirection==AX_DIR_BUY)?DEAL_TYPE_SELL:DEAL_TYPE_BUY;
   double weightedCloseValue=0.0;
   bool found=false;
   const int total=HistoryDealsTotal();
   for(int i=0;i<total;i++)
     {
      const ulong dealTicket=HistoryDealGetTicket(i);
      if(dealTicket==0 || dealTicket<=sinceTicketExclusive) continue;
      if((ulong)HistoryDealGetInteger(dealTicket,DEAL_POSITION_ID)!=positionIdentifier)
         return(false);
      if(HistoryDealGetString(dealTicket,DEAL_SYMBOL)!=expectedSymbol ||
         (ulong)HistoryDealGetInteger(dealTicket,DEAL_MAGIC)!=expectedMagic)
         return(false);

      const long entryType=HistoryDealGetInteger(dealTicket,DEAL_ENTRY);
      // A reversal deal mixes closing and opening volume. Its close allocation
      // cannot be inferred from DEAL_VOLUME, so force explicit reconciliation.
      if(entryType==DEAL_ENTRY_INOUT) return(false);
      if(entryType!=DEAL_ENTRY_OUT && entryType!=DEAL_ENTRY_OUT_BY) continue;
      if(HistoryDealGetInteger(dealTicket,DEAL_TYPE)!=expectedCloseType)
         return(false);

      const double dealVolume=HistoryDealGetDouble(dealTicket,DEAL_VOLUME);
      const double dealPrice=HistoryDealGetDouble(dealTicket,DEAL_PRICE);
      const double dealProfit=HistoryDealGetDouble(dealTicket,DEAL_PROFIT);
      const double dealCommission=HistoryDealGetDouble(dealTicket,DEAL_COMMISSION);
      const double dealSwap=HistoryDealGetDouble(dealTicket,DEAL_SWAP);
      const double dealFees=HistoryDealGetDouble(dealTicket,DEAL_FEE);
      if(!MathIsValidNumber(dealVolume) || dealVolume<=0.0 ||
         !MathIsValidNumber(dealPrice) || dealPrice<=0.0 ||
         !MathIsValidNumber(dealProfit) || !MathIsValidNumber(dealCommission) ||
         !MathIsValidNumber(dealSwap) || !MathIsValidNumber(dealFees))
         return(false);

      grossProfit+=dealProfit;
      commission+=dealCommission;
      swap+=dealSwap;
      fees+=dealFees;
      closedVolumeOut+=dealVolume;
      weightedCloseValue+=dealPrice*dealVolume;
      if(dealTicket>lastDealTicketOut)
        {
         lastDealTicketOut=dealTicket;
         closeTime=(datetime)HistoryDealGetInteger(dealTicket,DEAL_TIME);
        }
      found=true;
     }
   if(!found || closedVolumeOut<=0.0) return(false);
   closePrice=weightedCloseValue/closedVolumeOut;
   return(MathIsValidNumber(closePrice) && closePrice>0.0);
  }

// Persist one reconciled partial-exit slice without consulting single-position globals.
// The caller must supply the durable position snapshot and broker-history aggregates.
bool AxRecordHedgingPartialCloseLedger(const SAxVirtualExitRecord &saved,
                                       const double closePrice,const double grossProfit,
                                       const double commission,const double swap,
                                       const double fees,const datetime closeTime,
                                       const ulong lastDealTicket,
                                       const double closedVolume)
  {
   if(!g_hedgingPartialLedgerReady || !g_hedgingPartialCloseLedger.IsPersisting() ||
      saved.positionIdentifier==0 || saved.symbol=="" ||
      saved.entryTime<=0 || saved.entryPrice<=0.0 || saved.entryVolume<=0.0 ||
      lastDealTicket==0 || closeTime<=0 || closePrice<=0.0 ||
      closedVolume<=0.0 || closedVolume>=saved.entryVolume ||
      !MathIsValidNumber(closePrice) || !MathIsValidNumber(grossProfit) ||
      !MathIsValidNumber(commission) || !MathIsValidNumber(swap) ||
      !MathIsValidNumber(fees) || !MathIsValidNumber(closedVolume))
      return(false);

   SAxPartialCloseLedgerRecord record;
   record.positionIdentifier=saved.positionIdentifier;
   record.dealTicket=lastDealTicket;
   record.symbol=saved.symbol;
   record.magic=InpMagicNumber;
   record.direction=saved.dir;
   record.entryTime=saved.entryTime;
   record.entryPrice=saved.entryPrice;
   record.entryVolume=saved.entryVolume;
   record.closeTime=closeTime;
   record.closePrice=closePrice;
   record.closedVolume=closedVolume;
   record.grossProfit=grossProfit;
   record.commission=commission;
   record.swap=swap;
   record.fees=fees;
   if(!g_hedgingPartialCloseLedger.Record(record) ||
      !g_hedgingPartialCloseLedger.IsPersisting())
     {
      PrintFormat("FLIPDEMON HEDGING PARTIAL LEDGER ERROR: durable slice rejected for identifier=%I64u deal=%I64u; action lock must remain held.",
                  saved.positionIdentifier,lastDealTicket);
      return(false);
     }
   return(true);
  }

bool AxFetchCloseFinancials(const ulong posTicket,const ulong sinceTicketExclusive,double &closePrice,
                             double &grossProfit,double &commission,double &swap,datetime &closeTime,
                             ulong &lastDealTicketOut,double &closedVolumeOut)
  {
   closePrice=0; grossProfit=0; commission=0; swap=0; closeTime=0;
   lastDealTicketOut=sinceTicketExclusive; closedVolumeOut=0.0;
   // HistorySelectByPosition requires POSITION_IDENTIFIER, not POSITION_TICKET.
   // Prefer the campaign's retained identifier; fallback must select the exact ticket,
   // never an arbitrary same-symbol position on a hedging account.
   ulong positionId=(g_posState.ticket==posTicket)?g_positionIdentifier:0;
   if(positionId==0 && PositionSelectByTicket(posTicket) &&
      (ulong)PositionGetInteger(POSITION_TICKET)==posTicket)
      positionId=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
   if(positionId==0 || !HistorySelectByPosition((long)positionId)) return(false);
   int total=HistoryDealsTotal();
   double weightedCloseValue=0.0;
   bool found=false;
   for(int i=0;i<total;i++)
     {
      ulong dealTicket=HistoryDealGetTicket(i);
      if(dealTicket==0 || dealTicket<=sinceTicketExclusive) continue;
      long entryType=HistoryDealGetInteger(dealTicket,DEAL_ENTRY);
      // DEAL_ENTRY_INOUT reverses a netting position: one deal closes the old exposure
      // and opens residual exposure in the opposite direction. Its full DEAL_VOLUME is
      // not the old campaign's closed volume. Do not misattribute it as an ordinary exit.
      if(entryType==DEAL_ENTRY_INOUT)
        {
         g_recoveryReady=false;
         g_nettingReversalQuarantined=true;
         g_accountRiskReconciliationPending=true;
         PrintFormat("FLIPDEMON RECONCILIATION ERROR: netting reversal deal %I64u requires explicit close/open allocation; campaign management and new entries blocked until restart reconciliation.",dealTicket);
         return(false);
        }
      if(entryType!=DEAL_ENTRY_OUT && entryType!=DEAL_ENTRY_OUT_BY) continue;
      double dealVolume=HistoryDealGetDouble(dealTicket,DEAL_VOLUME);
      double dealPrice=HistoryDealGetDouble(dealTicket,DEAL_PRICE);
      if(!MathIsValidNumber(dealVolume) || dealVolume<=0.0 ||
         !MathIsValidNumber(dealPrice) || dealPrice<=0.0)
         return(false);
      grossProfit+=HistoryDealGetDouble(dealTicket,DEAL_PROFIT);
      commission+=HistoryDealGetDouble(dealTicket,DEAL_COMMISSION);
      swap+=HistoryDealGetDouble(dealTicket,DEAL_SWAP);
      closedVolumeOut+=dealVolume;
      weightedCloseValue+=dealPrice*dealVolume;
      if(dealTicket>lastDealTicketOut)
        {
         lastDealTicketOut=dealTicket;
         closeTime=(datetime)HistoryDealGetInteger(dealTicket,DEAL_TIME);
        }
      found=true;
     }
   if(!found || closedVolumeOut<=0.0) return(false);
   closePrice=weightedCloseValue/closedVolumeOut;
   return(MathIsValidNumber(closePrice) && closePrice>0.0);
  }

// Sum the complete broker-side campaign result, including entry and exit
// commissions/fees and every partial exit. A campaign is one position identifier;
// netting reversals and foreign-magic deals are rejected rather than misattributed.
bool AxGetCampaignNetProfit(const ulong positionIdentifier,const string symbol,
                            const ulong magic,double &netProfit,ulong &lastExitDeal)
  {
   netProfit=0.0;
   lastExitDeal=0;
   if(positionIdentifier==0 || symbol=="" ||
      !HistorySelectByPosition((long)positionIdentifier))
      return(false);

   bool found=false;
   for(int i=0;i<HistoryDealsTotal();i++)
     {
      ulong deal=HistoryDealGetTicket(i);
      if(deal==0) return(false);
      if((ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID)!=positionIdentifier)
         continue;
      if(HistoryDealGetString(deal,DEAL_SYMBOL)!=symbol ||
         (ulong)HistoryDealGetInteger(deal,DEAL_MAGIC)!=magic)
         return(false);

      long entry=HistoryDealGetInteger(deal,DEAL_ENTRY);
      if(entry==DEAL_ENTRY_INOUT)
         return(false);
      double profit=HistoryDealGetDouble(deal,DEAL_PROFIT);
      double commission=HistoryDealGetDouble(deal,DEAL_COMMISSION);
      double swap=HistoryDealGetDouble(deal,DEAL_SWAP);
      double fee=HistoryDealGetDouble(deal,DEAL_FEE);
      if(!MathIsValidNumber(profit) || !MathIsValidNumber(commission) ||
         !MathIsValidNumber(swap) || !MathIsValidNumber(fee))
         return(false);
      netProfit+=profit+commission+swap+fee;
      if(entry==DEAL_ENTRY_OUT || entry==DEAL_ENTRY_OUT_BY)
        {
         if(deal>lastExitDeal) lastExitDeal=deal;
         found=true;
        }
     }
   return(found && lastExitDeal>0 && MathIsValidNumber(netProfit));
  }

string AxBuildEntryReason(const SAxScore &score,const ENUM_AX_DIR dir)
  {
   string tags="";
   if(score.regime==AX_REGIME_BREAKOUT) tags+="BREAKOUT ";
   bool liqReady = (dir==AX_DIR_BUY) ? g_liq.BullishAttackReady(g_mom.DisplacementPts())
                                       : g_liq.BearishAttackReady(g_mom.DisplacementPts());
   if(liqReady) tags+="LIQUIDITY_SWEEP ";
   SAxMarketMakerModelSnapshot mmxm=g_marketMakerModel.Read();
   if(mmxm.direction==dir && mmxm.stage==AX_MMXM_REVERSAL_CONFIRMED)
      tags+=(dir==AX_DIR_BUY ? "MMBM_CONFIRMED " : "MMSM_CONFIRMED ");
   tags+="MOMENTUM";
   // VWAP trend read reported alongside the other engines here - advisory evidence only, never an
   // override of the regime/structure engines that already decided this trade (Task 2)
   return(StringFormat("%s | %s | VWAP=%s | B=%.0f S=%.0f C=%.0f",
          AxRegimeToString(score.regime),tags,g_vwapTrend,score.buyScore,score.sellScore,score.confidence));
  }

//--- builds a trade record from the current position state; does NOT touch g_posState or file it ---
SAxTradeRecord AxBuildTradeRecord(const double closePrice,const double grossProfit,const double commission,
                                   const double swap,const datetime closeTime,const ENUM_AX_EXIT_REASON reason,
                                   const double lotsForRecord,const bool isPartial)
  {
   SAxTradeRecord rec;
   rec.setupId       = g_posState.setupId;
   rec.entryModel     = (g_posState.entryModel=="")?"UNKNOWN":g_posState.entryModel;
   rec.dealIdIn      = g_posState.entryDealId;
   rec.ticket        = g_posState.ticket;
   rec.positionIdentifier = g_positionIdentifier;
   rec.entryTime     = g_posState.entryTime;
   rec.exitTime      = (closeTime>0)? closeTime : TimeCurrent();
   rec.direction     = g_posState.dir;
   rec.entryPrice    = g_posState.entryPrice;
   rec.exitPrice     = closePrice;
   rec.lots          = lotsForRecord;
   rec.spreadAtEntry = g_posState.entrySpreadPts;
   rec.slippagePts   = g_posState.entrySlippagePts;
   rec.holdSeconds   = (int)(rec.exitTime-g_posState.entryTime);
   rec.buyScore      = g_posState.entryBuyScore;
   rec.sellScore     = g_posState.entrySellScore;
   rec.confidence    = g_posState.entryConfidence;
   rec.vwapPullbackBullBonus=g_posState.vwapPullbackBullBonus;
   rec.vwapPullbackBearBonus=g_posState.vwapPullbackBearBonus;
   rec.overnightBiasBullBonus=g_posState.overnightBiasBullBonus;
   rec.overnightBiasBearBonus=g_posState.overnightBiasBearBonus;
   rec.twinContinuationBullBonus=g_posState.twinContinuationBullBonus;
   rec.twinContinuationBearBonus=g_posState.twinContinuationBearBonus;
   rec.regime        = g_posState.entryRegime;
   rec.entryReason   = g_posState.entryReason;
   rec.exitReason    = reason;
   rec.mfe           = g_posState.mfeCurrency;
   rec.mae           = g_posState.maeCurrency;
   rec.grossProfit   = grossProfit;
   rec.commission    = commission;
   rec.swap          = swap;
   rec.netProfit     = grossProfit+commission+swap;
   // a partial is never itself the flip's outcome - only the leg's eventual full close is,
   // so tag it flipSeq=0 to keep it out of CORRECT_FLIP/FALSE_FLIP classification entirely
   rec.flipSeq       = isPartial ? 0 : g_posState.flipSeq;
   rec.isPartial     = isPartial;
   rec.afeCapitalState   = g_posState.afeCapitalState;
   rec.afeRiskOfRuinPct  = g_posState.afeRiskOfRuinPct;
   rec.afeExpectedValueR = g_posState.afeExpectedValueR;
   rec.afeWinProbability = g_posState.afeWinProbability;
   rec.afeRiskMultiplier = g_posState.afeRiskMultiplier;
   rec.impactCostPct     = g_posState.impactCostPct;

   //--- R-multiple (Journal v2, spec section 27) - only computed for a full close, never a partial  ---
   //--- slice (a partial's netProfit isn't the whole original risk's outcome, and GetDatasetRecords  ---
   //--- excludes isPartial records from Monte Carlo/Kelly input anyway, so 0 here is correct, not a   ---
   //--- placeholder). Uses g_posState.originalSlPrice - the AS-PLACED stop, never mutated by break-   ---
   //--- even/trailing - so this is always measured against the true original risk, same invariant    ---
   //--- the existing partial-take-profit R-multiple trigger already relies on. ---
   rec.rMultiple = EMPTY_VALUE;
   if(!isPartial && g_posState.originalSlPrice>0)
     {
      double riskPricePts = MathAbs(g_posState.entryPrice-g_posState.originalSlPrice);
      double tickSize = g_md.TickSize();
      double tickValue = g_md.TickValue();
      if(riskPricePts>0 && tickSize>0 && tickValue>0 && g_posState.lots>0)
        {
         double originalRiskCurrency = (riskPricePts/tickSize)*tickValue*g_posState.lots;
         if(originalRiskCurrency>0) rec.rMultiple = rec.netProfit/originalRiskCurrency;
        }
     }

   //--- Frozen evidence is copied from the confirmed position snapshot, never reconstructed from exit-time data.
   rec.vwapStateAtEntry       = g_posState.vwapStateAtEntry;
   rec.vpMacdStateAtEntry     = g_posState.vpMacdStateAtEntry;
   rec.orderFlowStateAtEntry  = g_posState.orderFlowStateAtEntry;
   rec.structureStateAtEntry  = g_posState.structureStateAtEntry;
   rec.liquidityStateAtEntry  = g_posState.liquidityStateAtEntry;
   rec.newsStateAtEntry       = g_posState.newsStateAtEntry;
   rec.sessionAtEntry         = g_posState.sessionAtEntry;
   // dealIdIn is deliberately left 0 until the actual broker IN deal is reconciled by identifier.
   return(rec);
  }

void AxFinalizeTrade(const double closePrice,const double grossProfit,const double commission,
                      const double swap,const datetime closeTime,const ENUM_AX_EXIT_REASON reason,const ulong lastDealTicket)
  {
   SAxTradeRecord rec = AxBuildTradeRecord(closePrice,grossProfit,commission,swap,closeTime,reason,g_posState.lots,false);
   rec.dealIdOut=lastDealTicket;
   rec.positionIdentifier=g_positionIdentifier;

   g_autopsy.RecordTrade(rec);
   if(!g_autopsy.IsPersisting() ||
      (lastDealTicket>0 && g_autopsy.LastAccountedDealTicket(g_positionIdentifier)<lastDealTicket))
     {
      g_recoveryReady=false;
      g_virtualExitReady=false;
      g_hedgingLifecycleLock=true;
      g_engineState=AX_ENGINE_PAUSED;
      Print("FLIPDEMON JOURNAL ERROR: final exit persistence is unverified; durable recovery records retained and new entries blocked.");
      return; // Do not remove restart/position records until the final deal is durably journalled.
     }
   else if(lastDealTicket>0 && g_autopsy.LastAccountedDealTicket(g_positionIdentifier)>=lastDealTicket &&
           g_tradeLifecycle.SetupId()==g_posState.setupId)
     {
      // External SL/TP/manual closes arrive through broker history, not AxCloseAndRecord.
      // Convert those confirmed exits into the same lifecycle path before journal completion.
      bool exitTriggered=(g_tradeLifecycle.State()==AX_LIFECYCLE_EXIT_TRIGGERED);
      if(!exitTriggered &&
         (g_tradeLifecycle.State()==AX_LIFECYCLE_POSITION_ACTIVE ||
          g_tradeLifecycle.State()==AX_LIFECYCLE_POSITION_MANAGED))
         exitTriggered=g_tradeLifecycle.TransitionTo(AX_LIFECYCLE_EXIT_TRIGGERED);
      bool lifecycleClosed=exitTriggered &&
                           g_tradeLifecycle.TransitionTo(AX_LIFECYCLE_POSITION_CLOSED) &&
                           g_tradeLifecycle.TransitionTo(AX_LIFECYCLE_JOURNALED) &&
                           g_tradeLifecycle.TransitionTo(AX_LIFECYCLE_AUTOPSIED);
      if(!lifecycleClosed)
        {
         g_recoveryReady=false;
         g_virtualExitReady=false;
         g_hedgingLifecycleLock=true;
         g_engineState=AX_ENGINE_PAUSED;
         PrintFormat("FLIPDEMON LIFECYCLE ERROR: closed campaign %s could not complete journal/autopsy transitions (%s); durable recovery records retained and new entries blocked.",
                     g_posState.setupId,g_tradeLifecycle.LastError());
         return; // Keep durable position state until lifecycle completion is confirmed.
        }
     }
   // A campaign can contain several banked partial exits. Risk streaks must
   // use the complete broker-confirmed campaign result, not only its final slice.
   double campaignNetProfit=0.0;
   ulong campaignLastExitDeal=0;
   if(!AxGetCampaignNetProfit(g_positionIdentifier,_Symbol,InpMagicNumber,
                              campaignNetProfit,campaignLastExitDeal) ||
      campaignLastExitDeal!=lastDealTicket)
     {
      g_recoveryReady=false;
      g_virtualExitReady=false;
      g_hedgingLifecycleLock=true;
      g_engineState=AX_ENGINE_PAUSED;
      PrintFormat("FLIPDEMON RISK ACCOUNTING ERROR: full campaign result is not confirmed for identifier=%I64u; durable recovery records retained.",
                  g_positionIdentifier);
      return;
     }

   // Persist the exit-side registry update before clearing in-memory campaign state. A failed
   // removal does not undo the broker close, but it blocks future entries until recovery is sound.
   bool recoveryRemovalOk = true;
   if(g_recoveryInitialized)
      recoveryRemovalOk = g_restartRecovery.RemoveOpenSetup(g_posState.ticket);
   if(!recoveryRemovalOk || (g_recoveryInitialized && !g_restartRecovery.IsPersisting()))
     {
      g_recoveryReady = false;
      Print("FLIPDEMON RECOVERY ERROR: close completed but registry removal was not persisted; new entries remain blocked.");
     }
   if(g_virtualExitInitialized &&
      (!g_virtualExitRegistry.Remove(g_positionIdentifier) || !g_virtualExitRegistry.IsPersisting()))
     {
      g_virtualExitReady=false;
      Print("FLIPDEMON VIRTUAL EXIT ERROR: position closed but state removal failed; new entries remain blocked.");
     }
   if(g_positionStateRegistryReady &&
      (!g_positionStateRegistry.Remove(g_positionIdentifier) ||
       !g_positionStateRegistry.IsPersisting()))
     {
      g_recoveryReady=false;
      g_hedgingLifecycleLock=true;
      PrintFormat("FLIPDEMON POSITION STATE ERROR: closed identifier=%I64u could not be removed from durable lifecycle ledger; new entries remain blocked.",
                  g_positionIdentifier);
     }
   // Do not re-enable entries from an exit callback. Recovery may have been blocked because
   // startup reconciliation found an untracked/mismatched live position, not merely a failed write.
   // A fresh successful reconciliation is required to clear that safety latch.
   if(rec.flipSeq>0) g_accuracy.RegisterFlipOutcome(campaignNetProfit>0);
   if(campaignLastExitDeal==lastDealTicket)
      g_risk.RegisterTradeClosed(campaignNetProfit);
   if(reason==AX_EXIT_SL || reason==AX_EXIT_MOMENTUM_COLLAPSE || reason==AX_EXIT_MICROSTRUCTURE_REVERSAL)
      g_chop.RegisterStopOut();

   g_haveOpenPosition = false;
   g_posState.active  = false;
   g_posState.ticket  = 0;

   g_positionIdentifier = 0;

   g_posState.dir     = AX_DIR_NONE;
   g_posState.entryReason = "";
  }

bool AxCloseAndRecord(const ENUM_AX_EXIT_REASON reason)
  {
   ulong ticket = g_posState.ticket;
   if(g_tradeLifecycle.SetupId()==g_posState.setupId &&
      (g_tradeLifecycle.State()==AX_LIFECYCLE_POSITION_ACTIVE ||
       g_tradeLifecycle.State()==AX_LIFECYCLE_POSITION_MANAGED))
     {
      if(!g_tradeLifecycle.TransitionTo(AX_LIFECYCLE_EXIT_TRIGGERED))
        {
         PrintFormat("FLIPDEMON LIFECYCLE ERROR: close request withheld for setup %s (%s).",
                     g_posState.setupId,g_tradeLifecycle.LastError());
         return(false);
        }
     }
   // Capture the executable quote immediately before this EA-initiated full close.
   // BUY positions sell at bid; SELL positions buy at ask. Use it only after exact
   // broker close-history confirmation below.
   MqlTick exitBenchmarkTick;
   ZeroMemory(exitBenchmarkTick);
   bool exitBenchmarkValid=SymbolInfoTick(_Symbol,exitBenchmarkTick) &&
                           exitBenchmarkTick.bid>0.0 && exitBenchmarkTick.ask>=exitBenchmarkTick.bid &&
                           exitBenchmarkTick.time_msc>0;
   double exitBenchmarkPrice=0.0;
   if(exitBenchmarkValid)
      exitBenchmarkPrice=(g_posState.dir==AX_DIR_BUY)?exitBenchmarkTick.bid:exitBenchmarkTick.ask;

   string errReason;
   bool closeOutcomeUncertain=false;
   if(!g_exec.ClosePosition(_Symbol,ticket,g_positionIdentifier,InpMagicNumber,
                            errReason,closeOutcomeUncertain))
     {
      g_consecutiveExecFailures++;
      if(closeOutcomeUncertain)
        {
         // The close may have reached the broker. Stop all new actions and let
         // transaction/history reconciliation establish the actual residual state.
         g_recoveryReady=false;
         g_virtualExitReady=false;
         g_hedgingLifecycleLock=true;
         g_engineState=AX_ENGINE_PAUSED;
         g_accountRiskReconciliationPending=true;
         PrintFormat("FLIPDEMON FULL CLOSE UNCERTAIN: ticket=%I64u positionId=%I64u; no resend, campaign quarantined (%s)",
                     ticket,g_positionIdentifier,errReason);
        }
      else if(InpVerboseLogging)
         PrintFormat("AUTOPSY X: close rejected (%s)",errReason);
      return(false);
     }
   g_consecutiveExecFailures = 0;

   double closePrice=0,grossProfit=0,commission=0,swap=0; datetime closeTime=0; ulong lastTicket=0; double closedVolume=0.0;
   if(!AxFetchCloseFinancials(ticket,g_posState.lastAccountedDealTicket,closePrice,grossProfit,commission,swap,closeTime,lastTicket,closedVolume))
     {
      // Broker close succeeded, but history may lag. Preserve campaign state and defer
      // finalization; returning false prevents immediate flip-entry on incomplete evidence.
      Print("FLIPDEMON: close confirmed but deal history is not ready; finalization deferred.");
      return(false);
     }
   if(exitBenchmarkValid && exitBenchmarkPrice>0.0 && g_md.Point()>0.0)
     {
      // Adverse-only slippage: long exits sell below bid; short exits buy above ask.
      double adverseExitSlippagePts=(g_posState.dir==AX_DIR_BUY)
                                    ?MathMax(0.0,(exitBenchmarkPrice-closePrice)/g_md.Point())
                                    :MathMax(0.0,(closePrice-exitBenchmarkPrice)/g_md.Point());
      if(MathIsValidNumber(adverseExitSlippagePts))
        {
         datetime exitObservedAt=(datetime)(exitBenchmarkTick.time_msc/1000);
         g_spreadCost.ObserveExitSlippage(adverseExitSlippagePts,exitObservedAt);
         AxObservePortfolioExitSlippage(_Symbol,adverseExitSlippagePts,exitObservedAt);
         if(g_executionQualityJournalReady)
           {
            double exitAtrPoints=(g_volatilityReady && g_md.Point()>0.0)
                                 ?g_volatility.CurrentAtr()/g_md.Point():0.0;
            if(!g_executionQualityJournal.Record((datetime)(exitBenchmarkTick.time_msc/1000),"EXIT",(int)g_posState.dir,
                                                 exitBenchmarkTick.bid,exitBenchmarkTick.ask,
                                                 g_md.Point(),exitAtrPoints,(int)g_regime.Regime(),
                                                 (int)g_volatility.State(),adverseExitSlippagePts,0,exitBenchmarkTick.time_msc))
              {
               g_executionQualityJournalReady=g_executionQualityJournal.IsPersisting();
               if(!g_executionQualityJournalReady)
                  Print("FLIPDEMON EXECUTION JOURNAL WARNING: persistence lost; telemetry disabled, trading decisions unchanged.");
              }
           }
        }
     }
   AxFinalizeTrade(closePrice,grossProfit,commission,swap,closeTime,reason,lastTicket);
   return(true);
  }

ENUM_AX_EXIT_REASON AxClassifyExternalCloseReason(const ulong lastDealTicket,
                                                const double closePrice,
                                                const double initialSlPrice,
                                                const double initialTpPrice)
  {
   if(lastDealTicket>0 && HistoryDealSelect(lastDealTicket))
     {
      long dealReason=HistoryDealGetInteger(lastDealTicket,DEAL_REASON);
      if(dealReason==DEAL_REASON_CLIENT ||
         dealReason==DEAL_REASON_MOBILE ||
         dealReason==DEAL_REASON_WEB)
         return(AX_EXIT_MANUAL_CLOSE);
      if(dealReason==DEAL_REASON_TP)
         return(AX_EXIT_TP);
      if(dealReason==DEAL_REASON_SL)
         return(AX_EXIT_SL);
     }

   // With fixed take-profit disabled, an external full close that is not
   // broker-confirmed SL/TP is recorded as an operator close.
   if(initialTpPrice<=0.0)
      return(AX_EXIT_MANUAL_CLOSE);
   double distToSl=MathAbs(closePrice-initialSlPrice);
   double distToTp=MathAbs(closePrice-initialTpPrice);
   return((distToTp<distToSl)?AX_EXIT_TP:AX_EXIT_SL);
  }

void AxRecordExternalClose(void)
  {
   double closePrice=0,grossProfit=0,commission=0,swap=0; datetime closeTime=0; ulong lastTicket=0; double closedVolume=0.0;
   ENUM_AX_EXIT_REASON reason = AX_EXIT_SL;
   if(!AxFetchCloseFinancials(g_posState.ticket,g_posState.lastAccountedDealTicket,closePrice,grossProfit,commission,swap,closeTime,lastTicket,closedVolume))
     {
      // Never fabricate a zero-PnL outcome when the broker history cache lags.
      // Keep campaign state active so OnTick can retry this reconciliation.
      if(InpVerboseLogging) Print("FLIPDEMON: external close detected but deal history is not ready; finalization deferred.");
      return;
     }
   reason=AxClassifyExternalCloseReason(lastTicket,closePrice,
                                        g_posState.initialSlPrice,g_posState.initialTpPrice);
   AxFinalizeTrade(closePrice,grossProfit,commission,swap,closeTime,reason,lastTicket);
  }

//--- records the banked slice of a scale-out partial close without touching g_haveOpenPosition; ---
//--- the remainder keeps trading under the same ticket with g_posState.lots reduced accordingly ---
bool AxRecordPartialClose(const double volumeClosed,const double closePrice,const double grossProfit,
                           const double commission,const double swap,const datetime closeTime,
                           const ulong lastDealTicket)
  {
   if(volumeClosed<=0.0 || lastDealTicket==0 || g_positionIdentifier==0)
      return(false);
   SAxTradeRecord rec = AxBuildTradeRecord(closePrice,grossProfit,commission,swap,closeTime,AX_EXIT_TP,volumeClosed,true);
   rec.dealIdOut=lastDealTicket;
   rec.positionIdentifier=g_positionIdentifier;
   g_autopsy.RecordTrade(rec);
   if(g_autopsy.LastAccountedDealTicket(g_positionIdentifier)<lastDealTicket)
     {
      g_recoveryReady=false;
      Print("FLIPDEMON JOURNAL ERROR: partial exit record was not confirmed in the durable journal; action lock retained.");
      return(false);
     }
   // A partial is a banked slice, not the campaign's final outcome.
   g_posState.lots -= volumeClosed;
   g_posState.partialTaken = true;
   g_posState.lastAccountedDealTicket = lastDealTicket;
   g_posState.mfeCurrency = 0;
   g_posState.maeCurrency = 0;
   g_posState.bestFavorablePrice = 0;
   return(true);
  }

// Commit accounting only after broker volume and exact position history agree.
// Registry recording is idempotent for the last deal, allowing journal recovery
// without issuing another broker close request.
bool AxCommitPartialClose(const double volumeClosed,const double closePrice,const double grossProfit,
                          const double commission,const double swap,const datetime closeTime,
                          const ulong lastDealTicket)
  {
   // Commit the deal journal first. If the registry write then fails, the
   // still-locked baseline and unchanged last-deal cursor allow restart replay;
   // the journal deduplicates the already-accounted deal ticket.
   if(!AxRecordPartialClose(volumeClosed,closePrice,grossProfit,commission,swap,closeTime,lastDealTicket))
      return(false);
   if(!g_virtualExitRegistry.RecordPartialClose(g_positionIdentifier,volumeClosed,lastDealTicket) ||
      !g_virtualExitRegistry.IsPersisting())
     {
      g_virtualExitReady=false;
      g_hedgingLifecycleLock=true;
      g_engineState=AX_ENGINE_PAUSED;
      Print("FLIPDEMON PARTIAL CLOSE ERROR: journal is accounted but registry update failed; action lock retained for restart replay.");
      return(false);
     }
   if(!g_virtualExitRegistry.ResolveAction(g_positionIdentifier,3) ||
      !g_virtualExitRegistry.IsPersisting())
     {
      g_virtualExitReady=false;
      g_hedgingLifecycleLock=true;
      g_engineState=AX_ENGINE_PAUSED;
      Print("FLIPDEMON PARTIAL CLOSE ERROR: accounting is recorded but the durable action lock could not be cleared.");
      return(false);
     }
   return(true);
  }

// Retry accounting only. Never submit a second close order while reconciliation is pending.
bool AxSaveVirtualExitState(const ulong expectedTicket,const bool isNewFill=false)
  {
   // On hedging accounts, symbol selection is ambiguous. Seed lifecycle state
   // only from the exact position returned by the confirmed opening execution.
   if(expectedTicket==0 || !PositionSelectByTicket(expectedTicket))
      return(false);
   if((ulong)PositionGetInteger(POSITION_TICKET)!=expectedTicket ||
      PositionGetString(POSITION_SYMBOL)!=_Symbol ||
      (ulong)PositionGetInteger(POSITION_MAGIC)!=InpMagicNumber)
      return(false);

   ulong ticket=(ulong)PositionGetInteger(POSITION_TICKET);
   ulong positionId=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
   long type=PositionGetInteger(POSITION_TYPE);
   ENUM_AX_DIR dir=(type==POSITION_TYPE_BUY) ? AX_DIR_BUY : AX_DIR_SELL;
   double entry=PositionGetDouble(POSITION_PRICE_OPEN);
   double brokerSl=PositionGetDouble(POSITION_SL);
   double brokerTp=PositionGetDouble(POSITION_TP);
   double tickSize=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE);
   if(ticket==0 || positionId==0 || entry<=0.0 || brokerSl<=0.0 ||
      tickSize<=0.0 || !MathIsValidNumber(entry) || !MathIsValidNumber(brokerSl))
     {
      g_virtualExitReady=false;
      Print("FLIPDEMON VIRTUAL EXIT: broker position identity or emergency SL invalid; new entries blocked.");
      return(false);
     }

   SAxVirtualExitRecord record,existing;
   bool found=g_virtualExitRegistry.Find(positionId,existing);
   double riskDistance=MathAbs(entry-brokerSl);
   double initialSl=brokerSl;
   if(found)
     {
      // POSITION_IDENTIFIER is the stable broker identity. POSITION_TICKET can
      // change after broker service operations, so a ticket-only change is not
      // a different trade and must not discard its original-risk/exit history.
      if(existing.symbol!=_Symbol || existing.dir!=dir ||
         MathAbs(existing.emergencySlPrice-brokerSl)>tickSize*0.5)
        {
         g_virtualExitReady=false;
         PrintFormat("FLIPDEMON VIRTUAL EXIT ERROR: persisted state identity or emergency stop mismatches broker position ticket=%I64u identifier=%I64u; new entries blocked.",ticket,positionId);
         return(false);
        }
      if(existing.ticket!=ticket)
         PrintFormat("FLIPDEMON VIRTUAL EXIT: broker ticket refreshed from %I64u to %I64u using stable position identifier=%I64u.",
                     existing.ticket,ticket,positionId);
      initialSl=existing.initialSlPrice;
      riskDistance=existing.originalRiskDistance;
      g_posState.originalSlPrice=existing.initialSlPrice;
     }
   else
     {
      // Only a just-confirmed fill may seed a new record from the original broker stop.
      // A pre-existing position may already have a trailed/breakeven stop, so its original risk cannot be reconstructed safely from the current broker snapshot.
      bool stopOnLossSide=(dir==AX_DIR_BUY) ? (brokerSl<entry-tickSize*0.5)
                                            :(dir==AX_DIR_SELL)
                                              ?(brokerSl>entry+tickSize*0.5):false;
      if(!isNewFill || !stopOnLossSide || riskDistance<=tickSize*0.5 ||
         !MathIsValidNumber(riskDistance))
        {
         g_virtualExitReady=false;
         PrintFormat("FLIPDEMON VIRTUAL EXIT: untracked position %I64u has no verified original risk record; broker protection retained, new entries blocked.",ticket);
         return(false);
        }
     }

   g_posState.originalSlPrice=initialSl;
   g_posState.initialSlPrice=brokerSl;
   g_posState.initialTpPrice=brokerTp;

   record.ticket=ticket;
   record.positionIdentifier=positionId;
   record.symbol=_Symbol;
   record.dir=dir;
   record.initialSlPrice=initialSl;
   record.emergencySlPrice=brokerSl;
   record.virtualSlPrice=brokerSl;
   record.virtualTpPrice=brokerTp;
   record.originalRiskDistance=riskDistance;
   // Preserve lifecycle evidence when the current broker snapshot refreshes
   // ordinary position fields. Never clear an unresolved action lock on restart.
   if(found)
     {
      // Broker-confirmed SL remains the protection source during migration.
      record.partialCloseCount=existing.partialCloseCount;
      record.partialClosedVolume=existing.partialClosedVolume;
      record.partialLastDealTicket=existing.partialLastDealTicket;
      record.actionLocked=existing.actionLocked;
      record.actionCode=existing.actionCode;
      record.actionStartedAt=existing.actionStartedAt;
      record.actionBaselineVolume=existing.actionBaselineVolume;
     }
   else
     {
      record.partialCloseCount=0;
      record.partialClosedVolume=0.0;
      record.partialLastDealTicket=0;
      record.actionLocked=false;
      record.actionCode=0;
      record.actionStartedAt=0;
      record.actionBaselineVolume=0.0;
     }
   record.entryTime=(datetime)PositionGetInteger(POSITION_TIME);
    record.entryPrice=entry;
    // Preserve original filled volume across refreshes and scale-outs.
    // Legacy rows lack a trustworthy initial-volume baseline.
    record.entryVolume=(found ? existing.entryVolume : 0.0);
    if(!found && isNewFill)
       record.entryVolume=PositionGetDouble(POSITION_VOLUME);
   record.updatedAt=TimeCurrent();

   if(!g_virtualExitRegistry.Save(record) || !g_virtualExitRegistry.IsPersisting())
     {
      g_virtualExitReady=false;
      PrintFormat("FLIPDEMON VIRTUAL EXIT ERROR: state save failed for position %I64u; broker protection retained, new entries blocked.",ticket);
      return(false);
     }
   g_virtualExitReady=true;
   return(true);
  }

// Recover interrupted stop-modification actions only from a complete live
// broker snapshot. The durable emergency SL is the pre-request baseline.
// An unchanged stop proves no broker-side change; a strictly tighter stop is
// adopted only when its action-specific invariants are satisfied.
bool AxRecoverLockedStopAction(const SAxManagedPosition &live,
                               SAxVirtualExitRecord &saved)
  {
   if(!saved.actionLocked || (saved.actionCode!=1 && saved.actionCode!=2) ||
      saved.positionIdentifier!=live.positionIdentifier ||
      saved.ticket==0 || saved.symbol!=live.symbol || saved.dir!=live.direction ||
      saved.emergencySlPrice<=0.0 || !live.hasValidBrokerStop)
      return(false);

   double tickSize=SymbolInfoDouble(live.symbol,SYMBOL_TRADE_TICK_SIZE);
   if(tickSize<=0.0 || !MathIsValidNumber(live.stopLoss) ||
      !MathIsValidNumber(saved.emergencySlPrice))
      return(false);

   bool unchanged=(MathAbs(live.stopLoss-saved.emergencySlPrice)<=tickSize*0.5);
   if(unchanged)
     {
      if(!g_virtualExitRegistry.ResolveAction(live.positionIdentifier,saved.actionCode) ||
         !g_virtualExitRegistry.IsPersisting())
         return(false);
      PrintFormat("FLIPDEMON STOP ACTION RECOVERY: action=%d had no broker-side stop change; stale lock safely resolved for identifier=%I64u.",
                  saved.actionCode,live.positionIdentifier);
      return(true);
     }

   bool tighter=(live.direction==AX_DIR_BUY)
                ?(live.stopLoss>saved.emergencySlPrice+tickSize*0.5)
                :(live.direction==AX_DIR_SELL)
                  ?(live.stopLoss<saved.emergencySlPrice-tickSize*0.5):false;
   if(!tighter) return(false);

   // Legacy actionCode 1/2 records may describe old break-even or trailing
   // modifications. Do not recreate either manager. Preserve only the exact
   // broker-confirmed protective stop as recovery state.
   if(saved.actionCode!=1 && saved.actionCode!=2)
      return(false);
   bool stateRecorded=g_virtualExitRegistry.RecordRecoveredProtectionStop(
      live.positionIdentifier,live.stopLoss);

   if(!stateRecorded || !g_virtualExitRegistry.IsPersisting())
      return(false);
   if(!g_virtualExitRegistry.ResolveAction(live.positionIdentifier,saved.actionCode) ||
      !g_virtualExitRegistry.IsPersisting())
      return(false);

   PrintFormat("FLIPDEMON STOP ACTION RECOVERY: broker-confirmed tighter stop adopted for action=%d ticket=%I64u identifier=%I64u stop=%.*f.",
               saved.actionCode,live.ticket,live.positionIdentifier,
               (int)SymbolInfoInteger(live.symbol,SYMBOL_DIGITS),live.stopLoss);
   return(true);
  }

// Reconcile every persisted virtual-exit row against a complete broker snapshot.
// POSITION_IDENTIFIER is authoritative; tickets are refreshed, never used as primary keys.
// Missing state for a live leg is not fabricated from an unverified broker stop.
bool AxReconcileVirtualExitTickets(const bool removeStaleRecords)
  {
   if(!g_hedgingPositionManager.IsComplete() ||
      !g_virtualExitInitialized || !g_virtualExitRegistry.IsPersisting())
     {
      g_virtualExitReady=false;
      return(false);
     }

   int liveCount=g_hedgingPositionManager.Count();
   for(int i=0;i<liveCount;i++)
     {
      SAxManagedPosition live;
      if(!g_hedgingPositionManager.GetAt(i,live))
        {
         g_virtualExitReady=false;
         PrintFormat("FLIPDEMON VIRTUAL EXIT ERROR: broker snapshot row %d could not be read.",i);
         return(false);
        }

      SAxVirtualExitRecord saved;
      if(!g_virtualExitRegistry.Find(live.positionIdentifier,saved))
        {
         g_virtualExitReady=false;
         PrintFormat("FLIPDEMON VIRTUAL EXIT ERROR: live ticket=%I64u identifier=%I64u has no persisted per-position exit state; broker SL/TP retained and new entries blocked.",
                     live.ticket,live.positionIdentifier);
         return(false);
        }

      // Stop modifications are idempotent at the broker level. On restart,
      // compare the exact live stop with the persisted pre-request baseline.
      // Partial-close actions remain under deal-history reconciliation below.
      if(saved.actionLocked && (saved.actionCode==1 || saved.actionCode==2))
        {
         if(!AxRecoverLockedStopAction(live,saved))
           {
            g_virtualExitReady=false;
            g_hedgingLifecycleLock=true;
            g_engineState=AX_ENGINE_PAUSED;
            PrintFormat("FLIPDEMON VIRTUAL EXIT QUARANTINE: stop action=%d cannot be proven from broker state for identifier=%I64u; no retry or lock release.",
                        saved.actionCode,live.positionIdentifier);
            return(false);
           }
         if(!g_virtualExitRegistry.Find(live.positionIdentifier,saved))
           {
            g_virtualExitReady=false;
            g_hedgingLifecycleLock=true;
            g_engineState=AX_ENGINE_PAUSED;
            return(false);
           }
        }
      if(saved.actionLocked)
        {
         g_virtualExitReady=false;
         g_hedgingLifecycleLock=true;
         g_engineState=AX_ENGINE_PAUSED;
         PrintFormat("FLIPDEMON VIRTUAL EXIT QUARANTINE: unresolved action=%d started=%s identifier=%I64u; deal-history/manual reconciliation required.",
                     saved.actionCode,TimeToString(saved.actionStartedAt,TIME_DATE|TIME_SECONDS),
                     live.positionIdentifier);
         return(false);
        }

      double tickSize=SymbolInfoDouble(live.symbol,SYMBOL_TRADE_TICK_SIZE);
      if(tickSize<=0.0 || saved.symbol!=live.symbol ||
         saved.dir!=live.direction ||
         (live.hasValidBrokerStop && MathAbs(saved.emergencySlPrice-live.stopLoss)>tickSize*0.5) ||
          (!live.hasValidBrokerStop && (saved.emergencySlPrice<=0.0 || saved.virtualSlPrice<=0.0)) ||
         saved.initialSlPrice<=0.0 || saved.originalRiskDistance<=0.0 ||
         saved.virtualSlPrice<=0.0 || saved.entryTime<=0)
        {
         g_virtualExitReady=false;
         PrintFormat("FLIPDEMON VIRTUAL EXIT ERROR: persisted state does not match broker-confirmed stop/identity for ticket=%I64u identifier=%I64u; new entries blocked.",
                     live.ticket,live.positionIdentifier);
         return(false);
        }

      if(saved.ticket!=live.ticket)
        {
         ulong oldTicket=saved.ticket;
         saved.ticket=live.ticket;
         if(live.positionIdentifier==g_positionIdentifier)
            g_posState.ticket=live.ticket;
         if(!g_virtualExitRegistry.Save(saved) || !g_virtualExitRegistry.IsPersisting())
           {
            g_virtualExitReady=false;
            PrintFormat("FLIPDEMON VIRTUAL EXIT ERROR: could not persist refreshed ticket %I64u (previous=%I64u identifier=%I64u).",
                        live.ticket,oldTicket,live.positionIdentifier);
            return(false);
           }
         PrintFormat("FLIPDEMON VIRTUAL EXIT: refreshed broker ticket %I64u -> %I64u using stable identifier=%I64u.",
                     oldTicket,live.ticket,live.positionIdentifier);
        }

      // POSITION_IDENTIFIER is the durable key, but every execution manager
      // submits the current broker ticket. Refresh the position-state index in
      // the same pass so a legitimate ticket change cannot strand signal,
      // partial-close or stop-management orchestration behind a stale ticket.
      SAxPositionLifecycleRecord positionState;
      if(!g_positionStateRegistryReady ||
         !g_positionStateRegistry.IsPersisting() ||
         !g_positionStateRegistry.FindByIdentifier(live.positionIdentifier,positionState) ||
         !positionState.state.active ||
         positionState.positionIdentifier!=live.positionIdentifier ||
         positionState.symbol!=live.symbol || positionState.magic!=live.magic ||
         positionState.state.dir!=live.direction)
        {
         g_virtualExitReady=false;
         g_hedgingLifecycleLock=true;
         PrintFormat("FLIPDEMON POSITION STATE ERROR: no matching durable state for refreshed broker ticket=%I64u identifier=%I64u; execution remains blocked.",
                     live.ticket,live.positionIdentifier);
         return(false);
        }
      if(positionState.ticket!=live.ticket || positionState.state.ticket!=live.ticket)
        {
         ulong previousStateTicket=positionState.ticket;
         positionState.state.ticket=live.ticket;
         if(!g_positionStateRegistry.Upsert(live.positionIdentifier,live.ticket,
                                             live.symbol,live.magic,positionState.state) ||
            !g_positionStateRegistry.IsPersisting())
           {
            g_virtualExitReady=false;
            g_hedgingLifecycleLock=true;
            PrintFormat("FLIPDEMON POSITION STATE ERROR: could not persist refreshed ticket=%I64u (previous=%I64u identifier=%I64u).",
                        live.ticket,previousStateTicket,live.positionIdentifier);
            return(false);
           }
         if(live.positionIdentifier==g_positionIdentifier)
            g_posState.ticket=live.ticket;
         PrintFormat("FLIPDEMON POSITION STATE: refreshed broker ticket %I64u -> %I64u using stable identifier=%I64u.",
                     previousStateTicket,live.ticket,live.positionIdentifier);
        }
     }

   // Remove a stale row only after a complete broker snapshot proves its
   // stable identifier is no longer open for this EA and symbol.
   if(removeStaleRecords)
     {
      for(int index=g_virtualExitRegistry.Count()-1;index>=0;index--)
        {
         SAxVirtualExitRecord saved;
         if(!g_virtualExitRegistry.GetAt(index,saved))
           {
            g_virtualExitReady=false;
            PrintFormat("FLIPDEMON VIRTUAL EXIT ERROR: registry row %d could not be read.",index);
            return(false);
           }
         SAxManagedPosition live;
         if(!g_hedgingPositionManager.FindByIdentifier(saved.positionIdentifier,live))
           {
            if(saved.actionLocked)
              {
               // A locked row can represent an unjournaled final close. Never
               // erase it merely because the broker position is now absent.
               g_virtualExitReady=false;
               g_hedgingLifecycleLock=true;
               g_engineState=AX_ENGINE_PAUSED;
               PrintFormat("FLIPDEMON VIRTUAL EXIT QUARANTINE: closed/missing position %I64u has unresolved action=%d; preserve state for deal-history recovery.",
                           saved.positionIdentifier,saved.actionCode);
               return(false);
              }
            if(!g_virtualExitRegistry.Remove(saved.positionIdentifier) ||
               !g_virtualExitRegistry.IsPersisting())
              {
               g_virtualExitReady=false;
               PrintFormat("FLIPDEMON VIRTUAL EXIT ERROR: stale closed-position row %I64u could not be removed.",
                           saved.positionIdentifier);
               return(false);
              }
            PrintFormat("FLIPDEMON VIRTUAL EXIT: removed stale closed-position state identifier=%I64u.",
                        saved.positionIdentifier);
           }
        }
     }

   g_virtualExitReady=true;
   return(true);
  }

// Reconstruct a completed position whose final close happened while the EA was offline.
// Only broker entry/exit facts are restored. Signal scores, MFE/MAE, AFE state and flip
// generation were not persisted in the old setup registry, so they remain explicitly unknown.
bool AxRecoverFullyClosedPosition(const SAxVirtualExitRecord &saved,
                                  const double exitVolume,const double exitPrice,
                                  const double grossProfit,const double commission,
                                  const double swap,const datetime closeTime,
                                  const ulong journalCursor,const ulong lastExitDeal)
  {
   double tolerance=MathMax(SymbolInfoDouble(saved.symbol,SYMBOL_VOLUME_STEP)*0.5,0.0000001);
   if(saved.positionIdentifier==0 || saved.actionCode!=3 ||
      saved.actionBaselineVolume<=0.0 || exitVolume<=0.0 ||
      exitVolume>saved.actionBaselineVolume+tolerance ||
      exitPrice<=0.0 || lastExitDeal<journalCursor)
      return(false);

   SAxOpenSetupRecord setup;
   bool haveSetup=g_restartRecovery.FindByPositionIdentifier(saved.positionIdentifier,setup);
   if(haveSetup && (setup.symbol!=saved.symbol || setup.dir!=saved.dir))
      return(false);

   if(!HistorySelectByPosition((long)saved.positionIdentifier))
      return(false);
   double entryVolume=0.0,entryValue=0.0;
   ulong firstEntryDeal=0;
   datetime firstEntryTime=0;
   ENUM_AX_DIR entryDirection=AX_DIR_NONE;
   for(int i=0;i<HistoryDealsTotal();i++)
     {
      ulong deal=HistoryDealGetTicket(i);
      if(deal==0 ||
         (ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID)!=saved.positionIdentifier)
         continue;
      if(HistoryDealGetString(deal,DEAL_SYMBOL)!=saved.symbol ||
         (ulong)HistoryDealGetInteger(deal,DEAL_MAGIC)!=InpMagicNumber)
         return(false);
      long entry=HistoryDealGetInteger(deal,DEAL_ENTRY);
      if(entry==DEAL_ENTRY_INOUT) return(false);
      if(entry!=DEAL_ENTRY_IN) continue;
      long dealType=HistoryDealGetInteger(deal,DEAL_TYPE);
      ENUM_AX_DIR dealDirection=(dealType==DEAL_TYPE_BUY)?AX_DIR_BUY:
                                (dealType==DEAL_TYPE_SELL)?AX_DIR_SELL:AX_DIR_NONE;
      double volume=HistoryDealGetDouble(deal,DEAL_VOLUME);
      double price=HistoryDealGetDouble(deal,DEAL_PRICE);
      datetime dealTime=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
      if(dealDirection!=saved.dir || volume<=0.0 || price<=0.0 || dealTime<=0)
         return(false);
      entryVolume+=volume;
      entryValue+=volume*price;
      if(firstEntryDeal==0 || deal<firstEntryDeal)
        {
         firstEntryDeal=deal;
         firstEntryTime=dealTime;
         entryDirection=dealDirection;
        }
     }
   if(firstEntryDeal==0 || entryVolume+0.0000001<saved.actionBaselineVolume ||
      entryValue<=0.0 || entryDirection!=saved.dir)
      return(false);

   SAxTradeRecord rec;
   ZeroMemory(rec);
   rec.setupId=haveSetup ? setup.setupId : "";
   rec.entryModel=haveSetup ? setup.entryModel : "UNKNOWN";
   rec.vwapPullbackBullBonus=haveSetup ? setup.vwapPullbackBullBonus : 0.0;
   rec.vwapPullbackBearBonus=haveSetup ? setup.vwapPullbackBearBonus : 0.0;
   rec.overnightBiasBullBonus=haveSetup ? setup.overnightBiasBullBonus : 0.0;
   rec.overnightBiasBearBonus=haveSetup ? setup.overnightBiasBearBonus : 0.0;
   rec.twinContinuationBullBonus=haveSetup ? setup.twinContinuationBullBonus : 0.0;
   rec.twinContinuationBearBonus=haveSetup ? setup.twinContinuationBearBonus : 0.0;
   rec.ticket=saved.ticket;
   rec.positionIdentifier=saved.positionIdentifier;
   rec.dealIdIn=firstEntryDeal;
   rec.dealIdOut=lastExitDeal;
   rec.entryTime=(haveSetup && setup.entryTime>0)?setup.entryTime:firstEntryTime;
   rec.exitTime=(closeTime>0)?closeTime:TimeCurrent();
   rec.direction=saved.dir;
   rec.entryPrice=entryValue/entryVolume;
   rec.exitPrice=exitPrice;
   rec.lots=exitVolume;
   rec.holdSeconds=(int)MathMax(0,(long)(rec.exitTime-rec.entryTime));
   rec.regime=AX_REGIME_UNSAFE; // entry regime was not durably captured; do not fabricate a normal regime.
   rec.entryReason="RESTART_RECOVERED | ENTRY_THESIS_UNAVAILABLE";
   rec.entryModel=haveSetup ? setup.entryModel : "UNKNOWN";
   // Broker history is sufficient to prove the close and its financial result,
   // but this recovery path does not yet map every DEAL_REASON to an exit class.
   // Record NONE rather than falsely labelling a manual or external close as SL/TP.
   rec.exitReason=AX_EXIT_NONE;
   rec.grossProfit=grossProfit;
   rec.commission=commission;
   rec.swap=swap;
   rec.netProfit=grossProfit+commission+swap;
   rec.flipSeq=0;
   rec.isPartial=false;
   rec.rMultiple=EMPTY_VALUE;
   double tickSize=SymbolInfoDouble(saved.symbol,SYMBOL_TRADE_TICK_SIZE);
   double tickValue=SymbolInfoDouble(saved.symbol,SYMBOL_TRADE_TICK_VALUE);
   if(saved.originalRiskDistance>0.0 && tickSize>0.0 && tickValue>0.0 && exitVolume>0.0)
     {
      double originalRiskCurrency=(saved.originalRiskDistance/tickSize)*tickValue*exitVolume;
      if(originalRiskCurrency>0.0)
         rec.rMultiple=rec.netProfit/originalRiskCurrency;
     }

   // The trade journal is the durable source of the final slice's financial result.
   // Risk state is in-memory, so replay it on every startup recovery, including the
   // crash window where the journal append succeeded but risk registration did not.
   // Read the exact durable row to avoid substituting whole-position totals for the
   // final exit slice when earlier partial closes were already journalled.
   bool alreadyJournaled=(g_autopsy.LastAccountedDealTicket(saved.positionIdentifier)>=lastExitDeal);
   if(!alreadyJournaled)
     {
      g_autopsy.RecordTrade(rec);
      if(g_autopsy.LastAccountedDealTicket(saved.positionIdentifier)<lastExitDeal)
        {
         g_recoveryReady=false;
         g_virtualExitReady=false;
         g_hedgingLifecycleLock=true;
         g_engineState=AX_ENGINE_PAUSED;
         PrintFormat("FLIPDEMON FULL-CLOSE RECOVERY: journal write not confirmed for identifier=%I64u; both durable recovery records retained.",
                     saved.positionIdentifier);
         return(false);
        }
     }

   ulong durableDealTicket=0;
   bool durablePartial=false;
   double durableLots=0.0,durableNetProfit=0.0;
   if(!g_autopsy.LastAccountedRecord(saved.positionIdentifier,durableDealTicket,
                                      durablePartial,durableLots,durableNetProfit) ||
      durableDealTicket!=lastExitDeal || durablePartial || durableLots<=0.0)
     {
      g_recoveryReady=false;
      g_virtualExitReady=false;
      g_hedgingLifecycleLock=true;
      g_engineState=AX_ENGINE_PAUSED;
      PrintFormat("FLIPDEMON FULL-CLOSE RECOVERY: final journal row could not be verified for identifier=%I64u deal=%I64u.",
                  saved.positionIdentifier,lastExitDeal);
      return(false);
     }

   // Restore the complete campaign outcome, including previously journalled
   // partial slices and entry-side charges. The final journal row alone is only
   // the last slice and is not the campaign's total result.
   double campaignNetProfit=0.0;
   ulong campaignLastExitDeal=0;
   if(!AxGetCampaignNetProfit(saved.positionIdentifier,saved.symbol,InpMagicNumber,
                              campaignNetProfit,campaignLastExitDeal) ||
      campaignLastExitDeal!=lastExitDeal)
     {
      g_recoveryReady=false;
      g_virtualExitReady=false;
      g_hedgingLifecycleLock=true;
      g_engineState=AX_ENGINE_PAUSED;
      PrintFormat("FLIPDEMON FULL-CLOSE RECOVERY: complete campaign result unavailable for identifier=%I64u.",
                  saved.positionIdentifier);
      return(false);
     }
   // This function runs during startup reconciliation. Replaying the complete
   // broker-confirmed result restores the risk streak after an interrupted close.
   g_risk.RegisterTradeClosed(campaignNetProfit);

   if(g_restartRecovery.FindByPositionIdentifier(saved.positionIdentifier,setup) &&
      (!g_restartRecovery.RemoveOpenSetupByPositionIdentifier(saved.positionIdentifier) ||
       !g_restartRecovery.IsPersisting()))
     {
      g_recoveryReady=false;
      g_virtualExitReady=false;
      g_hedgingLifecycleLock=true;
      g_engineState=AX_ENGINE_PAUSED;
      return(false);
     }
   if(!g_virtualExitRegistry.Remove(saved.positionIdentifier) ||
      !g_virtualExitRegistry.IsPersisting())
     {
      g_virtualExitReady=false;
      g_hedgingLifecycleLock=true;
      g_engineState=AX_ENGINE_PAUSED;
      return(false);
     }
   PrintFormat("FLIPDEMON FULL-CLOSE RECOVERY: identifier=%I64u journal boundary=%I64u final deal=%I64u recovered volume=%.8f net=%.2f; stale lifecycle records removed.",
               saved.positionIdentifier,journalCursor,lastExitDeal,exitVolume,rec.netProfit);
   return(true);
  }

// Recover a locked partial close for one hedging leg without touching the
// single-position trade journal or global g_posState.
bool AxRecoverHedgingPartialCloseAction(const SAxVirtualExitRecord &saved)
  {
   if(!g_hedgingPartialLedgerReady || !g_hedgingPartialCloseLedger.IsPersisting() ||
      !g_virtualExitRegistry.IsPersisting() || !saved.actionLocked ||
      saved.actionCode!=3 || saved.positionIdentifier==0 ||
      saved.actionBaselineVolume<=0.0 || saved.entryTime<=0 ||
      saved.entryPrice<=0.0 || saved.entryVolume<=0.0 ||
      saved.symbol=="" || (saved.partialLastDealTicket==0 && saved.partialCloseCount>0))
      return(false);

   SAxManagedPosition live;
   if(!g_hedgingPositionManager.FindByIdentifier(saved.positionIdentifier,live) ||
      live.positionIdentifier!=saved.positionIdentifier || live.ticket==0 ||
      live.symbol!=saved.symbol || live.magic!=InpMagicNumber ||
      live.direction!=saved.dir || !PositionSelectByTicket(live.ticket) ||
      PositionGetString(POSITION_SYMBOL)!=saved.symbol ||
      (ulong)PositionGetInteger(POSITION_IDENTIFIER)!=saved.positionIdentifier ||
      (ulong)PositionGetInteger(POSITION_MAGIC)!=InpMagicNumber ||
      ((saved.dir==AX_DIR_BUY && PositionGetInteger(POSITION_TYPE)!=POSITION_TYPE_BUY) ||
       (saved.dir==AX_DIR_SELL && PositionGetInteger(POSITION_TYPE)!=POSITION_TYPE_SELL)))
      return(false);

   const double liveVolume=PositionGetDouble(POSITION_VOLUME);
   const double expectedReduction=saved.actionBaselineVolume-liveVolume;
   const double step=SymbolInfoDouble(saved.symbol,SYMBOL_VOLUME_STEP);
   const double tolerance=MathMax(step*0.5,0.0000001);
   if(step<=0.0 || !MathIsValidNumber(liveVolume) || liveVolume<=0.0 ||
      expectedReduction<=tolerance)
      return(false);

   const ulong ledgerHighWater=g_hedgingPartialCloseLedger.LastDealTicket(saved.positionIdentifier);
   if(ledgerHighWater<saved.partialLastDealTicket)
      return(false);

   // Recover both crash windows: ledger durable before registry cursor, and
   // registry cursor durable before action-lock release. Rebuild the complete
   // post-cursor broker-history slice and compare every aggregate with the
   // durable row. Verifying only the final deal ticket is insufficient when a
   // single close request is filled through several broker deals.
   if(ledgerHighWater>0 && ledgerHighWater>=saved.partialLastDealTicket)
     {
      SAxPartialCloseLedgerRecord accounted;
      if(!g_hedgingPartialCloseLedger.Find(saved.positionIdentifier,
                                            ledgerHighWater,accounted) ||
         accounted.symbol!=saved.symbol || accounted.magic!=InpMagicNumber ||
         accounted.direction!=saved.dir ||
         MathAbs(accounted.entryPrice-saved.entryPrice)>0.00000001 ||
         MathAbs(accounted.entryVolume-saved.entryVolume)>0.00000001 ||
         MathAbs(accounted.closedVolume-expectedReduction)>tolerance ||
         saved.partialClosedVolume+accounted.closedVolume>=saved.entryVolume-tolerance ||
         accounted.closeTime<saved.actionStartedAt)
         return(false);

      // If the registry cursor already equals the ledger high-water mark,
      // the history slice has already been committed. Re-querying strictly
      // after that cursor returns an empty slice, so validate the durable
      // ledger against the broker volume above and release only the action lock.
      if(saved.partialLastDealTicket<ledgerHighWater)
        {
         double historyClosePrice=0.0,historyGross=0.0,historyCommission=0.0;
         double historySwap=0.0,historyFees=0.0,historyClosedVolume=0.0;
         datetime historyCloseTime=0;
         ulong historyLastDeal=saved.partialLastDealTicket;
         if(!AxFetchCloseFinancialsByIdentifier(saved.positionIdentifier,saved.symbol,
                                                 InpMagicNumber,saved.dir,
                                                 saved.partialLastDealTicket,
                                                 historyClosePrice,historyGross,
                                                 historyCommission,historySwap,historyFees,
                                                 historyCloseTime,historyLastDeal,
                                                 historyClosedVolume) ||
            historyLastDeal!=ledgerHighWater ||
            historyCloseTime!=accounted.closeTime ||
            MathAbs(historyClosedVolume-accounted.closedVolume)>tolerance ||
            MathAbs(historyClosePrice-accounted.closePrice)>
               MathMax(SymbolInfoDouble(saved.symbol,SYMBOL_TRADE_TICK_SIZE)*0.51,0.00000001) ||
            MathAbs(historyGross-accounted.grossProfit)>0.0000001 ||
            MathAbs(historyCommission-accounted.commission)>0.0000001 ||
            MathAbs(historySwap-accounted.swap)>0.0000001 ||
            MathAbs(historyFees-accounted.fees)>0.0000001)
            return(false);

         // The ledger write won the crash race. Advance the durable cursor
         // only after the complete multi-deal history slice matches the row.
         if(!g_virtualExitRegistry.RecordPartialClose(saved.positionIdentifier,
                                                        accounted.closedVolume,ledgerHighWater) ||
            !g_virtualExitRegistry.IsPersisting())
            return(false);
        }
      if(!g_virtualExitRegistry.ResolveAction(saved.positionIdentifier,3) ||
         !g_virtualExitRegistry.IsPersisting())
         return(false);
      PrintFormat("FLIPDEMON HEDGING PARTIAL RECOVERY: identifier=%I64u verified durable slice %.8f at final deal=%I64u; action lock cleared.",
                  saved.positionIdentifier,accounted.closedVolume,ledgerHighWater);
      return(true);
     }

   double closePrice=0.0,grossProfit=0.0,commission=0.0,swap=0.0,fees=0.0,closedVolume=0.0;
   datetime closeTime=0;
   ulong lastDeal=saved.partialLastDealTicket;
   if(!AxFetchCloseFinancialsByIdentifier(saved.positionIdentifier,saved.symbol,
                                           InpMagicNumber,saved.dir,
                                           saved.partialLastDealTicket,
                                           closePrice,grossProfit,commission,swap,fees,
                                           closeTime,lastDeal,closedVolume) ||
      lastDeal<=saved.partialLastDealTicket || closeTime<=0 ||
      MathAbs(expectedReduction-closedVolume)>tolerance ||
      saved.partialClosedVolume+closedVolume>=saved.entryVolume-tolerance)
      return(false);

   // The ledger write is idempotent by (position identifier, final deal ticket).
   // Only after it is durable may the virtual-exit cursor advance and unlock.
   if(ledgerHighWater>lastDeal)
      return(false);
   if(!AxRecordHedgingPartialCloseLedger(saved,closePrice,grossProfit,commission,swap,fees,
                                          closeTime,lastDeal,closedVolume))
      return(false);
   if(!g_virtualExitRegistry.RecordPartialClose(saved.positionIdentifier,closedVolume,lastDeal) ||
      !g_virtualExitRegistry.IsPersisting())
      return(false);
   if(!g_virtualExitRegistry.ResolveAction(saved.positionIdentifier,3) ||
      !g_virtualExitRegistry.IsPersisting())
      return(false);

   PrintFormat("FLIPDEMON HEDGING PARTIAL RECOVERY: identifier=%I64u ticket=%I64u closed=%.8f remaining=%.8f deal=%I64u; per-leg ledger durable.",
               saved.positionIdentifier,live.ticket,closedVolume,liveVolume,lastDeal);
   return(true);
  }

// Rebuild the immutable final-liquidation record from the complete position
// history. This deliberately aggregates prior scale-outs and the final exit.
bool AxBuildHedgingFullCloseRecord(const SAxVirtualExitRecord &saved,
                                   SAxFullCloseLedgerRecord &recordOut)
  {
   if(!g_hedgingFullCloseLedgerReady || !g_hedgingFullCloseLedger.IsPersisting() ||
      !g_hedgingPartialLedgerReady || !g_hedgingPartialCloseLedger.IsPersisting() ||
      saved.positionIdentifier==0 || saved.symbol=="" || saved.entryTime<=0 ||
      saved.entryPrice<=0.0 || saved.entryVolume<=0.0 ||
      saved.actionBaselineVolume<=0.0 || !MathIsValidNumber(saved.actionBaselineVolume) ||
      (saved.dir!=AX_DIR_BUY && saved.dir!=AX_DIR_SELL) ||
      !g_hedgingPositionManager.IsComplete() ||
      !HistorySelectByPosition((long)saved.positionIdentifier))
      return(false);

   SAxManagedPosition live;
   if(g_hedgingPositionManager.FindByIdentifier(saved.positionIdentifier,live))
      return(false); // never journal a position that still has live broker volume

   const long entryTypeExpected=(saved.dir==AX_DIR_BUY)?DEAL_TYPE_BUY:DEAL_TYPE_SELL;
   const long exitTypeExpected=(saved.dir==AX_DIR_BUY)?DEAL_TYPE_SELL:DEAL_TYPE_BUY;
   double entryVolume=0.0,entryValue=0.0,exitVolume=0.0,exitValue=0.0;
   double gross=0.0,commission=0.0,swap=0.0,fees=0.0;
   double finalActionExitVolume=0.0;
   datetime lastExitTime=0;
   ulong firstEntryDeal=0,lastExitDeal=0;
   int exitCount=0;
   bool historyValid=true;
   for(int i=0;i<HistoryDealsTotal();i++)
     {
      const ulong deal=HistoryDealGetTicket(i);
      if(deal==0 ||
         (ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID)!=saved.positionIdentifier ||
         HistoryDealGetString(deal,DEAL_SYMBOL)!=saved.symbol ||
         (ulong)HistoryDealGetInteger(deal,DEAL_MAGIC)!=InpMagicNumber)
        {
         historyValid=false;
         break;
        }
      const long entry=HistoryDealGetInteger(deal,DEAL_ENTRY);
      const long type=HistoryDealGetInteger(deal,DEAL_TYPE);
      const double volume=HistoryDealGetDouble(deal,DEAL_VOLUME);
      const double price=HistoryDealGetDouble(deal,DEAL_PRICE);
      const double profit=HistoryDealGetDouble(deal,DEAL_PROFIT);
      const double dealCommission=HistoryDealGetDouble(deal,DEAL_COMMISSION);
      const double dealSwap=HistoryDealGetDouble(deal,DEAL_SWAP);
      const double dealFees=HistoryDealGetDouble(deal,DEAL_FEE);
      const datetime dealTime=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
      if(entry==DEAL_ENTRY_INOUT || !MathIsValidNumber(volume) ||
         volume<=0.0 || !MathIsValidNumber(price) || price<=0.0 ||
         !MathIsValidNumber(profit) || !MathIsValidNumber(dealCommission) ||
         !MathIsValidNumber(dealSwap) || !MathIsValidNumber(dealFees) || dealTime<=0)
        {
         historyValid=false;
         break;
        }
      gross+=profit;
      commission+=dealCommission;
      swap+=dealSwap;
      fees+=dealFees;
      if(entry==DEAL_ENTRY_IN)
        {
         if(type!=entryTypeExpected)
           {
            historyValid=false;
            break;
           }
         entryVolume+=volume;
         entryValue+=volume*price;
         if(firstEntryDeal==0 || deal<firstEntryDeal) firstEntryDeal=deal;
        }
      else if(entry==DEAL_ENTRY_OUT || entry==DEAL_ENTRY_OUT_BY)
        {
         if(type!=exitTypeExpected)
           {
            historyValid=false;
            break;
           }
         exitVolume+=volume;
         exitValue+=volume*price;
         // The final liquidation must account for the exact residual broker
         // volume captured before actionCode=4 was submitted. Earlier partial
         // exits have deal tickets at or below the durable partial-close cursor.
         if(deal>saved.partialLastDealTicket)
            finalActionExitVolume+=volume;
         exitCount++;
         if(deal>lastExitDeal)
           {
            lastExitDeal=deal;
            lastExitTime=dealTime;
           }
        }
      else
        {
         historyValid=false;
         break;
        }
     }
   const double volumeStep=SymbolInfoDouble(saved.symbol,SYMBOL_VOLUME_STEP);
   const double volumeTolerance=MathMax(volumeStep*0.51,0.0000001);
   const double tickSize=SymbolInfoDouble(saved.symbol,SYMBOL_TRADE_TICK_SIZE);
   const double priceTolerance=MathMax(tickSize*0.51,0.00000001);
   if(!historyValid || firstEntryDeal==0 || lastExitDeal==0 || exitCount<=0 ||
      entryVolume<=0.0 || exitVolume<=0.0 || exitValue<=0.0 ||
      MathAbs(entryVolume-saved.entryVolume)>volumeTolerance ||
      MathAbs(entryValue/entryVolume-saved.entryPrice)>priceTolerance ||
      MathAbs(exitVolume-saved.entryVolume)>volumeTolerance ||
      MathAbs(finalActionExitVolume-saved.actionBaselineVolume)>volumeTolerance ||
      lastExitDeal<=saved.partialLastDealTicket ||
      lastExitTime<=0 || (saved.actionStartedAt>0 && lastExitTime<saved.actionStartedAt))
      return(false);

   // Reconcile every committed partial-close action, not just the final row.
   // partialCloseCount is incremented once per durable action; one action may
   // itself aggregate several broker deals. The ledger therefore has one row
   // per action, keyed by (position identifier, final deal ticket).
   if(saved.partialClosedVolume>volumeTolerance)
     {
      if(saved.partialCloseCount<=0 || saved.partialLastDealTicket==0)
         return(false);

      double ledgerPartialVolume=0.0;
      int ledgerPartialCount=0;
      ulong ledgerLastDeal=0;
      // Do not reduce this to Find(lastDeal): every earlier action row is part
      // of the durable campaign contract and must agree before finalization.
      for(int ledgerIndex=0;ledgerIndex<g_hedgingPartialCloseLedger.Count();ledgerIndex++)
        {
         SAxPartialCloseLedgerRecord partial;
         if(!g_hedgingPartialCloseLedger.GetAt(ledgerIndex,partial))
            return(false);
         if(partial.positionIdentifier!=saved.positionIdentifier)
            continue;
         if(partial.symbol!=saved.symbol || partial.magic!=InpMagicNumber ||
            partial.direction!=saved.dir || partial.entryTime!=saved.entryTime ||
            MathAbs(partial.entryPrice-saved.entryPrice)>priceTolerance ||
            MathAbs(partial.entryVolume-saved.entryVolume)>volumeTolerance ||
            partial.closedVolume<=0.0 || !MathIsValidNumber(partial.closedVolume))
            return(false);
         ledgerPartialVolume+=partial.closedVolume;
         ledgerPartialCount++;
         if(partial.dealTicket>ledgerLastDeal)
            ledgerLastDeal=partial.dealTicket;
        }

      if(ledgerPartialCount!=saved.partialCloseCount ||
         ledgerLastDeal!=saved.partialLastDealTicket ||
         MathAbs(ledgerPartialVolume-saved.partialClosedVolume)>volumeTolerance)
         return(false);
     }
   else if(saved.partialCloseCount!=0 || saved.partialLastDealTicket!=0)
      return(false);

   ZeroMemory(recordOut);
   recordOut.positionIdentifier=saved.positionIdentifier;
   recordOut.finalDealTicket=lastExitDeal;
   recordOut.lastExitDealTicket=lastExitDeal;
   recordOut.symbol=saved.symbol;
   recordOut.magic=InpMagicNumber;
   recordOut.direction=saved.dir;
   recordOut.entryTime=saved.entryTime;
   recordOut.entryPrice=entryValue/entryVolume;
   recordOut.entryVolume=entryVolume;
   recordOut.closeTime=lastExitTime;
   recordOut.weightedClosePrice=exitValue/exitVolume;
   recordOut.totalClosedVolume=exitVolume;
   recordOut.exitDealCount=exitCount;
   recordOut.grossProfit=gross;
   recordOut.commission=commission;
   recordOut.swap=swap;
   recordOut.fees=fees;
   recordOut.netProfit=gross+commission+swap+fees;
   recordOut.partialClosedVolume=saved.partialClosedVolume;
   return(MathIsValidNumber(recordOut.netProfit) &&
          recordOut.weightedClosePrice>0.0);
  }

// Rebuild each symbol's consecutive-outcome state from immutable, broker-confirmed
// campaign records. Each symbol ledger preserves its own close order. The risk
// registry receipt key makes repeated recovery calls idempotent within this run.
bool AxReplayPortfolioClosedCampaignOutcomes(void)
  {
   if(!g_multiSymbolRiskRegistry.IsReady() ||
      !g_hedgingFullCloseLedgerReady ||
      !g_hedgingFullCloseLedger.IsPersisting())
      return(false);
   for(int i=0;i<g_hedgingFullCloseLedger.Count();i++)
     {
      SAxFullCloseLedgerRecord record;
      if(!g_hedgingFullCloseLedger.GetAt(i,record) ||
         record.positionIdentifier==0 || record.symbol=="" ||
         !g_multiSymbolRiskRegistry.RestoreTradeClosedOnce(
            record.symbol,record.positionIdentifier,record.netProfit))
        {
         PrintFormat("FLIPDEMON PORTFOLIO RISK RECOVERY FAILED: full-close record index=%d could not be applied.",i);
         return(false);
        }
     }
   return(true);
  }

// The final journal is written before the virtual-exit row is removed. Replaying
// after a crash is idempotent because the ledger accepts only an identical row.

string AxPortfolioExitBenchmarkKey(const ulong positionIdentifier,const string field)
  {
   if(positionIdentifier==0 || field=="") return("");
   return(StringFormat("AXEXB_%I64d_%I64u_%I64u_%s",
                       (long)AccountInfoInteger(ACCOUNT_LOGIN),
                       InpMagicNumber,positionIdentifier,field));
  }

bool AxCapturePortfolioExitBenchmark(const SAxManagedPosition &live)
  {
   if(live.positionIdentifier==0 || live.symbol=="" ||
      (live.direction!=AX_DIR_BUY && live.direction!=AX_DIR_SELL))
      return(false);
   MqlTick quote;
   double point=SymbolInfoDouble(live.symbol,SYMBOL_POINT);
   if(point<=0.0 || !SymbolInfoTick(live.symbol,quote) ||
      quote.bid<=0.0 || quote.ask<quote.bid || quote.time_msc<=0)
      return(false);
   string bidKey=AxPortfolioExitBenchmarkKey(live.positionIdentifier,"B");
   string askKey=AxPortfolioExitBenchmarkKey(live.positionIdentifier,"A");
   string pointKey=AxPortfolioExitBenchmarkKey(live.positionIdentifier,"P");
   string timeKey=AxPortfolioExitBenchmarkKey(live.positionIdentifier,"T");
   if(bidKey=="" || askKey=="" || pointKey=="" || timeKey=="")
      return(false);
   if(GlobalVariableSet(bidKey,quote.bid)<=0 ||
      GlobalVariableSet(askKey,quote.ask)<=0 ||
      GlobalVariableSet(pointKey,point)<=0 ||
      GlobalVariableSet(timeKey,(double)quote.time_msc)<=0)
      return(false);
   GlobalVariablesFlush();
   return(true);
  }

bool AxRecordPortfolioExitCalibration(const SAxFullCloseLedgerRecord &closed)
  {
   if(closed.positionIdentifier==0 || closed.symbol=="" ||
      closed.weightedClosePrice<=0.0 || closed.closeTime<=0 ||
      (closed.direction!=AX_DIR_BUY && closed.direction!=AX_DIR_SELL))
      return(false);
   string bidKey=AxPortfolioExitBenchmarkKey(closed.positionIdentifier,"B");
   string askKey=AxPortfolioExitBenchmarkKey(closed.positionIdentifier,"A");
   string pointKey=AxPortfolioExitBenchmarkKey(closed.positionIdentifier,"P");
   string timeKey=AxPortfolioExitBenchmarkKey(closed.positionIdentifier,"T");
   if(!GlobalVariableCheck(bidKey) || !GlobalVariableCheck(askKey) ||
      !GlobalVariableCheck(pointKey) || !GlobalVariableCheck(timeKey))
      return(false);
   double bid=GlobalVariableGet(bidKey);
   double ask=GlobalVariableGet(askKey);
   double point=GlobalVariableGet(pointKey);
   double timeMsc=GlobalVariableGet(timeKey);
   if(!MathIsValidNumber(bid) || !MathIsValidNumber(ask) ||
      !MathIsValidNumber(point) || !MathIsValidNumber(timeMsc) ||
      bid<=0.0 || ask<bid || point<=0.0 || timeMsc<=0.0)
      return(false);
   // Use the exact final broker deal, not the campaign's weighted average,
   // which may include earlier externally reduced volume.
   if(!HistoryDealSelect(closed.finalDealTicket) ||
      (ulong)HistoryDealGetInteger(closed.finalDealTicket,DEAL_POSITION_ID)!=closed.positionIdentifier ||
      HistoryDealGetString(closed.finalDealTicket,DEAL_SYMBOL)!=closed.symbol ||
      (ulong)HistoryDealGetInteger(closed.finalDealTicket,DEAL_MAGIC)!=closed.magic ||
      HistoryDealGetInteger(closed.finalDealTicket,DEAL_ENTRY)!=DEAL_ENTRY_OUT)
      return(false);
   long expectedCloseType=(closed.direction==AX_DIR_BUY)?DEAL_TYPE_SELL:DEAL_TYPE_BUY;
   if(HistoryDealGetInteger(closed.finalDealTicket,DEAL_TYPE)!=expectedCloseType)
      return(false);
   double brokerClosePrice=HistoryDealGetDouble(closed.finalDealTicket,DEAL_PRICE);
   if(!MathIsValidNumber(brokerClosePrice) || brokerClosePrice<=0.0)
      return(false);
   double executable=(closed.direction==AX_DIR_BUY)?bid:ask;
   double adverseSlippagePts=(closed.direction==AX_DIR_BUY)
      ?MathMax(0.0,(executable-brokerClosePrice)/point)
      :MathMax(0.0,(brokerClosePrice-executable)/point);
   if(!MathIsValidNumber(adverseSlippagePts))
      return(false);
   int symbolIndex=AxPortfolioSpreadCostIndex(closed.symbol);
   if(symbolIndex<0) return(false);
   if(closed.symbol!=_Symbol)
     {
      if(symbolIndex>=ArraySize(g_portfolioExecutionQualityJournalReady) ||
         !g_portfolioExecutionQualityJournalReady[symbolIndex] ||
         !g_portfolioExecutionQualityJournals[symbolIndex].Record(
            closed.closeTime,"EXIT",(closed.direction==AX_DIR_BUY)?1:-1,
            bid,ask,point,0.0,0,0,adverseSlippagePts,0,(long)timeMsc))
         return(false);
     }
   if(!AxObservePortfolioExitSlippage(closed.symbol,adverseSlippagePts,closed.closeTime))
      return(false);
   GlobalVariableDel(bidKey);
   GlobalVariableDel(askKey);
   GlobalVariableDel(pointKey);
   GlobalVariableDel(timeKey);
   GlobalVariablesFlush();
   return(true);
  }

bool AxFinalizeHedgingFullClose(const SAxVirtualExitRecord &saved)
  {
   SAxFullCloseLedgerRecord finalRecord;
   if(!AxBuildHedgingFullCloseRecord(saved,finalRecord) ||
      !g_hedgingFullCloseLedger.Record(finalRecord) ||
      !g_hedgingFullCloseLedger.IsPersisting())
      return(false);
   SAxFullCloseLedgerRecord verified;
   if(!g_hedgingFullCloseLedger.Find(saved.positionIdentifier,verified) ||
      verified.finalDealTicket!=finalRecord.finalDealTicket ||
      MathAbs(verified.totalClosedVolume-finalRecord.totalClosedVolume)>0.0000001 ||
      MathAbs(verified.netProfit-finalRecord.netProfit)>0.0000001)
      return(false);
   // The benchmark was durably captured before the close request. Match it
   // only to this broker-confirmed immutable final close record.
   if(!AxRecordPortfolioExitCalibration(verified) && InpVerboseLogging)
      PrintFormat("FLIPDEMON EXIT CALIBRATION: no usable exact-position benchmark for %s id=%I64u; sample excluded.",
                  verified.symbol,verified.positionIdentifier);
   // Apply the broker-confirmed campaign outcome after verifying the immutable
   // liquidation record. Startup replay and close retries share this position key.
   if(!g_multiSymbolRiskRegistry.RegisterTradeClosedOnce(
         verified.symbol,verified.positionIdentifier,verified.netProfit))
      return(false);
   // The open-setup registry is a third durable lifecycle index. Remove it
   // by POSITION_IDENTIFIER only after the immutable full-close record is
   // verified. This is idempotent, so a later state-ledger retry is safe.
   if(!g_recoveryInitialized || !g_restartRecovery.IsPersisting())
      return(false);
   SAxOpenSetupRecord recoveredSetup;
   if(g_restartRecovery.FindByPositionIdentifier(saved.positionIdentifier,recoveredSetup) &&
      (!g_restartRecovery.RemoveOpenSetupByPositionIdentifier(saved.positionIdentifier) ||
       !g_restartRecovery.IsPersisting()))
      return(false);

   // Keep the virtual-exit action lock until both durable lifecycle ledgers
   // have committed. A failed state removal must remain recoverable on restart.
   if(!g_positionStateRegistryReady ||
      !g_positionStateRegistry.Remove(saved.positionIdentifier) ||
      !g_positionStateRegistry.IsPersisting())
      return(false);
   if(!g_virtualExitRegistry.Remove(saved.positionIdentifier) ||
      !g_virtualExitRegistry.IsPersisting())
      return(false);
   PrintFormat("FLIPDEMON HEDGING FULL CLOSE: identifier=%I64u final deal=%I64u volume=%.8f net=%.2f; immutable liquidation journal committed.",
               saved.positionIdentifier,finalRecord.finalDealTicket,
               finalRecord.totalClosedVolume,finalRecord.netProfit);
   return(true);
  }

// Restart/tick recovery for actionCode=4. It never submits another close request.
// If any live volume remains after an uncertain close, the action stays quarantined.
bool AxRecoverLockedHedgingFullCloseActions(void)
  {
   if(!g_virtualExitInitialized || !g_virtualExitRegistry.IsPersisting() ||
      !g_hedgingPositionManager.IsComplete() || !g_hedgingFullCloseLedgerReady ||
      !g_hedgingFullCloseLedger.IsPersisting())
      return(false);

   // Never infer completion from a durable action lock or an old request result.
   // Refresh broker truth before touching any actionCode=4 record.
   if(!g_hedgingPositionManager.RefreshAll(InpMagicNumber))
     {
      g_virtualExitReady=false;
      g_hedgingLifecycleLock=true;
      g_recoveryReady=false;
      g_engineState=AX_ENGINE_PAUSED;
      Print("FLIPDEMON HEDGING FULL-CLOSE RECOVERY: broker snapshot incomplete; locked actions preserved.");
      return(false);
     }

   bool allActionsResolved=true;
   for(int i=0;i<g_virtualExitRegistry.Count();i++)
     {
      SAxVirtualExitRecord saved;
      if(!g_virtualExitRegistry.GetAt(i,saved)) return(false);
      if(!saved.actionLocked || saved.actionCode!=4) continue;

      // Quarantine is position-local. An unresolved live leg must not prevent
      // independent, broker-proven closed identifiers later in this registry
      // from completing their own durable journal and cleanup sequence.
      SAxManagedPosition stillLive;
      if(saved.positionIdentifier==0 || saved.actionBaselineVolume<=0.0 ||
         !MathIsValidNumber(saved.actionBaselineVolume) ||
         g_hedgingPositionManager.FindByIdentifier(saved.positionIdentifier,stillLive))
        {
         allActionsResolved=false;
         g_virtualExitReady=false;
         g_hedgingLifecycleLock=true;
         g_recoveryReady=false;
         g_engineState=AX_ENGINE_PAUSED;
         PrintFormat("FLIPDEMON HEDGING FULL-CLOSE RECOVERY QUARANTINE: identifier=%I64u still has live broker exposure or invalid baseline; action lock retained and no retry issued.",
                     saved.positionIdentifier);
         continue;
        }

      // Broker absence is necessary but not sufficient. AxBuildHedgingFullCloseRecord
      // independently requires complete, correctly attributed exit-deal volume.
      if(!AxFinalizeHedgingFullClose(saved))
        {
         allActionsResolved=false;
         g_virtualExitReady=false;
         g_hedgingLifecycleLock=true;
         g_recoveryReady=false;
         g_engineState=AX_ENGINE_PAUSED;
         PrintFormat("FLIPDEMON HEDGING FULL-CLOSE RECOVERY QUARANTINE: identifier=%I64u has no live position but complete deal-history finalization is unavailable; action lock retained.",
                     saved.positionIdentifier);
         continue;
        }
      // Finalization removes this registry row. Revisit the same index because
      // the next locked record shifts into its place.
      i--;
     }
   // A single unresolved identifier still blocks execution, even though other
   // independently verified campaigns may now have completed recovery. Keep the
   // unresolved record intact so the next tick/restart can retry its own evidence.
   return(allActionsResolved);
  }

bool AxRecoverLockedPartialCloseActions(void)
  {
   if(!g_virtualExitInitialized || !g_virtualExitRegistry.IsPersisting() ||
      !g_hedgingPositionManager.IsComplete())
      return(false);

   // Account mode, not the current leg count, selects the recovery ledger.
   // A hedging account may have only one surviving leg after other positions close.
   // Never route any hedging-account partial close through the legacy single-trade journal.
   long marginMode=AccountInfoInteger(ACCOUNT_MARGIN_MODE);
   bool hedgingAccount=(marginMode==ACCOUNT_MARGIN_MODE_RETAIL_HEDGING);
   if(hedgingAccount)
     {
      bool allHedgingActionsResolved=true;
      for(int i=0;i<g_virtualExitRegistry.Count();i++)
        {
         SAxVirtualExitRecord hedged;
         if(!g_virtualExitRegistry.GetAt(i,hedged))
           {
            allHedgingActionsResolved=false;
            g_virtualExitReady=false;
            g_hedgingLifecycleLock=true;
            g_recoveryReady=false;
            g_engineState=AX_ENGINE_PAUSED;
            Print("FLIPDEMON HEDGING PARTIAL RECOVERY: registry read failed; remaining actions stay locked.");
            break;
           }
         if(!hedged.actionLocked || hedged.actionCode!=3) continue;
         if(!AxRecoverHedgingPartialCloseAction(hedged))
           {
            allHedgingActionsResolved=false;
            g_virtualExitReady=false;
            g_hedgingLifecycleLock=true;
            g_recoveryReady=false;
            g_engineState=AX_ENGINE_PAUSED;
            PrintFormat("FLIPDEMON HEDGING PARTIAL RECOVERY QUARANTINE: identifier=%I64u remains locked; independent positions will still be checked; no retry or journal mutation.",
                        hedged.positionIdentifier);
            continue;
           }
        }
      return(allHedgingActionsResolved);
     }

   for(int i=0;i<g_virtualExitRegistry.Count();i++)
     {
      SAxVirtualExitRecord saved;
      if(!g_virtualExitRegistry.GetAt(i,saved)) return(false);
      if(!saved.actionLocked || saved.actionCode!=3) continue;
      if(saved.actionBaselineVolume<=0.0 || saved.positionIdentifier==0)
        {
         g_virtualExitReady=false;
         g_hedgingLifecycleLock=true;
         PrintFormat("FLIPDEMON PARTIAL RECOVERY QUARANTINE: legacy action lock for identifier=%I64u has no baseline volume.",
                     saved.positionIdentifier);
         return(false);
        }

      ulong journalCursor=saved.partialLastDealTicket;
      bool journalRowPartial=false;
      double journalRowLots=0.0,journalRowNetProfit=0.0;
      bool journalRowFound=g_autopsy.LastAccountedRecord(saved.positionIdentifier,
                                                          journalCursor,journalRowPartial,
                                                          journalRowLots,journalRowNetProfit);
      ulong journalHighWater=g_autopsy.LastAccountedDealTicket(saved.positionIdentifier);
      if(saved.partialLastDealTicket>journalHighWater ||
         (journalRowFound && (journalCursor<saved.partialLastDealTicket ||
                              !MathIsValidNumber(journalRowNetProfit))))
        {
         g_virtualExitReady=false;
         g_hedgingLifecycleLock=true;
         g_recoveryReady=false;
         g_engineState=AX_ENGINE_PAUSED;
         PrintFormat("FLIPDEMON PARTIAL RECOVERY QUARANTINE: registry deal cursor %I64u is ahead of durable journal cursor %I64u for identifier=%I64u.",
                     saved.partialLastDealTicket,journalHighWater,saved.positionIdentifier);
         return(false);
        }
      if(!journalRowFound)
         journalCursor=saved.partialLastDealTicket;

      if(!HistorySelectByPosition((long)saved.positionIdentifier))
         return(false);
      double historyExitVolume=0.0,journalExitVolume=0.0,unaccountedExitVolume=0.0;
      double allWeightedClose=0.0,allGross=0.0,allCommission=0.0,allSwap=0.0;
      double pendingWeightedClose=0.0,pendingGross=0.0,pendingCommission=0.0,pendingSwap=0.0;
      datetime allCloseTime=0,pendingCloseTime=0;
      ulong lastExitDeal=saved.partialLastDealTicket;
      ulong lastJournalExitDeal=saved.partialLastDealTicket;
      ulong lastUnaccountedExitDeal=journalCursor;
      bool historyValid=true;
      for(int d=0;d<HistoryDealsTotal();d++)
        {
         ulong deal=HistoryDealGetTicket(d);
         if(deal==0 || deal<=saved.partialLastDealTicket) continue;
         if((ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID)!=saved.positionIdentifier ||
            HistoryDealGetString(deal,DEAL_SYMBOL)!=saved.symbol ||
            (ulong)HistoryDealGetInteger(deal,DEAL_MAGIC)!=InpMagicNumber)
           {
            historyValid=false;
            break;
           }
         long entry=HistoryDealGetInteger(deal,DEAL_ENTRY);
         if(entry==DEAL_ENTRY_INOUT)
           {
            historyValid=false;
            break;
           }
         if(entry!=DEAL_ENTRY_OUT && entry!=DEAL_ENTRY_OUT_BY) continue;
         double volume=HistoryDealGetDouble(deal,DEAL_VOLUME);
         double price=HistoryDealGetDouble(deal,DEAL_PRICE);
         if(!MathIsValidNumber(volume) || volume<=0.0 ||
            !MathIsValidNumber(price) || price<=0.0)
           {
            historyValid=false;
            break;
           }
         double profit=HistoryDealGetDouble(deal,DEAL_PROFIT);
         double dealCommission=HistoryDealGetDouble(deal,DEAL_COMMISSION);
         double dealSwap=HistoryDealGetDouble(deal,DEAL_SWAP);
         datetime dealTime=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
         historyExitVolume+=volume;
         allWeightedClose+=price*volume;
         allGross+=profit;
         allCommission+=dealCommission;
         allSwap+=dealSwap;
         if(deal>lastExitDeal)
           {
            lastExitDeal=deal;
            allCloseTime=dealTime;
           }
         if(deal<=journalCursor)
           {
            journalExitVolume+=volume;
            if(deal>lastJournalExitDeal) lastJournalExitDeal=deal;
           }
         else
           {
            unaccountedExitVolume+=volume;
            pendingWeightedClose+=price*volume;
            pendingGross+=profit;
            pendingCommission+=dealCommission;
            pendingSwap+=dealSwap;
            if(deal>lastUnaccountedExitDeal)
              {
               lastUnaccountedExitDeal=deal;
               pendingCloseTime=dealTime;
              }
           }
        }
      if(!historyValid)
        {
         g_virtualExitReady=false;
         g_hedgingLifecycleLock=true;
         g_recoveryReady=false;
         g_engineState=AX_ENGINE_PAUSED;
         PrintFormat("FLIPDEMON PARTIAL RECOVERY QUARANTINE: invalid, foreign-magic or reversal deal history for identifier=%I64u.",
                     saved.positionIdentifier);
         return(false);
        }

      bool journalAdvanced=(journalCursor>saved.partialLastDealTicket);
      if(journalAdvanced &&
         (!journalRowFound || lastJournalExitDeal!=journalCursor || journalExitVolume<=0.0))
        {
         g_virtualExitReady=false;
         g_hedgingLifecycleLock=true;
         g_recoveryReady=false;
         g_engineState=AX_ENGINE_PAUSED;
         PrintFormat("FLIPDEMON PARTIAL RECOVERY QUARANTINE: journal cursor %I64u does not match exact exit-deal history for identifier=%I64u.",
                     journalCursor,saved.positionIdentifier);
         return(false);
        }

      SAxManagedPosition live;
      bool positionStillOpen=g_hedgingPositionManager.FindByIdentifier(saved.positionIdentifier,live);
      double step=SymbolInfoDouble(saved.symbol,SYMBOL_VOLUME_STEP);
      double tolerance=MathMax(step*0.5,0.0000001);
      if(step<=0.0) return(false);

      if(!positionStillOpen)
        {
         if(MathAbs(historyExitVolume-saved.actionBaselineVolume)>tolerance ||
            historyExitVolume<=0.0 || allWeightedClose<=0.0)
           {
            g_virtualExitReady=false;
            g_hedgingLifecycleLock=true;
            g_recoveryReady=false;
            g_engineState=AX_ENGINE_PAUSED;
            PrintFormat("FLIPDEMON PARTIAL RECOVERY QUARANTINE: closed identifier=%I64u exit volume %.8f does not reconcile to action baseline %.8f.",
                        saved.positionIdentifier,historyExitVolume,saved.actionBaselineVolume);
            return(false);
           }

         // A durable non-partial row at the final exit ticket means the close
         // was journalled before the crash. Re-run cleanup only, never append it again.
         if(journalAdvanced && !journalRowPartial)
           {
            if(journalCursor!=lastExitDeal)
               return(false);
            if(!AxRecoverFullyClosedPosition(saved,historyExitVolume,
                                             allWeightedClose/historyExitVolume,
                                             allGross,allCommission,allSwap,allCloseTime,
                                             journalCursor,lastExitDeal))
               return(false);
            continue;
           }

         double expectedFinalVolume=saved.actionBaselineVolume-journalExitVolume;
         if(journalAdvanced && !journalRowPartial)
            return(false);
         if(MathAbs(unaccountedExitVolume-expectedFinalVolume)>tolerance ||
            unaccountedExitVolume<=0.0 || pendingWeightedClose<=0.0 ||
            lastUnaccountedExitDeal<=journalCursor)
           {
            g_virtualExitReady=false;
            g_hedgingLifecycleLock=true;
            g_recoveryReady=false;
            g_engineState=AX_ENGINE_PAUSED;
            PrintFormat("FLIPDEMON FULL-CLOSE RECOVERY QUARANTINE: identifier=%I64u remaining expected=%.8f unaccounted exit volume=%.8f journal cursor=%I64u.",
                        saved.positionIdentifier,expectedFinalVolume,
                        unaccountedExitVolume,journalCursor);
            return(false);
           }
         if(!AxRecoverFullyClosedPosition(saved,unaccountedExitVolume,
                                          pendingWeightedClose/unaccountedExitVolume,
                                          pendingGross,pendingCommission,pendingSwap,
                                          pendingCloseTime,journalCursor,lastUnaccountedExitDeal))
            return(false);
         continue;
        }

      if(live.symbol!=saved.symbol || live.magic!=InpMagicNumber ||
         live.positionIdentifier!=saved.positionIdentifier ||
         !PositionSelectByTicket(live.ticket))
         return(false);
      double currentVolume=PositionGetDouble(POSITION_VOLUME);
      double expectedReduction=saved.actionBaselineVolume-currentVolume;
      if(expectedReduction<=tolerance ||
         MathAbs(expectedReduction-historyExitVolume)>tolerance)
        {
         g_virtualExitReady=false;
         g_hedgingLifecycleLock=true;
         g_engineState=AX_ENGINE_PAUSED;
         PrintFormat("FLIPDEMON PARTIAL RECOVERY QUARANTINE: identifier=%I64u baseline=%.8f live=%.8f reduction=%.8f dealVolume=%.8f; no journal mutation.",
                     saved.positionIdentifier,saved.actionBaselineVolume,currentVolume,
                     expectedReduction,historyExitVolume);
         return(false);
        }
      if(journalAdvanced && !journalRowPartial)
        {
         g_virtualExitReady=false;
         g_hedgingLifecycleLock=true;
         g_recoveryReady=false;
         g_engineState=AX_ENGINE_PAUSED;
         PrintFormat("FLIPDEMON PARTIAL RECOVERY QUARANTINE: full-close journal row exists while position %I64u remains open.",
                     saved.positionIdentifier);
         return(false);
        }
      if(!g_posState.active || g_positionIdentifier!=saved.positionIdentifier)
        {
         g_virtualExitReady=false;
         g_hedgingLifecycleLock=true;
         g_recoveryReady=false;
         g_engineState=AX_ENGINE_PAUSED;
         PrintFormat("FLIPDEMON PARTIAL RECOVERY QUARANTINE: broker volume reconciles for identifier=%I64u, but restored campaign state is unavailable.",
                     saved.positionIdentifier);
         return(false);
        }

      if(journalAdvanced)
        {
         if(!g_virtualExitRegistry.RecordPartialClose(saved.positionIdentifier,
                                                       journalExitVolume,journalCursor) ||
            !g_virtualExitRegistry.IsPersisting())
           {
            g_virtualExitReady=false;
            g_hedgingLifecycleLock=true;
            g_engineState=AX_ENGINE_PAUSED;
            return(false);
           }
        }
      g_posState.lots=saved.actionBaselineVolume-journalExitVolume;
      g_posState.lastAccountedDealTicket=journalCursor;
      if(journalExitVolume>tolerance)
         g_posState.partialTaken=true;

      if(unaccountedExitVolume>tolerance)
        {
         double closePrice=0.0,grossProfit=0.0,commission=0.0,swap=0.0,closedVolume=0.0;
         datetime closeTime=0;
         ulong lastDeal=journalCursor;
         if(!AxFetchCloseFinancials(live.ticket,journalCursor,
                                    closePrice,grossProfit,commission,swap,closeTime,lastDeal,closedVolume) ||
            MathAbs(closedVolume-unaccountedExitVolume)>tolerance)
            return(false);
         if(!AxCommitPartialClose(unaccountedExitVolume,closePrice,grossProfit,commission,
                                  swap,closeTime,lastDeal))
            return(false);
         PrintFormat("FLIPDEMON PARTIAL RECOVERY: identifier=%I64u reconciled new partial volume=%.8f remaining=%.8f lastDeal=%I64u.",
                     saved.positionIdentifier,unaccountedExitVolume,currentVolume,lastDeal);
        }
      else
        {
         if(!g_virtualExitRegistry.ResolveAction(saved.positionIdentifier,3) ||
            !g_virtualExitRegistry.IsPersisting())
           {
            g_virtualExitReady=false;
            g_hedgingLifecycleLock=true;
            g_engineState=AX_ENGINE_PAUSED;
            return(false);
           }
         PrintFormat("FLIPDEMON PARTIAL RECOVERY: identifier=%I64u recovered journal-first partial volume=%.8f remaining=%.8f; action lock cleared.",
                     saved.positionIdentifier,journalExitVolume,currentVolume);
        }
     }
   return(true);
  }

bool AxReconcilePyramidCampaignTickets(const bool removeStaleRecords)
  {
   if(!g_hedgingPositionManager.IsComplete() ||
      !g_pyramidCampaignRegistry.IsPersisting())
     {
      g_pyramidReady=false;
      return(false);
     }

   int liveCount=g_hedgingPositionManager.Count();
   for(int i=0;i<liveCount;i++)
     {
      SAxManagedPosition live;
      if(!g_hedgingPositionManager.GetAt(i,live))
        {
         g_pyramidReady=false;
         PrintFormat("FLIPDEMON PYRAMID ERROR: broker snapshot row %d could not be read.",i);
         return(false);
        }

      // A broker entry transaction or an accepted-but-unacknowledged add marks the
      // campaign dirty. Rebuild tier count, last deal, actual filled volume and weighted
      // fill price from the complete position history before allowing another scale-in.
      if(g_pyramidReconcilePending)
        {
         if(!PositionSelectByTicket(live.ticket) ||
            (ulong)PositionGetInteger(POSITION_IDENTIFIER)!=live.positionIdentifier ||
            PositionGetString(POSITION_SYMBOL)!=live.symbol ||
            (ulong)PositionGetInteger(POSITION_MAGIC)!=live.magic)
           {
            g_pyramidReady=false;
            PrintFormat("FLIPDEMON PYRAMID ERROR: pending campaign reconciliation could not reselect exact ticket=%I64u identifier=%I64u.",
                        live.ticket,live.positionIdentifier);
            return(false);
           }
         double brokerOpen=PositionGetDouble(POSITION_PRICE_OPEN);
         double brokerSl=PositionGetDouble(POSITION_SL);
         long brokerType=PositionGetInteger(POSITION_TYPE);
         bool brokerProtected=(brokerSl>0.0 &&
            ((brokerType==POSITION_TYPE_BUY && brokerSl<brokerOpen) ||
             (brokerType==POSITION_TYPE_SELL && brokerSl>brokerOpen)));
         if(!brokerProtected)
           {
            g_pyramidReady=false;
            PrintFormat("FLIPDEMON PYRAMID ERROR: pending add has no valid broker protective stop, ticket=%I64u; reconciliation remains pending.",
                        live.ticket);
            return(false);
           }
         bool reconciled=false;
         if(!g_pyramidCampaignRegistry.ReconcileLivePosition(live.ticket,reconciled) ||
            !reconciled)
           {
            g_pyramidReady=false;
            PrintFormat("FLIPDEMON PYRAMID ERROR: pending add history could not be reconciled for ticket=%I64u identifier=%I64u; no retry permitted.",
                        live.ticket,live.positionIdentifier);
            return(false);
           }
        }

      SAxPyramidCampaignRecord campaign;
      if(!g_pyramidCampaignRegistry.Find(live.positionIdentifier,campaign))
        {
         bool recovered=false;
         if(!g_pyramidCampaignRegistry.ReconcileLivePosition(live.ticket,recovered) ||
            !recovered ||
            !g_pyramidCampaignRegistry.Find(live.positionIdentifier,campaign))
           {
            g_pyramidReady=false;
            PrintFormat("FLIPDEMON PYRAMID ERROR: no campaign record for live ticket=%I64u identifier=%I64u and broker deal-history reconstruction failed; scale-ins blocked.",
                        live.ticket,live.positionIdentifier);
            return(false);
           }
         PrintFormat("FLIPDEMON PYRAMID: reconstructed missing campaign from broker deal history, ticket=%I64u identifier=%I64u tiers=%d.",
                     live.ticket,live.positionIdentifier,campaign.tierCount);
        }

      if(!campaign.active || campaign.positionIdentifier!=live.positionIdentifier ||
         campaign.symbol!=live.symbol || campaign.dir!=live.direction ||
         campaign.tierCount<1 ||
         campaign.lastTierDealTicket==0 || campaign.lastTierFillPrice<=0.0 ||
         campaign.lastTierFilledLots<=0.0 || campaign.campaignStartTime<=0)
        {
         g_pyramidReady=false;
         PrintFormat("FLIPDEMON PYRAMID ERROR: campaign identity or tier state conflicts with broker ticket=%I64u identifier=%I64u; scale-ins blocked.",
                     live.ticket,live.positionIdentifier);
         return(false);
        }

      if(campaign.ticket!=live.ticket)
        {
         ulong previousTicket=campaign.ticket;
         campaign.ticket=live.ticket;
         if(!g_pyramidCampaignRegistry.Save(campaign) ||
            !g_pyramidCampaignRegistry.IsPersisting())
           {
            g_pyramidReady=false;
            PrintFormat("FLIPDEMON PYRAMID ERROR: could not persist refreshed broker ticket=%I64u (previous=%I64u identifier=%I64u).",
                        live.ticket,previousTicket,live.positionIdentifier);
            return(false);
           }
         PrintFormat("FLIPDEMON PYRAMID: refreshed broker ticket %I64u -> %I64u using stable identifier=%I64u.",
                     previousTicket,live.ticket,live.positionIdentifier);
        }
     }

   // A complete flat broker snapshot also resolves an add that filled and then
   // closed before the next tick. Remove its now-stale campaign rows durably; never
   // leave the pending flag stuck merely because there is no longer a live ticket.
   bool resolveClosedPending=(g_pyramidReconcilePending && liveCount==0);
   // Stale campaign rows are removed only after a complete position snapshot.
   if(removeStaleRecords || resolveClosedPending)
     {
      for(int index=g_pyramidCampaignRegistry.Count()-1;index>=0;index--)
        {
         SAxPyramidCampaignRecord campaign;
         if(!g_pyramidCampaignRegistry.GetAt(index,campaign))
           {
            g_pyramidReady=false;
            PrintFormat("FLIPDEMON PYRAMID ERROR: registry row %d could not be read.",index);
            return(false);
           }
         SAxManagedPosition live;
         if(!g_hedgingPositionManager.FindByIdentifier(campaign.positionIdentifier,live))
           {
            if(!g_pyramidCampaignRegistry.Remove(campaign.positionIdentifier) ||
               !g_pyramidCampaignRegistry.IsPersisting())
              {
               g_pyramidReady=false;
               PrintFormat("FLIPDEMON PYRAMID ERROR: stale campaign for closed identifier=%I64u could not be removed.",
                           campaign.positionIdentifier);
               return(false);
              }
            PrintFormat("FLIPDEMON PYRAMID: removed stale closed-position campaign identifier=%I64u.",
                        campaign.positionIdentifier);
           }
        }
     }

   if(g_pyramidReconcilePending)
     {
      if(liveCount>0)
        {
         g_pyramidReconcilePending=false;
         Print("FLIPDEMON PYRAMID: pending broker campaign history reconciled and durably saved; scale-in gate may reopen after remaining risk checks.");
        }
      else if(resolveClosedPending && g_pyramidCampaignRegistry.Count()==0 &&
              g_pyramidCampaignRegistry.IsPersisting())
        {
         g_pyramidReconcilePending=false;
         Print("FLIPDEMON PYRAMID: pending add resolved against a complete flat broker snapshot; closed campaign rows durably cleared. Account-risk reconciliation remains independently required.");
        }
      else
        {
         g_pyramidReady=false;
         Print("FLIPDEMON PYRAMID ERROR: flat broker snapshot did not produce an empty durable campaign registry; pending add remains quarantined.");
         return(false);
        }
     }
   g_pyramidReady=true;
   return(true);
  }

void AxInitPositionState(const ulong ticket,const ENUM_AX_DIR dir,const double lots,const double fillPrice,
                          const double slPrice,const double tpPrice,const SAxScore &score,
                          const string entryReason,const int flipSeq,const double intendedPrice)
  {
   g_posState.ticket=ticket;
   g_positionIdentifier=0;
   // PositionSelect(symbol) is ambiguous on hedging accounts. Select the exact
   // broker-confirmed ticket, then verify symbol and magic before accepting its ID.
   if(PositionSelectByTicket(ticket) &&
      (ulong)PositionGetInteger(POSITION_TICKET)==ticket &&
      PositionGetString(POSITION_SYMBOL)==_Symbol &&
      (ulong)PositionGetInteger(POSITION_MAGIC)==InpMagicNumber)
      g_positionIdentifier=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
   g_posState.entryTime          = TimeCurrent();
   g_posState.entryPrice         = fillPrice;
   g_posState.dir                = dir;
   g_posState.lots               = lots;
   g_posState.initialSlPrice     = slPrice;
   g_posState.initialTpPrice     = tpPrice;
   g_posState.originalSlPrice    = slPrice;
   g_posState.bestFavorablePrice = fillPrice;
   g_posState.mfeCurrency        = 0;
   g_posState.maeCurrency        = 0;
   g_posState.entryBuyScore      = score.buyScore;
   g_posState.entrySellScore     = score.sellScore;
   g_posState.entryConfidence    = score.confidence;
   g_posState.vwapPullbackBullBonus=score.vwapPullbackBullBonus;
   g_posState.vwapPullbackBearBonus=score.vwapPullbackBearBonus;
   g_posState.overnightBiasBullBonus=score.overnightBiasBullBonus;
   g_posState.overnightBiasBearBonus=score.overnightBiasBearBonus;
   g_posState.twinContinuationBullBonus=score.twinContinuationBullBonus;
   g_posState.twinContinuationBearBonus=score.twinContinuationBearBonus;
   g_posState.entryRegime        = score.regime;
   g_posState.entryReason        = entryReason;
   g_posState.setupId            = "";
   g_posState.entryModel          = "UNKNOWN";
   g_posState.entryDealId         = 0;
   g_posState.vwapStateAtEntry   = "NOT_CAPTURED";
   g_posState.vpMacdStateAtEntry = "NOT_CAPTURED";
   g_posState.orderFlowStateAtEntry = "NOT_CAPTURED";
   g_posState.structureStateAtEntry = "NOT_CAPTURED";
   g_posState.liquidityStateAtEntry = "NOT_CAPTURED";
   g_posState.newsStateAtEntry   = "NOT_CAPTURED";
   g_posState.sessionAtEntry     = "NOT_CAPTURED";
   g_posState.entrySpreadPts     = g_md.CurrentSpreadPts();
   double point = g_md.Point();
   g_posState.entrySlippagePts = (point>0) ? MathAbs(fillPrice-intendedPrice)/point : 0.0;
   g_posState.flipSeq = flipSeq;
   g_posState.active  = true;
   g_posState.modifyFailCount = 0;
   g_posState.partialTaken = false;
   g_posState.lastAccountedDealTicket = 0; // a freshly opened position has no OUT deals yet
   g_haveOpenPosition  = true;
  }

//--- higher-timeframe confluence: block entries that fight a clear HTF trend. A HTF with no ---
//--- clear direction (low R^2) never blocks - this is a filter against fighting HTF trend,  ---
//--- not a requirement that HTF agree outright. ---
bool AxHtfConfluenceOk(const ENUM_AX_DIR dir)
  {
   // W1 institutional direction is the non-bypassable directional authority.
   // Neutral, reversal-pending and unavailable weekly states all fail closed.
   if(!g_w1Institutional.AllowsDirection(dir))
     {
      if(InpVerboseLogging)
         PrintFormat("AUTOPSY X: W1 institutional authority blocked %s (%s)",
                     AxDirToString(dir),g_w1Institutional.Summary());
      return(false);
     }
   // D1 structure and liquidity map confirms the weekly direction. This gate is
   // deliberately independent of the optional legacy H1 regression filter.
   if(!g_d1Institutional.AllowsDirection(dir))
     {
      if(InpVerboseLogging)
         PrintFormat("AUTOPSY X: D1 institutional confirmation blocked %s (%s)",
                     AxDirToString(dir),g_d1Institutional.Summary());
      return(false);
     }
   // H4 EMA400 is a directional regime filter, not a replacement for W1/D1.
   // Missing H4 history fails closed when this filter is enabled.
   if(InpRequireH4TrendFilter && !g_h4TrendBreakout.AllowsDirection(dir))
     {
      if(InpVerboseLogging)
         PrintFormat("AUTOPSY X: H4 trend filter blocked %s (%s)",
                     AxDirToString(dir),g_h4TrendBreakout.Summary());
      return(false);
     }
   // M15 confirmation is mandatory even when the legacy regression filter is disabled.
   // It uses only the last completed candle, never a forming-bar signal.
   if(!g_precisionEntryReady || !g_precisionEntry.AllowsDirection(dir))
     {
      if(InpVerboseLogging)
         PrintFormat("AUTOPSY X: M15 precision displacement confirmation blocked %s.",AxDirToString(dir));
      return(false);
     }
   if(!InpRequireHtfConfluence) return(true);
   if(g_regimeHtf.R2() < InpHtfMinR2ToBlock) return(true);
   double slope = g_regimeHtf.Slope();
   if(dir==AX_DIR_BUY)  return(slope>=0);
   if(dir==AX_DIR_SELL) return(slope<=0);
   return(true);
  }

//--- blends order flow / footprint / volume profile / heatmap into an already-computed score as a ---
//--- bounded advisory bonus (never a hard gate) - each of the (up to) four contributes at most     ---
//--- InpOrderFlowScoreWeight points to a side's raw score (heatmap only when available - see       ---
//--- below), same additive-component pattern the scorer already uses internally for micro/         ---
//--- liquidity/momentum. Confidence and action are then                                            ---
//--- RE-derived from the blended scores using the EA's own configured thresholds, so a strong      ---
//--- order-flow read can genuinely turn a sub-threshold score into an actionable one (and vice     ---
//--- versa a contradicting order-flow read can silently keep a borderline score from firing)       ---
//--- exactly as if it had been part of the score from the start. ---
//--- Regime-condition the combined flow/footprint/profile/DOM evidence bundle.
//--- This is an advisory weight adjustment, not a new trade gate. Trend direction
//--- comes from the already-updated completed-bar regime engine. Countertrend flow
//--- remains visible at reduced weight; range/shock regimes cannot dominate the score.
double AxOrderFlowRegimeMultiplier(const ENUM_AX_DIR direction)
  {
   ENUM_AX_REGIME regime=g_regime.Regime();
   switch(regime)
     {
      case AX_REGIME_STRONG_TREND:
        if(g_regime.Slope()==0.0) return(0.65);
        return(((direction==AX_DIR_BUY && g_regime.Slope()>0.0) ||
                (direction==AX_DIR_SELL && g_regime.Slope()<0.0)) ? 1.0 : 0.35);
      case AX_REGIME_TREND:
        if(g_regime.Slope()==0.0) return(0.60);
        return(((direction==AX_DIR_BUY && g_regime.Slope()>0.0) ||
                (direction==AX_DIR_SELL && g_regime.Slope()<0.0)) ? 0.85 : 0.45);
      case AX_REGIME_BREAKOUT:
        if(g_regime.Slope()==0.0) return(0.70);
        return(((direction==AX_DIR_BUY && g_regime.Slope()>0.0) ||
                (direction==AX_DIR_SELL && g_regime.Slope()<0.0)) ? 0.90 : 0.30);
      case AX_REGIME_RANGE:          return(0.55);
      case AX_REGIME_MEAN_REVERSION: return(0.65);
      case AX_REGIME_HIGH_VOL:       return(0.50);
      case AX_REGIME_LOW_VOL:        return(0.70);
      case AX_REGIME_CHAOTIC:        return(0.20);
      case AX_REGIME_UNSAFE:         return(0.0);
     }
   return(0.0);
  }

// Ten-method MTF MA consensus is bounded confirmation, not standalone authority.
void AxApplyMultiTimeframeMAScoreBonus(SAxScore &score,const SAxMultiTimeframeMARead &ma)
  {
   if(!InpEnableMultiTimeframeMA || !ma.available || !g_regime.TradingAllowed())
      return;
   const double weight=6.0;
   double buyBonus=0.0,sellBonus=0.0;
   if(g_w1Institutional.AllowsDirection(AX_DIR_BUY) &&
      g_d1Institutional.AllowsDirection(AX_DIR_BUY))
      buyBonus=AxClampD(ma.buyScore/100.0,0.0,1.0)*weight;
   if(g_w1Institutional.AllowsDirection(AX_DIR_SELL) &&
      g_d1Institutional.AllowsDirection(AX_DIR_SELL))
      sellBonus=AxClampD(ma.sellScore/100.0,0.0,1.0)*weight;
   if(buyBonus<=0.0 && sellBonus<=0.0) return;
   score.buyScore=AxClampD(score.buyScore+buyBonus,0.0,100.0);
   score.sellScore=AxClampD(score.sellScore+sellBonus,0.0,100.0);
   score.scoreGap=MathAbs(score.buyScore-score.sellScore);
   score.confidence=AxClampD(score.scoreGap*1.15,0.0,100.0);
   score.action=AX_DIR_NONE;
   if(score.scoreGap>=score.minimumGapToAct)
     {
      if(score.buyScore>score.sellScore && score.buyScore>=score.minimumScoreToAct &&
         g_w1Institutional.AllowsDirection(AX_DIR_BUY) &&
         g_d1Institutional.AllowsDirection(AX_DIR_BUY))
         score.action=AX_DIR_BUY;
      else if(score.sellScore>score.buyScore && score.sellScore>=score.minimumScoreToAct &&
              g_w1Institutional.AllowsDirection(AX_DIR_SELL) &&
              g_d1Institutional.AllowsDirection(AX_DIR_SELL))
         score.action=AX_DIR_SELL;
     }
   if(InpVerboseLogging)
      PrintFormat("AUTOPSY X MTF MA: votes bull/bear=%d/%d methods=%d score(B/S)=%.1f/%.1f",
                  ma.bullishVotes,ma.bearishVotes,ma.methodsEvaluated,
                  ma.buyScore,ma.sellScore);
  }

// Ultimate MA + MFI Alerts (Rouxam) translated to closed-bar evidence.
// BUY requires an MTF MA direction reversal with MFI below its oversold threshold.
// SELL requires MFI to cross down through the overbought threshold.
// Both are bounded score evidence and remain subordinate to W1/D1 permission.
void AxApplyUltimateMAMFIScoreBonus(SAxScore &score,
                                   const SAxMultiTimeframeMARead &ma,
                                   const SAxAdvancedReading &mfi)
  {
   if(!InpEnableAdvancedTrendSuite || !InpEnableMultiTimeframeMA ||
      !ma.available || !mfi.available || !g_regime.TradingAllowed())
      return;
   double weight=AxClampD(InpUltimateMFIAlertScoreWeight,0.0,10.0);
   if(weight<=0.0) return;

   double buyThreshold=AxClampD(InpUltimateMFIBuyThreshold,0.0,100.0);
   bool buyAlert=(ma.reversalDirection==AX_DIR_BUY &&
                  mfi.value<=buyThreshold);
   bool sellAlert=g_mfi.CrossedBelow(InpUltimateMFIOverboughtThreshold);
   double buyBonus=(buyAlert &&
                    g_w1Institutional.AllowsDirection(AX_DIR_BUY) &&
                    g_d1Institutional.AllowsDirection(AX_DIR_BUY))?weight:0.0;
   double sellBonus=(sellAlert &&
                     g_w1Institutional.AllowsDirection(AX_DIR_SELL) &&
                     g_d1Institutional.AllowsDirection(AX_DIR_SELL))?weight:0.0;
   if(buyBonus<=0.0 && sellBonus<=0.0) return;

   score.buyScore=AxClampD(score.buyScore+buyBonus,0.0,100.0);
   score.sellScore=AxClampD(score.sellScore+sellBonus,0.0,100.0);
   score.scoreGap=MathAbs(score.buyScore-score.sellScore);
   score.confidence=AxClampD(score.scoreGap*1.15,0.0,100.0);
   score.action=AX_DIR_NONE;
   if(score.scoreGap>=score.minimumGapToAct)
     {
      if(score.buyScore>score.sellScore && score.buyScore>=score.minimumScoreToAct &&
         g_w1Institutional.AllowsDirection(AX_DIR_BUY) &&
         g_d1Institutional.AllowsDirection(AX_DIR_BUY))
         score.action=AX_DIR_BUY;
      else if(score.sellScore>score.buyScore && score.sellScore>=score.minimumScoreToAct &&
              g_w1Institutional.AllowsDirection(AX_DIR_SELL) &&
              g_d1Institutional.AllowsDirection(AX_DIR_SELL))
         score.action=AX_DIR_SELL;
     }
   if(InpVerboseLogging && (buyAlert || sellAlert))
      PrintFormat("AUTOPSY X ULTIMATE MA/MFI ALERT: buy=%s sell=%s MFI=%.2f previous=%.2f MTF reversal=%s",
                  buyAlert?"YES":"NO",sellAlert?"YES":"NO",mfi.value,
                  g_mfi.PreviousValue(),
                  ma.reversalDirection==AX_DIR_BUY?"BUY":
                  ma.reversalDirection==AX_DIR_SELL?"SELL":"NONE");
  }

// Soros-style reflexive flow and Broken Peg compression-breakout outputs
// contribute bounded confirmation only. Neither can create trade permission.
void AxApplyReflexiveBrokenPegScoreBonus(SAxScore &score)
  {
   if(!g_regime.TradingAllowed()) return;
   double buyBonus=0.0,sellBonus=0.0;

   if(g_reflexiveMetricsReady && g_reflexiveSnapshot.valid &&
      g_reflexiveSnapshot.regimeAllowed &&
      g_reflexiveSnapshot.directionalAlignment &&
      g_reflexiveSnapshot.state==AX_REFLEX_EXPANSION &&
      MathIsValidNumber(g_reflexiveSnapshot.score))
     {
      double weight=AxClampD(InpReflexiveScoreWeight,0.0,5.0);
      double evidence=AxClampD(g_reflexiveSnapshot.score/100.0,0.0,1.0);
      double bonus=weight*evidence;
      if(g_reflexiveSnapshot.direction>0 &&
         g_w1Institutional.AllowsDirection(AX_DIR_BUY) &&
         g_d1Institutional.AllowsDirection(AX_DIR_BUY))
         buyBonus+=bonus;
      else if(g_reflexiveSnapshot.direction<0 &&
              g_w1Institutional.AllowsDirection(AX_DIR_SELL) &&
              g_d1Institutional.AllowsDirection(AX_DIR_SELL))
         sellBonus+=bonus;
     }

   bool brokenPegBull=(InpEnableBrokenPegAnalysis &&
      g_brokenPegDetectorReady && g_brokenPegSnapshot.valid &&
      g_brokenPegSnapshot.state==AX_BROKEN_PEG_BULLISH &&
      g_brokenPegSnapshot.direction>0 &&
      g_reflexiveSnapshot.valid &&
      g_reflexiveSnapshot.directionalAlignment &&
      g_reflexiveSnapshot.direction>0);
   bool brokenPegBear=(InpEnableBrokenPegAnalysis &&
      g_brokenPegDetectorReady && g_brokenPegSnapshot.valid &&
      g_brokenPegSnapshot.state==AX_BROKEN_PEG_BEARISH &&
      g_brokenPegSnapshot.direction<0 &&
      g_reflexiveSnapshot.valid &&
      g_reflexiveSnapshot.directionalAlignment &&
      g_reflexiveSnapshot.direction<0);
   double brokenPegBonus=AxClampD(InpBrokenPegScoreWeight,0.0,5.0);
   if(brokenPegBull && g_w1Institutional.AllowsDirection(AX_DIR_BUY) &&
      g_d1Institutional.AllowsDirection(AX_DIR_BUY))
      buyBonus+=brokenPegBonus;
   if(brokenPegBear && g_w1Institutional.AllowsDirection(AX_DIR_SELL) &&
      g_d1Institutional.AllowsDirection(AX_DIR_SELL))
      sellBonus+=brokenPegBonus;

   if(buyBonus<=0.0 && sellBonus<=0.0) return;
   score.buyScore=AxClampD(score.buyScore+buyBonus,0.0,100.0);
   score.sellScore=AxClampD(score.sellScore+sellBonus,0.0,100.0);
   score.scoreGap=MathAbs(score.buyScore-score.sellScore);
   score.confidence=AxClampD(score.scoreGap*1.15,0.0,100.0);
   score.action=AX_DIR_NONE;
   if(score.scoreGap>=score.minimumGapToAct)
     {
      if(score.buyScore>score.sellScore && score.buyScore>=score.minimumScoreToAct &&
         g_w1Institutional.AllowsDirection(AX_DIR_BUY) &&
         g_d1Institutional.AllowsDirection(AX_DIR_BUY))
         score.action=AX_DIR_BUY;
      else if(score.sellScore>score.buyScore && score.sellScore>=score.minimumScoreToAct &&
              g_w1Institutional.AllowsDirection(AX_DIR_SELL) &&
              g_d1Institutional.AllowsDirection(AX_DIR_SELL))
         score.action=AX_DIR_SELL;
     }
   if(InpVerboseLogging)
      PrintFormat("AUTOPSY X REFLEXIVE/BROKEN PEG SCORE: reflexive=%.1f peg=%s bonus(B/S)=%.2f/%.2f",
                  g_reflexiveSnapshot.score,
                  brokenPegBull?"BULLISH":brokenPegBear?"BEARISH":"NONE",
                  buyBonus,sellBonus);
  }

// Five-engine VWAP confluence is a bounded directional score contribution.
// It cannot override the weekly/daily institutional direction or regime gate.
void AxApplyAdvancedVWAPScoreBonus(SAxScore &score)
  {
   if(!g_advancedVwapReady || !g_advancedVwapSnapshot.available ||
      g_advancedVwapSnapshot.regime=="EXTENDED" ||
      !g_regime.TradingAllowed())
      return;
   int signedConfluence=g_advancedVwapSnapshot.confluenceScore;
   if(signedConfluence==0) return;
   double maxWeight=AxClampD(InpAdvancedVWAPScoreWeight,0.0,8.0);
   double bonus=maxWeight*AxClampD(MathAbs((double)signedConfluence)/10.0,0.0,1.0);
   if(bonus<=0.0) return;

   if(signedConfluence>0 &&
      g_w1Institutional.AllowsDirection(AX_DIR_BUY) &&
      g_d1Institutional.AllowsDirection(AX_DIR_BUY))
      score.buyScore=AxClampD(score.buyScore+bonus,0.0,100.0);
   else if(signedConfluence<0 &&
           g_w1Institutional.AllowsDirection(AX_DIR_SELL) &&
           g_d1Institutional.AllowsDirection(AX_DIR_SELL))
      score.sellScore=AxClampD(score.sellScore+bonus,0.0,100.0);
   else
      return;

   score.scoreGap=MathAbs(score.buyScore-score.sellScore);
   score.confidence=AxClampD(score.scoreGap*1.15,0.0,100.0);
   score.action=AX_DIR_NONE;
   if(score.scoreGap>=score.minimumGapToAct)
     {
      if(score.buyScore>score.sellScore && score.buyScore>=score.minimumScoreToAct &&
         g_w1Institutional.AllowsDirection(AX_DIR_BUY) &&
         g_d1Institutional.AllowsDirection(AX_DIR_BUY))
         score.action=AX_DIR_BUY;
      else if(score.sellScore>score.buyScore && score.sellScore>=score.minimumScoreToAct &&
              g_w1Institutional.AllowsDirection(AX_DIR_SELL) &&
              g_d1Institutional.AllowsDirection(AX_DIR_SELL))
         score.action=AX_DIR_SELL;
     }
   if(InpVerboseLogging)
      PrintFormat("AUTOPSY X ADVANCED VWAP SCORE: confluence=%d bonus=%.2f BUY=%.2f SELL=%.2f",
                  signedConfluence,bonus,score.buyScore,score.sellScore);
  }

// Open/Close DEMA crossover is a bounded directional confirmation only.
void AxApplyOpenCloseCrossScoreBonus(SAxScore &score,const SAxAdvancedReading &cross)
  {
   if(!InpEnableAdvancedTrendSuite || !cross.available ||
      cross.direction==AX_DIR_NONE || !g_regime.TradingAllowed())
      return;
   double weight=AxClampD(InpOpenCloseCrossScoreWeight,0.0,10.0);
   if(weight<=0.0) return;
   if(cross.direction==AX_DIR_BUY &&
      g_w1Institutional.AllowsDirection(AX_DIR_BUY) &&
      g_d1Institutional.AllowsDirection(AX_DIR_BUY))
      score.buyScore=AxClampD(score.buyScore+weight,0.0,100.0);
   else if(cross.direction==AX_DIR_SELL &&
           g_w1Institutional.AllowsDirection(AX_DIR_SELL) &&
           g_d1Institutional.AllowsDirection(AX_DIR_SELL))
      score.sellScore=AxClampD(score.sellScore+weight,0.0,100.0);
   else
      return;

   score.scoreGap=MathAbs(score.buyScore-score.sellScore);
   score.confidence=AxClampD(score.scoreGap*1.15,0.0,100.0);
   score.action=AX_DIR_NONE;
   if(score.scoreGap>=score.minimumGapToAct)
     {
      if(score.buyScore>score.sellScore && score.buyScore>=score.minimumScoreToAct &&
         g_w1Institutional.AllowsDirection(AX_DIR_BUY) &&
         g_d1Institutional.AllowsDirection(AX_DIR_BUY))
         score.action=AX_DIR_BUY;
      else if(score.sellScore>score.buyScore && score.sellScore>=score.minimumScoreToAct &&
              g_w1Institutional.AllowsDirection(AX_DIR_SELL) &&
              g_d1Institutional.AllowsDirection(AX_DIR_SELL))
         score.action=AX_DIR_SELL;
     }
   if(InpVerboseLogging)
      PrintFormat("AUTOPSY X OPEN/CLOSE DEMA CROSS: state=%s timeframe=%s period=%d value=%.10f",
                  cross.state,EnumToString(InpOpenCloseCrossTimeframe),
                  InpOpenCloseCrossPeriod,cross.value);
  }

// Advanced trend suite is bounded confirmation evidence, never an independent entry authority.
void AxApplyAdvancedTrendScoreBonus(SAxScore &score,const SAxUltimateTrendAlpha &trend)
  {
   if(!InpEnableAdvancedTrendSuite || !trend.available || !g_regime.TradingAllowed())
      return;
   const double weight=8.0;
   double buyBonus=0.0,sellBonus=0.0;
   if(g_w1Institutional.AllowsDirection(AX_DIR_BUY) &&
      g_d1Institutional.AllowsDirection(AX_DIR_BUY))
      buyBonus=AxClampD(trend.buyScore/100.0,0.0,1.0)*weight;
   if(g_w1Institutional.AllowsDirection(AX_DIR_SELL) &&
      g_d1Institutional.AllowsDirection(AX_DIR_SELL))
      sellBonus=AxClampD(trend.sellScore/100.0,0.0,1.0)*weight;
   if(buyBonus<=0.0 && sellBonus<=0.0) return;
   score.buyScore=AxClampD(score.buyScore+buyBonus,0.0,100.0);
   score.sellScore=AxClampD(score.sellScore+sellBonus,0.0,100.0);
   score.scoreGap=MathAbs(score.buyScore-score.sellScore);
   score.confidence=AxClampD(score.scoreGap*1.15,0.0,100.0);
   score.action=AX_DIR_NONE;
   if(score.scoreGap>=score.minimumGapToAct)
     {
      if(score.buyScore>score.sellScore && score.buyScore>=score.minimumScoreToAct &&
         g_w1Institutional.AllowsDirection(AX_DIR_BUY) &&
         g_d1Institutional.AllowsDirection(AX_DIR_BUY))
         score.action=AX_DIR_BUY;
      else if(score.sellScore>score.buyScore && score.sellScore>=score.minimumScoreToAct &&
              g_w1Institutional.AllowsDirection(AX_DIR_SELL) &&
              g_d1Institutional.AllowsDirection(AX_DIR_SELL))
         score.action=AX_DIR_SELL;
     }
   if(InpVerboseLogging)
      PrintFormat("AUTOPSY X ADVANCED TREND SCORE: bonus(B/S)=%.2f/%.2f BUY=%.2f SELL=%.2f action=%s",
                  buyBonus,sellBonus,score.buyScore,score.sellScore,
                  score.action==AX_DIR_BUY?"BUY":score.action==AX_DIR_SELL?"SELL":"WAIT");
  }


void AxApplyOrderFlowBonus(SAxScore &score)
  {
   if(!InpUseOrderFlow) return;
   // mirror CSignalScorer::Evaluate's own regime gate - an unsafe/untradeable regime already forces
   // an all-zero score with action=NONE, and a bonus must never be the thing that overrides that
   if(!g_regime.TradingAllowed()) return;

   double w = InpOrderFlowScoreWeight;
   double refPrice = g_md.CurrentMid();

   double buyBonus  = (g_orderFlow.BullishScoreComponent(InpUseCvdDivergence)/100.0)*w
                     + (g_footprint.BullishScoreComponent()/100.0)*w
                     + (g_volProfile.BullishScoreComponent(refPrice)/100.0)*w;
   double sellBonus = (g_orderFlow.BearishScoreComponent(InpUseCvdDivergence)/100.0)*w
                     + (g_footprint.BearishScoreComponent()/100.0)*w
                     + (g_volProfile.BearishScoreComponent(refPrice)/100.0)*w;

   if(InpUseHeatmap && g_heatmap.IsAvailable())
     {
      buyBonus  += (g_heatmap.BullishScoreComponent()/100.0)*w;
      sellBonus += (g_heatmap.BearishScoreComponent()/100.0)*w;
     }

   // Regime-conditioned evidence weighting: directional flow aligned with a
   // confirmed trend keeps its influence; countertrend flow and unstable regimes
   // are discounted rather than treated as equally predictive.
   double buyRegimeMultiplier=AxOrderFlowRegimeMultiplier(AX_DIR_BUY);
   double sellRegimeMultiplier=AxOrderFlowRegimeMultiplier(AX_DIR_SELL);
   buyBonus*=buyRegimeMultiplier;
   sellBonus*=sellRegimeMultiplier;

   // Preserve the final additive evidence, including its regime adjustment.
   // These fields remain diagnostic and do not alter the base score formula.
   score.orderFlowBullBonus=buyBonus;
   score.orderFlowBearBonus=sellBonus;
   score.buyScore  = AxClampD(score.preBonusBuyScore+buyBonus,0,100);
   score.sellScore = AxClampD(score.preBonusSellScore+sellBonus,0,100);

   double gap = MathAbs(score.buyScore-score.sellScore);
   score.scoreGap=gap;
   score.minimumScoreToAct=InpMinScoreToAct;
   score.minimumGapToAct=InpMinGapToAct;
   score.confidence = AxClampD(gap*1.15,0,100);

   score.action = AX_DIR_NONE;
   if(gap>=InpMinGapToAct)
     {
      if(score.buyScore>score.sellScore && score.buyScore>=InpMinScoreToAct)       score.action = AX_DIR_BUY;
      else if(score.sellScore>score.buyScore && score.sellScore>=InpMinScoreToAct) score.action = AX_DIR_SELL;
     }
  }

//--- Premium/discount is location evidence only. W1/D1 remain the directional
//--- authority, while H4 supplies the primary dealing range and H1 refines it.
void AxApplyPremiumDiscountScoreBonus(SAxScore &score)
  {
   if(!InpUsePremiumDiscountEngine || InpPremiumDiscountScoreWeight<=0.0 ||
      !g_regime.TradingAllowed())
      return;
   double weight=AxClampD(InpPremiumDiscountScoreWeight,0.0,20.0);
   double buyComponent=g_premiumDiscount.BullishScoreComponent();
   double sellComponent=g_premiumDiscount.BearishScoreComponent();
   double buyBonus=0.0,sellBonus=0.0;
   if(g_w1Institutional.AllowsDirection(AX_DIR_BUY) &&
      g_d1Institutional.AllowsDirection(AX_DIR_BUY))
      buyBonus=(buyComponent/100.0)*weight;
   if(g_w1Institutional.AllowsDirection(AX_DIR_SELL) &&
      g_d1Institutional.AllowsDirection(AX_DIR_SELL))
      sellBonus=(sellComponent/100.0)*weight;
   score.buyScore=AxClampD(score.buyScore+buyBonus,0.0,100.0);
   score.sellScore=AxClampD(score.sellScore+sellBonus,0.0,100.0);
   score.scoreGap=MathAbs(score.buyScore-score.sellScore);
   score.confidence=AxClampD(score.scoreGap*1.15,0.0,100.0);
   score.action=AX_DIR_NONE;
   if(score.scoreGap>=InpMinGapToAct)
     {
      if(score.buyScore>score.sellScore && score.buyScore>=InpMinScoreToAct)
         score.action=AX_DIR_BUY;
      else if(score.sellScore>score.buyScore && score.sellScore>=InpMinScoreToAct)
         score.action=AX_DIR_SELL;
     }
   if(InpVerboseLogging && (buyBonus>0.0 || sellBonus>0.0))
      PrintFormat("AUTOPSY X PREMIUM/DISCOUNT: BUY +%.1f SELL +%.1f | %s",
                  buyBonus,sellBonus,g_premiumDiscount.Summary());
  }

//--- FVG retest is bounded confirmation evidence, never an independent order signal.
void AxApplyFvgRetestScoreBonus(SAxScore &score)
  {
   if(!InpUseFvgRetestEngine || InpFvgScoreWeight<=0.0 || !g_regime.TradingAllowed())
      return;
   double weight=AxClampD(InpFvgScoreWeight,0.0,8.0);
   double buyComponent=g_fvg.BullishScoreComponent();
   double sellComponent=g_fvg.BearishScoreComponent();
   double buyBonus=0.0,sellBonus=0.0;
   if(buyComponent>0.0 && g_w1Institutional.AllowsDirection(AX_DIR_BUY) &&
      g_d1Institutional.AllowsDirection(AX_DIR_BUY))
      buyBonus=(buyComponent/100.0)*weight;
   if(sellComponent>0.0 && g_w1Institutional.AllowsDirection(AX_DIR_SELL) &&
      g_d1Institutional.AllowsDirection(AX_DIR_SELL))
      sellBonus=(sellComponent/100.0)*weight;
   if(buyBonus<=0.0 && sellBonus<=0.0) return;
   score.buyScore=AxClampD(score.buyScore+buyBonus,0.0,100.0);
   score.sellScore=AxClampD(score.sellScore+sellBonus,0.0,100.0);
   score.scoreGap=MathAbs(score.buyScore-score.sellScore);
   score.confidence=AxClampD(score.scoreGap*1.15,0.0,100.0);
   score.action=AX_DIR_NONE;
   if(score.scoreGap>=InpMinGapToAct)
     {
      if(score.buyScore>score.sellScore && score.buyScore>=InpMinScoreToAct)
         score.action=AX_DIR_BUY;
      else if(score.sellScore>score.buyScore && score.sellScore>=InpMinScoreToAct)
         score.action=AX_DIR_SELL;
     }
   if(InpVerboseLogging)
      PrintFormat("AUTOPSY X ICT FVG RETEST: BUY +%.2f SELL +%.2f | %s",
                  buyBonus,sellBonus,g_fvg.Summary());
  }

//--- Order Block / Breaker is location evidence only after a closed-bar structure break.
void AxApplyOrderBlockScoreBonus(SAxScore &score)
  {
   if(!InpUseOrderBlockEngine || InpOrderBlockScoreWeight<=0.0 || !g_regime.TradingAllowed())
      return;
   double weight=AxClampD(InpOrderBlockScoreWeight,0.0,8.0);
   double buyComponent=g_orderBlock.BullishScoreComponent();
   double sellComponent=g_orderBlock.BearishScoreComponent();
   double buyBonus=0.0,sellBonus=0.0;
   if(buyComponent>0.0 && g_w1Institutional.AllowsDirection(AX_DIR_BUY) &&
      g_d1Institutional.AllowsDirection(AX_DIR_BUY))
      buyBonus=(buyComponent/100.0)*weight;
   if(sellComponent>0.0 && g_w1Institutional.AllowsDirection(AX_DIR_SELL) &&
      g_d1Institutional.AllowsDirection(AX_DIR_SELL))
      sellBonus=(sellComponent/100.0)*weight;
   if(buyBonus<=0.0 && sellBonus<=0.0) return;
   score.buyScore=AxClampD(score.buyScore+buyBonus,0.0,100.0);
   score.sellScore=AxClampD(score.sellScore+sellBonus,0.0,100.0);
   score.scoreGap=MathAbs(score.buyScore-score.sellScore);
   score.confidence=AxClampD(score.scoreGap*1.15,0.0,100.0);
   score.action=AX_DIR_NONE;
   if(score.scoreGap>=InpMinGapToAct)
     {
      if(score.buyScore>score.sellScore && score.buyScore>=InpMinScoreToAct)
         score.action=AX_DIR_BUY;
      else if(score.sellScore>score.buyScore && score.sellScore>=InpMinScoreToAct)
         score.action=AX_DIR_SELL;
     }
   if(InpVerboseLogging && (buyBonus>0.0 || sellBonus>0.0))
      PrintFormat("AUTOPSY X ICT ORDER BLOCK: BUY +%.2f SELL +%.2f | %s",
                  buyBonus,sellBonus,g_orderBlock.Summary());
  }

//---
 //--- Complete Market Maker Buy/Sell delivery-cycle confirmation.
 //--- W1/D1 remain directional authorities; this cannot bypass risk or execution gates.
 void AxApplyMarketMakerModelScoreBonus(SAxScore &score)
   {
    if(!InpEnableMarketMakerModel || InpMMXMScoreWeight<=0.0 ||
       !g_regime.TradingAllowed())
       return;
    SAxMarketMakerModelSnapshot mmxm=g_marketMakerModel.Read();
    if(!mmxm.available || !mmxm.reversalConfirmed ||
       mmxm.stage!=AX_MMXM_REVERSAL_CONFIRMED ||
       mmxm.direction==AX_DIR_NONE)
       return;
    if(!g_w1Institutional.AllowsDirection(mmxm.direction) ||
       !g_d1Institutional.AllowsDirection(mmxm.direction))
       return;

    double weight=AxClampD(InpMMXMScoreWeight,0.0,8.0);
    double bonus=(g_marketMakerModel.DirectionalScoreComponent()/100.0)*weight;
    if(mmxm.direction==AX_DIR_BUY)
       score.buyScore=AxClampD(score.buyScore+bonus,0.0,100.0);
    else
       score.sellScore=AxClampD(score.sellScore+bonus,0.0,100.0);

    score.scoreGap=MathAbs(score.buyScore-score.sellScore);
    score.confidence=AxClampD(score.scoreGap*1.15,0.0,100.0);
    score.action=AX_DIR_NONE;
    if(score.scoreGap>=InpMinGapToAct)
      {
       if(score.buyScore>score.sellScore && score.buyScore>=InpMinScoreToAct)
          score.action=AX_DIR_BUY;
       else if(score.sellScore>score.buyScore && score.sellScore>=InpMinScoreToAct)
          score.action=AX_DIR_SELL;
      }
    if(InpVerboseLogging)
       PrintFormat("AUTOPSY X MMXM CONFIRMED: %s +%.2f | %s",
                   (mmxm.direction==AX_DIR_BUY ? "BUY" : "SELL"),
                   bonus,g_marketMakerModel.Summary());
   }

//--- VWAP pullback, overnight bias and twin continuation are bounded confirmation evidence.
void AxApplyContinuationIntelligenceBonus(SAxScore &score)
  {
   if(!InpUseContinuationIntelligence || !g_regime.TradingAllowed()) return;
   SAxContinuationSnapshot r=g_continuationIntelligence.Read();
   if(!r.available) return;
   datetime completedRegimeBar=iTime(_Symbol,InpRegimeTimeframe,1);
   if(completedRegimeBar<=0 || r.barTime!=completedRegimeBar)
      return;
   if(!MathIsValidNumber(r.adx) || !MathIsValidNumber(r.plusDI) ||
      !MathIsValidNumber(r.minusDI) || r.adx<0.0 || r.plusDI<0.0 || r.minusDI<0.0)
      return;
   double buy=0.0,sell=0.0;
   if(r.vwapPullbackDirection==AX_DIR_BUY && g_w1Institutional.AllowsDirection(AX_DIR_BUY) && g_d1Institutional.AllowsDirection(AX_DIR_BUY)) buy+=(r.vwapPullbackScore/100.0)*AxClampD(InpVWAPPullbackScoreWeight,0.0,8.0);
   if(r.vwapPullbackDirection==AX_DIR_SELL && g_w1Institutional.AllowsDirection(AX_DIR_SELL) && g_d1Institutional.AllowsDirection(AX_DIR_SELL)) sell+=(r.vwapPullbackScore/100.0)*AxClampD(InpVWAPPullbackScoreWeight,0.0,8.0);
   if(r.overnightBias==AX_DIR_BUY && g_w1Institutional.AllowsDirection(AX_DIR_BUY) && g_d1Institutional.AllowsDirection(AX_DIR_BUY)) buy+=(r.overnightBiasScore/100.0)*AxClampD(InpOvernightBiasScoreWeight,0.0,5.0);
   if(r.overnightBias==AX_DIR_SELL && g_w1Institutional.AllowsDirection(AX_DIR_SELL) && g_d1Institutional.AllowsDirection(AX_DIR_SELL)) sell+=(r.overnightBiasScore/100.0)*AxClampD(InpOvernightBiasScoreWeight,0.0,5.0);
   if(r.twinDirection==AX_DIR_BUY && g_w1Institutional.AllowsDirection(AX_DIR_BUY) && g_d1Institutional.AllowsDirection(AX_DIR_BUY)) buy+=(r.twinContinuationScore/100.0)*AxClampD(InpTwinContinuationScoreWeight,0.0,8.0);
   if(r.twinDirection==AX_DIR_SELL && g_w1Institutional.AllowsDirection(AX_DIR_SELL) && g_d1Institutional.AllowsDirection(AX_DIR_SELL)) sell+=(r.twinContinuationScore/100.0)*AxClampD(InpTwinContinuationScoreWeight,0.0,8.0);
   // Preserve strategy-level attribution after the W1/D1 authority filters.
   score.vwapPullbackBullBonus=(r.vwapPullbackDirection==AX_DIR_BUY && g_w1Institutional.AllowsDirection(AX_DIR_BUY) && g_d1Institutional.AllowsDirection(AX_DIR_BUY)) ? (r.vwapPullbackScore/100.0)*AxClampD(InpVWAPPullbackScoreWeight,0.0,8.0) : 0.0;
   score.vwapPullbackBearBonus=(r.vwapPullbackDirection==AX_DIR_SELL && g_w1Institutional.AllowsDirection(AX_DIR_SELL) && g_d1Institutional.AllowsDirection(AX_DIR_SELL)) ? (r.vwapPullbackScore/100.0)*AxClampD(InpVWAPPullbackScoreWeight,0.0,8.0) : 0.0;
   score.overnightBiasBullBonus=(r.overnightBias==AX_DIR_BUY && g_w1Institutional.AllowsDirection(AX_DIR_BUY) && g_d1Institutional.AllowsDirection(AX_DIR_BUY)) ? (r.overnightBiasScore/100.0)*AxClampD(InpOvernightBiasScoreWeight,0.0,5.0) : 0.0;
   score.overnightBiasBearBonus=(r.overnightBias==AX_DIR_SELL && g_w1Institutional.AllowsDirection(AX_DIR_SELL) && g_d1Institutional.AllowsDirection(AX_DIR_SELL)) ? (r.overnightBiasScore/100.0)*AxClampD(InpOvernightBiasScoreWeight,0.0,5.0) : 0.0;
   score.twinContinuationBullBonus=(r.twinDirection==AX_DIR_BUY && g_w1Institutional.AllowsDirection(AX_DIR_BUY) && g_d1Institutional.AllowsDirection(AX_DIR_BUY)) ? (r.twinContinuationScore/100.0)*AxClampD(InpTwinContinuationScoreWeight,0.0,8.0) : 0.0;
   score.twinContinuationBearBonus=(r.twinDirection==AX_DIR_SELL && g_w1Institutional.AllowsDirection(AX_DIR_SELL) && g_d1Institutional.AllowsDirection(AX_DIR_SELL)) ? (r.twinContinuationScore/100.0)*AxClampD(InpTwinContinuationScoreWeight,0.0,8.0) : 0.0;
   if(buy<=0.0 && sell<=0.0) return;
   score.buyScore=AxClampD(score.buyScore+buy,0.0,100.0);
   score.sellScore=AxClampD(score.sellScore+sell,0.0,100.0);
   score.scoreGap=MathAbs(score.buyScore-score.sellScore);
   score.confidence=AxClampD(score.scoreGap*1.15,0.0,100.0);
   score.action=AX_DIR_NONE;
   if(score.scoreGap>=score.minimumGapToAct)
     {
      if(score.buyScore>score.sellScore && score.buyScore>=score.minimumScoreToAct) score.action=AX_DIR_BUY;
      else if(score.sellScore>score.buyScore && score.sellScore>=score.minimumScoreToAct) score.action=AX_DIR_SELL;
     }
   if(InpVerboseLogging && r.barTime!=g_lastContinuationDiagnosticBar)
     {
      g_lastContinuationDiagnosticBar=r.barTime;
      PrintFormat("AUTOPSY X CONTINUATION INTELLIGENCE: BUY +%.2f SELL +%.2f | %s",buy,sell,g_continuationIntelligence.Summary());
     }
  }

//--- Session ORB is bounded confirmation evidence, never an independent order signal.
void AxApplyAdvancedORBScoreBonus(SAxScore &score)
  {
   if(!InpEnableAdvancedSessionORB || InpORBScoreBonus<=0.0 ||
      !g_regime.TradingAllowed())
      return;

   SAxAdvancedOrbReading orb=g_advancedSessionOrb.Read();
   if(!orb.available || orb.direction==AX_DIR_NONE || orb.sessionCount<=0)
      return;

   // ORB is confirmation evidence only. It cannot override the weekly
   // institutional authority or the daily structure direction.
   if(!g_w1Institutional.AllowsDirection(orb.direction) ||
      !g_d1Institutional.AllowsDirection(orb.direction))
      return;

   // Optional room-to-run check against the previous completed D1/W1
   // extremes. Missing higher-timeframe history fails closed when enabled.
   if(InpORBMinRoomToHTFLevelPoints>0.0)
     {
      if(!orb.htfLevelsAvailable) return;
      if(orb.direction==AX_DIR_BUY && orb.nearestResistance>0.0 &&
         orb.roomToNextLevelPoints<InpORBMinRoomToHTFLevelPoints) return;
      if(orb.direction==AX_DIR_SELL && orb.nearestSupport>0.0 &&
         orb.roomToNextLevelPoints<InpORBMinRoomToHTFLevelPoints) return;
     }

   double multiplier=1.0+0.5*(double)MathMax(0,orb.sessionCount-1);
   double bonus=MathMin(InpORBScoreBonus*2.0,InpORBScoreBonus*multiplier);
   if(orb.direction==AX_DIR_BUY)
      score.buyScore=AxClampD(score.buyScore+bonus,0.0,100.0);
   else if(orb.direction==AX_DIR_SELL)
      score.sellScore=AxClampD(score.sellScore+bonus,0.0,100.0);

   double gap=MathAbs(score.buyScore-score.sellScore);
   score.scoreGap=gap;
   score.confidence=AxClampD(gap*1.15,0.0,100.0);
   score.action=AX_DIR_NONE;
   if(gap>=score.minimumGapToAct)
     {
      if(score.buyScore>score.sellScore && score.buyScore>=score.minimumScoreToAct)
         score.action=AX_DIR_BUY;
      else if(score.sellScore>score.buyScore && score.sellScore>=score.minimumScoreToAct)
         score.action=AX_DIR_SELL;
     }

   if(InpVerboseLogging && orb.signalBar>0 && orb.signalBar!=g_lastOrbDiagnosticBar)
     {
      g_lastOrbDiagnosticBar=orb.signalBar;
      PrintFormat("AUTOPSY X ADVANCED ORB: %s direction=%s sessions=%d [%s] range=%.*f-%.*f width=%.1fpts volumeRatio=%.2f bonus=%.1f",
                  orb.status,AxDirToString(orb.direction),orb.sessionCount,orb.sessionNames,
                  (int)SymbolInfoInteger(_Symbol,SYMBOL_DIGITS),orb.rangeLow,
                  (int)SymbolInfoInteger(_Symbol,SYMBOL_DIGITS),orb.rangeHigh,
                  orb.rangeWidthPoints,orb.volumeRatio,bonus);
     }
  }

//--- H4 breakout is a bounded confirmation bonus, never an independent order signal.
void AxApplyH4BreakoutBonus(SAxScore &score)
  {
   if(InpH4BreakoutScoreBonus<=0.0 || score.action==AX_DIR_NONE) return;
   if(g_h4TrendBreakout.BullishBreakout())
      score.buyScore=AxClampD(score.buyScore+InpH4BreakoutScoreBonus,0.0,100.0);
   if(g_h4TrendBreakout.BearishBreakout())
      score.sellScore=AxClampD(score.sellScore+InpH4BreakoutScoreBonus,0.0,100.0);

   double gap=MathAbs(score.buyScore-score.sellScore);
   score.scoreGap=gap;
   score.confidence=AxClampD(gap*1.15,0.0,100.0);
   score.action=AX_DIR_NONE;
   if(gap>=score.minimumGapToAct)
     {
      if(score.buyScore>score.sellScore && score.buyScore>=score.minimumScoreToAct)
         score.action=AX_DIR_BUY;
      else if(score.sellScore>score.buyScore && score.sellScore>=score.minimumScoreToAct)
         score.action=AX_DIR_SELL;
     }
  }


int AxPortfolioSpreadCostIndex(const string symbol)
  {
   if(symbol=="") return(-1);
   for(int i=0;i<g_portfolioSpreadCostCount;i++)
      if(g_portfolioSpreadCostSymbols[i]==symbol) return(i);
   return(-1);
  }

bool AxInitPortfolioSpreadCostRegistry(const string csvSymbols)
  {
   g_portfolioSpreadCostCount=0;
   ArrayResize(g_portfolioSpreadCostStreams,0);
   ArrayResize(g_portfolioSpreadCostSymbols,0);
   ArrayResize(g_portfolioSpreadLastTickMsc,0);
   string tokens[];
   ushort separator=StringGetCharacter(",",0);
   int tokenCount=StringSplit(csvSymbols,separator,tokens);
   if(tokenCount<=0) return(false);
   for(int token=0;token<tokenCount;token++)
     {
      string symbol=tokens[token];
      StringTrimLeft(symbol);
      StringTrimRight(symbol);
      if(symbol=="" || AxPortfolioSpreadCostIndex(symbol)>=0) continue;
      if(!SymbolSelect(symbol,true)) return(false);
      int next=g_portfolioSpreadCostCount+1;
      if(ArrayResize(g_portfolioSpreadCostStreams,next)!=next ||
         ArrayResize(g_portfolioSpreadCostSymbols,next)!=next ||
         ArrayResize(g_portfolioSpreadLastTickMsc,next)!=next)
         return(false);
      g_portfolioSpreadCostSymbols[g_portfolioSpreadCostCount]=symbol;
      g_portfolioSpreadLastTickMsc[g_portfolioSpreadCostCount]=0;
      g_portfolioSpreadCostStreams[g_portfolioSpreadCostCount].Configure(
         InpSpreadCostMinSamples,InpSpreadCostMaxCostToGross,
         InpSpreadCostMaxSpreadToAtr);
      if(!g_portfolioSpreadCostStreams[g_portfolioSpreadCostCount].BindSymbol(symbol))
         return(false);
      g_portfolioSpreadCostCount++;
     }
   return(g_portfolioSpreadCostCount>0);
  }


bool AxInitPortfolioExecutionQualityJournals(void)
  {
   if(g_portfolioSpreadCostCount<=0) return(false);
   if(ArrayResize(g_portfolioExecutionQualityJournals,g_portfolioSpreadCostCount)!=g_portfolioSpreadCostCount ||
      ArrayResize(g_portfolioExecutionQualityJournalReady,g_portfolioSpreadCostCount)!=g_portfolioSpreadCostCount)
      return(false);
   bool allReady=true;
   for(int i=0;i<g_portfolioSpreadCostCount;i++)
     {
      string symbol=g_portfolioSpreadCostSymbols[i];
      int restoredEntry=0,restoredExit=0;
      if(symbol==_Symbol)
        {
         g_portfolioExecutionQualityJournalReady[i]=g_executionQualityJournalReady;
         if(g_executionQualityJournalReady &&
            !g_executionQualityJournal.RestoreRecentSamples(
               g_portfolioSpreadCostStreams[i],TimeCurrent(),
               InpExecutionStressMaxSampleAgeSeconds,restoredEntry,restoredExit))
           {
            g_portfolioExecutionQualityJournalReady[i]=false;
            allReady=false;
           }
        }
      else
        {
         g_portfolioExecutionQualityJournalReady[i]=
            g_portfolioExecutionQualityJournals[i].Init(symbol,InpMagicNumber);
         if(g_portfolioExecutionQualityJournalReady[i] &&
            !g_portfolioExecutionQualityJournals[i].RestoreRecentSamples(
               g_portfolioSpreadCostStreams[i],TimeCurrent(),
               InpExecutionStressMaxSampleAgeSeconds,restoredEntry,restoredExit))
            g_portfolioExecutionQualityJournalReady[i]=false;
        }
      if(!g_portfolioExecutionQualityJournalReady[i])
        {
         allReady=false;
         PrintFormat("FLIPDEMON EXECUTION CALIBRATION: durable per-symbol journal unavailable for %s; that symbol cannot satisfy fresh execution evidence.",
                     symbol);
        }
      else
         PrintFormat("FLIPDEMON EXECUTION CALIBRATION: %s journal restored entry=%d exit=%d.",
                     symbol,restoredEntry,restoredExit);
     }
   return(allReady);
  }

void AxObservePortfolioSpreadCosts(void)
  {
   for(int i=0;i<g_portfolioSpreadCostCount;i++)
     {
      string symbol=g_portfolioSpreadCostSymbols[i];
      MqlTick quote;
      double point=SymbolInfoDouble(symbol,SYMBOL_POINT);
      if(point<=0.0 || !SymbolInfoTick(symbol,quote) ||
         quote.bid<=0.0 || quote.ask<quote.bid || quote.time_msc<=0 ||
         quote.time_msc<=g_portfolioSpreadLastTickMsc[i])
         continue;
      if(g_portfolioSpreadCostStreams[i].Observe(quote.bid,quote.ask,point))
         g_portfolioSpreadLastTickMsc[i]=quote.time_msc;
     }
  }

bool AxObservePortfolioEntryFill(const SAxCampaignDealFill &fill)
  {
   int index=AxPortfolioSpreadCostIndex(fill.symbol);
   if(index<0 || fill.benchmarkTimeMsc<=0 ||
      !MathIsValidNumber(fill.adverseSlippagePoints) ||
      fill.adverseSlippagePoints<0.0 ||
      g_portfolioSpreadCostStreams[index].BoundSymbol()!=fill.symbol)
      return(false);
   datetime observedAt=(datetime)(fill.benchmarkTimeMsc/1000);
   if(fill.symbol!=_Symbol)
     {
      if(index>=ArraySize(g_portfolioExecutionQualityJournalReady) ||
         !g_portfolioExecutionQualityJournalReady[index] ||
         !g_portfolioExecutionQualityJournals[index].Record(
            (datetime)(fill.timeMsc/1000),"ENTRY",
            (fill.direction=="BUY")?1:-1,fill.benchmarkBid,fill.benchmarkAsk,
            fill.benchmarkPoint,0.0,0,0,fill.adverseSlippagePoints,0,
            fill.benchmarkTimeMsc))
         return(false);
     }
   if(!g_portfolioSpreadCostStreams[index].ObserveFillSlippage(
         fill.adverseSlippagePoints,observedAt))
      return(false);
   if(fill.symbol==_Symbol)
      g_spreadCost.ObserveFillSlippage(fill.adverseSlippagePoints,observedAt);
   return(true);
  }

bool AxObservePortfolioExitSlippage(const string symbol,const double slippagePts,
                                    const datetime observedAt)
  {
   int index=AxPortfolioSpreadCostIndex(symbol);
   if(index<0 || observedAt<=0 ||
      !g_portfolioSpreadCostStreams[index].ObserveExitSlippage(slippagePts,observedAt))
      return(false);
   if(symbol==_Symbol)
      g_spreadCost.ObserveExitSlippage(slippagePts,observedAt);
   return(true);
  }

bool AxEstimatePortfolioExecutionStress(const string symbol,
                                        const ENUM_ORDER_TYPE orderType,
                                        const double volume,
                                        const int minimumSamples,
                                        const int maximumSampleAgeSeconds,
                                        SAxExecutionStressEstimate &out)
  {
   int index=AxPortfolioSpreadCostIndex(symbol);
   if(index<0)
     {
      out.valid=false;
      out.rejectionReason="SYMBOL_EXECUTION_CALIBRATION_NOT_REGISTERED";
      return(false);
     }
   return(g_executionStressEstimator.EstimateCandidate(
      symbol,orderType,volume,minimumSamples,maximumSampleAgeSeconds,
      g_portfolioSpreadCostStreams[index],out));
  }

bool AxEstimatePortfolioExitStress(const string symbol,
                                   const ENUM_ORDER_TYPE positionType,
                                   const double volume,
                                   const int minimumSamples,
                                   const int maximumSampleAgeSeconds,
                                   SAxExecutionStressEstimate &out)
  {
   int index=AxPortfolioSpreadCostIndex(symbol);
   if(index<0)
     {
      out.valid=false;
      out.rejectionReason="SYMBOL_EXECUTION_CALIBRATION_NOT_REGISTERED";
      return(false);
     }
   return(g_executionStressEstimator.EstimateOpenPositionExit(
      symbol,positionType,volume,minimumSamples,maximumSampleAgeSeconds,
      g_portfolioSpreadCostStreams[index],out));
  }

// Account-wide calibrated execution cost across live positions, pending
// remainders and the proposed candidate. Unresolved distributed reservations
// invalidate the snapshot because their symbol/volume attribution is not
// reconstructed here. This is measured cost evidence, not budget authority.
bool AxEstimateAccountPortfolioExecutionStress(
   const string candidateSymbol,const ENUM_ORDER_TYPE candidateType,
   const double candidateVolume,const int minimumSamples,
   const int maximumSampleAgeSeconds,const bool requireReservationReconciliation,
   double &totalStressMoney,int &valuedPositionCount,
   int &valuedPendingOrderCount,string &accountCurrency,string &reason)
  {
   totalStressMoney=0.0;
   valuedPositionCount=0;
   valuedPendingOrderCount=0;
   accountCurrency=AccountInfoString(ACCOUNT_CURRENCY);
   reason="UNSET";
   if(accountCurrency=="" || candidateSymbol=="" ||
      (candidateType!=ORDER_TYPE_BUY && candidateType!=ORDER_TYPE_SELL) ||
      !MathIsValidNumber(candidateVolume) || candidateVolume<=0.0)
     {
      reason="PORTFOLIO_EXECUTION_STRESS_CANDIDATE_OR_CURRENCY_INVALID";
      return(false);
     }
   if(requireReservationReconciliation)
     {
      double reserved=0.0;
      int reservationCount=0,unattributedCount=0;
      bool allAttributed=false;
      string reservationError="";
      if(!g_distributedRiskCoordinator.ReservationAttributionSnapshot(
            reserved,reservationCount,unattributedCount,
            allAttributed,reservationError) ||
         !MathIsValidNumber(reserved) || reserved<0.0 ||
         reservationCount<0 || unattributedCount<0 ||
         unattributedCount>reservationCount)
        {
         reason="PORTFOLIO_EXECUTION_STRESS_RESERVATION_DETAILS_UNKNOWN:"+
                reservationError;
         return(false);
        }
      if(!allAttributed || unattributedCount>0)
        {
         reason="PORTFOLIO_EXECUTION_STRESS_UNATTRIBUTED_RESERVATIONS";
         return(false);
        }
      if(reservationCount>0 || reserved>0.01)
        {
         reason="PORTFOLIO_EXECUTION_STRESS_ATTRIBUTED_RESERVATIONS_REQUIRE_BROKER_INTENT_RECONCILIATION";
         return(false);
        }
     }

   const int initialPositions=PositionsTotal();
   const int initialOrders=OrdersTotal();
   for(int i=0;i<initialPositions;i++)
     {
      ulong ticket=PositionGetTicket(i);
      if(ticket==0 || !PositionSelectByTicket(ticket))
        {
         reason=StringFormat("PORTFOLIO_EXECUTION_STRESS_POSITION_SELECT_FAILED index=%d",i);
         return(false);
        }
      string symbol=PositionGetString(POSITION_SYMBOL);
      long positionType=PositionGetInteger(POSITION_TYPE);
      double volume=PositionGetDouble(POSITION_VOLUME);
      if(symbol=="" || !MathIsValidNumber(volume) || volume<=0.0 ||
         (positionType!=POSITION_TYPE_BUY && positionType!=POSITION_TYPE_SELL))
        {
         reason=StringFormat("PORTFOLIO_EXECUTION_STRESS_POSITION_INVALID ticket=%I64u",ticket);
         return(false);
        }
      ENUM_ORDER_TYPE side=(positionType==POSITION_TYPE_BUY)
                           ?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
      SAxExecutionStressEstimate estimate;
      if(!AxEstimatePortfolioExitStress(symbol,side,volume,
             minimumSamples,maximumSampleAgeSeconds,estimate))
        {
         reason=StringFormat("PORTFOLIO_EXECUTION_STRESS_POSITION_UNAVAILABLE symbol=%s reason=%s",
                             symbol,estimate.rejectionReason);
         return(false);
        }
      // Entry slippage on an already-open position is sunk cost. Only
      // the future adverse exit leg belongs in remaining execution stress.
      if(estimate.accountCurrency!=accountCurrency ||
         !MathIsValidNumber(estimate.exitStressMoney) ||
         estimate.exitStressMoney<0.0)
        {
         reason=StringFormat("PORTFOLIO_EXECUTION_STRESS_POSITION_CURRENCY_OR_VALUE_INVALID symbol=%s",symbol);
         return(false);
        }
      totalStressMoney+=estimate.exitStressMoney;
      if(!MathIsValidNumber(totalStressMoney))
        {
         reason="PORTFOLIO_EXECUTION_STRESS_POSITION_AGGREGATE_OVERFLOW";
         return(false);
        }
      valuedPositionCount++;
     }

   for(int i=0;i<initialOrders;i++)
     {
      ulong ticket=OrderGetTicket(i);
      if(ticket==0)
        {
         reason=StringFormat("PORTFOLIO_EXECUTION_STRESS_PENDING_SELECT_FAILED index=%d",i);
         return(false);
        }
      ENUM_ORDER_TYPE pending=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      ENUM_ORDER_TYPE side;
      if(pending==ORDER_TYPE_BUY_LIMIT || pending==ORDER_TYPE_BUY_STOP ||
         pending==ORDER_TYPE_BUY_STOP_LIMIT)
         side=ORDER_TYPE_BUY;
      else if(pending==ORDER_TYPE_SELL_LIMIT || pending==ORDER_TYPE_SELL_STOP ||
              pending==ORDER_TYPE_SELL_STOP_LIMIT)
         side=ORDER_TYPE_SELL;
      else
        {
         reason=StringFormat("PORTFOLIO_EXECUTION_STRESS_UNSUPPORTED_PENDING_TYPE ticket=%I64u",
                             ticket);
         return(false);
        }
      string symbol=OrderGetString(ORDER_SYMBOL);
      double volume=OrderGetDouble(ORDER_VOLUME_CURRENT);
      if(symbol=="" || !MathIsValidNumber(volume) || volume<=0.0)
        {
         reason=StringFormat("PORTFOLIO_EXECUTION_STRESS_PENDING_VOLUME_INVALID ticket=%I64u",
                             ticket);
         return(false);
        }
      SAxExecutionStressEstimate estimate;
      if(!AxEstimatePortfolioExecutionStress(symbol,side,volume,
             minimumSamples,maximumSampleAgeSeconds,estimate))
        {
         reason=StringFormat("PORTFOLIO_EXECUTION_STRESS_PENDING_UNAVAILABLE symbol=%s reason=%s",
                             symbol,estimate.rejectionReason);
         return(false);
        }
      if(estimate.accountCurrency!=accountCurrency ||
         !MathIsValidNumber(estimate.totalStressMoney) ||
         estimate.totalStressMoney<0.0)
        {
         reason=StringFormat("PORTFOLIO_EXECUTION_STRESS_PENDING_CURRENCY_OR_VALUE_INVALID symbol=%s",symbol);
         return(false);
        }
      totalStressMoney+=estimate.totalStressMoney;
      if(!MathIsValidNumber(totalStressMoney))
        {
         reason="PORTFOLIO_EXECUTION_STRESS_PENDING_AGGREGATE_OVERFLOW";
         return(false);
        }
      valuedPendingOrderCount++;
     }

   SAxExecutionStressEstimate candidateEstimate;
   if(!AxEstimatePortfolioExecutionStress(candidateSymbol,candidateType,
         candidateVolume,minimumSamples,maximumSampleAgeSeconds,candidateEstimate))
     {
      reason="PORTFOLIO_EXECUTION_STRESS_CANDIDATE_UNAVAILABLE:"+
             candidateEstimate.rejectionReason;
      return(false);
     }
   if(candidateEstimate.accountCurrency!=accountCurrency ||
      !MathIsValidNumber(candidateEstimate.totalStressMoney) ||
      candidateEstimate.totalStressMoney<0.0)
     {
      reason="PORTFOLIO_EXECUTION_STRESS_CANDIDATE_CURRENCY_OR_VALUE_INVALID";
      return(false);
     }
   totalStressMoney+=candidateEstimate.totalStressMoney;
   if(!MathIsValidNumber(totalStressMoney) ||
      PositionsTotal()!=initialPositions || OrdersTotal()!=initialOrders ||
      AccountInfoString(ACCOUNT_CURRENCY)!=accountCurrency)
     {
      totalStressMoney=0.0;
      reason="PORTFOLIO_EXECUTION_STRESS_ACCOUNT_OR_EXPOSURE_CHANGED_DURING_CAPTURE";
      return(false);
     }
   reason="";
   return(true);
  }

//--- tracks live execution quality (slippage + fill latency) across fills. A demo feed rarely
//--- exercises this path meaningfully; on a live account, repeated poor fills are a real signal
//--- that current broker/network conditions aren't fit for this strategy right now, and the EA
//--- protects capital by killing itself rather than continuing to trade through it.
void AxRegisterFillQuality(const double slippagePts,const int latencyMs,
                            const ulong confirmedDealTicket)
  {
   g_sumSlippagePts += slippagePts;
   g_sumLatencyMs   += latencyMs;
   g_fillCount++;

   // Calibration requires the exact deal's persisted dispatch-time benchmark.
   // A post-fill quote is not an execution benchmark and must never train the
   // stream, especially when a deal belongs to an off-chart broker symbol.
   SAxCampaignDealFill confirmedFill;
   bool haveBenchmark=(g_campaignDealFillJournal.IsReady() &&
      g_campaignDealFillJournal.FindByDealTicket(confirmedDealTicket,confirmedFill) &&
      confirmedFill.symbol!="" &&
      confirmedFill.benchmarkTimeMsc>0 &&
      confirmedFill.benchmarkPoint>0.0 &&
      MathIsValidNumber(confirmedFill.adverseSlippagePoints) &&
      confirmedFill.adverseSlippagePoints>=0.0 &&
      AxPortfolioSpreadCostIndex(confirmedFill.symbol)>=0);
   if(haveBenchmark)
      haveBenchmark=AxObservePortfolioEntryFill(confirmedFill);

   // Contextual journal fields below are chart-scoped. Off-chart fills train
   // only their own symbol-bound stream, never chart regime or ATR metadata.
   if(haveBenchmark && confirmedFill.symbol==_Symbol &&
      g_executionQualityJournalReady)
     {
      double fillAtrPoints=(g_volatilityReady && g_md.Point()>0.0)
                           ?g_volatility.CurrentAtr()/g_md.Point():0.0;
      if(!g_executionQualityJournal.Record(
            (datetime)(confirmedFill.timeMsc/1000),"ENTRY",(int)((confirmedFill.direction=="BUY")?AX_DIR_BUY:AX_DIR_SELL),
            confirmedFill.benchmarkBid,confirmedFill.benchmarkAsk,
            confirmedFill.benchmarkPoint,fillAtrPoints,(int)g_regime.Regime(),
            (int)g_volatility.State(),confirmedFill.adverseSlippagePoints,latencyMs,
             confirmedFill.benchmarkTimeMsc))
        {
         g_executionQualityJournalReady=g_executionQualityJournal.IsPersisting();
         if(!g_executionQualityJournalReady)
            Print("FLIPDEMON EXECUTION JOURNAL WARNING: persistence lost; telemetry disabled, trading decisions unchanged.");
        }
     }
   else if(!haveBenchmark && confirmedDealTicket>0 && InpVerboseLogging)
      PrintFormat("FLIPDEMON EXECUTION CALIBRATION: deal=%I64u excluded, no exact symbol-matched dispatch benchmark.",
                  confirmedDealTicket);
   else if(haveBenchmark && confirmedFill.symbol!=_Symbol && InpVerboseLogging)
      PrintFormat("FLIPDEMON EXECUTION CALIBRATION: off-chart deal=%I64u admitted to %s stream; chart-context journal intentionally skipped.",
                  confirmedDealTicket,confirmedFill.symbol);

   bool poor = !g_risk.SlippageAcceptable(slippagePts) || (latencyMs>InpMaxFillLatencyMs);
   if(poor)
     {
      g_consecutivePoorFills++;
      g_poorFillsToday++;
      if(InpVerboseLogging)
         PrintFormat("AUTOPSY X: poor fill quality (slippage=%.1fpts latency=%dms) - streak=%d",
                     slippagePts,latencyMs,g_consecutivePoorFills);
      if(g_consecutivePoorFills>=InpMaxConsecutivePoorFills && !g_risk.IsKilled())
         g_risk.ActivateKillSwitch("Repeated poor live execution quality (slippage/latency)");
     }
   else
      g_consecutivePoorFills = 0;
  }

//--- real, broker-backed position/exposure counts for THIS symbol+magic, scanned by index (never   ---
//--- PositionSelect(symbol) alone - see DuplicateGuard.mqh's own comment on why that alone misses    ---
//--- positions on a hedging account). Used to feed CRiskEngine::PreTradeAllowed()'s per-symbol/     ---
//--- directional-exposure circuit breakers with real numbers instead of the hardcoded 0/0.0 that     ---
//--- call site used before Phase 8 (code-review finding: those two new breakers were otherwise       ---
//--- silently unreachable, always seeing 0 regardless of real exposure). ---
//--- every entry (fresh or flip re-entry) funnels through here, so risk/chop/HTF gates apply ---
//--- unconditionally - a confirmed flip is always allowed to CLOSE the losing side, but the   ---
//--- re-open into the new direction is still just another entry subject to every hard limit.  ---
//--- A netting account has only one position per symbol. If another EA or a manual trade owns
//--- that position, sending an opposite deal can reduce, close, or reverse somebody else's exposure.
//--- Fail closed instead of treating the symbol as flat just because this EA's magic differs.
bool AxHasForeignPositionOnSymbol(string &reasonOut)
  {
   int total=PositionsTotal();
   for(int i=0;i<total;i++)
     {
      ulong ticket=PositionGetTicket(i);
      if(ticket==0) continue;
      if(PositionGetString(POSITION_SYMBOL)!=_Symbol) continue;
      ulong positionMagic=(ulong)PositionGetInteger(POSITION_MAGIC);
      if(positionMagic!=InpMagicNumber)
        {
         reasonOut=StringFormat("Foreign position on %s (ticket %I64u, magic %I64u); refusing to trade a shared netting position",
                                _Symbol,ticket,positionMagic);
         return(true);
        }
     }
   reasonOut="";
   return(false);
  }

// Fresh local monetary survival check used by post-fill, restart and
// reconciliation paths. Scan() is exposure-only and must never be compared
// with a percentage or zero-valued policy budget.
// Progressive Account Flip allocation. Verified realised gains increase the
// share of independently approved remaining capacity assigned to a qualified
// opportunity. This never expands gross survival capacity or bypasses risk gates.
bool AxCalculateOpportunityAllocation(const SAxScore &score,
                                      double &allocationFraction,
                                      string &reason)
  {
   allocationFraction=0.0;
   if(!g_opportunityRiskAllocator.Calculate(score,allocationFraction,reason))
      return(false);
   if(!g_accountFlip.GrowthEvidenceReady())
     {
      reason="BASE_OPPORTUNITY_ALLOCATION_ONLY_GROWTH_EVIDENCE_UNAVAILABLE";
      return(true);
     }
   double realizedGrowth=g_accountFlip.RealizedGrowthNet();
   double baselineCapital=g_accountFlip.StartingEquity();
   if(!MathIsValidNumber(realizedGrowth) ||
      !MathIsValidNumber(baselineCapital) || baselineCapital<=0.0)
     {
      reason="BASE_OPPORTUNITY_ALLOCATION_ONLY_GROWTH_METRICS_INVALID";
      return(true);
     }
   double positiveGrowth=MathMax(0.0,realizedGrowth);
   double growthParticipation=positiveGrowth/(baselineCapital+positiveGrowth);
   if(!MathIsValidNumber(growthParticipation) ||
      growthParticipation<0.0 || growthParticipation>1.0)
     {
      reason="PROGRESSIVE_GROWTH_PARTICIPATION_INVALID";
      allocationFraction=0.0;
      return(false);
     }
   allocationFraction=allocationFraction+
                      (1.0-allocationFraction)*growthParticipation;
   allocationFraction=AxClampD(allocationFraction,0.0,1.0);
   reason="PROGRESSIVE_REALIZED_GROWTH_ALLOCATION";
   return(allocationFraction>0.0);
  }

bool AxAdaptiveSurvivalBudgetWithinCapacity(double &grossCapacityMoney,string &reason)
  {
   grossCapacityMoney=0.0;
   double remainingNewRiskMoney=0.0;
   double reservedRiskMoney=0.0;
   int maximumAge=(int)MathMax(1,InpExecutionStressMaxSampleAgeSeconds);
   return(g_adaptiveSurvivalCapacity.CalculateKnownRemainingRiskMoney(
      g_risk,g_afe,g_accountRisk,g_distributedRiskCoordinator,
      (InpExecutionMode==AX_EXEC_LIVE),maximumAge,
      grossCapacityMoney,remainingNewRiskMoney,reservedRiskMoney,reason,
      (InpExecutionMode==AX_EXEC_LIVE),InpPortfolioCorrelationTimeframe,InpPortfolioCorrelationLookback,InpPortfolioCorrelationMinimumSamples));
  }

// Attach the current gross adaptive monetary allowance to an exposure-only
// broker snapshot before sending it to the distributed ledger. Scan() intentionally
// carries no policy budget of its own.
bool AxStampAdaptiveSurvivalBudget(
   SAxAccountRiskSnapshot &snapshot,string &reason,
   const bool executionReserveKnown=false,
   const double executionReserveMoney=0.0,
   const string executionReserveCurrency="",
   const bool requireCompletePolicy=true)
  {
   if(!snapshot.exposureKnown)
     {
      reason="BROKER_EXPOSURE_SNAPSHOT_UNKNOWN";
      return(false);
     }
   double grossCapacityMoney=0.0;
   double remainingNewRiskMoney=0.0;
   double reservedRiskMoney=0.0;
   int maximumAge=(int)MathMax(1,InpExecutionStressMaxSampleAgeSeconds);
   bool completePolicyRequired=(InpExecutionMode==AX_EXEC_LIVE &&
                                 requireCompletePolicy);
   if(!g_adaptiveSurvivalCapacity.CalculateKnownRemainingRiskMoney(
         g_risk,g_afe,g_accountRisk,g_distributedRiskCoordinator,
         completePolicyRequired,maximumAge,
         grossCapacityMoney,remainingNewRiskMoney,reservedRiskMoney,reason,
         completePolicyRequired,InpPortfolioCorrelationTimeframe,InpPortfolioCorrelationLookback,InpPortfolioCorrelationMinimumSamples,
         executionReserveKnown,executionReserveMoney,executionReserveCurrency))
      return(false);
   if(!MathIsValidNumber(grossCapacityMoney) || grossCapacityMoney<0.0 ||
      !MathIsValidNumber(remainingNewRiskMoney) || remainingNewRiskMoney<0.0 ||
      !MathIsValidNumber(snapshot.existingRiskMoney) || snapshot.existingRiskMoney<0.0)
     {
      reason="ADAPTIVE_SURVIVAL_BUDGET_STAMP_INVALID_MONETARY_VALUE";
      return(false);
     }
   snapshot.hardRiskBudgetMoney=grossCapacityMoney;
   // LIVE remaining capacity already deducts open, pending, distributed,
   // execution and concentration claims. Do not subtract broker exposure twice.
   if(completePolicyRequired)
      snapshot.remainingRiskBudgetMoney=remainingNewRiskMoney;
   else
      snapshot.remainingRiskBudgetMoney=MathMax(0.0,
         grossCapacityMoney-snapshot.existingRiskMoney);
   return(true);
  }

// Resolve the opaque broker comment token only from the journal that owns
// this symbol. The token is an attribution key, never proof of a broker fill.
string AxBuildPortfolioIntentComment(const string symbol,const string intentId,
                                     const bool fullMargin=false)
  {
   if(!g_multiSymbolCampaignIntentReady ||
      !g_multiSymbolCampaignIntentRegistry.IsReady())
      return("");
   return(g_multiSymbolCampaignIntentRegistry.BuildBrokerComment(
             symbol,intentId,fullMargin));
  }

// Shared HFT execution-health gate. It affects only new order submissions.
// Existing positions, protective exits and broker-state reconciliation continue.
bool AxHftExecutionCanSubmit(string &reason)
  {
   reason="";
   datetime now=TimeTradeServer();
   if(now<=0) now=TimeCurrent();
   if(!g_executionAnomalyMonitor.CanSubmitNewEntry(now,reason))
      return(false);

   ulong latencyP50Us=0,latencyP95Us=0;
   if(g_executionLatency.IsOrderLatencyDegraded(
         InpHftLatencyMinimumSamples,InpHftLatencyDegradationMultiple,
         InpHftLatencyMinimumExcessMicroseconds,now,
         InpHftLatencyRecoveryProbeSeconds,latencyP50Us,latencyP95Us))
     {
      reason=StringFormat("EXECUTION_TAIL_LATENCY_DEGRADED_P50_%I64u_P95_%I64u_US",
                          latencyP50Us,latencyP95Us);
      return(false);
     }
   return(true);
  }

// Single entry funnel shared by standard, Gap Hour, Sniper and Flip triggers.
// Keep decision, eligibility, account-risk and broker-preflight authority centralized here.
bool AxAttemptEntry(const ENUM_AX_DIR dir,const SAxScore &score,const int flipSeq,const string tag,
                    const bool gapHourRoute=false)
  {
   // In multi-symbol mode the timer-side portfolio controller is the sole
   // authority for fresh entries. Suppress the chart-bound legacy funnel.
   if(g_multiSymbolPortfolio.SymbolCount()>1)
     {
      if(InpVerboseLogging)
         Print("FLIPDEMON LEGACY ENTRY FUNNEL: chart entry suppressed; portfolio controller owns new multi-symbol entries.");
      return(false);
     }
   // The chart engine must supply a fresh completed-bar structural snapshot
   // whenever this confirmation module is enabled. Missing/stale evidence blocks
   // new exposure, while position management and analysis continue.
   if(InpEnableStructuralMomentumIntelligence &&
      (!g_structuralMomentumReady || !g_structuralMomentum.IsCurrent()))
     {
      if(InpVerboseLogging)
         Print("FLIPDEMON ENTRY HOLD: structural momentum evidence is unavailable or stale.");
      return(false);
     }
   string executionGuardReason="";
   if(!AxHftExecutionCanSubmit(executionGuardReason))
     {
      if(InpVerboseLogging)
         PrintFormat("FLIPDEMON HFT ENTRY HOLD: %s. Existing positions continue to be managed.",executionGuardReason);
      return(false);
     }
   if(!g_autopsy.IsPersisting())
     {
      g_recoveryReady=false;
      if(InpVerboseLogging) Print("FLIPDEMON JOURNAL: new entry blocked; trade journal is not verified as persistent.");
      return(false);
     }
   if(g_portfolioFillReconciliationBlocked)
     {
      if(InpVerboseLogging)
         Print("FLIPDEMON PORTFOLIO FILL: fresh entry blocked until every confirmed position has durable state, restart and protection records.");
      return(false);
     }

   // A post-fill exposure breach latches entries until a fresh broker scan proves
   // A distributed reservation left by a prior terminal session is unresolved.
   // Existing positions continue to be managed, but no fresh entry or pyramid add is allowed.
   if(InpExecutionMode==AX_EXEC_LIVE && g_distributedRecoveryPending)
     {
      if(InpVerboseLogging) Print("FLIPDEMON DISTRIBUTED RISK: new entry blocked; terminal reservation recovery is still pending.");
      return(false);
     }

   // that all live positions and pending orders are known and back inside the cap.
   if(g_accountRiskIntegrityLock)
     {
      double unlockGrossCapacityMoney=0.0;
      string unlockCapacityReason="";
      if(!AxAdaptiveSurvivalBudgetWithinCapacity(unlockGrossCapacityMoney,
                                                  unlockCapacityReason))
        {
         if(InpVerboseLogging)
            PrintFormat("FLIPDEMON ACCOUNT RISK LOCK: entries remain blocked; adaptive monetary exposure check failed (%s).",
                        unlockCapacityReason);
         return(false);
        }
      g_accountRiskIntegrityLock=false;
      PrintFormat("FLIPDEMON ACCOUNT RISK LOCK: cleared after fresh monetary exposure reconciliation; capacity=%.2f.",
                  unlockGrossCapacityMoney);
     }

   // Restart recovery is a hard entry prerequisite. Never add exposure when the persisted
   // ticket-to-setup registry is unreadable, stale, or failed to save. Existing positions
   // continue through the normal management loop.
   if(!g_recoveryReady)
     {
      if(InpVerboseLogging) Print("FLIPDEMON RECOVERY: new entry blocked; registry is not verified and persisted.");
      return(false);
     }
   if(!g_multiSymbolCampaignIntentReady || g_campaignIntentRecoveryBlocked ||
      !g_multiSymbolCampaignIntentRegistry.IsReady())
     {
      if(InpVerboseLogging)
         PrintFormat("FLIPDEMON CAMPAIGN INTENT: new entry blocked; journal_ready=%s unresolved=%d reason=%s.",
                     g_multiSymbolCampaignIntentReady?"YES":"NO",
                     g_multiSymbolCampaignIntentRegistry.PreparedIntentCount(),
                     g_multiSymbolCampaignIntentRegistry.FailureReason());
      return(false);
     }
   if(!g_virtualExitReady || !g_virtualExitRegistry.IsPersisting())
     {
      if(InpVerboseLogging) Print("FLIPDEMON VIRTUAL EXIT: new entry blocked; persisted position state is not verified.");
      return(false);
     }
   string gateReason;
   //--- emergency controls checked FIRST, ahead of every other gate - an operator-triggered stop or
   //--- a disabled direction is a deliberate override and should never be shadowed by a message that
   //--- makes it look like an ordinary risk/session gate declined the trade (spec section 38). ---
   if(!g_emergency.CanEnterDirection(dir,gateReason))
     {
      if(InpVerboseLogging) PrintFormat("AUTOPSY X: entry blocked (%s)",gateReason);
      return(false);
     }
   // Hard directional authority for every entry route: BUY only when the
   // completed W1/D1/H4 trend stack permits bullish exposure, SELL only when
   // it permits bearish exposure. Neutral, unavailable or conflicting trend
   // evidence fails closed. This is checked before sizing or broker preflight.
   if(!AxHtfConfluenceOk(dir))
     {
      if(InpVerboseLogging)
         PrintFormat("FLIPDEMON TREND DIRECTION BLOCK: %s is not aligned with the confirmed W1/D1/H4 trend stack.",
                     AxDirToString(dir));
      return(false);
     }
   // The portfolio-owned context is a second, symbol-keyed authority. Require
   // the chart symbol to exist in that registry and agree on direction before
   // any shared chart-bound entry engine can submit an order.
   if(!g_multiSymbolPortfolio.IsInitialized() ||
      !g_multiSymbolPortfolio.SignalAllowsDirection(_Symbol,dir))
     {
      if(InpVerboseLogging)
         PrintFormat("FLIPDEMON PORTFOLIO SIGNAL BLOCK: %s is not approved by its own configured symbol signal, trend and confidence context.",
                     AxDirToString(dir));
      return(false);
     }
   if(AxHasForeignPositionOnSymbol(gateReason))
     {
      if(InpVerboseLogging) PrintFormat("AUTOPSY X: entry blocked (%s)",gateReason);
      return(false);
     }
   if(!g_risk.PreTradeAllowed(g_md.CurrentSpreadPts(),gateReason))
     {
      if(InpVerboseLogging) PrintFormat("AUTOPSY X: entry blocked (%s)",gateReason);
      return(false);
     }
   int effectiveSessionStart=InpSessionStartHour;
   int effectiveSessionEnd=InpSessionEndHour;
   int effectiveRolloverAvoidance=InpAvoidRolloverMinutes;
   if(gapHourRoute && InpGapHourBypassSessionHours)
     {
      effectiveSessionStart=0;
      effectiveSessionEnd=0; // preserve rollover protection unless separately permitted
     }
   if(gapHourRoute && InpGapHourAllowRollover)
      effectiveRolloverAvoidance=0;
   if(!g_entryEngine.SessionAllowed(effectiveSessionStart,effectiveSessionEnd,
                                    effectiveRolloverAvoidance,gateReason))
     {
      if(InpVerboseLogging) PrintFormat("AUTOPSY X: entry blocked (%s)",gateReason);
      return(false);
     }
   if(g_chop.IsInCooldown())
     {
      if(InpVerboseLogging) Print("AUTOPSY X: entry blocked (anti-chop cooldown)");
      return(false);
     }
   // Zarattini-Aziz directional rule: VWAP is a trade-direction constraint, not merely another
   // weighted vote. A BUY requires a valid bullish closed-bar VWAP read; a SELL requires bearish.
   // Neutral/deadband or unavailable VWAP is not permission to guess. This filter is entry-only;
   // existing positions remain under their already-armed exit and broker protection.
   if(InpRequireVWAPDirection)
     {
      bool vwapDirectionAligned=(dir==AX_DIR_BUY && g_vwapValue>0.0 && g_vwapTrend=="BULLISH") ||
                                (dir==AX_DIR_SELL && g_vwapValue>0.0 && g_vwapTrend=="BEARISH");
      if(!vwapDirectionAligned)
        {
         if(InpVerboseLogging)
            PrintFormat("AUTOPSY X: VWAP directional rule blocked %s (VWAP=%.10f trend=%s; valid aligned trend required).",
                        AxDirToString(dir),g_vwapValue,g_vwapTrend);
         return(false);
        }
     }

   string compositeReason="";
   bool compositeSpreadOk=g_micro.SpreadAcceptable(InpMaxSpreadPoints);
   ENUM_AX_COMPOSITE_DIRECTION compositeDirection=g_compositeDirection.Evaluate(
      g_regime,g_regimeHtf,g_structure,g_orderFlow,g_chop,score,
      g_vwapValue,g_vwapTrend,g_vpMacd.State(),g_newsDefense.State(),
      compositeSpreadOk,compositeReason);
   bool compositeDirectionMatches=(dir==AX_DIR_BUY && compositeDirection==AX_COMPOSITE_BULLISH) ||
                                  (dir==AX_DIR_SELL && compositeDirection==AX_COMPOSITE_BEARISH);
   if(!compositeDirectionMatches)
     {
      if(InpVerboseLogging)
         PrintFormat("AUTOPSY X: composite direction gate blocked %s (%s, structure=%s).",
                     AxDirToString(dir),compositeReason,AxStructTrendToString(g_structure.Trend()));
      return(false);
     }

   double intendedPrice = (dir==AX_DIR_BUY) ? g_md.CurrentAsk() : g_md.CurrentBid();
   double point = g_md.Point();
   double slPrice,tpPrice;
   double atrForStops = InpUseAtrStops ? g_regime.CurrentAtr() : 0.0;
   g_exit.ComputeInitialStops(g_md,dir,intendedPrice,atrForStops,slPrice,tpPrice);

   // sniper precision extends to risk placement: prefer a stop just beyond the nearest tracked
   // liquidity level over the generic ATR/fixed one, but only when it's actually TIGHTER and
   // still respects the broker's minimum stop distance - never widen risk, only sharpen it.
   // Gated on InpUseSniperEntry too so turning sniper entries off is a true A/B baseline, per README.
   // Flip re-entries ("FLIP" tag) are excluded on purpose: they're a defensive, time-critical
   // reaction to a reversal already in progress and must stay on the plain ATR/fixed stop untouched
   // by sniper precision, exactly as README section 13's "Scope" documents.
   if(InpUseSniperEntry && InpSniperUseStructureStop && point>0 && tag!="FLIP")
     {
      bool wantHighLevel = (dir==AX_DIR_SELL); // SELL stops sit above a recent high, BUY below a recent low
      double levelPrice = g_liq.GetNearestLevel(wantHighLevel,intendedPrice);
      double d1SwingLevel = g_d1Institutional.NearestValidSwingLevel(wantHighLevel,intendedPrice);
      bool existingLevelCorrectSide=(dir==AX_DIR_BUY) ? (levelPrice<intendedPrice) : (levelPrice>intendedPrice);
      if(d1SwingLevel>0.0 &&
         (!existingLevelCorrectSide || MathAbs(intendedPrice-d1SwingLevel)<MathAbs(intendedPrice-levelPrice)))
         levelPrice=d1SwingLevel;
      // NearestLevel only picks the geometrically closest level of the requested side - it does NOT
      // guarantee that level is on the correct side of price, e.g. a stale/lagging "low" fractal that
      // now sits above the current ask after a fast reversal. A stop must sit strictly on the loss
      // side of entry (below for BUY, above for SELL); reject anything else outright rather than let
      // an absolute-distance "tighter" comparison mask a stop on the wrong side of the market.
      bool correctSide = (dir==AX_DIR_BUY) ? (levelPrice<intendedPrice) : (levelPrice>intendedPrice);
      if(levelPrice>0 && correctSide)
        {
         double buffer = InpSniperStructureBufferPts*point;
         double structureSl = (dir==AX_DIR_BUY) ? levelPrice-buffer : levelPrice+buffer;
         bool tighter = (dir==AX_DIR_BUY) ? (structureSl>slPrice) : (structureSl<slPrice);
         int minStopPts = g_md.MinStopDistancePts();
         double distFromEntryPts = MathAbs(intendedPrice-structureSl)/point;
         if(tighter && distFromEntryPts>=minStopPts)
            slPrice = g_md.NormalizePrice(structureSl);
        }
     }

   // size off the ACTUAL resulting stop distance (which the above may have widened for the
   // broker's stops/freeze level, widened for ATR, or tightened to structure) so the dollar
   // risk stays pinned to the configured risk percent regardless of how far away the stop sits
   double actualSlDistPts = (point>0) ? MathAbs(intendedPrice-slPrice)/point : InpEmergencySlPoints;

   // Refresh broker metadata and executable quote at the entry decision, not only at OnInit.
   // The existing strategy-session gate above must already have approved this attempt.
   SAxBrokerCompatibilitySnapshot entryBrokerSnapshot;
   if(!g_brokerCompatibility.Capture(_Symbol,entryBrokerSnapshot))
     {
      PrintFormat("FLIPDEMON MARKET PROFILE BLOCK: fresh broker snapshot failed (%s).",
                  entryBrokerSnapshot.validationReason);
      return(false);
     }
   SAxMarketExecutionPolicy marketExecutionPolicy;
   marketExecutionPolicy.forexMaxSpreadToAtr=InpForexMaxSpreadToAtr;
   marketExecutionPolicy.metalsMaxSpreadToAtr=InpMetalsMaxSpreadToAtr;
   marketExecutionPolicy.cryptoMaxSpreadToAtr=InpCryptoMaxSpreadToAtr;
   marketExecutionPolicy.stockIndexMaxSpreadToAtr=InpStockIndexMaxSpreadToAtr;
   marketExecutionPolicy.syntheticIndexMaxSpreadToAtr=InpSyntheticIndexMaxSpreadToAtr;
   SAxMarketExecutionProfile marketExecutionDecision;
   if(!g_marketExecutionProfile.Build(entryBrokerSnapshot,dir,g_regime.CurrentAtr(),true,
                                      marketExecutionPolicy,marketExecutionDecision))
     {
      PrintFormat("FLIPDEMON MARKET PROFILE BLOCK: symbol=%s class=%d spread/ATR=%.5f limit=%.5f reason=%s",
                  _Symbol,(int)marketExecutionDecision.marketClass,
                  marketExecutionDecision.spreadToAtr,
                  marketExecutionDecision.maximumSpreadToAtr,
                  marketExecutionDecision.rejectionReason);
      return(false);
     }
   if(InpVerboseLogging)
      PrintFormat("FLIPDEMON MARKET PROFILE PASS: symbol=%s class=%d spread/ATR=%.5f limit=%.5f strategy_session=CONFIRMED",
                  _Symbol,(int)marketExecutionDecision.marketClass,
                  marketExecutionDecision.spreadToAtr,
                  marketExecutionDecision.maximumSpreadToAtr);

   SAxRiskSizingDecision sizingDecision;
   double grossSurvivalCapacityMoney=0.0;
   double remainingNewRiskMoney=0.0;
   double reservedSurvivalRiskMoney=0.0;
   string survivalCapacityReason="";
   bool requireDistributedReservations=(InpExecutionMode==AX_EXEC_LIVE);
   int survivalSnapshotMaximumAge=(int)MathMax(1,InpExecutionStressMaxSampleAgeSeconds);
   if(!g_adaptiveSurvivalCapacity.CalculateKnownRemainingRiskMoney(
         g_risk,g_afe,g_accountRisk,g_distributedRiskCoordinator,
         requireDistributedReservations,survivalSnapshotMaximumAge,
         grossSurvivalCapacityMoney,remainingNewRiskMoney,
         reservedSurvivalRiskMoney,survivalCapacityReason,
          (InpExecutionMode==AX_EXEC_LIVE),InpPortfolioCorrelationTimeframe,InpPortfolioCorrelationLookback,InpPortfolioCorrelationMinimumSamples))
     {
      PrintFormat("FLIPDEMON MONETARY SIZING BLOCK: adaptive survival capacity unavailable (%s).",
                  survivalCapacityReason);
      return(false);
     }
   double opportunityAllocationFraction=0.0;
   string opportunityAllocationReason="";
   if(!AxCalculateOpportunityAllocation(score,opportunityAllocationFraction,
                                             opportunityAllocationReason))
     {
      PrintFormat("FLIPDEMON OPPORTUNITY ALLOCATION BLOCK: %s",
                  opportunityAllocationReason);
      return(false);
     }
   double opportunityRiskBudgetMoney=remainingNewRiskMoney*
                                      opportunityAllocationFraction;
   if(!MathIsValidNumber(opportunityRiskBudgetMoney) ||
      opportunityRiskBudgetMoney<=0.0)
     {
      Print("FLIPDEMON OPPORTUNITY ALLOCATION BLOCK: no positive monetary allocation.");
      return(false);
     }
   double lots=0.0;
   if(!g_multiSymbolRiskRegistry.CalculateLotSizeFromMoney(
         _Symbol,g_md,intendedPrice,slPrice,dir,opportunityRiskBudgetMoney,
         sizingDecision,lots))
     {
      PrintFormat("FLIPDEMON SYMBOL RISK SIZING BLOCK: %s",
                  sizingDecision.rejectionReason);
      return(false);
     }
   if(InpVerboseLogging)
      PrintFormat("FLIPDEMON OPPORTUNITY ALLOCATION: direction=%s score=%.2f gap=%.2f confidence=%.2f allocation=%.3f budget=%.2f of remaining=%.2f.",
                  AxDirToString(dir),
                  (dir==AX_DIR_BUY)?score.buyScore:score.sellScore,
                  score.scoreGap,score.confidence,opportunityAllocationFraction,
                  opportunityRiskBudgetMoney,remainingNewRiskMoney);
   int executionStressMinimumSamples=(int)MathMax(5,MathMin(512,InpSpreadCostMinSamples));
   double entryExecutionStressCostMoney=EMPTY_VALUE;
   SAxExecutionStressEstimate entryExecutionStress;
   entryExecutionStress.rejectionReason="BASE_LOT_UNAVAILABLE";
   ENUM_ORDER_TYPE entryStressOrderType=(dir==AX_DIR_BUY)?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
   if(lots>0.0 && g_executionStressEstimator.EstimateCandidate(
         _Symbol,entryStressOrderType,lots,executionStressMinimumSamples,
         InpExecutionStressMaxSampleAgeSeconds,g_spreadCost,entryExecutionStress))
      {
       entryExecutionStressCostMoney=entryExecutionStress.totalStressMoney;
       if(InpVerboseLogging)
          PrintFormat("FLIPDEMON EXECUTION STRESS: entryP95=%.2f exitP95=%.2f points, samples=%d/%d, stress=%.2f %s.",
                      entryExecutionStress.entrySlippageP95Points,
                      entryExecutionStress.exitSlippageP95Points,
                      entryExecutionStress.entrySamples,entryExecutionStress.exitSamples,
                      entryExecutionStressCostMoney,entryExecutionStress.accountCurrency);
      }
   else if(InpVerboseLogging)
      PrintFormat("FLIPDEMON EXECUTION STRESS: empirical estimate unavailable; configured fallback remains active (%s).",
                  entryExecutionStress.rejectionReason);
   double accountPortfolioExecutionStressMoney=0.0;
   int executionStressPositionCount=0,executionStressPendingCount=0;
   string executionStressCurrency="",portfolioExecutionStressReason="";
   bool portfolioExecutionStressKnown=AxEstimateAccountPortfolioExecutionStress(
      _Symbol,entryStressOrderType,lots,executionStressMinimumSamples,
      InpExecutionStressMaxSampleAgeSeconds,
      (InpExecutionMode==AX_EXEC_LIVE),
      accountPortfolioExecutionStressMoney,executionStressPositionCount,
      executionStressPendingCount,executionStressCurrency,
      portfolioExecutionStressReason);
   if(!portfolioExecutionStressKnown && InpExecutionMode==AX_EXEC_LIVE)
     {
      PrintFormat("FLIPDEMON PORTFOLIO EXECUTION STRESS BLOCK: %s",
                  portfolioExecutionStressReason);
      return(false);
     }
   if(portfolioExecutionStressKnown && InpVerboseLogging)
      PrintFormat("FLIPDEMON PORTFOLIO EXECUTION STRESS: total=%.2f %s positions=%d pending_remainders=%d candidate_included=true. Measured cost only, not capacity.",
                  accountPortfolioExecutionStressMoney,executionStressCurrency,
                  executionStressPositionCount,executionStressPendingCount);
   g_lastApprovedRiskPercent=sizingDecision.projectedRiskPercent;
   if(InpVerboseLogging) PrintFormat("FLIPDEMON SIZING | equity=%.2f budgetMoney=%.2f rawLots=%.5f approvedLots=%.5f projectedRiskMoney=%.2f reason=%s",sizingDecision.equity,sizingDecision.riskBudgetMoney,sizingDecision.rawLots,sizingDecision.normalizedLots,sizingDecision.projectedRiskMoney,sizingDecision.rejectionReason);
   string accountTargetReason="";
   if(g_accountFlip.SelectTarget(score,accountTargetReason) && InpVerboseLogging)
      PrintFormat("ACCOUNT FLIP TARGET INTELLIGENCE | baseline=%.2f selected_target=%.2f quality=%.1f horizon=%d-%d days reason=%s",
                  g_accountFlip.StartingEquity(),g_accountFlip.TargetEquity(),
                  g_accountFlip.TargetSelectionQuality(),g_accountFlip.TargetWindowMinDays(),
                  g_accountFlip.TargetWindowMaxDays(),accountTargetReason);
   else if(InpVerboseLogging && accountTargetReason!="")
      PrintFormat("ACCOUNT FLIP TARGET INTELLIGENCE | target unchanged %.2f reason=%s",
                  g_accountFlip.TargetEquity(),accountTargetReason);
   double empiricalTargetRate=0.0;
   int empiricalTargetSamples=0;
   bool empiricalTargetAvailable=g_accountFlip.EmpiricalTargetRate(
      empiricalTargetRate,empiricalTargetSamples);
   if(InpVerboseLogging)
     {
      if(empiricalTargetAvailable)
         PrintFormat("ACCOUNT FLIP EMPIRICAL OUTCOMES | target=%.2f observed_success_rate=%.1f%% samples=%d completed_episodes=%d. Historical cohort frequency only, not a forecast.",
                     g_accountFlip.TargetEquity(),empiricalTargetRate*100.0,
                     empiricalTargetSamples,g_accountFlip.CompletedTargetEpisodes());
      else
         PrintFormat("ACCOUNT FLIP EMPIRICAL OUTCOMES | probability unavailable, cohort_samples=%d required=30 completed_episodes=%d.",
                     empiricalTargetSamples,g_accountFlip.CompletedTargetEpisodes());
     }
   if(InpVerboseLogging) PrintFormat("ACCOUNT FLIP | baseline=%.2f target=%.2f peak=%.2f progress=%.2fx milestone=%d targetReached=%s scaler=%.2f",g_accountFlip.StartingEquity(),g_accountFlip.TargetEquity(),g_accountFlip.PeakEquity(),g_accountFlip.ProgressMultiple(),g_accountFlip.Milestone(),g_accountFlip.TargetReached()?"YES":"NO",g_accountFlip.RiskMultiplier());

   // CalculateLotSizeFromMoney validates broker-normalized volume against the
   // monetary allowance. No percentage-based recheck may override this sizing.

   // Adaptive Flip Engine: capital-protection gate + position-size scaler, applied unconditionally
   // like every other gate above - a flip re-entry gets no exemption from risk-of-ruin/drawdown
   // protection just because it's defensive in nature. Runs here (AFTER stops/base lot size are
   // known) rather than before, because CalculateExpectedCost() needs a real lot size to convert
   // spread/commission/swap/slippage into a real currency figure - it can't run against nothing.
   // Computing the stats snapshot here (rather than reusing OnTimer's cached one) keeps this
   // function a pure read of current state; it's only ever called at an actual entry attempt, far
   // rarer than the tick loop, so this cost is fine.
   double afeRiskMultiplier = 1.0;
   // this signal's own direction vs the current VWAP trend read - feeds both AFE's VWAP alignment
   // bonus (Task 4) below AND g_posState.vwapAlignedAtEntry further down, so it's computed once
   // here, outside the AFE toggle, rather than being unreachable when InpUseAdaptiveFlipEngine is
   // off. Deliberately does NOT check g_posState: this is evaluated before any position exists for
   // this specific attempt, at the moment of a fresh entry/flip decision.
   bool vwapAlignedForThisEntry = (dir==AX_DIR_BUY && g_vwapTrend=="BULLISH") ||
                                   (dir==AX_DIR_SELL && g_vwapTrend=="BEARISH");
   if(InpUseAdaptiveFlipEngine)
     {
      SAxStatsSnapshot afeStats = g_stats.Compute(g_autopsy,g_risk.DayStartEquity()>0?g_risk.DayStartEquity():AccountInfoDouble(ACCOUNT_EQUITY));
      // Replace the account-wide outcome distribution only when this exact entry model
      // has enough completed, internally consistent campaigns in the active dataset.
      // Otherwise retain the AFE's existing cold-start signal-confidence path.
      int modelTrades=0,modelWins=0,modelLosses=0;
      double modelWinRate=0.0,modelAvgWin=0.0,modelAvgLoss=0.0;
      // Never let another model's history leak into this setup's probability or
      // reward:risk estimate. Until this model has enough clean campaigns, AFE
      // uses its explicit cold-start signal-confidence and configured-RR path.
      afeStats.totalTrades=0;
      afeStats.wins=0;
      afeStats.losses=0;
      afeStats.decisiveTrades=0;
      afeStats.winRate=0.0;
      afeStats.avgWin=0.0;
      afeStats.avgLoss=0.0;
      if(g_autopsy.GetEntryModelStats(tag,(int)AxDetectProvenance(),
                                      InpMinTradesForValidation,modelTrades,
                                      modelWins,modelLosses,modelWinRate,
                                      modelAvgWin,modelAvgLoss))
        {
         afeStats.totalTrades=modelTrades;
         afeStats.wins=modelWins;
         afeStats.losses=modelLosses;
         afeStats.decisiveTrades=modelWins+modelLosses;
         afeStats.winRate=modelWinRate;
         afeStats.avgWin=modelAvgWin;
         afeStats.avgLoss=modelAvgLoss;
        }
      // volatility reused from CRegimeEngine's own ATR (never duplicated here), converted to points
      // to match CalculateExpectedCost's point-based cost math. Session volume is a real MT5 API
      // field, often 0/unavailable on OTC forex-CFD symbols with no consolidated tape - the impact
      // term inside CalculateExpectedCost treats that honestly as "cannot compute", not zero cost.
      double afeVolatilityPts = (point>0) ? g_regime.CurrentAtr()/point : 0.0;
      double afeSessionVolumeLots = SymbolInfoDouble(_Symbol,SYMBOL_SESSION_VOLUME);
      string afeReason;
      g_afe.SetAdaptiveRiskFraction(sizingDecision.projectedRiskMoney,
                                    sizingDecision.equity);
      if(!g_afe.Evaluate(score,afeStats,g_consecutivePoorFills,
                          _Symbol,dir,lots,point,g_md.TickSize(),g_md.TickValue(),
                          afeVolatilityPts,InpMaxHoldSeconds,afeSessionVolumeLots,
                          InpUseVWAPAlignmentBonus,vwapAlignedForThisEntry,
                          afeRiskMultiplier,afeReason,entryExecutionStressCostMoney))
        {
         if(InpVerboseLogging) PrintFormat("AUTOPSY X: entry blocked by Adaptive Flip Engine (%s)",afeReason);
         return(false);
        }
     }

   // AFE only ever SCALES DOWN from the approved adaptive monetary lot size.
   // Its multiplier remains clamped to [0,1], so it cannot enlarge the approved volume.
   // NormalizeVolume() clamps UP to the broker's minimum rather than down to zero, so a scaled size
   // that falls below half a volume step must be treated as "AFE wants this skipped", not silently
   // promoted back up to the broker minimum - that would defeat DEFENSIVE/CAUTION sizing outright
   // on small accounts where the base lot size already sits near the minimum.
   double accountFlipRiskMultiplier=g_accountFlip.RiskMultiplier();
   double combinedRiskMultiplier=MathMin(afeRiskMultiplier,accountFlipRiskMultiplier);
   if(combinedRiskMultiplier<1.0)
     {
      double scaledLots = lots*combinedRiskMultiplier;
      // the real trigger for the up-clamp defeat is scaledLots < VolumeMin() - anything below that
      // floors to (or below) the broker minimum inside NormalizeVolume and gets forced back up to
      // volMin by its own clamp, regardless of how close it is to volMin. A base lot size that's
      // already at the broker minimum (the small-account case this fix targets) times any scaling
      // multiplier below 1.0 will always land under volMin, so it must be zeroed here, not normalized.
      double volMin = g_md.VolumeMin();
      lots = (scaledLots < volMin) ? 0.0 : g_md.NormalizeVolume(scaledLots);
     }

   // order-book impact-cost sizing (Patnaik & Thomas 2004): cap size to what the book can actually
   // absorb within budget, rather than trusting a spread-based tolerance to say anything about a
   // size-dependent cost. A no-op when the broker provides no real depth - EstimateExecution()
   // returns false and lots is left exactly as AFE/RiskEngine already decided it.
   double impactCostPct = 0.0;
   if(InpUseImpactCostSizing && InpUseHeatmap && lots>0)
     {
      double maxAffordableLots = 0.0;
      if(g_heatmap.EstimateExecution(dir,lots,InpMaxImpactCostPct,impactCostPct,maxAffordableLots))
        {
         if(maxAffordableLots<lots)
           {
            double volMin = g_md.VolumeMin();
            lots = (maxAffordableLots < volMin) ? 0.0 : g_md.NormalizeVolume(maxAffordableLots);
           }
        }
     }
   if(lots<=0)
     {
      if(InpVerboseLogging) Print("AUTOPSY X: computed lot size is zero - entry skipped");
      return(false);
     }

   // Scale only the already risk-approved volume. OrderCalcMargin is called for
   // the exact side and executable quote, so symbol-specific HMR is reflected even
   // when ACCOUNT_LEVERAGE remains unchanged. Never force the broker minimum upward.
   MqlTick guardedMarginTick;
   if(!SymbolInfoTick(_Symbol,guardedMarginTick) ||
      guardedMarginTick.bid<=0.0 || guardedMarginTick.ask<=0.0 ||
      guardedMarginTick.ask<guardedMarginTick.bid)
     {
      Print("FLIPDEMON MARGIN GUARD: fresh executable quote unavailable; entry blocked.");
      return(false);
     }
   ENUM_ORDER_TYPE guardedOrderType=(dir==AX_DIR_BUY)?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
   double guardedPrice=(dir==AX_DIR_BUY)?guardedMarginTick.ask:guardedMarginTick.bid;
   double marginScaledLots=0.0,guardedRequiredMargin=0.0;
   double additionalMarginBudget=0.0;
   string marginGuardReason="";
   if(!AxAdditionalMarginBudgetMoney(additionalMarginBudget,marginGuardReason) ||
      !g_marginGuard.FitVolumeToFreeMargin(_Symbol,guardedOrderType,guardedPrice,
                                           lots,additionalMarginBudget,
                                           marginScaledLots,guardedRequiredMargin,
                                           marginGuardReason))
     {
      PrintFormat("FLIPDEMON MARGIN GUARD BLOCK: requested=%.8f additionalBudget=%.2f reason=%s",
                  lots,additionalMarginBudget,marginGuardReason);
      return(false);
     }
   if(marginScaledLots<lots-1e-8 && InpVerboseLogging)
      PrintFormat("FLIPDEMON HMR SCALE: requested=%.8f approved=%.8f requiredMargin=%.2f freeMargin=%.2f additionalBudget=%.2f (%s)",
                  lots,marginScaledLots,guardedRequiredMargin,
                  AccountInfoDouble(ACCOUNT_MARGIN_FREE),additionalMarginBudget,
                  marginGuardReason);
   lots=marginScaledLots;

   string symbolOrderReason="";
   if(!AxBrokerSymbolOrderPreflight(dir,lots,symbolOrderReason))
     {
      PrintFormat("FLIPDEMON SYMBOL ORDER BLOCK: symbol=%s direction=%s lots=%.8f reason=%s",
                  _Symbol,dir==AX_DIR_BUY?"BUY":"SELL",lots,symbolOrderReason);
      return(false);
     }

   // Final broker-side margin preflight must use the actual post-risk, post-AFE,
   // post-impact lot size and a fresh executable-side quote. Account leverage alone
   // is not proof that this order is affordable; OrderCalcMargin is broker-specific.
   MqlTick marginTick;
   if(!SymbolInfoTick(_Symbol,marginTick) ||
      marginTick.bid<=0.0 || marginTick.ask<=0.0 || marginTick.ask<marginTick.bid)
     {
      PrintFormat("FLIPDEMON MARGIN ERROR: no valid fresh quote for '%s'; entry blocked.",_Symbol);
      return(false);
     }
   ENUM_ORDER_TYPE marginOrderType=(dir==AX_DIR_BUY) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   double marginPrice=(dir==AX_DIR_BUY) ? marginTick.ask : marginTick.bid;
   double requiredMargin=0.0;
   ResetLastError();
   bool marginCalculated=OrderCalcMargin(marginOrderType,_Symbol,lots,marginPrice,requiredMargin);
   int marginTerminalError=GetLastError();
   if(!marginCalculated || !MathIsValidNumber(requiredMargin) || requiredMargin<=0.0)
     {
      PrintFormat("FLIPDEMON MARGIN ERROR: OrderCalcMargin failed or returned invalid margin for %s lots=%.8f price=%.10g; entry blocked. error=%d",
                  _Symbol,lots,marginPrice,marginTerminalError);
      return(false);
     }
   double projectedUsage=0.0,projectedLevel=0.0;
   string marginReason="";
   if(!AxBrokerMarginPreflight(requiredMargin,projectedUsage,projectedLevel,marginReason))
     {
      PrintFormat("FLIPDEMON MARGIN BLOCK: symbol=%s lots=%.8f required=%.2f usageAfter=%.2f%% levelAfter=%.2f%% reason=%s",
                  _Symbol,lots,requiredMargin,projectedUsage,projectedLevel,marginReason);
      return(false);
     }
   if(InpVerboseLogging)
      PrintFormat("FLIPDEMON MARGIN OK: symbol=%s lots=%.8f required=%.2f usageAfter=%.2f%% levelAfter=%.2f%%",
                  _Symbol,lots,requiredMargin,projectedUsage,projectedLevel);

   // Final thesis-quality gate. It runs after the actual stops, final lot size and broker
   // margin have been calculated, but before any reservation or broker request is created.
   // Existing risk, account-wide monetary-risk and distributed reservation controls remain
   // authoritative and are deliberately retained after this additional eligibility check.
   // One identifier follows the setup through broker fill, recovery and autopsy.
   // Ambiguous sends remain ORDER_SUBMITTED until broker reconciliation resolves them.
   string entryReason = AxBuildEntryReason(score,dir)+" "+tag+" "+g_d1Institutional.Summary();
   string lifecycleSetupId = AxGenerateSetupId(_Symbol,dir);
   g_tradeLifecycle.Begin(lifecycleSetupId);
   bool lifecycleReady =
      g_tradeLifecycle.TransitionTo(AX_LIFECYCLE_THESIS_CREATED) &&
      g_tradeLifecycle.TransitionTo(AX_LIFECYCLE_VALIDATING) &&
      g_tradeLifecycle.TransitionTo(AX_LIFECYCLE_RISK_CHECK);
   if(!lifecycleReady)
     {
      PrintFormat("FLIPDEMON LIFECYCLE ERROR: could not initialize setup %s (%s).",
                  lifecycleSetupId,g_tradeLifecycle.LastError());
      return(false);
     }
   SAxTradeThesis executionThesis;
   executionThesis.setupId=lifecycleSetupId;
   executionThesis.symbol=_Symbol;
   executionThesis.direction=dir;
   executionThesis.timestamp=TimeCurrent();
   executionThesis.htfBias=AX_COMPOSITE_NEUTRAL; // not independently synthesized here
   executionThesis.executionBias=compositeDirection;
   executionThesis.marketRegime=score.regime;
   executionThesis.liquidityTargetPrice=0.0; // no verified target is supplied by this entry path
   executionThesis.liquidityCondition=g_structure.StateSummary();
   executionThesis.structureState=g_structure.StateSummary();
   executionThesis.entryModel=tag;
   executionThesis.vwapState=g_vwapTrend;
   executionThesis.vpMacdState=g_vpMacd.State();
   double thesisFlowImbalance=g_orderFlow.ImbalanceRatio();
   double thesisFlowVolume=g_orderFlow.WindowVolume();
   executionThesis.orderFlowState=(MathIsValidNumber(thesisFlowImbalance) &&
                                   MathIsValidNumber(thesisFlowVolume) && thesisFlowVolume>0.0)
                                  ? (thesisFlowImbalance>0.0 ? "BUY_DOMINANT" :
                                     thesisFlowImbalance<0.0 ? "SELL_DOMINANT" : "MIXED")
                                  : "DATA_UNAVAILABLE";
   executionThesis.momentumState="SCORE_CONFIRMED";
   executionThesis.signalScore=score;
   executionThesis.expectedEntry=marginPrice;
   executionThesis.stopLoss=slPrice;
   executionThesis.takeProfit=tpPrice;
   double thesisRiskDistance=MathAbs(marginPrice-slPrice);
   double thesisRewardDistance=(tpPrice>0.0) ? MathAbs(tpPrice-marginPrice) : 0.0;
   executionThesis.initialRR=(thesisRiskDistance>0.0 && thesisRewardDistance>0.0)
                             ? thesisRewardDistance/thesisRiskDistance : 0.0;
   executionThesis.spreadPts=g_md.CurrentSpreadPts();
   executionThesis.estimatedImpactCostPct=impactCostPct;
   // Recompute setup EV with the final broker-approved lots and the actual monetary
   // loss at this thesis stop. The AFE's earlier portfolio sizing estimate is not reused.
   double candidateStopPnl=0.0;
   ENUM_ORDER_TYPE candidateRiskOrder=(dir==AX_DIR_BUY)?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
   if(!OrderCalcProfit(candidateRiskOrder,_Symbol,lots,marginPrice,slPrice,candidateStopPnl) ||
      !MathIsValidNumber(candidateStopPnl) || candidateStopPnl>=0.0)
     {
      PrintFormat("FLIPDEMON EV BLOCK: cannot calculate final stop risk for %s lots=%.8f entry=%.10g stop=%.10g; entry blocked.",
                  _Symbol,lots,marginPrice,slPrice);
      return(false);
     }
   double finalExecutionStressCostMoney=EMPTY_VALUE;
   SAxExecutionStressEstimate finalExecutionStress;
   finalExecutionStress.rejectionReason="FINAL_VOLUME_UNAVAILABLE";
   ENUM_ORDER_TYPE finalStressOrderType=(dir==AX_DIR_BUY)?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
   if(g_executionStressEstimator.EstimateCandidate(
         _Symbol,finalStressOrderType,lots,executionStressMinimumSamples,
         InpExecutionStressMaxSampleAgeSeconds,g_spreadCost,finalExecutionStress))
      {
       finalExecutionStressCostMoney=finalExecutionStress.totalStressMoney;
       if(InpVerboseLogging)
          PrintFormat("FLIPDEMON FINAL EXECUTION STRESS: p95 entry/exit=%.2f/%.2f points, lots=%.5f, cost=%.2f %s.",
                      finalExecutionStress.entrySlippageP95Points,
                      finalExecutionStress.exitSlippageP95Points,lots,
                      finalExecutionStressCostMoney,finalExecutionStress.accountCurrency);
      }
   else if(InpVerboseLogging)
      PrintFormat("FLIPDEMON FINAL EXECUTION STRESS: empirical estimate unavailable; configured fallback remains active (%s).",
                  finalExecutionStress.rejectionReason);

   double candidateWinProbability=InpUseAdaptiveFlipEngine
                                  ? g_afe.WinProbability()
                                  : AxClampD(score.confidence/100.0,0.05,0.95);
   double candidateCostR=EMPTY_VALUE;
   executionThesis.expectedValueR=EMPTY_VALUE;
   if(!g_afe.CandidateExpectedValueR(_Symbol,dir,lots,point,
                                     g_md.TickSize(),g_md.TickValue(),
                                     afeVolatilityPts,InpMaxHoldSeconds,
                                     afeSessionVolumeLots,MathAbs(candidateStopPnl),
                                     executionThesis.initialRR,candidateWinProbability,
                                     executionThesis.expectedValueR,candidateCostR,
                                     finalExecutionStressCostMoney))
     {
      PrintFormat("FLIPDEMON EV BLOCK: candidate cost or risk inputs unavailable for %s; entry blocked.",
                  _Symbol);
      return(false);
     }
   // Final lot volume is recalculated by the hybrid engine using the
   // already-approved monetary survival capacity, the independent opportunity
   // allocator, calibrated win probability, and measured execution costs.
   double directionalOpportunityScore=(dir==AX_DIR_BUY)?score.buyScore:score.sellScore;
   // OpportunityRiskAllocator has already converted the live evidence into
   // opportunityRiskBudgetMoney. Pass that final allowance through unchanged.
   // HybridLotSizeIntelligence validates evidence and expectancy, then sizes
   // against this exact budget without applying a second score/confidence haircut.
   double hybridSurvivalBudget=opportunityRiskBudgetMoney;
   double oneLotStopPnl=0.0;
   ENUM_ORDER_TYPE hybridOrderType=(dir==AX_DIR_BUY)?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
   if(!MathIsValidNumber(hybridSurvivalBudget) || hybridSurvivalBudget<=0.0 ||
      !OrderCalcProfit(hybridOrderType,_Symbol,1.0,intendedPrice,slPrice,oneLotStopPnl) ||
      !MathIsValidNumber(oneLotStopPnl) || oneLotStopPnl>=0.0 ||
      !MathIsValidNumber(finalExecutionStressCostMoney) ||
      finalExecutionStressCostMoney<0.0 || lots<=0.0)
     {
      Print("FLIPDEMON HYBRID LOT BLOCK: monetary stop-risk or execution-cost inputs unavailable.");
      return(false);
     }

   double oneLotStopRiskMoney=MathAbs(oneLotStopPnl);
   if(!MathIsValidNumber(candidateWinProbability) ||
      candidateWinProbability<=0.0 || candidateWinProbability>=1.0)
     {
      Print("FLIPDEMON HYBRID LOT BLOCK: calibrated win probability is invalid.");
      return(false);
     }
   double grossRewardRisk=(executionThesis.expectedValueR+
                           (1.0-candidateWinProbability)+candidateCostR)/
                          candidateWinProbability;
   double executionStressPerLot=finalExecutionStressCostMoney/lots;
   double grossRewardPerLotMoney=oneLotStopRiskMoney*grossRewardRisk;
   double allInCostPerLotMoney=MathMax(0.0,
      candidateCostR*oneLotStopRiskMoney-executionStressPerLot);
   if(!MathIsValidNumber(grossRewardRisk) || grossRewardRisk<=0.0 ||
      !MathIsValidNumber(grossRewardPerLotMoney) || grossRewardPerLotMoney<=0.0 ||
      !MathIsValidNumber(allInCostPerLotMoney) ||
      !MathIsValidNumber(executionStressPerLot))
     {
      Print("FLIPDEMON HYBRID LOT BLOCK: expectancy could not be converted to per-lot reward and costs.");
      return(false);
     }

   SAxHybridLotRequest hybridRequest;
   hybridRequest.symbol=_Symbol;
   hybridRequest.direction=dir;
   hybridRequest.entryPrice=intendedPrice;
   hybridRequest.stopPrice=slPrice;
   hybridRequest.survivalRiskBudgetMoney=hybridSurvivalBudget;
   hybridRequest.opportunityScore=directionalOpportunityScore;
   hybridRequest.confidenceScore=score.confidence;
   hybridRequest.minimumOpportunityScore=score.minimumScoreToAct;
   hybridRequest.minimumConfidenceScore=InpMinConfidenceToEnter;
   hybridRequest.grossRewardPerLotMoney=grossRewardPerLotMoney;
   hybridRequest.allInCostPerLotMoney=allInCostPerLotMoney;
   hybridRequest.executionStressCostPerLotMoney=executionStressPerLot;
   hybridRequest.minimumNetRewardRisk=1.5;

   SAxHybridLotDecision hybridDecision;
   if(!g_hybridLotSizer.Calculate(hybridRequest,hybridDecision))
     {
      PrintFormat("FLIPDEMON HYBRID LOT BLOCK: %s",
                  hybridDecision.rejectionReason);
      return(false);
     }

   double provisionalLots=lots;
   double hybridLots=hybridDecision.normalizedLots;
   double hybridStressCostMoney=finalExecutionStressCostMoney*
                                (hybridLots/provisionalLots);
   SAxExecutionStressEstimate hybridStress;
   hybridStress.rejectionReason="PROPORTIONAL_FALLBACK_FROM_VALIDATED_STRESS";
   if(g_executionStressEstimator.EstimateCandidate(
         _Symbol,entryStressOrderType,hybridLots,executionStressMinimumSamples,
         InpExecutionStressMaxSampleAgeSeconds,g_spreadCost,hybridStress))
     {
      finalExecutionStress=hybridStress;
      hybridStressCostMoney=hybridStress.totalStressMoney;
     }

   double hybridStopPnl=0.0;
   if(!OrderCalcProfit(hybridOrderType,_Symbol,hybridLots,intendedPrice,slPrice,hybridStopPnl) ||
      !MathIsValidNumber(hybridStopPnl) || hybridStopPnl>=0.0)
     {
      Print("FLIPDEMON HYBRID LOT BLOCK: final normalized stop risk could not be recalculated.");
      return(false);
     }

   double hybridExpectedValueR=EMPTY_VALUE;
   double hybridCostR=EMPTY_VALUE;
   if(!g_afe.CandidateExpectedValueR(_Symbol,dir,hybridLots,point,
                                     g_md.TickSize(),g_md.TickValue(),
                                     afeVolatilityPts,InpMaxHoldSeconds,
                                     afeSessionVolumeLots,MathAbs(hybridStopPnl),
                                     executionThesis.initialRR,candidateWinProbability,
                                     hybridExpectedValueR,hybridCostR,
                                     hybridStressCostMoney))
     {
      Print("FLIPDEMON HYBRID LOT BLOCK: final-volume expectancy/cost recalculation failed.");
      return(false);
     }
   // Reconcile the final, volume-specific execution-stress estimate against
   // the same monetary allowance used to size the trade. Slippage can be
   // nonlinear with volume, so the preliminary per-lot estimate is not enough.
   double finalTradingCostMoney=allInCostPerLotMoney*hybridLots;
   double finalAllInRiskMoney=MathAbs(hybridStopPnl)+
                              finalTradingCostMoney+
                              hybridStressCostMoney;
   double finalNetRewardPerLot=grossRewardPerLotMoney-
                               allInCostPerLotMoney-
                               (hybridStressCostMoney/hybridLots);
   double finalNetRewardMoney=finalNetRewardPerLot*hybridLots;
   double finalNetRewardRisk=(finalAllInRiskMoney>0.0)
      ?finalNetRewardMoney/finalAllInRiskMoney:0.0;
   if(!MathIsValidNumber(hybridStressCostMoney) || hybridStressCostMoney<0.0 ||
      !MathIsValidNumber(finalTradingCostMoney) || finalTradingCostMoney<0.0 ||
      !MathIsValidNumber(finalAllInRiskMoney) ||
      finalAllInRiskMoney>opportunityRiskBudgetMoney+0.01)
     {
      PrintFormat("FLIPDEMON HYBRID LOT BLOCK: final all-in risk %.2f exceeds approved allowance %.2f (stop %.2f, trading cost %.2f, execution stress %.2f).",
                  finalAllInRiskMoney,opportunityRiskBudgetMoney,
                  MathAbs(hybridStopPnl),finalTradingCostMoney,hybridStressCostMoney);
      return(false);
     }
   if(!MathIsValidNumber(finalNetRewardPerLot) || finalNetRewardPerLot<=0.0 ||
      !MathIsValidNumber(finalNetRewardRisk) || finalNetRewardRisk<1.5)
     {
      PrintFormat("FLIPDEMON HYBRID LOT BLOCK: final all-in net R:R %.3f is below 1.5.",
                  finalNetRewardRisk);
      return(false);
     }

   lots=hybridLots;
   candidateStopPnl=hybridStopPnl;
   finalExecutionStressCostMoney=hybridStressCostMoney;
   candidateCostR=hybridCostR;
   executionThesis.expectedValueR=hybridExpectedValueR;
   sizingDecision.equity=hybridDecision.equity;
   sizingDecision.riskBudgetMoney=hybridDecision.survivalRiskBudgetMoney;
   sizingDecision.oneLotStopLossMoney=hybridDecision.oneLotStopLossMoney;
   sizingDecision.rawLots=hybridDecision.rawLots;
   sizingDecision.normalizedLots=hybridLots;
   sizingDecision.projectedRiskMoney=finalAllInRiskMoney;
   sizingDecision.projectedRiskPercent=(hybridDecision.equity>0.0)
      ?100.0*hybridDecision.projectedStopRiskMoney/hybridDecision.equity:0.0;
   sizingDecision.rejectionReason="HYBRID_OPPORTUNITY_SIZING_APPROVED";

   if(InpVerboseLogging)
      PrintFormat("FLIPDEMON HYBRID LOT APPROVED: score=%.2f confidence=%.2f allocation=%.4f survivalBudget=%.2f lots=%.8f stopRisk=%.2f netRewardRisk=%.3f stress=%.2f.",
                  directionalOpportunityScore,score.confidence,
                  hybridDecision.opportunityAllocationFactor,
                  hybridDecision.survivalRiskBudgetMoney,lots,
                  finalAllInRiskMoney,
                  finalNetRewardRisk,
                  hybridDecision.projectedExecutionStressMoney);

   if(InpVerboseLogging)
      PrintFormat("FLIPDEMON SETUP EV: model=%s p=%.3f RR=%.3f finalLots=%.8f stopRisk=%.2f cost=%.3fR EV=%.3fR",
                  tag,candidateWinProbability,executionThesis.initialRR,lots,
                  MathAbs(candidateStopPnl),candidateCostR,executionThesis.expectedValueR);
   executionThesis.newsState=g_newsDefense.State();
   executionThesis.session="NOT_CAPTURED";
   executionThesis.volatilityState=AxRegimeToString(score.regime);
   executionThesis.riskPercent=sizingDecision.projectedRiskPercent;
   executionThesis.riskMultiplier=afeRiskMultiplier;
   executionThesis.flipSeq=0;
   executionThesis.eligibilityStatus="";
   executionThesis.entryReason=entryReason;
   executionThesis.invalidationReason="";
   string eligibilityReason="";
   ENUM_AX_ELIGIBILITY eligibility=g_executionEligibility.Check(
      executionThesis,compositeDirection,g_risk,g_md.CurrentSpreadPts(),eligibilityReason);
   if(eligibility!=AX_ELIGIBLE_LONG && eligibility!=AX_ELIGIBLE_SHORT)
     {
      if(!g_tradeLifecycle.TransitionTo(AX_LIFECYCLE_CANCELLED))
         PrintFormat("FLIPDEMON LIFECYCLE WARNING: rejected setup could not enter CANCELLED (%s).",
                     g_tradeLifecycle.LastError());
      if(InpVerboseLogging)
         PrintFormat("FLIPDEMON EXECUTION ELIGIBILITY: %s blocked %s (%s)",
                     AxDirToString(dir),AxEligibilityToString(eligibility),eligibilityReason);
      return(false);
     }
   if(!g_tradeLifecycle.TransitionTo(AX_LIFECYCLE_ORDER_READY))
     {
      PrintFormat("FLIPDEMON LIFECYCLE ERROR: setup %s could not reach ORDER_READY (%s).",
                  lifecycleSetupId,g_tradeLifecycle.LastError());
      return(false);
     }
   if(InpVerboseLogging)
      PrintFormat("FLIPDEMON EXECUTION ELIGIBILITY: %s approved (R:R=%.2f, margin=%.2f, reason=%s)",
                  AxDirToString(dir),executionThesis.initialRR,requiredMargin,eligibilityReason);

   // live spread can widen well past anything a demo feed shows - scale the allowed deviation to
   // it (floored at the configured minimum) so normal spread widening doesn't spuriously reject
   // an otherwise-fine fill, while still capping how far price can move against us
   int deviationPts = (int)MathMax(InpDeviationPoints,MathRound(g_md.CurrentSpreadPts()*InpDeviationSpreadMultiplier));
   g_exec.SetDeviationPoints(deviationPts);

   ulong newTicket; double fillPrice; double actualLots; string execErr; int fillLatencyMs;
   bool entryOutcomeUncertain=false;
   // Hold the shared terminal-local account mutex from the final scan through the
   // broker request and post-fill reconciliation. This closes the race where two
   // charts both approve against the same uncommitted remaining budget.
   if(!g_accountRiskCoordinator.TryAcquire())
     {
      if(InpVerboseLogging) Print("FLIPDEMON: account risk mutex busy; this entry attempt is rejected.");
      return(false);
     }

   // Refresh known monetary survival capacity under the terminal-local mutex.
   // The account-risk calculator independently rescans broker exposure and
   // deducts authenticated distributed reservations exactly once.
   double finalGrossSurvivalCapacityMoney=0.0;
   double finalRemainingNewRiskMoney=0.0;
   double finalReservedSurvivalRiskMoney=0.0;
   string finalSurvivalCapacityReason="";
   if(!g_adaptiveSurvivalCapacity.CalculateKnownRemainingRiskMoney(
         g_risk,g_afe,g_accountRisk,g_distributedRiskCoordinator,
         requireDistributedReservations,survivalSnapshotMaximumAge,
         finalGrossSurvivalCapacityMoney,finalRemainingNewRiskMoney,
         finalReservedSurvivalRiskMoney,finalSurvivalCapacityReason,
          (InpExecutionMode==AX_EXEC_LIVE),InpPortfolioCorrelationTimeframe,InpPortfolioCorrelationLookback,InpPortfolioCorrelationMinimumSamples))
     {
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      PrintFormat("FLIPDEMON FINAL MONETARY GATE BLOCK: survival snapshot unavailable (%s).",
                  finalSurvivalCapacityReason);
      return(false);
     }
   SAxAccountRiskDecision accountRiskDecision;
   string accountRiskReason;
   if(!g_accountRisk.EvaluateMonetaryWithReservations(
         _Symbol,dir,lots,slPrice,deviationPts,
         finalGrossSurvivalCapacityMoney,finalReservedSurvivalRiskMoney,
         accountRiskDecision,accountRiskReason))
     {
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      if(InpVerboseLogging)
         PrintFormat("FLIPDEMON: final monetary account-risk gate blocked entry (%s)",
                     accountRiskReason);
      return(false);
     }

   // Persist the exact approved order intent before any broker submission.
   // The broker comment carries its opaque token so a restart can bind an accepted
   // order even if the terminal dies before the result ticket is persisted.
   if(!g_multiSymbolCampaignIntentReady ||
      !g_multiSymbolCampaignIntentRegistry.IsReady() ||
      lifecycleSetupId=="")
     {
      g_campaignIntentRecoveryBlocked=true;
      Print("FLIPDEMON CAMPAIGN INTENT: order blocked; durable symbol intent journal or setup identity is unavailable.");
      return(false);
     }
   SAxCampaignIntent preparedCampaignIntent;
   preparedCampaignIntent.intentId=lifecycleSetupId;
   preparedCampaignIntent.campaignId=lifecycleSetupId;
   preparedCampaignIntent.signalKey=lifecycleSetupId;
   preparedCampaignIntent.symbol=_Symbol;
   preparedCampaignIntent.direction=(dir==AX_DIR_BUY)?"BUY":"SELL";
   preparedCampaignIntent.requestedVolume=lots;
   preparedCampaignIntent.intendedStop=slPrice;
   preparedCampaignIntent.riskBudgetMoney=accountRiskDecision.proposedRiskMoney;
   preparedCampaignIntent.createdAt=TimeCurrent();
   preparedCampaignIntent.orderTicket=0;
   preparedCampaignIntent.reservationId="";
   preparedCampaignIntent.status="PREPARED";
   preparedCampaignIntent.intentKind="FRESH_ENTRY";
   preparedCampaignIntent.parentCampaignId="";
   preparedCampaignIntent.parentPositionIdentifier=0;
   if(!g_multiSymbolCampaignIntentRegistry.CreateIntent(preparedCampaignIntent))
     {
      g_multiSymbolCampaignIntentReady=false;
      g_campaignIntentRecoveryBlocked=true;
      PrintFormat("FLIPDEMON CAMPAIGN INTENT: order blocked; PREPARE record was not persisted (%s).",
                  g_multiSymbolCampaignIntentRegistry.FailureReason());
      return(false);
     }
   string brokerIntentComment=AxBuildPortfolioIntentComment(_Symbol,lifecycleSetupId,false);
   if(brokerIntentComment=="")
     {
      if(!g_multiSymbolCampaignIntentRegistry.RejectIntent(_Symbol,lifecycleSetupId))
        {
         g_campaignIntentRecoveryBlocked=true;
         g_recoveryReady=false;
        }
      Print("FLIPDEMON CAMPAIGN INTENT: order blocked; broker attribution token could not be built.");
      return(false);
     }

   string distributedReservationId="";
   string distributedInstanceId=g_distributedRiskCoordinator.InstanceId();
   bool distributedReservationActive=false;
   if(InpExecutionMode==AX_EXEC_LIVE)
     {
      SAxAccountRiskSnapshot reservationSnapshot;
      string reservationError;
      if(!g_accountRisk.Scan(reservationSnapshot) || !reservationSnapshot.exposureKnown ||
         !AxStampAdaptiveSurvivalBudget(reservationSnapshot,reservationError) ||
         !g_distributedRiskCoordinator.Reserve(accountRiskDecision,reservationSnapshot,
                                                _Symbol,lifecycleSetupId,distributedInstanceId,
                                                distributedReservationId,
                                                reservationError))
        {
         if(!g_multiSymbolCampaignIntentRegistry.RejectIntent(_Symbol,lifecycleSetupId))
           {
            g_campaignIntentRecoveryBlocked=true;
            g_recoveryReady=false;
           }
         g_accountRiskIntegrityLock=true;
         if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
         PrintFormat("FLIPDEMON DISTRIBUTED RISK: order blocked; central reservation was not confirmed (%s).",
                     reservationError);
         return(false);
        }
      distributedReservationActive=true;
      if(!g_multiSymbolCampaignIntentRegistry.AttachReservation(
            _Symbol,lifecycleSetupId,distributedReservationId))
        {
         g_accountRiskIntegrityLock=true;
         g_distributedRecoveryPending=true;
         if(!g_multiSymbolCampaignIntentRegistry.RejectIntent(_Symbol,lifecycleSetupId))
           {
            g_campaignIntentRecoveryBlocked=true;
            g_recoveryReady=false;
           }
         if(!EventSetMillisecondTimer(100))
            Print("FLIPDEMON RECOVERY ERROR: timer could not be armed; account risk remains locked.");
         PrintFormat("FLIPDEMON DISTRIBUTED RISK: entry blocked; reservation could not be linked to durable intent (%s). No broker request was sent.",
                     g_multiSymbolCampaignIntentRegistry.FailureReason());
         if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
         return(false);
        }
      if(!g_distributedRiskCoordinator.AttachIntentIdentity(lifecycleSetupId,reservationError))
        {
         g_accountRiskIntegrityLock=true;
         g_distributedRecoveryPending=true;
         if(!EventSetMillisecondTimer(100))
            Print("FLIPDEMON RECOVERY ERROR: timer could not be armed; account risk remains locked.");
         PrintFormat("FLIPDEMON DISTRIBUTED RISK: entry blocked; reservation intent identity was not persisted (%s).",
                     reservationError);
         return(false);
        }
      // Arm the durable uncertainty marker BEFORE submitting to the broker. A crash
      // between send and confirmation must not let restart recovery release risk.
      if(!g_distributedRiskCoordinator.MarkExecutionUncertain(reservationError))
        {
         g_accountRiskIntegrityLock=true;
         g_distributedRecoveryPending=true;
         if(!EventSetMillisecondTimer(100))
           {
            g_accountRiskIntegrityLock=true;
            Print("FLIPDEMON RECOVERY ERROR: timer could not be armed; account risk remains locked.");
           }
         if(!g_multiSymbolCampaignIntentRegistry.RejectIntent(_Symbol,lifecycleSetupId))
           {
            g_campaignIntentRecoveryBlocked=true;
            g_recoveryReady=false;
           }
         PrintFormat("FLIPDEMON DISTRIBUTED RISK: entry blocked; execution journal could not be armed (%s).",reservationError);
         if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
         return(false);
        }
     }

   // IQ200 records the fully approved candidate and the current execution route.
   // These events are analysis-only and are not consulted by any trading gate.
   if(g_iq200TelemetryReady)
     {
      SAxIQ200Event decisionEvent;
      g_iq200Telemetry.NewEvent(decisionEvent,AX_IQ200_DECISION,_Symbol,InpMagicNumber);
      decisionEvent.decisionId=lifecycleSetupId;
      decisionEvent.intentId=lifecycleSetupId;
      decisionEvent.direction=(dir==AX_DIR_BUY)?1:-1;
      decisionEvent.requestedVolume=lots;
      decisionEvent.requestedPrice=marginPrice;
      decisionEvent.bid=marginTick.bid;
      decisionEvent.ask=marginTick.ask;
      decisionEvent.pointSize=SymbolInfoDouble(_Symbol,SYMBOL_POINT);
      decisionEvent.tickSize=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE);
      decisionEvent.atrPoints=(decisionEvent.pointSize>0.0 && g_regime.CurrentAtr()>0.0)
                              ?g_regime.CurrentAtr()/decisionEvent.pointSize:0.0;
      decisionEvent.reasonCode=(int)0;
      if(!g_iq200Telemetry.Enqueue(decisionEvent))
         Print("FLIPDEMON IQ200 WARNING: decision event was not accepted by telemetry queue.");

      SAxIQ200Event routeEvent;
      g_iq200Telemetry.NewEvent(routeEvent,AX_IQ200_ROUTE_PLAN,_Symbol,InpMagicNumber);
      routeEvent.decisionId=lifecycleSetupId;
      routeEvent.intentId=lifecycleSetupId;
      routeEvent.direction=(dir==AX_DIR_BUY)?1:-1;
      routeEvent.orderType=(int)((dir==AX_DIR_BUY)?ORDER_TYPE_BUY:ORDER_TYPE_SELL);
      routeEvent.requestedVolume=lots;
      routeEvent.requestedPrice=marginPrice;
      routeEvent.bid=marginTick.bid;
      routeEvent.ask=marginTick.ask;
      routeEvent.reasonCode=(int)0;
      if(!g_iq200Telemetry.Enqueue(routeEvent))
         Print("FLIPDEMON IQ200 WARNING: route event was not accepted by telemetry queue.");
     }
   ulong orderCallStartUs=GetMicrosecondCount();
   if(!g_exec.OpenMarket(_Symbol,dir,lots,slPrice,tpPrice,brokerIntentComment,newTicket,fillPrice,execErr,fillLatencyMs,actualLots,entryOutcomeUncertain,g_iq200Telemetry,lifecycleSetupId))
     {
      g_executionLatency.RecordOrderCall(GetMicrosecondCount()-orderCallStartUs);
      if(!entryOutcomeUncertain && g_tradeLifecycle.State()==AX_LIFECYCLE_ORDER_SUBMITTED)
        {
         if(!g_tradeLifecycle.TransitionTo(AX_LIFECYCLE_FAILED))
            PrintFormat("FLIPDEMON LIFECYCLE ERROR: failed order could not enter FAILED (%s).",
                        g_tradeLifecycle.LastError());
        }
      g_consecutiveExecFailures++;
      g_risk.RegisterExecutionFailure(); // feeds CRiskEngine's own MaxExecutionFailures circuit breaker
                                          // (spec section 18) - a distinct counter/threshold from
                                          // g_consecutiveExecFailures above, which existed before this
                                          // phase for its own purposes; both now track every failure
      if(entryOutcomeUncertain)
        {
         // Preserve PREPARED intent. A timeout or accepted-but-not-visible request
         // is not a rejection; timer/startup history reconciliation owns resolution.
         g_campaignIntentRecoveryBlocked=true;
        }
      else if(!g_multiSymbolCampaignIntentRegistry.RejectIntent(_Symbol,lifecycleSetupId))
        {
         g_campaignIntentRecoveryBlocked=true;
         g_recoveryReady=false;
         Print("FLIPDEMON CAMPAIGN INTENT ERROR: definitive failed order could not be durably rejected; new entries remain locked.");
        }

      if(distributedReservationActive && entryOutcomeUncertain)
        {
         // Timeout, connection loss, or accepted-but-not-visible state is not a
         // rejection. Keep the server reservation and durable journal active.
         g_accountRiskIntegrityLock=true;
         g_distributedRecoveryPending=true;
         if(!EventSetMillisecondTimer(100))
            {
             g_accountRiskIntegrityLock=true;
             Print("FLIPDEMON RECOVERY ERROR: timer could not be armed; account risk remains locked.");
            }
         PrintFormat("FLIPDEMON DISTRIBUTED RISK: execution outcome is ambiguous; reservation retained and all new entries locked (%s).",
                     execErr);
        }
      else if(distributedReservationActive)
        {
         // The immediate definitive-rejection path below owns this outcome.
         // Clear any callback flag captured during the synchronous OrderSend.
         g_distributedRejectedCallbackPending=false;
         // Persist the definitive broker rejection before release. If the release
         // response is lost, restart recovery can safely retry it.
         SAxAccountRiskSnapshot failedOrderSnapshot;
         string releaseError;
         if(!g_distributedRiskCoordinator.MarkExecutionRejected(releaseError) ||
            !g_accountRisk.Scan(failedOrderSnapshot) || !failedOrderSnapshot.exposureKnown ||
            !AxStampAdaptiveSurvivalBudget(failedOrderSnapshot,releaseError) ||
            !g_distributedRiskCoordinator.Release(distributedReservationId,distributedInstanceId,
                                                   failedOrderSnapshot,releaseError))
           {
            g_accountRiskIntegrityLock=true;
            g_distributedRecoveryPending=true;
            if(!EventSetMillisecondTimer(100))
            {
             g_accountRiskIntegrityLock=true;
             Print("FLIPDEMON RECOVERY ERROR: timer could not be armed; account risk remains locked.");
            }
            PrintFormat("FLIPDEMON DISTRIBUTED RISK: rejected-order reservation could not be safely released; recovery lock retained (%s).",
                        releaseError);
           }
         else
           {
            distributedReservationActive=false;
            double failedOrderCapacityMoney=0.0;
            string failedOrderCapacityReason="";
            if(!AxAdaptiveSurvivalBudgetWithinCapacity(failedOrderCapacityMoney,
                                                       failedOrderCapacityReason))
              {
               g_accountRiskIntegrityLock=true;
               PrintFormat("FLIPDEMON FAILED-ORDER RECONCILIATION: adaptive monetary capacity check failed (%s).",
                           failedOrderCapacityReason);
              }
           }
        }
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      if(InpVerboseLogging) PrintFormat("AUTOPSY X: entry failed (%s)",execErr);
      return(false);
     }
   g_executionLatency.RecordOrderCall(GetMicrosecondCount()-orderCallStartUs);
   int intentBoundAfterFill=0,intentRejectedAfterFill=0,intentAmbiguousAfterFill=0;
   bool intentReconciledAfterFill=g_multiSymbolCampaignIntentRegistry.ReconcilePreparedOrders(
                                    0,intentBoundAfterFill,intentRejectedAfterFill,
                                    intentAmbiguousAfterFill);
   SAxCampaignIntent confirmedCampaignIntent;
   double intentVolumeStep=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   double intentTickSize=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE);
   if(intentVolumeStep<=0.0) intentVolumeStep=0.00000001;
   if(intentTickSize<=0.0) intentTickSize=SymbolInfoDouble(_Symbol,SYMBOL_POINT);
   bool exactIntentBound=(g_multiSymbolCampaignIntentRegistry.FindByIntentId(
                             _Symbol,lifecycleSetupId,confirmedCampaignIntent) &&
                          confirmedCampaignIntent.status=="BOUND" &&
                          confirmedCampaignIntent.orderTicket>0 &&
                          confirmedCampaignIntent.campaignId==lifecycleSetupId &&
                          confirmedCampaignIntent.symbol==_Symbol &&
                          confirmedCampaignIntent.reservationId==
                             (distributedReservationActive?distributedReservationId:"") &&
                          confirmedCampaignIntent.direction==((dir==AX_DIR_BUY)?"BUY":"SELL") &&
                          MathAbs(confirmedCampaignIntent.requestedVolume-lots)<=
                             MathMax(intentVolumeStep*0.51,0.00000001) &&
                          intentTickSize>0.0 &&
                          MathAbs(confirmedCampaignIntent.intendedStop-slPrice)<=
                             MathMax(intentTickSize*0.51,0.00000001));
   bool unresolvedCampaignIntent=g_multiSymbolCampaignIntentRegistry.HasUnresolvedIntent();
   bool intentBoundConfirmed=(intentReconciledAfterFill && exactIntentBound &&
                              !unresolvedCampaignIntent);
   g_campaignIntentRecoveryBlocked=!intentBoundConfirmed;
   if(g_campaignIntentRecoveryBlocked)
     {
      // Keep the campaign-intent latch separate from the broader restart latch.
      // Timer history replay may resolve this binding without requiring a restart.
      PrintFormat("FLIPDEMON CAMPAIGN INTENT ERROR: broker fill is confirmed but order-to-intent binding is unresolved. bound=%d rejected=%d ambiguous=%d unresolved=%d. Position management continues; new entries blocked.",
                  intentBoundAfterFill,intentRejectedAfterFill,
                  intentAmbiguousAfterFill,
                  g_multiSymbolCampaignIntentRegistry.PreparedIntentCount());
     }
   g_consecutiveExecFailures = 0;
   g_risk.RegisterExecutionSuccess();
   // OpenMarket returns true only after broker-position confirmation, never on request acceptance.
   if(!g_tradeLifecycle.TransitionTo(AX_LIFECYCLE_ORDER_FILLED) ||
      !g_tradeLifecycle.TransitionTo(AX_LIFECYCLE_POSITION_ACTIVE))
     {
      g_recoveryReady=false;
      PrintFormat("FLIPDEMON LIFECYCLE ERROR: confirmed fill exists for %s but lifecycle transition failed (%s); position remains managed and new entries are blocked.",
                  lifecycleSetupId,g_tradeLifecycle.LastError());
     }

   // Use the confirmed filled volume, not the requested volume. A legitimate partial
   // fill is a real position and must be managed at its actual exposure.
   lots = actualLots;
   AxInitPositionState(newTicket,dir,lots,fillPrice,slPrice,tpPrice,score,entryReason,flipSeq,intendedPrice);
   // The broker has already confirmed this fill. Persist its real ticket and a unique setup ID
   // immediately; if persistence fails, keep managing the open position but block every new entry.
   string recoverySetupId = lifecycleSetupId;
   string recoveryCampaignId = lifecycleSetupId;
   g_posState.setupId = recoverySetupId;
   g_posState.campaignId = recoveryCampaignId;
   g_posState.entryModel = executionThesis.entryModel;
   // Snapshot the actual engine states at fill time. Missing readings remain explicit.
   g_posState.vwapStateAtEntry = g_vwapTrend;
   g_posState.vpMacdStateAtEntry = g_vpMacd.State();
   double entryFlowImbalance = g_orderFlow.ImbalanceRatio();
   double entrySessionCvd = g_orderFlow.SessionCvd();
   double entryFlowVolume = g_orderFlow.WindowVolume();
   string entryFlowDirection="DATA_UNAVAILABLE";
   if(MathIsValidNumber(entryFlowImbalance) && MathIsValidNumber(entrySessionCvd) &&
      MathIsValidNumber(entryFlowVolume) && entryFlowVolume>0.0)
     {
      if(entryFlowImbalance>0.0 && entrySessionCvd>0.0)
         entryFlowDirection="BUY_DOMINANT";
      else if(entryFlowImbalance<0.0 && entrySessionCvd<0.0)
         entryFlowDirection="SELL_DOMINANT";
      else
         entryFlowDirection="MIXED";
      // Freeze feature values at confirmed fill time. This extends the existing
      // journal field without changing its CSV schema or any production score.
      g_posState.orderFlowStateAtEntry=StringFormat(
         "%s;IMBALANCE=%.4f;PERSISTENCE=%.2f;ABSORPTION=%.2f;BULL_ABS=%d;BEAR_ABS=%d;COVERAGE=%.2f;VOLUME_SOURCE=%s",
         entryFlowDirection,entryFlowImbalance,g_orderFlow.FlowPersistence(),
         g_orderFlow.AbsorptionStrength(),(int)g_orderFlow.BullishAbsorption(),
         (int)g_orderFlow.BearishAbsorption(),g_orderFlow.DirectionalCoveragePct(),
         g_orderFlow.VolumeEvidenceLabel());
     }
   else
      g_posState.orderFlowStateAtEntry="DATA_UNAVAILABLE";
   g_posState.structureStateAtEntry = g_structure.StateSummary();
   bool entryLiquidityReady = (dir==AX_DIR_BUY)
                              ? g_liq.BullishAttackReady(g_mom.DisplacementPts())
                              : g_liq.BearishAttackReady(g_mom.DisplacementPts());
   g_posState.liquidityStateAtEntry = entryLiquidityReady ? "ATTACK_READY" : "NOT_READY_OR_CONSUMED";
   g_posState.newsStateAtEntry = g_newsDefense.State();
   g_posState.sessionAtEntry = "NOT_CAPTURED";
   // Resolve the real opening deal from broker history using the stable position identifier.
   // Do not guess from request/result tickets, which are not guaranteed to be deal tickets.
   g_posState.setupId = recoverySetupId;
   g_posState.entryReason = entryReason;
   g_posState.lastAccountedDealTicket = 0;
   if(g_positionIdentifier>0 && HistorySelectByPosition(g_positionIdentifier))
     {
      int entryDeals=HistoryDealsTotal();
      for(int dealIndex=0;dealIndex<entryDeals;dealIndex++)
        {
         ulong entryDeal=HistoryDealGetTicket(dealIndex);
         if(entryDeal==0) continue;
         if((ulong)HistoryDealGetInteger(entryDeal,DEAL_POSITION_ID)!=g_positionIdentifier) continue;
         if(HistoryDealGetInteger(entryDeal,DEAL_ENTRY)!=DEAL_ENTRY_IN) continue;
         if(HistoryDealGetString(entryDeal,DEAL_SYMBOL)!=_Symbol) continue;
         if((ulong)HistoryDealGetInteger(entryDeal,DEAL_MAGIC)!=InpMagicNumber) continue;
         g_posState.entryDealId=entryDeal;
         break; // history is chronological; retain the first actual opening deal
        }
     }
   bool recoverySaved = g_recoveryInitialized &&
                        g_restartRecovery.RecordOpenSetup(newTicket,g_positionIdentifier,recoverySetupId,recoveryCampaignId,_Symbol,dir,TimeCurrent(),
                          g_posState.vwapPullbackBullBonus,g_posState.vwapPullbackBearBonus,
                          g_posState.overnightBiasBullBonus,g_posState.overnightBiasBearBonus,
                          g_posState.twinContinuationBullBonus,g_posState.twinContinuationBearBonus,
                          g_posState.entryModel);
   if(!recoverySaved || !g_restartRecovery.IsPersisting())
     {
      g_recoveryReady = false;
      PrintFormat("FLIPDEMON RECOVERY ERROR: live position ticket %I64u is open but its setup registry could not be verified; managing existing position and blocking new entries.",newTicket);
     }
   if(!AxSaveVirtualExitState(newTicket,true))
      Print("FLIPDEMON VIRTUAL EXIT: filled position remains under broker protection; new entries are locked.");

   // AFE's readings at the moment of this entry, carried through to the closed-trade autopsy record
   g_posState.afeCapitalState   = g_afe.State();
   g_posState.afeRiskOfRuinPct  = g_afe.RiskOfRuinPct();
   g_posState.afeExpectedValueR = g_afe.ExpectedValueR();
   g_posState.afeWinProbability = g_afe.WinProbability();
   g_posState.afeRiskMultiplier = afeRiskMultiplier;
   g_posState.impactCostPct     = impactCostPct;
   // arms CExitEngine's mechanical VWAP exit for THIS position only - reuses vwapAlignedForThisEntry
   // (already computed above, same dir/g_vwapTrend comparison) rather than re-deriving it
   g_posState.vwapAlignedAtEntry = InpUseVWAPAlignmentBonus && vwapAlignedForThisEntry;
   if(g_positionIdentifier==0 || !g_positionStateRegistryReady ||
      !g_positionStateRegistry.Upsert(g_positionIdentifier,g_posState.ticket,_Symbol,
                                      InpMagicNumber,g_posState) ||
      !g_positionStateRegistry.IsPersisting())
     {
      g_recoveryReady=false;
      g_hedgingLifecycleLock=true;
      g_engineState=AX_ENGINE_PAUSED;
      PrintFormat("FLIPDEMON POSITION STATE ERROR: confirmed fill ticket=%I64u has no verified durable per-position state; existing broker protection retained and new entries blocked.",
                  g_posState.ticket);
     }
   AxRegisterFillQuality(g_posState.entrySlippagePts,fillLatencyMs,g_posState.entryDealId);

   // Reconcile the broker-confirmed fill, not the requested size or pre-trade estimate.
   // This catches market fills beyond the configured deviation and any concurrent account
   // exposure change that occurred between approval and execution.
   SAxAccountRiskSnapshot postFillRisk;
   string settlementError="";
   bool postFillScanOk=(g_accountRisk.Scan(postFillRisk) && postFillRisk.exposureKnown);
   if(postFillScanOk)
      postFillScanOk=AxStampAdaptiveSurvivalBudget(postFillRisk,settlementError);
   bool distributedSettlementOk=true;
   bool distributedWithinCap=true;
   if(postFillScanOk && distributedReservationActive)
     {
      if(!g_distributedRiskCoordinator.Settle(distributedReservationId,distributedInstanceId,
                                               postFillRisk,distributedWithinCap,settlementError))
        {
         distributedSettlementOk=false;
         g_accountRiskIntegrityLock=true;
         PrintFormat("FLIPDEMON DISTRIBUTED RISK: broker fill is open but central settlement failed; position remains managed and new entries locked (%s).",
                     settlementError);
        }
      else
         distributedReservationActive=false;
     }

   double postFillSurvivalCapacityMoney=0.0;
   string postFillCapacityReason="";
   bool postFillCapacityOk=AxAdaptiveSurvivalBudgetWithinCapacity(
      postFillSurvivalCapacityMoney,postFillCapacityReason);
   if(!postFillScanOk || !postFillCapacityOk || !distributedWithinCap)
     {
      g_accountRiskIntegrityLock=true;
      string postFillReason=postFillRisk.failureReason;
      if(!postFillCapacityOk)
         postFillReason="ADAPTIVE_MONETARY_CAPACITY_CHECK_FAILED: "+postFillCapacityReason;
      else if(!distributedWithinCap)
         postFillReason="DISTRIBUTED_SURVIVAL_BUDGET_EXCEEDED";
      PrintFormat("FLIPDEMON POST-FILL RISK BREACH: ticket=%I64u actualLots=%.8f fill=%.8f; %s. New entries locked; attempting defensive close.",
                  newTicket,actualLots,fillPrice,postFillReason);
      if(!AxCloseAndRecord(AX_EXIT_EXECUTION_QUALITY))
         Print("FLIPDEMON POST-FILL DEFENCE: close/finalization not confirmed; existing position remains under management and entry lock stays active.");
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      return(false);
     }
   if(!distributedSettlementOk)
     {
      g_accountRiskIntegrityLock=true;
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      return(false);
     }
   PrintFormat("FLIPDEMON POST-FILL RISK VERIFIED: ticket=%I64u actualLots=%.8f aggregateRisk=%.2f adaptiveCapacity=%.2f",
               newTicket,actualLots,postFillRisk.existingRiskMoney,postFillSurvivalCapacityMoney);
   if(!g_accountRiskCoordinator.Release())
     {
      g_accountRiskIntegrityLock=true;
      Print("FLIPDEMON COORDINATION ERROR: mutex release failed after fill; new entries remain locked.");
      return(false);
     }

   if(dir==AX_DIR_BUY && g_liq.BullishAttackReady(g_mom.DisplacementPts())) g_liq.ConsumeBullishAttack();
   if(dir==AX_DIR_SELL && g_liq.BearishAttackReady(g_mom.DisplacementPts())) g_liq.ConsumeBearishAttack();

   return(true);
  }

// Converts live directional evidence into an adaptive anti-martingale tier factor.
// Directional strength, separation from the opposing side and calibrated confidence
// must agree. A large score without confidence cannot justify aggressive scaling.
// This factor proposes progression only. Fresh monetary survival capacity, exact
// stop-loss exposure, portfolio reservations, broker volume rules and margin remain
// authoritative caps at every add. There is deliberately no position-count ceiling.
double AxOpportunityPyramidMultiplier(const SAxScore &score,
                                      const ENUM_AX_DIR campaignDirection)
  {
   if(score.action!=campaignDirection ||
      (campaignDirection!=AX_DIR_BUY && campaignDirection!=AX_DIR_SELL) ||
      !MathIsValidNumber(InpPyramidLotMultiplier) ||
      InpPyramidLotMultiplier<=1.0 || InpPyramidLotMultiplier>5.0)
      return(0.0);

   double directional=(campaignDirection==AX_DIR_BUY)?score.buyScore:score.sellScore;
   if(!MathIsValidNumber(directional) || !MathIsValidNumber(score.scoreGap) ||
      !MathIsValidNumber(score.confidence) ||
      !MathIsValidNumber(score.minimumScoreToAct) ||
      !MathIsValidNumber(score.minimumGapToAct) ||
      directional<score.minimumScoreToAct || score.scoreGap<score.minimumGapToAct ||
      score.confidence<InpMinConfidenceToEnter ||
      score.confidence<0.0 || score.confidence>100.0)
      return(0.0);

   double directionalStrength=AxClampD(directional/100.0,0.0,1.0);
   double separationStrength=AxClampD(score.scoreGap/100.0,0.0,1.0);
   double confidenceStrength=AxClampD(score.confidence/100.0,0.0,1.0);

   // Confidence has material weight. The convex response makes weak or mixed
   // continuation evidence grow exposure slowly, while strong independent evidence
   // can approach the configured progression factor without exceeding it.
   double evidence=AxClampD(0.40*directionalStrength+
                            0.25*separationStrength+
                            0.35*confidenceStrength,0.0,1.0);
   double conviction= MathPow(evidence,1.25);
   double progression=1.0+(InpPyramidLotMultiplier-1.0)*conviction;
   if(!MathIsValidNumber(progression) || progression<=1.0 ||
      progression>InpPyramidLotMultiplier+1e-10)
      return(0.0);
   return(progression);
  }

// Broker-confirmed pyramid continuation for single-symbol NETTING, EXCHANGE and HEDGING accounts.
// Hedging adds receive a fresh account-wide ticket lifecycle audit before submission and
// durable per-leg registration after the broker confirms the new position.
bool AxAttemptPyramidNettingAdd(SAxPyramidCampaignRecord &campaign,
                               const double requestedLots,const datetime triggerBar)
  {
   string executionGuardReason="";
   if(!AxHftExecutionCanSubmit(executionGuardReason))
     {
      if(InpVerboseLogging)
         PrintFormat("FLIPDEMON HFT PYRAMID HOLD: symbol=%s reason=%s. Existing campaign management remains active.",
                     campaign.symbol,executionGuardReason);
      return(false);
     }
   // The campaign must use its own portfolio snapshot. Never borrow chart
   // symbol authority, signal state or spread for an off-chart campaign.
   SAxPortfolioSymbolSnapshot campaignSnapshot;
   if(!g_multiSymbolPortfolio.GetSnapshot(campaign.symbol,campaignSnapshot) ||
      !campaignSnapshot.initialized || !campaignSnapshot.directionReady ||
      !campaignSnapshot.signalReady)
      return(false);
   bool campaignTrendAllows=(campaign.dir==AX_DIR_BUY)?
      campaignSnapshot.trendAllowsBuy:campaignSnapshot.trendAllowsSell;
   bool campaignSignalAllows=(campaign.dir==AX_DIR_BUY)?
      campaignSnapshot.allowsBuy:campaignSnapshot.allowsSell;
   if(!campaignTrendAllows || !campaignSignalAllows)
      return(false);
   double approvedLots=requestedLots;
   string gateReason="";
   if(!g_emergency.CanEnterDirection(campaign.dir,gateReason))
     {
      if(InpVerboseLogging) PrintFormat("FLIPDEMON PYRAMID BLOCKED: %s",gateReason);
      return(false);
     }
   // This function submits a real broker order. ANALYSIS_ONLY and PAPER_EXECUTION
   // must never reach CTrade, even if the pyramid opt-in is accidentally enabled.
   // Demo-account validation uses LIVE execution mode on a broker demo account.
   if(InpExecutionMode!=AX_EXEC_LIVE || !InpEnablePyramidExecution ||
      !g_pyramidReady || g_pyramidReconcilePending ||
      g_accountRiskIntegrityLock || g_accountRiskReconciliationPending ||
      g_portfolioFillReconciliationBlocked || g_hedgingLifecycleLock ||
      g_nettingReversalQuarantined || !g_recoveryReady ||
      !g_virtualExitReady || !g_virtualExitRegistry.IsPersisting())
      return(false);

   // Pyramid order execution is a demo-validation feature in this rollout.
   // AX_EXEC_LIVE means broker orders are enabled; it does NOT mean a real-money
   // account is permitted. Refuse real/contest accounts even if the input is
   // accidentally enabled. A separate reviewed authorization is required before
   // any future real-account campaign execution can be considered.
   if(AccountInfoInteger(ACCOUNT_TRADE_MODE)!=ACCOUNT_TRADE_MODE_DEMO)
     {
      Print("FLIPDEMON PYRAMID BLOCKED: campaign order execution is restricted to MT5 DEMO accounts.");
      return(false);
     }

   long marginMode=AccountInfoInteger(ACCOUNT_MARGIN_MODE);
   bool hedgingAccount=(marginMode==ACCOUNT_MARGIN_MODE_RETAIL_HEDGING);
   if(!hedgingAccount && marginMode!=ACCOUNT_MARGIN_MODE_RETAIL_NETTING &&
      marginMode!=ACCOUNT_MARGIN_MODE_EXCHANGE)
     {
      Print("FLIPDEMON PYRAMID BLOCKED: unsupported account margin mode.");
      return(false);
     }
   if(!PositionSelectByTicket(campaign.ticket) ||
      PositionGetString(POSITION_SYMBOL)!=campaign.symbol ||
      (ulong)PositionGetInteger(POSITION_MAGIC)!=InpMagicNumber ||
      (ulong)PositionGetInteger(POSITION_IDENTIFIER)!=campaign.positionIdentifier)
     {
      g_pyramidReady=false;
      Print("FLIPDEMON PYRAMID BLOCKED: campaign broker identity changed.");
      return(false);
     }
   long liveType=PositionGetInteger(POSITION_TYPE);
   ENUM_AX_DIR liveDir=(liveType==POSITION_TYPE_BUY)?AX_DIR_BUY:AX_DIR_SELL;
   double stop=PositionGetDouble(POSITION_SL);
   if(liveDir!=campaign.dir || PositionGetDouble(POSITION_VOLUME)<=0.0 || stop<=0.0)
     {
      g_pyramidReady=false;
      Print("FLIPDEMON PYRAMID BLOCKED: direction, volume or protective stop is invalid.");
      return(false);
     }

   string symbolOrderReason="";
   if(!AxBrokerSymbolOrderPreflight(campaign.symbol,campaign.dir,requestedLots,symbolOrderReason))
     {
      PrintFormat("FLIPDEMON PYRAMID BLOCKED: broker symbol contract preflight failed (%s).",
                  symbolOrderReason);
      return(false);
     }

   double step=SymbolInfoDouble(campaign.symbol,SYMBOL_VOLUME_STEP);
   double minLot=SymbolInfoDouble(campaign.symbol,SYMBOL_VOLUME_MIN);
   double maxLot=SymbolInfoDouble(campaign.symbol,SYMBOL_VOLUME_MAX);
   if(step<=0.0 || minLot<=0.0 || maxLot<minLot ||
      requestedLots<minLot || requestedLots>maxLot ||
      MathAbs(requestedLots/step-MathRound(requestedLots/step))>0.000001)
     {
      PrintFormat("FLIPDEMON PYRAMID BLOCKED: add volume %.8f violates broker min/step/max %.8f/%.8f/%.8f.",
                  requestedLots,minLot,step,maxLot);
      return(false);
     }
   if(!MathIsValidNumber(campaignSnapshot.spreadPoints) ||
      campaignSnapshot.spreadPoints<0.0 ||
      campaignSnapshot.spreadPoints>InpMaxSpreadPoints) return(false);

   // No EA-imposed gross or directional lot ceiling. The broker preflight above
   // enforces SYMBOL_VOLUME_MIN/MAX/STEP and SYMBOL_VOLUME_LIMIT for this symbol;
   // account-wide stop-risk and margin checks remain authoritative for total exposure.

   MqlTick quote;
   if(!SymbolInfoTick(campaign.symbol,quote) || quote.bid<=0.0 || quote.ask<quote.bid) return(false);
   ENUM_ORDER_TYPE orderType=(campaign.dir==AX_DIR_BUY)?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
   double orderPrice=(campaign.dir==AX_DIR_BUY)?quote.ask:quote.bid;
   double requiredMargin=0.0;
   bool marginCalcOk=OrderCalcMargin(orderType,campaign.symbol,requestedLots,orderPrice,requiredMargin);
   double projectedMarginUsage=0.0,projectedMarginLevel=0.0;
   string marginReason="";
   if(!marginCalcOk ||
      !AxBrokerMarginPreflight(requiredMargin,projectedMarginUsage,projectedMarginLevel,marginReason))
     {
      PrintFormat("FLIPDEMON PYRAMID BLOCKED: margin preflight failed; required=%.2f usageAfter=%.2f%% levelAfter=%.2f%% reason=%s.",
                  requiredMargin,projectedMarginUsage,projectedMarginLevel,
                  marginCalcOk?marginReason:"ORDER_CALC_MARGIN_FAILED");
      return(false);
     }

   int deviationPts=(int)MathMax(InpDeviationPoints,
                                 MathRound(campaignSnapshot.spreadPoints*InpDeviationSpreadMultiplier));
   g_multiSymbolExecutionRouter.SetDeviationPoints(campaign.symbol,deviationPts);
   if(!g_accountRiskCoordinator.TryAcquire()) return(false);

   // A hedging add creates a new broker position identifier and therefore a new
   // ticket-specific state/exit record. Audit every existing EA leg while holding
   // the account mutex before allowing another leg into that campaign.
   if(hedgingAccount)
     {
      SAxHedgingCampaignSnapshot preAddHedgingSnapshot;
      string preAddFailureReason="BROKER_POSITION_REFRESH_FAILED";
      bool preAddRefreshReady=g_hedgingPositionManager.RefreshAll(InpMagicNumber);
      bool preAddAuditEvaluated=false;
      bool preAddLifecycleReady=false;
      if(preAddRefreshReady)
        {
         preAddAuditEvaluated=g_hedgingCampaignLifecycle.Evaluate(
            g_hedgingPositionManager,g_positionStateRegistry,g_virtualExitRegistry,
            g_pyramidCampaignRegistry,preAddHedgingSnapshot);
         if(preAddAuditEvaluated)
           {
            preAddLifecycleReady=(preAddHedgingSnapshot.valid &&
               preAddHedgingSnapshot.sameDirection &&
               preAddHedgingSnapshot.allProtected &&
               preAddHedgingSnapshot.allVirtualExitsReady &&
               preAddHedgingSnapshot.allCampaignsReady &&
               preAddHedgingSnapshot.noUnresolvedActions);
            preAddFailureReason=preAddHedgingSnapshot.failureReason;
            if(preAddLifecycleReady) preAddFailureReason="";
            else if(preAddFailureReason=="")
               preAddFailureReason="HEDGING_CAMPAIGN_LIFECYCLE_FLAGS_NOT_ALL_READY";
           }
         else
            preAddFailureReason="HEDGING_CAMPAIGN_LIFECYCLE_EVALUATION_FAILED";
        }
      else
         preAddFailureReason=g_hedgingPositionManager.FailureReason();
      if(!preAddLifecycleReady)
        {
         g_hedgingLifecycleLock=true;
         g_pyramidReady=false;
         if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
         PrintFormat("FLIPDEMON PYRAMID BLOCKED: existing hedging campaign failed its pre-add ticket lifecycle audit (%s).",
                     preAddFailureReason);
         return(false);
        }
     }

   // Revalidate the campaign trigger and profit after taking the account mutex.
   // This prevents a stale preflight from becoming a market order after a pullback.
   if(!PositionSelectByTicket(campaign.ticket) ||
      (ulong)PositionGetInteger(POSITION_IDENTIFIER)!=campaign.positionIdentifier ||
      PositionGetDouble(POSITION_PROFIT)+PositionGetDouble(POSITION_SWAP)<InpPyramidMinProfitMoney ||
      campaign.lastTriggerBarTime==triggerBar)
     {
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      return(false);
     }
   ENUM_AX_DIR lockedTrend=AX_DIR_NONE;
   bool lockedCross=false;
   double lockedAtr=0.0;
   MqlTick lockedQuote;
   double lockedGap=0.0;
   SAxPortfolioSymbolSnapshot lockedCampaignSnapshot;
   bool lockedSnapshotReady=g_multiSymbolPortfolio.GetSnapshot(campaign.symbol,
                                                                 lockedCampaignSnapshot);
   bool lockedTrendAllows=(lockedSnapshotReady && lockedCampaignSnapshot.directionReady &&
      ((campaign.dir==AX_DIR_BUY)?lockedCampaignSnapshot.trendAllowsBuy:
                                  lockedCampaignSnapshot.trendAllowsSell));
   bool lockedSignalAllows=(lockedSnapshotReady && lockedCampaignSnapshot.signalReady &&
      ((campaign.dir==AX_DIR_BUY)?lockedCampaignSnapshot.allowsBuy:
                                  lockedCampaignSnapshot.allowsSell));
   bool lockedTrigger=(lockedTrendAllows && lockedSignalAllows &&
                       g_multiSymbolPyramidEngines.ReadClosedTrend(campaign.symbol,lockedTrend,lockedCross) &&
                       g_multiSymbolPyramidEngines.ReadClosedAtr(campaign.symbol,lockedAtr) &&
                       SymbolInfoTick(campaign.symbol,lockedQuote) &&
                       lockedQuote.bid>0.0 && lockedQuote.ask>=lockedQuote.bid);
   if(lockedTrigger)
     {
      lockedGap=lockedAtr*InpPyramidAtrGapMultiplier;
      lockedTrigger=(lockedTrend==campaign.dir &&
         g_multiSymbolPyramidEngines.TierTriggerReached(campaign.symbol,campaign.dir,AX_PYRAMID_ATR_GAP,
            campaign.lastTierFillPrice,lockedQuote.bid,lockedQuote.ask,
            lockedGap,iClose(campaign.symbol,PERIOD_H1,1)));
     }
   if(!lockedTrigger)
     {
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      return(false);
     }
   stop=PositionGetDouble(POSITION_SL);
   if(stop<=0.0 ||
      (campaign.dir==AX_DIR_BUY && stop>=lockedQuote.bid) ||
      (campaign.dir==AX_DIR_SELL && stop<=lockedQuote.ask))
     {
      g_pyramidReady=false;
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      return(false);
     }

   // Re-size the continuation add against the latest monetary survival
   // capacity while the account mutex is held. The requested tier volume is
   // an upper bound, not a compulsory size or a risk allowance.
   double grossSurvivalCapacityMoney=0.0;
   double remainingNewRiskMoney=0.0;
   double reservedSurvivalRiskMoney=0.0;
   string survivalCapacityReason="";
   int survivalSnapshotMaximumAge=(int)MathMax(1,InpExecutionStressMaxSampleAgeSeconds);
   if(!g_adaptiveSurvivalCapacity.CalculateKnownRemainingRiskMoney(
         g_risk,g_afe,g_accountRisk,g_distributedRiskCoordinator,true,
         survivalSnapshotMaximumAge,grossSurvivalCapacityMoney,
         remainingNewRiskMoney,reservedSurvivalRiskMoney,survivalCapacityReason,
          (InpExecutionMode==AX_EXEC_LIVE),InpPortfolioCorrelationTimeframe,InpPortfolioCorrelationLookback,InpPortfolioCorrelationMinimumSamples))
     {
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      PrintFormat("FLIPDEMON PYRAMID BLOCKED: monetary survival capacity unavailable (%s).",
                  survivalCapacityReason);
      return(false);
     }
   SAxRiskSizingDecision pyramidSizingDecision;
   double survivalAllowedLots=0.0;
   double pyramidAllocation=0.0;
   string pyramidAllocationReason="";
   if(lockedCampaignSnapshot.score.action!=campaign.dir ||
      !AxCalculateOpportunityAllocation(lockedCampaignSnapshot.score,
                                             pyramidAllocation,pyramidAllocationReason))
     {
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      PrintFormat("FLIPDEMON PYRAMID OPPORTUNITY BLOCKED: %s",pyramidAllocationReason);
      return(false);
     }
   double pyramidRiskBudget=remainingNewRiskMoney*pyramidAllocation;
   if(!MathIsValidNumber(pyramidRiskBudget) || pyramidRiskBudget<=0.0 ||
      !g_multiSymbolRiskRegistry.CalculateLotSizeFromMoney(
         campaign.symbol,(campaign.dir==AX_DIR_BUY)?lockedQuote.ask:lockedQuote.bid,
         stop,campaign.dir,pyramidRiskBudget,pyramidSizingDecision,
         survivalAllowedLots))
     {
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      PrintFormat("FLIPDEMON SYMBOL RISK PYRAMID SIZING BLOCKED: %s",
                  pyramidSizingDecision.rejectionReason);
      return(false);
     }
   approvedLots=MathMin(requestedLots,survivalAllowedLots);
   double brokerStep=SymbolInfoDouble(campaign.symbol,SYMBOL_VOLUME_STEP);
   if(brokerStep<=0.0 || approvedLots<=0.0)
     {
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      PrintFormat("FLIPDEMON PYRAMID BLOCKED: monetary sizing rejected add (%s).",
                  pyramidSizingDecision.rejectionReason);
      return(false);
     }
   approvedLots=MathFloor((approvedLots+1e-10)/brokerStep)*brokerStep;
   approvedLots=NormalizeDouble(approvedLots,8);
   double brokerMin=SymbolInfoDouble(campaign.symbol,SYMBOL_VOLUME_MIN);
   double brokerMax=SymbolInfoDouble(campaign.symbol,SYMBOL_VOLUME_MAX);
   if(approvedLots<brokerMin || approvedLots>brokerMax ||
      approvedLots>requestedLots+brokerStep*0.25 ||
      !AxBrokerSymbolOrderPreflight(campaign.symbol,campaign.dir,approvedLots,symbolOrderReason))
     {
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      PrintFormat("FLIPDEMON PYRAMID BLOCKED: approved monetary volume invalid (%.8f, %s).",
                  approvedLots,symbolOrderReason);
      return(false);
     }

   // Recalculate broker margin with the fresh quote while holding the account
   // mutex. The earlier preflight is only an early rejection; it is not trusted
   // as the final margin decision because price, equity and free margin can move
   // while the campaign is being revalidated.
   double lockedOrderPrice=(campaign.dir==AX_DIR_BUY)?lockedQuote.ask:lockedQuote.bid;
   requiredMargin=0.0;
   projectedMarginUsage=0.0;
   projectedMarginLevel=0.0;
   marginReason="";
   if(!OrderCalcMargin(orderType,campaign.symbol,approvedLots,lockedOrderPrice,requiredMargin) ||
      !MathIsValidNumber(requiredMargin) || requiredMargin<=0.0 ||
      !AxBrokerMarginPreflight(requiredMargin,projectedMarginUsage,projectedMarginLevel,marginReason))
     {
      PrintFormat("FLIPDEMON PYRAMID BLOCKED: locked final margin recheck failed; required=%.2f usageAfter=%.2f%% levelAfter=%.2f%% reason=%s.",
                  requiredMargin,projectedMarginUsage,projectedMarginLevel,
                  marginReason==""?"ORDER_CALC_MARGIN_FAILED":marginReason);
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      return(false);
     }

   SAxAccountRiskDecision riskDecision;
   string riskReason="";
   if(!g_accountRisk.EvaluateMonetaryWithReservations(
         campaign.symbol,campaign.dir,approvedLots,stop,deviationPts,
         grossSurvivalCapacityMoney,reservedSurvivalRiskMoney,
         riskDecision,riskReason))
     {
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      PrintFormat("FLIPDEMON PYRAMID BLOCKED: final account risk check failed (%s).",riskReason);
      return(false);
     }

   // Resolve the durable parent lifecycle before creating an add intent.
   // Campaign identity and broker position identity are separate keys.
   SAxPositionLifecycleRecord pyramidParentLifecycle;
   if(!g_positionStateRegistry.FindByIdentifier(campaign.positionIdentifier,
                                                 pyramidParentLifecycle) ||
      !pyramidParentLifecycle.state.active ||
      pyramidParentLifecycle.positionIdentifier!=campaign.positionIdentifier ||
      pyramidParentLifecycle.symbol!=campaign.symbol ||
      pyramidParentLifecycle.magic!=InpMagicNumber ||
      pyramidParentLifecycle.state.dir!=campaign.dir ||
      pyramidParentLifecycle.state.campaignId=="")
     {
      g_accountRiskIntegrityLock=true;
      g_pyramidReady=false;
      Print("FLIPDEMON PYRAMID BLOCKED: durable parent campaign lifecycle is unavailable or inconsistent.");
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      return(false);
     }
   string pyramidParentCampaignId=pyramidParentLifecycle.state.campaignId;

   // Persist a pyramid-specific intent before reserving risk or sending an order.
   // The broker comment carries the journal's unique token for restart reconciliation.
   string pyramidIntentId=AxGenerateSetupId(campaign.symbol,campaign.dir)+"P"+
                          IntegerToString((int)triggerBar)+"T"+
                          IntegerToString(campaign.tierCount+1);
   SAxCampaignIntent pyramidIntent;
   pyramidIntent.intentId=pyramidIntentId;
   pyramidIntent.campaignId=pyramidParentCampaignId;
   pyramidIntent.signalKey=pyramidIntentId;
   pyramidIntent.symbol=campaign.symbol;
   pyramidIntent.direction=(campaign.dir==AX_DIR_BUY)?"BUY":"SELL";
   pyramidIntent.requestedVolume=approvedLots;
   pyramidIntent.intendedStop=stop;
   pyramidIntent.riskBudgetMoney=riskDecision.proposedRiskMoney;
   pyramidIntent.createdAt=TimeCurrent();
   pyramidIntent.orderTicket=0;
   pyramidIntent.reservationId="";
   pyramidIntent.status="PREPARED";
   pyramidIntent.intentKind="PYRAMID_ADD";
   pyramidIntent.parentCampaignId=pyramidParentCampaignId;
   pyramidIntent.parentPositionIdentifier=campaign.positionIdentifier;
   if(pyramidIntent.riskBudgetMoney<=0.0 ||
      !g_multiSymbolCampaignIntentReady ||
      !g_multiSymbolCampaignIntentRegistry.CreateIntent(pyramidIntent))
     {
      g_accountRiskIntegrityLock=true;
      g_pyramidReady=false;
      PrintFormat("FLIPDEMON PYRAMID BLOCKED: durable add intent could not be persisted (%s).",
                  g_multiSymbolCampaignIntentRegistry.FailureReason());
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      return(false);
     }
   string pyramidBrokerComment=
      g_multiSymbolCampaignIntentRegistry.BuildBrokerComment(campaign.symbol,pyramidIntentId,false);
   if(pyramidBrokerComment=="")
     {
      if(!g_multiSymbolCampaignIntentRegistry.RejectIntent(campaign.symbol,pyramidIntentId))
         g_accountRiskIntegrityLock=true;
      g_accountRiskIntegrityLock=true;
      g_pyramidReady=false;
      Print("FLIPDEMON PYRAMID BLOCKED: durable intent has no safe broker comment token.");
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      return(false);
     }

   string reservationId="";
   string instanceId=g_distributedRiskCoordinator.InstanceId();
   bool reservationActive=false;
   if(InpExecutionMode==AX_EXEC_LIVE)
     {
      SAxAccountRiskSnapshot reserveSnapshot;
      string reserveError="";
      if(!g_accountRisk.Scan(reserveSnapshot) || !reserveSnapshot.exposureKnown ||
         !AxStampAdaptiveSurvivalBudget(reserveSnapshot,reserveError) ||
         !g_distributedRiskCoordinator.Reserve(riskDecision,reserveSnapshot,symbol,intentId,
                                                instanceId,reservationId,reserveError))
        {
         g_accountRiskIntegrityLock=true;
         // Reserve failed before any broker request. Close this order intent;
         // distributed-risk recovery independently resolves any uncertain reserve.
         if(!g_multiSymbolCampaignIntentRegistry.RejectIntent(campaign.symbol,pyramidIntentId))
            g_accountRiskIntegrityLock=true;
         if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
         PrintFormat("FLIPDEMON PYRAMID BLOCKED: central reservation not confirmed (%s).",reserveError);
         return(false);
        }
      reservationActive=true;
      if(!g_multiSymbolCampaignIntentRegistry.AttachReservation(
            campaign.symbol,pyramidIntentId,reservationId))
        {
         // A central reservation exists, but its ID could not be durably linked
         // to this add intent. Do not submit. Keep both recovery records intact.
         g_accountRiskIntegrityLock=true;
         g_accountRiskReconciliationPending=true;
         g_pyramidReady=false;
         g_distributedRecoveryPending=true;
         if(!g_multiSymbolCampaignIntentRegistry.RejectIntent(campaign.symbol,pyramidIntentId))
            g_campaignIntentRecoveryBlocked=true;
         if(!EventSetMillisecondTimer(100))
            Print("FLIPDEMON RECOVERY ERROR: timer could not be armed; account risk remains locked.");
         PrintFormat("FLIPDEMON PYRAMID BLOCKED: distributed reservation could not be linked to durable add intent (%s). No broker request was sent.",
                     g_multiSymbolCampaignIntentRegistry.FailureReason());
         if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
         return(false);
        }
     }

   if(reservationActive &&
      !g_distributedRiskCoordinator.AttachIntentIdentity(pyramidIntentId,reserveError))
     {
      g_accountRiskIntegrityLock=true;
      g_distributedRecoveryPending=true;
      g_pyramidReady=false;
      if(!EventSetMillisecondTimer(100))
         Print("FLIPDEMON RECOVERY ERROR: timer could not be armed; account risk remains locked.");
      PrintFormat("FLIPDEMON PYRAMID BLOCKED: reservation intent identity was not persisted (%s).",
                  reserveError);
      return(false);
     }

   // Persist the H1 bar guard before sending. A failed attempt cannot loop on ticks
   // or repeat immediately after a restart in the same completed bar.
   campaign.lastTriggerBarTime=triggerBar;
   if(!g_pyramidCampaignRegistry.Save(campaign) || !g_pyramidCampaignRegistry.IsPersisting())
     {
      g_accountRiskIntegrityLock=true;
      if(reservationActive)
        {
         SAxAccountRiskSnapshot releaseSnapshot;
         string releaseError="";
         bool reservationReleased=
            (g_accountRisk.Scan(releaseSnapshot) && releaseSnapshot.exposureKnown &&
             AxStampAdaptiveSurvivalBudget(releaseSnapshot,releaseError) &&
             g_distributedRiskCoordinator.Release(reservationId,instanceId,releaseSnapshot,releaseError));
         if(!reservationReleased)
           {
            if(releaseError=="") releaseError="CAMPAIGN_GUARD_FAILURE_RELEASE_SNAPSHOT_OR_RELEASE_FAILED";
            g_accountRiskIntegrityLock=true;
            g_distributedRecoveryPending=true;
            if(!EventSetMillisecondTimer(100))
               Print("FLIPDEMON RECOVERY ERROR: timer could not be armed; account risk remains locked.");
            PrintFormat("FLIPDEMON PYRAMID: reservation retained after campaign guard persistence failure; recovery queued (%s).",
                        releaseError);
           }
        }
      if(!g_multiSymbolCampaignIntentRegistry.RejectIntent(campaign.symbol,pyramidIntentId))
         g_accountRiskIntegrityLock=true;
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      return(false);
     }

   // Persist uncertainty after all local pre-send work, immediately before the broker
   // request. A crash after OrderSend must not release this reservation from a flat
   // account snapshot alone.
   string uncertaintyError="";
   if(reservationActive && !g_distributedRiskCoordinator.MarkExecutionUncertain(uncertaintyError))
     {
      g_accountRiskIntegrityLock=true;
      g_distributedRecoveryPending=true;
      if(!EventSetMillisecondTimer(100))
            {
             g_accountRiskIntegrityLock=true;
             Print("FLIPDEMON RECOVERY ERROR: timer could not be armed; account risk remains locked.");
            }
      PrintFormat("FLIPDEMON PYRAMID BLOCKED: execution journal could not be armed; broker request was not sent and reservation remains under recovery (%s).",
                  uncertaintyError);
      if(!g_multiSymbolCampaignIntentRegistry.RejectIntent(campaign.symbol,pyramidIntentId))
         g_accountRiskIntegrityLock=true;
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      return(false);
     }

   ulong newTicket=0,newPositionId=0,orderTicket=0;
   double actualAddLots=0.0,fillPrice=0.0;
   bool outcomeUncertain=false;
   string executionError="";
   bool added=false;
   if(hedgingAccount)
     {
      int addLatencyMs=0;
      string legSetupId=pyramidIntentId;
      added=g_multiSymbolExecutionRouter.OpenMarket(campaign.symbol,campaign.dir,
                              approvedLots,stop,0.0,pyramidBrokerComment,
                              newTicket,fillPrice,executionError,addLatencyMs,
                              actualAddLots,outcomeUncertain,g_iq200Telemetry,
                              legSetupId);
      if(added)
        {
         if(!PositionSelectByTicket(newTicket) ||
            (ulong)PositionGetInteger(POSITION_TICKET)!=newTicket ||
            PositionGetString(POSITION_SYMBOL)!=campaign.symbol ||
            (ulong)PositionGetInteger(POSITION_MAGIC)!=InpMagicNumber)
           {
            outcomeUncertain=true;
            executionError="HEDGING_ADD_CONFIRMED_BUT_EXACT_POSITION_IDENTITY_UNAVAILABLE";
            added=false;
           }
         else
           {
            newPositionId=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
            SAxPositionLifecycleRecord parentStateRecord;
            SAxPositionState legStateTemplate;
            bool parentStateReady=(newPositionId>0 && g_positionStateRegistryReady &&
               g_positionStateRegistry.IsPersisting() &&
               g_positionStateRegistry.FindByIdentifier(campaign.positionIdentifier,parentStateRecord) &&
               parentStateRecord.state.active &&
               parentStateRecord.state.campaignId!="" &&
               parentStateRecord.state.dir==campaign.dir &&
               parentStateRecord.positionIdentifier==campaign.positionIdentifier);
            if(parentStateReady)
              {
               legStateTemplate=parentStateRecord.state;
               legStateTemplate.setupId=legSetupId;
               legStateTemplate.campaignId=parentStateRecord.state.campaignId;
               legStateTemplate.entryReason="PYRAMID_CONTINUATION";
               legStateTemplate.ticket=newTicket;
               legStateTemplate.lots=actualAddLots;
               legStateTemplate.active=true;
               SAxHedgingCampaignSnapshot hedgingRegistrationSnapshot;
               string registrationError="";
               if(!g_hedgingPyramidLegRegistrar.RegisterConfirmedLeg(
                     newTicket,campaign.symbol,InpMagicNumber,legStateTemplate,
                     g_positionStateRegistry,g_virtualExitRegistry,
                     g_pyramidCampaignRegistry,g_hedgingPositionManager,
                     g_hedgingCampaignLifecycle,hedgingRegistrationSnapshot,
                     registrationError))
                 {
                  outcomeUncertain=true;
                  executionError="HEDGING_LEG_REGISTRATION_FAILED: "+registrationError;
                  added=false;
                 }
               else
                 {
                  SAxPositionLifecycleRecord registeredLegState;
                  if(!g_positionStateRegistry.FindByIdentifier(newPositionId,registeredLegState) ||
                     registeredLegState.ticket!=newTicket ||
                     registeredLegState.state.setupId!=legSetupId)
                    {
                     outcomeUncertain=true;
                     executionError="HEDGING_LEG_REGISTRATION_RELOAD_FAILED";
                     added=false;
                    }
                  else
                     g_posState=registeredLegState.state;
                 }
              }
            else
              {
               outcomeUncertain=true;
               executionError="HEDGING_LEG_PARENT_CAMPAIGN_STATE_UNAVAILABLE";
               added=false;
              }
           }
        }
     }
   else
      added=g_multiSymbolExecutionRouter.AddToNettingPosition(
                    campaign.symbol,campaign.dir,campaign.ticket,
                    campaign.positionIdentifier,approvedLots,InpMagicNumber,
                    pyramidBrokerComment,newTicket,newPositionId,orderTicket,
                    actualAddLots,fillPrice,outcomeUncertain,executionError);
   if(added)
     {
      // Bind only after the journal independently finds the broker order and
      // its opening deal(s) using the unique comment token and exact metadata.
      int pyramidBound=0,pyramidRejected=0,pyramidAmbiguous=0;
      bool pyramidJournalReconciled=
         g_multiSymbolCampaignIntentRegistry.ReconcilePreparedOrders(
            86400,pyramidBound,pyramidRejected,pyramidAmbiguous);
      SAxCampaignIntent boundPyramidIntent;
      bool pyramidIntentBound=(pyramidJournalReconciled &&
         g_multiSymbolCampaignIntentRegistry.FindByIntentId(
            campaign.symbol,pyramidIntentId,boundPyramidIntent) &&
         boundPyramidIntent.status=="BOUND" &&
         boundPyramidIntent.orderTicket>0 &&
         boundPyramidIntent.campaignId==pyramidIntent.campaignId &&
         boundPyramidIntent.symbol==campaign.symbol &&
         boundPyramidIntent.reservationId==(reservationActive?reservationId:"") &&
         boundPyramidIntent.direction==pyramidIntent.direction &&
         MathAbs(boundPyramidIntent.requestedVolume-approvedLots)<=
            SymbolInfoDouble(campaign.symbol,SYMBOL_VOLUME_STEP)*0.51 &&
         MathAbs(boundPyramidIntent.intendedStop-stop)<=
            SymbolInfoDouble(campaign.symbol,SYMBOL_TRADE_TICK_SIZE)*0.51);
      if(!pyramidIntentBound)
        {
         outcomeUncertain=true;
         added=false;
         executionError=StringFormat(
            "PYRAMID_FILL_NOT_DURABLY_BOUND_TO_ORDER_AND_OPENING_DEAL:reconciled=%s:ambiguous=%d",
            pyramidJournalReconciled?"true":"false",pyramidAmbiguous);
        }
      else
         orderTicket=boundPyramidIntent.orderTicket;
     }
   if(!added)
     {
      if(outcomeUncertain)
        {
         g_accountRiskIntegrityLock=true;
         g_accountRiskReconciliationPending=true;
         g_pyramidReady=false;
         g_pyramidReconcilePending=true;
         if(reservationActive)
           {
            g_distributedRecoveryPending=true;
            if(!EventSetMillisecondTimer(100))
               Print("FLIPDEMON RECOVERY ERROR: timer could not be armed; account risk remains locked.");
           }
         PrintFormat("FLIPDEMON PYRAMID UNCERTAIN: no retry permitted; broker reconciliation required (%s).",executionError);
        }
      else
        {
         // No broker request was accepted. Close the prepared intent durably
         // before the distributed reservation is released.
         if(!g_multiSymbolCampaignIntentRegistry.RejectIntent(campaign.symbol,pyramidIntentId))
           {
            g_accountRiskIntegrityLock=true;
            g_accountRiskReconciliationPending=true;
            g_pyramidReady=false;
            g_distributedRecoveryPending=reservationActive;
            if(!EventSetMillisecondTimer(100))
               Print("FLIPDEMON RECOVERY ERROR: timer could not be armed; account risk remains locked.");
            PrintFormat("FLIPDEMON PYRAMID: definitive rejection could not close intent journal (%s).",
                        g_multiSymbolCampaignIntentRegistry.FailureReason());
           }
         if(reservationActive)
           {
            // The execution adapter returned a definitive non-ambiguous failure.
            // Persist that broker outcome before attempting release. If the release
            // or snapshot fails, OnTimer retries the same definitive resolution.
            string rejectionError="";
            if(!g_distributedRiskCoordinator.MarkExecutionRejected(rejectionError))
              {
               g_accountRiskIntegrityLock=true;
               g_distributedRecoveryPending=true;
               if(!EventSetMillisecondTimer(100))
            {
             g_accountRiskIntegrityLock=true;
             Print("FLIPDEMON RECOVERY ERROR: timer could not be armed; account risk remains locked.");
            }
               PrintFormat("FLIPDEMON PYRAMID: rejection could not be journaled; reservation retained and recovery locked (%s).",
                           rejectionError);
              }
            else
              {
               g_distributedRejectedCallbackPending=true;
               SAxAccountRiskSnapshot releaseSnapshot;
               string releaseError="";
               if(!g_accountRisk.Scan(releaseSnapshot) ||
                  !releaseSnapshot.exposureKnown ||
                  !AxStampAdaptiveSurvivalBudget(releaseSnapshot,releaseError) ||
                  !g_distributedRiskCoordinator.ResolveDefinitiveRejection(
                     releaseSnapshot,releaseError))
                 {
                  g_accountRiskIntegrityLock=true;
                  g_distributedRecoveryPending=true;
                  if(!EventSetMillisecondTimer(100))
            {
             g_accountRiskIntegrityLock=true;
             Print("FLIPDEMON RECOVERY ERROR: timer could not be armed; account risk remains locked.");
            }
                  PrintFormat("FLIPDEMON PYRAMID: definitive rejection recorded; reservation release deferred to recovery (%s).",
                              releaseError);
                 }
               else
                  g_distributedRejectedCallbackPending=false;
              }
           }
         PrintFormat("FLIPDEMON PYRAMID: broker rejected add (%s).",executionError);
        }
      if(!g_accountRiskCoordinator.Release()) g_accountRiskIntegrityLock=true;
      return(false);
     }

   // Exact order deals and the resulting net position are broker-confirmed.
   g_pyramidReady=false;
   g_pyramidReconcilePending=true;
   g_accountRiskReconciliationPending=true;
   if(PositionSelectByTicket(newTicket) &&
      (ulong)PositionGetInteger(POSITION_IDENTIFIER)==newPositionId)
     {
      g_posState.ticket=newTicket;
      g_posState.lots=PositionGetDouble(POSITION_VOLUME);
      g_posState.entryPrice=PositionGetDouble(POSITION_PRICE_OPEN);
      g_posState.initialSlPrice=PositionGetDouble(POSITION_SL);
      g_posState.initialTpPrice=PositionGetDouble(POSITION_TP);
      g_positionIdentifier=newPositionId;
      g_haveOpenPosition=true;
     }
   else
      g_accountRiskIntegrityLock=true;

   SAxAccountRiskSnapshot postFill;
   string settlementError="";
   bool postFillKnown=(g_accountRisk.Scan(postFill) && postFill.exposureKnown);
   if(postFillKnown)
      postFillKnown=AxStampAdaptiveSurvivalBudget(postFill,settlementError);
   bool centralWithinCap=true;
   bool settlementOk=true;
   if(postFillKnown && reservationActive)
     {
      settlementOk=g_distributedRiskCoordinator.Settle(reservationId,instanceId,postFill,
                                                         centralWithinCap,settlementError);
      if(settlementOk) reservationActive=false;
      else
        {
         g_accountRiskIntegrityLock=true;
         g_distributedRecoveryPending=true;
         if(!EventSetMillisecondTimer(100))
           {
            g_accountRiskIntegrityLock=true;
            Print("FLIPDEMON RECOVERY ERROR: timer could not be armed; account risk remains locked.");
           }
         PrintFormat("FLIPDEMON PYRAMID: confirmed fill but central settlement failed; recovery queued (%s).",settlementError);
        }
     }
   else if(reservationActive)
     {
      // A confirmed broker add with an unavailable post-fill snapshot is not a
      // rejection. Keep the uncertain reservation and explicitly schedule recovery.
      g_accountRiskIntegrityLock=true;
      g_distributedRecoveryPending=true;
      if(!EventSetMillisecondTimer(100))
        {
         g_accountRiskIntegrityLock=true;
         Print("FLIPDEMON RECOVERY ERROR: timer could not be armed; account risk remains locked.");
        }
      settlementError="PYRAMID_POST_FILL_BROKER_EXPOSURE_UNKNOWN_RESERVATION_RETAINED";
      Print("FLIPDEMON PYRAMID: post-fill exposure is unknown; reservation retained and recovery queued.");
     }
   double pyramidPostFillCapacityMoney=0.0;
   string pyramidPostFillCapacityReason="";
   bool pyramidPostFillCapacityOk=AxAdaptiveSurvivalBudgetWithinCapacity(
      pyramidPostFillCapacityMoney,pyramidPostFillCapacityReason);
   if(!postFillKnown || !pyramidPostFillCapacityOk || !centralWithinCap)
     {
      g_accountRiskIntegrityLock=true;
      PrintFormat("FLIPDEMON PYRAMID RISK UNKNOWN/BREACH: add %.8f at %.8f; localCapacity=%.2f reason=%s centralWithinCap=%s; entries locked.",
                  actualAddLots,fillPrice,pyramidPostFillCapacityMoney,
                  pyramidPostFillCapacityReason,centralWithinCap?"true":"false");
     }
   if(!settlementOk) g_accountRiskIntegrityLock=true;
   if(!g_accountRiskCoordinator.Release())
     {
      g_accountRiskIntegrityLock=true;
      Print("FLIPDEMON PYRAMID: mutex release failed after confirmed add; entries locked.");
     }
   PrintFormat("FLIPDEMON PYRAMID ADD CONFIRMED: tier=%d addLots=%.8f totalLots=%.8f fill=%.8f order=%I64u positionId=%I64u. Awaiting campaign reconciliation.",
               campaign.tierCount+1,actualAddLots,g_posState.lots,fillPrice,orderTicket,newPositionId);
   return(true);
  }



bool AxEvaluatePortfolioPyramidCampaigns(void)
  {
   if(!InpEnablePyramidDecision || !g_pyramidReady ||
      g_pyramidReconcilePending || g_accountRiskIntegrityLock ||
      g_accountRiskReconciliationPending || g_portfolioFillReconciliationBlocked ||
      g_campaignIntentRecoveryBlocked || g_distributedRecoveryPending ||
      g_nettingReversalQuarantined || !g_recoveryReady ||
      !g_pyramidCampaignRegistry.IsPersisting() ||
      !g_multiSymbolPyramidEngines.IsReady() ||
      !g_multiSymbolPortfolio.IsInitialized() ||
      (InpRequireVWAPDirection && !g_multiSymbolVwap.IsReady()))
      return(true);

   SAxHedgingCampaignGroup groups[];
   int groupCount=0;
   string groupFailure="";
   if(!g_hedgingCampaignLifecycle.BuildGroups(
         g_hedgingPositionManager,g_positionStateRegistry,
         g_virtualExitRegistry,g_pyramidCampaignRegistry,
         groups,groupCount,groupFailure))
     {
      g_hedgingLifecycleLock=true;
      g_pyramidReady=false;
      PrintFormat("FLIPDEMON PORTFOLIO PYRAMID AUDIT BLOCKED: %s",groupFailure);
      return(false);
     }

   for(int i=0;i<groupCount;i++)
     {
      SAxHedgingCampaignGroup group=groups[i];
      if(group.campaignId=="" || group.symbol=="" ||
         (group.direction!=AX_DIR_BUY && group.direction!=AX_DIR_SELL) ||
         group.parentTicket==0 || group.parentPositionIdentifier==0 ||
         group.floatingPnl<InpPyramidMinProfitMoney)
         continue;

      SAxPyramidCampaignRecord campaign;
      if(!g_pyramidCampaignRegistry.Find(
            group.parentPositionIdentifier,campaign) ||
         !campaign.active || campaign.symbol!=group.symbol ||
         campaign.dir!=group.direction || campaign.ticket!=group.parentTicket ||
         campaign.positionIdentifier!=group.parentPositionIdentifier)
        {
         g_hedgingLifecycleLock=true;
         g_pyramidReady=false;
         PrintFormat("FLIPDEMON PORTFOLIO PYRAMID BLOCKED: parent campaign record missing or stale symbol=%s id=%I64u.",
                     group.symbol,group.parentPositionIdentifier);
         return(false);
        }

      datetime closedBar=iTime(group.symbol,PERIOD_H1,1);
      if(closedBar<=0 || campaign.lastTriggerBarTime==closedBar)
         continue;

      SAxPortfolioSymbolSnapshot snapshot;
      if(!g_multiSymbolPortfolio.GetSnapshot(group.symbol,snapshot) ||
         !snapshot.initialized || !snapshot.directionReady ||
         !snapshot.signalReady || snapshot.score.time<=0 ||
         TimeCurrent()<snapshot.score.time ||
         (TimeCurrent()-snapshot.score.time)>120 ||
         snapshot.spreadPoints<0.0 ||
         snapshot.spreadPoints>InpMaxSpreadPoints)
         continue;
      bool signalAllows=(group.direction==AX_DIR_BUY)?
                        snapshot.allowsBuy:snapshot.allowsSell;
      bool trendAllows=(group.direction==AX_DIR_BUY)?
                       snapshot.trendAllowsBuy:snapshot.trendAllowsSell;
      if(!signalAllows || !trendAllows)
         continue;

      ENUM_AX_DIR closedTrend=AX_DIR_NONE;
      bool crossed=false;
      double atr=0.0;
      if(!g_multiSymbolPyramidEngines.ReadClosedTrend(group.symbol,closedTrend,crossed) ||
         closedTrend!=group.direction ||
         !g_multiSymbolPyramidEngines.ReadClosedAtr(group.symbol,atr) ||
         !MathIsValidNumber(atr) || atr<=0.0)
         continue;

      // Every campaign reads VWAP from its own symbol-owned engine and closed
      // bar. Missing, invalid or neutral VWAP remains a hard block.
      if(InpRequireVWAPDirection)
        {
         double symbolVwap=-1.0;
         string symbolVwapTrend="NEUTRAL";
         datetime vwapBarTime=0;
         if(!g_multiSymbolVwap.Read(group.symbol,InpRegimeTimeframe,
                                    symbolVwap,symbolVwapTrend,vwapBarTime) ||
            vwapBarTime<=0 || symbolVwap<=0.0)
            continue;
         bool vwapAligned=(group.direction==AX_DIR_BUY)?
                          symbolVwapTrend=="BULLISH":
                          symbolVwapTrend=="BEARISH";
         if(!vwapAligned)
            continue;
        }

      MqlTick quote;
      datetime quoteClock=TimeTradeServer();
      if(quoteClock<=0) quoteClock=TimeCurrent();
      if(!SymbolInfoTick(group.symbol,quote) || quote.bid<=0.0 ||
         quote.ask<quote.bid || quote.time<=0 || quoteClock<=0 ||
         quote.time>quoteClock || (quoteClock-quote.time)>5)
         continue;
      double closedClose=iClose(group.symbol,PERIOD_H1,1);
      if(closedClose<=0.0)
         continue;
      double requiredGap=atr*InpPyramidAtrGapMultiplier;
      if(!g_multiSymbolPyramidEngines.TierTriggerReached(
            group.symbol,group.direction,AX_PYRAMID_ATR_GAP,
            group.lastTierFillPrice,quote.bid,quote.ask,requiredGap,closedClose))
         continue;

      if(!PositionSelectByTicket(group.parentTicket) ||
         PositionGetString(POSITION_SYMBOL)!=group.symbol ||
         (ulong)PositionGetInteger(POSITION_MAGIC)!=InpMagicNumber ||
         (ulong)PositionGetInteger(POSITION_IDENTIFIER)!=group.parentPositionIdentifier ||
         PositionGetDouble(POSITION_SL)<=0.0)
        {
         g_hedgingLifecycleLock=true;
         g_pyramidReady=false;
         PrintFormat("FLIPDEMON PORTFOLIO PYRAMID BLOCKED: exact parent position or broker stop unavailable symbol=%s ticket=%I64u.",
                     group.symbol,group.parentTicket);
         return(false);
        }

      double step=SymbolInfoDouble(group.symbol,SYMBOL_VOLUME_STEP);
      double minLot=SymbolInfoDouble(group.symbol,SYMBOL_VOLUME_MIN);
      double maxLot=SymbolInfoDouble(group.symbol,SYMBOL_VOLUME_MAX);
      if(step<=0.0 || minLot<=0.0 || maxLot<minLot)
         continue;
      double pyramidProgression=AxOpportunityPyramidMultiplier(snapshot.score,group.direction);
      if(pyramidProgression<=1.0)
         continue;
      double tierLots=g_multiSymbolPyramidEngines.CalculateTierVolume(
         group.symbol,group.baseTierLots,group.tierCount+1,
         AX_PYRAMID_MULTIPLIER,pyramidProgression,0.0,"");
      if(!MathIsValidNumber(tierLots) || tierLots<=0.0)
         continue;
      tierLots=MathFloor((tierLots+1e-10)/step)*step;
      tierLots=NormalizeDouble(MathMin(tierLots,maxLot),8);
      if(tierLots<minLot || tierLots<=group.lastTierFilledLots+step*0.25)
         continue;

      double grossCapacity=0.0,remainingCapacity=0.0,reservedCapacity=0.0;
      string capacityReason="";
      int capacityAge=(int)MathMax(1,InpExecutionStressMaxSampleAgeSeconds);
      if(!g_adaptiveSurvivalCapacity.CalculateKnownRemainingRiskMoney(
            g_risk,g_afe,g_accountRisk,g_distributedRiskCoordinator,
            (InpExecutionMode==AX_EXEC_LIVE),capacityAge,grossCapacity,
            remainingCapacity,reservedCapacity,capacityReason,
             (InpExecutionMode==AX_EXEC_LIVE),InpPortfolioCorrelationTimeframe,InpPortfolioCorrelationLookback,InpPortfolioCorrelationMinimumSamples))
        {
         if(InpVerboseLogging)
            PrintFormat("FLIPDEMON PORTFOLIO PYRAMID CAPACITY BLOCKED symbol=%s reason=%s",
                        group.symbol,capacityReason);
         continue;
        }

      double price=(group.direction==AX_DIR_BUY)?quote.ask:quote.bid;
      double stop=PositionGetDouble(POSITION_SL);
      SAxPortfolioSymbolSnapshot pyramidSnapshot;
      double pyramidAllocation=0.0;
      string pyramidAllocationReason="";
      if(!g_multiSymbolPortfolio.GetSnapshot(group.symbol,pyramidSnapshot) ||
         !pyramidSnapshot.signalReady || pyramidSnapshot.score.action!=group.direction ||
         !AxCalculateOpportunityAllocation(pyramidSnapshot.score,
                                                pyramidAllocation,pyramidAllocationReason))
         continue;
      double pyramidRiskBudget=remainingCapacity*pyramidAllocation;
      SAxRiskSizingDecision sizing;
      double allowedLots=0.0;
      if(!MathIsValidNumber(pyramidRiskBudget) || pyramidRiskBudget<=0.0 ||
         !g_multiSymbolRiskRegistry.CalculateLotSizeFromMoney(
            group.symbol,price,stop,group.direction,pyramidRiskBudget,
            sizing,allowedLots))
         continue;
      double candidateLots=MathFloor((MathMin(tierLots,allowedLots)+1e-10)/step)*step;
      candidateLots=NormalizeDouble(candidateLots,8);
      if(candidateLots<minLot || candidateLots>maxLot)
         continue;

      int deviation=(int)MathMax(InpDeviationPoints,
                       MathRound(snapshot.spreadPoints*InpDeviationSpreadMultiplier));
      SAxAccountRiskDecision accountDecision;
      string riskReason="";
      if(!g_accountRisk.EvaluateMonetaryWithReservations(
            group.symbol,group.direction,candidateLots,stop,deviation,
            grossCapacity,reservedCapacity,accountDecision,riskReason))
         continue;

      PrintFormat("FLIPDEMON PORTFOLIO PYRAMID CANDIDATE: symbol=%s campaign=%s direction=%s legs=%d tier=%d lots=%.8f basketPnl=%.2f bar=%s riskMoney=%.2f.",
                  group.symbol,group.campaignId,
                  group.direction==AX_DIR_BUY?"BUY":"SELL",
                  group.legCount,group.tierCount+1,candidateLots,
                  group.floatingPnl,TimeToString(closedBar,TIME_DATE|TIME_MINUTES),
                  accountDecision.proposedRiskMoney);
      if(InpEnablePyramidExecution)
        {
         if(AxAttemptPyramidNettingAdd(campaign,candidateLots,closedBar))
            return(true);
         if(g_accountRiskIntegrityLock || g_accountRiskReconciliationPending ||
            g_distributedRecoveryPending || g_campaignIntentRecoveryBlocked ||
            g_portfolioFillReconciliationBlocked || !g_pyramidReady ||
            g_pyramidReconcilePending)
            return(false);
        }
     }
   return(true);
  }

//--- self-tuning: nudges the entry confidence bar from trailing live performance, bounded so ---
//--- it can never widen or narrow the gate beyond the configured min/max multiplier. This is  ---
//--- the only thing adaptive tuning touches - never position size, never risk limits. ---
double AxAdaptiveConfidenceMultiplier(void)
  {
   if(!InpAdaptiveTuning) return(1.0);
   int n = g_autopsy.Count();
   if(n<=0) return(1.0);

   // walk backward from the most recent record, skipping scale-out partials - a partial is a
   // banked slice of a still-open thesis, not a standalone outcome, and would otherwise pad
   // the win rate with guaranteed wins (it only ever fires in profit) and mislead this reading
   int wins=0,counted=0; double netSum=0;
   for(int i=n-1;i>=0 && counted<InpAdaptiveLookbackTrades;i--)
     {
      SAxTradeRecord r;
      if(!g_autopsy.GetRecord(i,r)) continue;
      if(r.isPartial) continue;
      double campaignNet=0.0;
      bool campaignClosed=false;
      if(!g_autopsy.GetCampaignNetProfit(r.positionIdentifier,campaignNet,campaignClosed) ||
         !campaignClosed) continue;
      // Only the final row represents a completed campaign. Its outcome includes
      // every partial scale-out plus the final close, net of recorded costs.
      if(campaignNet==0.0) continue;
      if(campaignNet>0.0) wins++;
      netSum+=campaignNet;
      counted++;
     }
   if(counted<10) return(1.0);
   double winRate = 100.0*wins/counted;

   double mult = 1.0;
   if(winRate>=55.0 && netSum>0)      mult = 0.90; // performing well - allow slightly more entries
   else if(winRate<40.0 || netSum<0)  mult = 1.15; // performing poorly - be pickier until it improves

   return(AxClampD(mult,InpAdaptiveMinMultiplier,InpAdaptiveMaxMultiplier));
  }

void AxReconcileExistingPosition(void)
  {
   if(!PositionSelect(_Symbol)) return;
   if((ulong)PositionGetInteger(POSITION_MAGIC)!=InpMagicNumber) return;

   long type = PositionGetInteger(POSITION_TYPE);
   g_posState.ticket            = (ulong)PositionGetInteger(POSITION_TICKET);

   g_positionIdentifier          = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
   g_posState.entryTime          = (datetime)PositionGetInteger(POSITION_TIME);
   g_posState.entryPrice          = PositionGetDouble(POSITION_PRICE_OPEN);
   g_posState.dir                  = (type==POSITION_TYPE_BUY)? AX_DIR_BUY : AX_DIR_SELL;
   g_posState.lots                  = PositionGetDouble(POSITION_VOLUME);
   g_posState.initialSlPrice         = PositionGetDouble(POSITION_SL);
   g_posState.initialTpPrice          = PositionGetDouble(POSITION_TP);
   // true original (pre-break-even) SL isn't recoverable from position state alone after a
   // restart - approximate with the current SL; only affects the partial-TP R-multiple trigger
   g_posState.originalSlPrice          = g_posState.initialSlPrice;
   g_posState.bestFavorablePrice        = g_posState.entryPrice;
   g_posState.mfeCurrency                = 0;
   g_posState.maeCurrency                 = 0;
   g_posState.entryBuyScore                = 0;
   g_posState.entrySellScore                = 0;
   g_posState.entryConfidence                = 0;
   g_posState.vwapPullbackBullBonus=0.0;
   g_posState.vwapPullbackBearBonus=0.0;
   g_posState.overnightBiasBullBonus=0.0;
   g_posState.overnightBiasBearBonus=0.0;
   g_posState.twinContinuationBullBonus=0.0;
   g_posState.twinContinuationBearBonus=0.0;
   g_posState.entryRegime                     = AX_REGIME_UNSAFE;
   g_posState.entryReason                      = "RECONCILED_ON_INIT";
   g_posState.setupId                           = "RESTART_RECOVERED";
   g_posState.campaignId                        = StringFormat("LEGACY_POSITION_%I64u",g_positionIdentifier);
   g_posState.entryModel                         = "UNKNOWN";
   SAxOpenSetupRecord recoveredSetup;
   if(g_restartRecovery.FindByPositionIdentifier(g_positionIdentifier,recoveredSetup))
     {
      if(recoveredSetup.symbol==_Symbol && recoveredSetup.dir==g_posState.dir)
        {
         g_posState.setupId=recoveredSetup.setupId;
         g_posState.campaignId=recoveredSetup.campaignId;
         g_posState.entryModel=recoveredSetup.entryModel;
         g_posState.vwapPullbackBullBonus=recoveredSetup.vwapPullbackBullBonus;
         g_posState.vwapPullbackBearBonus=recoveredSetup.vwapPullbackBearBonus;
         g_posState.overnightBiasBullBonus=recoveredSetup.overnightBiasBullBonus;
         g_posState.overnightBiasBearBonus=recoveredSetup.overnightBiasBearBonus;
         g_posState.twinContinuationBullBonus=recoveredSetup.twinContinuationBullBonus;
         g_posState.twinContinuationBearBonus=recoveredSetup.twinContinuationBearBonus;
        }
      else
        {
         g_recoveryReady=false;
         Print("FLIPDEMON RECOVERY ERROR: persisted strategy attribution does not match the live position; new entries remain blocked.");
        }
     }
   g_posState.entryDealId                        = 0;
   g_posState.vwapStateAtEntry                  = "DATA_UNAVAILABLE";
   g_posState.vpMacdStateAtEntry                = "DATA_UNAVAILABLE";
   g_posState.orderFlowStateAtEntry             = "DATA_UNAVAILABLE";
   g_posState.structureStateAtEntry             = "DATA_UNAVAILABLE";
   g_posState.liquidityStateAtEntry             = "DATA_UNAVAILABLE";
   g_posState.newsStateAtEntry                  = "DATA_UNAVAILABLE";
   g_posState.sessionAtEntry                    = "DATA_UNAVAILABLE";
   g_posState.entrySpreadPts                    = 0;
   g_posState.entrySlippagePts                   = 0;
   g_posState.flipSeq = 0;
   g_posState.active  = true;
   g_posState.modifyFailCount = 0;
   // no live AFE reading exists for a position the EA is re-attaching to after a restart -
   // neutral defaults rather than a fabricated one; the autopsy record for this trade will show them
   g_posState.afeCapitalState   = AX_CAPITAL_NORMAL;
   g_posState.afeRiskOfRuinPct  = 0.0;
   g_posState.afeExpectedValueR = 0.0;
   g_posState.afeWinProbability = 0.5;
   g_posState.afeRiskMultiplier = 1.0;
   g_posState.impactCostPct     = 0.0;
   // no real "VWAP trend at entry" reading exists for a position from before this EA session
   // started - never arm the mechanical exit off a fabricated alignment, default to unarmed
   g_posState.vwapAlignedAtEntry = false;

   // baseline to any OUT deals that already happened on this position before this EA session
   // started (e.g. a partial close from before a restart), so they are never re-reported -
   // and if any such deal exists, a partial must already have fired (the position is still
   // open, so a full close would have left PositionSelect() false above) - never re-arm it
   double rClosePrice=0,rGross=0,rComm=0,rSwap=0,closedVolume=0.0; datetime rTime=0; ulong rLastTicket=0;
   bool priorDealFound = AxFetchCloseFinancials(g_posState.ticket,0,rClosePrice,rGross,rComm,rSwap,rTime,rLastTicket,closedVolume);
   // A history high-water mark is NOT proof that earlier exit deals were durably journaled.
   // This build has no persistent deal-by-deal accounting ledger, so silently baselining those
   // deals can hide partial-close PnL after a restart. Keep the known boundary to avoid double
   // counting already-journaled deals, but fail closed and report the unresolved history explicitly.
   g_posState.lastAccountedDealTicket = rLastTicket;
   g_posState.partialTaken = priorDealFound;
   ulong journalBoundary=g_autopsy.LastAccountedDealTicket(g_positionIdentifier);
   if(priorDealFound && rLastTicket>journalBoundary)
     {
      g_recoveryReady = false;
      PrintFormat("FLIPDEMON RECOVERY ERROR: position %I64u has exit history through deal %I64u but the durable journal only confirms through deal %I64u. Existing position will remain managed; NEW ENTRIES BLOCKED pending accounting reconciliation.",g_posState.ticket,rLastTicket,journalBoundary);
     }
   else if(priorDealFound)
      PrintFormat("FLIPDEMON RECOVERY: historical exit deals through %I64u are covered by journal boundary %I64u.",rLastTicket,journalBoundary);

   g_haveOpenPosition  = true;
  }

// Validate broker-specific order permissions and per-symbol directional volume.
// SYMBOL_VOLUME_LIMIT includes open positions and pending orders in that direction.
bool AxBrokerSymbolOrderPreflight(const string symbol,
                                  const ENUM_AX_DIR direction,const double lots,
                                  string &reason)
  {
   reason="";
   if(direction!=AX_DIR_BUY && direction!=AX_DIR_SELL)
     {
      reason="INVALID_ORDER_DIRECTION";
      return(false);
     }
   if(!MathIsValidNumber(lots) || lots<=0.0)
     {
      reason="INVALID_ORDER_VOLUME";
      return(false);
     }
   long tradeMode=SymbolInfoInteger(symbol,SYMBOL_TRADE_MODE);
   long orderMode=SymbolInfoInteger(symbol,SYMBOL_ORDER_MODE);
   if(tradeMode==SYMBOL_TRADE_MODE_DISABLED || tradeMode==SYMBOL_TRADE_MODE_CLOSEONLY)
     {
      reason="BROKER_SYMBOL_DOES_NOT_ALLOW_NEW_POSITIONS";
      return(false);
     }
   if((orderMode & SYMBOL_ORDER_MARKET)==0)
     {
      reason="BROKER_SYMBOL_MARKET_ORDERS_NOT_ALLOWED";
      return(false);
     }
   if(direction==AX_DIR_BUY && tradeMode==SYMBOL_TRADE_MODE_SHORTONLY)
     {
      reason="BROKER_SYMBOL_SHORT_ONLY";
      return(false);
     }
   if(direction==AX_DIR_SELL && tradeMode==SYMBOL_TRADE_MODE_LONGONLY)
     {
      reason="BROKER_SYMBOL_LONG_ONLY";
      return(false);
     }

   double volumeMin=SymbolInfoDouble(symbol,SYMBOL_VOLUME_MIN);
   double volumeMax=SymbolInfoDouble(symbol,SYMBOL_VOLUME_MAX);
   double volumeStep=SymbolInfoDouble(symbol,SYMBOL_VOLUME_STEP);
   double volumeLimit=SymbolInfoDouble(symbol,SYMBOL_VOLUME_LIMIT);
   double point=SymbolInfoDouble(symbol,SYMBOL_POINT);
   double tickSize=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
   if(!MathIsValidNumber(volumeMin) || !MathIsValidNumber(volumeMax) ||
      !MathIsValidNumber(volumeStep) || !MathIsValidNumber(point) ||
      !MathIsValidNumber(tickSize) || !MathIsValidNumber(volumeLimit) ||
      volumeMin<=0.0 || volumeMax<volumeMin || volumeStep<=0.0 ||
      point<=0.0 || tickSize<=0.0 || volumeLimit<0.0)
     {
      reason="BROKER_SYMBOL_CONTRACT_METADATA_INVALID";
      return(false);
     }
   double gridUnits=lots/volumeStep;
   double gridTolerance=MathMax(0.000001,MathAbs(gridUnits)*0.000000001);
   if(lots<volumeMin-1e-10 || lots>volumeMax+1e-10 ||
      MathAbs(gridUnits-MathRound(gridUnits))>gridTolerance)
     {
      reason="ORDER_VOLUME_OUTSIDE_BROKER_MIN_MAX_STEP";
      return(false);
     }

   if(volumeLimit>0.0)
     {
      double directionalVolume=0.0;
      for(int i=0;i<PositionsTotal();i++)
        {
         ulong ticket=PositionGetTicket(i);
         if(ticket==0 || PositionGetString(POSITION_SYMBOL)!=symbol) continue;
         long type=PositionGetInteger(POSITION_TYPE);
         if((direction==AX_DIR_BUY && type==POSITION_TYPE_BUY) ||
            (direction==AX_DIR_SELL && type==POSITION_TYPE_SELL))
            directionalVolume+=PositionGetDouble(POSITION_VOLUME);
        }
      for(int i=0;i<OrdersTotal();i++)
        {
         ulong ticket=OrderGetTicket(i);
         if(ticket==0 || OrderGetString(ORDER_SYMBOL)!=symbol) continue;
         ENUM_ORDER_TYPE type=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
         bool sameDirection=(direction==AX_DIR_BUY)?
            (type==ORDER_TYPE_BUY_LIMIT || type==ORDER_TYPE_BUY_STOP ||
             type==ORDER_TYPE_BUY_STOP_LIMIT):
            (type==ORDER_TYPE_SELL_LIMIT || type==ORDER_TYPE_SELL_STOP ||
             type==ORDER_TYPE_SELL_STOP_LIMIT);
         if(sameDirection)
            directionalVolume+=OrderGetDouble(ORDER_VOLUME_CURRENT);
        }
      if(directionalVolume+lots>volumeLimit+MathMax(volumeStep*0.000001,1e-10))
        {
         reason=StringFormat("BROKER_SYMBOL_DIRECTIONAL_VOLUME_LIMIT %.8f + %.8f > %.8f",
                             directionalVolume,lots,volumeLimit);
         return(false);
        }
     }
   return(true);
  }

// Chart-symbol compatibility wrapper for existing single-symbol callers.
bool AxBrokerSymbolOrderPreflight(const ENUM_AX_DIR direction,const double lots,
                                  string &reason)
  {
   return(AxBrokerSymbolOrderPreflight(_Symbol,direction,lots,reason));
  }

//====================================================================
// BROKER / SYMBOL CAPABILITY DIAGNOSTICS
// Runtime metadata is authoritative; broker names are never used as an allowlist.
// Unsupported or invalid symbol properties must be visible before trading is considered.
//====================================================================
bool AxLogBrokerCompatibility(void)
  {
   string company=AccountInfoString(ACCOUNT_COMPANY);
   string server=AccountInfoString(ACCOUNT_SERVER);
   string currency=AccountInfoString(ACCOUNT_CURRENCY);
   long leverage=AccountInfoInteger(ACCOUNT_LEVERAGE);
   long marginMode=AccountInfoInteger(ACCOUNT_MARGIN_MODE);
   long accountTradeMode=AccountInfoInteger(ACCOUNT_TRADE_MODE);

   if(!SymbolSelect(_Symbol,true))
     {
      PrintFormat("FLIPDEMON BROKER ERROR: unable to select symbol '%s' in Market Watch; entries must remain blocked.",_Symbol);
      return(false);
     }

   long digits=SymbolInfoInteger(_Symbol,SYMBOL_DIGITS);
   long tradeMode=SymbolInfoInteger(_Symbol,SYMBOL_TRADE_MODE);
   long executionMode=SymbolInfoInteger(_Symbol,SYMBOL_TRADE_EXEMODE);
   long fillingMode=SymbolInfoInteger(_Symbol,SYMBOL_FILLING_MODE);
   long orderMode=SymbolInfoInteger(_Symbol,SYMBOL_ORDER_MODE);
   long stopsLevel=SymbolInfoInteger(_Symbol,SYMBOL_TRADE_STOPS_LEVEL);
   long freezeLevel=SymbolInfoInteger(_Symbol,SYMBOL_TRADE_FREEZE_LEVEL);
   long swapMode=SymbolInfoInteger(_Symbol,SYMBOL_SWAP_MODE);
   double point=SymbolInfoDouble(_Symbol,SYMBOL_POINT);
   double tickSize=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE);
   double tickValue=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_VALUE);
   double tickValueProfit=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_VALUE_PROFIT);
   double tickValueLoss=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_VALUE_LOSS);
   double contractSize=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_CONTRACT_SIZE);
   double volumeMin=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN);
   double volumeMax=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MAX);
   double volumeStep=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   double volumeLimit=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_LIMIT);
   double swapLong=SymbolInfoDouble(_Symbol,SYMBOL_SWAP_LONG);
   double swapShort=SymbolInfoDouble(_Symbol,SYMBOL_SWAP_SHORT);
   double bid=0.0,ask=0.0,spreadPoints=0.0;
   MqlTick quote;
   if(SymbolInfoTick(_Symbol,quote))
     {
      bid=quote.bid;
      ask=quote.ask;
      if(point>0.0 && ask>=bid && bid>0.0) spreadPoints=(ask-bid)/point;
     }

   PrintFormat("FLIPDEMON BROKER: company='%s' server='%s' terminal_build=%d account_currency='%s' leverage=1:%I64d margin_mode=%I64d account_trade_mode=%I64d",
               company,server,(int)TerminalInfoInteger(TERMINAL_BUILD),currency,leverage,marginMode,accountTradeMode);
   PrintFormat("FLIPDEMON SYMBOL: name='%s' digits=%I64d point=%.10g tick_size=%.10g tick_value=%.10g tick_value_profit=%.10g tick_value_loss=%.10g contract_size=%.10g",
               _Symbol,digits,point,tickSize,tickValue,tickValueProfit,tickValueLoss,contractSize);
   PrintFormat("FLIPDEMON SYMBOL RULES: trade_mode=%I64d execution_mode=%I64d filling_flags=%I64d order_flags=%I64d stops_level_points=%I64d freeze_level_points=%I64d volume_min=%.8g volume_max=%.8g volume_step=%.8g volume_limit=%.8g swap_mode=%I64d swap_long=%.8g swap_short=%.8g",
               tradeMode,executionMode,fillingMode,orderMode,stopsLevel,freezeLevel,volumeMin,volumeMax,volumeStep,volumeLimit,swapMode,swapLong,swapShort);
   PrintFormat("FLIPDEMON QUOTE: symbol='%s' bid=%.10g ask=%.10g spread_points=%.2f",
               _Symbol,bid,ask,spreadPoints);

   if(!MathIsValidNumber(point) || point<=0.0 ||
      !MathIsValidNumber(tickSize) || tickSize<=0.0 ||
      !MathIsValidNumber(volumeMin) || volumeMin<=0.0 ||
      !MathIsValidNumber(volumeStep) || volumeStep<=0.0 ||
      !MathIsValidNumber(volumeMax) || volumeMax<volumeMin ||
      !MathIsValidNumber(contractSize) || contractSize<=0.0)
     {
      PrintFormat("FLIPDEMON BROKER ERROR: critical symbol metadata is invalid for '%s'; refusing initialization rather than guessing broker specifications.",_Symbol);
      return(false);
     }

   if(tradeMode==SYMBOL_TRADE_MODE_DISABLED ||
      tradeMode==SYMBOL_TRADE_MODE_CLOSEONLY)
     {
      PrintFormat("FLIPDEMON BROKER ERROR: symbol '%s' does not permit new positions under trade mode %I64d.",_Symbol,tradeMode);
      return(false);
     }
   if((orderMode & SYMBOL_ORDER_MARKET)==0)
     {
      PrintFormat("FLIPDEMON BROKER ERROR: symbol '%s' does not permit market orders.",_Symbol);
      return(false);
     }
   if(!MathIsValidNumber(volumeLimit) || volumeLimit<0.0)
     {
      PrintFormat("FLIPDEMON BROKER ERROR: symbol '%s' has invalid directional volume limit %.8g.",_Symbol,volumeLimit);
      return(false);
     }

   return(true);
  }

//====================================================================
// SPREAD COST INTELLIGENCE
//====================================================================
//--- Additional fail-closed entry filter. Existing absolute spread and risk gates remain intact.
bool AxSpreadCostAllowed(string &reason)
  {
   if(InpGapContinuousExecutionEnabled)
     {
      if(!g_gapMarketCondition.executionConditionsAcceptable)
        {
         reason=g_gapMarketCondition.reason;
         if(InpVerboseLogging)
            PrintFormat("FLIPDEMON GAP CONTINUOUS GATE: blocked (%s), state=%d spread=%.2f baseline=%.2f samples=%d.",
                        reason,(int)g_gapMarketCondition.state,
                        g_gapMarketCondition.currentSpreadPoints,
                        g_gapMarketCondition.baselineSpreadPoints,
                        g_gapMarketCondition.samples);
         return(false);
        }
     }
   if(!InpUseSpreadCostIntelligence) { reason=""; return(true); }
   double point=g_md.Point();
   double atrPoints=(point>0.0) ? g_regime.CurrentAtr()/point : 0.0;
   SAxSpreadCostAssessment assessment;
   bool allowed=g_spreadCost.Assess(g_md.CurrentBid(),g_md.CurrentAsk(),point,
                                    atrPoints,InpEmergencySlPoints,
                                    1.0,g_md.TickSize(),g_md.TickValue(),
                                    InpCommissionPerLot,InpSlippageToleranceBufferPts,
                                    assessment);
   if(!allowed)
     {
      reason=assessment.reason;
      if(InpVerboseLogging)
         PrintFormat("FLIPDEMON SPREAD COST: blocked (%s), spread=%.1f pts, median=%.1f, percentile=%.1f, slip/side=%.1f pts, fillSamples=%d empiricalP95=%s, cost/gross=%.3f, spread/ATR=%.3f",
                     reason,assessment.currentSpreadPts,assessment.medianSpreadPts,
                     assessment.percentileRank,assessment.effectiveSlippagePerSidePts,
                     assessment.empiricalSlippageSamples,
                     assessment.usedEmpiricalSlippage?"yes":"no",
                     assessment.costToGrossRatio,assessment.spreadToAtr);
      return(false);
     }
   reason="";
   return(true);
  }

//====================================================================
// GAP HOUR OBSERVATION
//====================================================================
// Samples broker/account conditions without granting trade permission.
// Reopening classification is based on an observed quote outage followed by
// a fresh quote. It is an observation label, not proof of a broker promotion.
void AxObserveGapHour(void)
  {
   SAxGapObservation observation;
   ZeroMemory(observation);

   MqlTick quote;
   bool quoteOk=SymbolInfoTick(_Symbol,quote) &&
                quote.bid>0.0 && quote.ask>=quote.bid &&
                quote.time_msc>0;
   datetime serverNow=TimeTradeServer();
   if(serverNow<=0) serverNow=TimeCurrent();
   // quote.time_msc is server-epoch milliseconds, not terminal uptime.
   // Use the same time domain for quote-age validation.
   ulong nowMsc=(ulong)serverNow*1000+999;

   observation.brokerCompany=g_brokerSnapshot.brokerCompany;
   observation.tradeServer=g_brokerSnapshot.tradeServer;
   observation.accountCurrency=g_brokerSnapshot.accountCurrency;
   observation.accountTypeLabel=g_brokerSnapshot.accountProfile;
   observation.symbol=_Symbol;
   observation.serverTime=serverNow;
   observation.quoteAvailable=quoteOk;
   observation.accountLeverage=AccountInfoInteger(ACCOUNT_LEVERAGE);
   observation.leveragePolicy=InpGapUnlimitedLeverageVerified
      ? AX_GAP_LEVERAGE_UNLIMITED_VERIFIED : AX_GAP_LEVERAGE_UNKNOWN;
   observation.unlimitedLeverageVerified=InpGapUnlimitedLeverageVerified;
   observation.leverageEligibilityVerified=InpGapLeverageEligibilityVerified;
   observation.accountTradingAllowed=(AccountInfoInteger(ACCOUNT_TRADE_ALLOWED)!=0);
   observation.expertTradingAllowed=(AccountInfoInteger(ACCOUNT_TRADE_EXPERT)!=0);
   observation.symbolTradingAllowed=(SymbolInfoInteger(_Symbol,SYMBOL_TRADE_MODE)!=SYMBOL_TRADE_MODE_DISABLED &&
                                     SymbolInfoInteger(_Symbol,SYMBOL_TRADE_MODE)!=SYMBOL_TRADE_MODE_CLOSEONLY);
   observation.marketStatus=observation.symbolTradingAllowed
      ? AX_GAP_MARKET_OPEN : AX_GAP_MARKET_CLOSED;

   observation.commissionPerLotRoundTrip=InpCommissionPerLot;
   observation.commissionVerified=InpGapCommissionScheduleVerified;
   observation.executionTelemetryVerified=(g_executionLatency.OrderSampleCount()>0 &&
                                            g_spreadCost.FillSlippageSampleCount()>0);
   observation.confirmedFillSamples=g_spreadCost.FillSlippageSampleCount();
   observation.orderLatencyP50Us=g_executionLatency.OrderPercentile(0.50);
   observation.orderLatencyP95Us=g_executionLatency.OrderPercentile(0.95);
   observation.orderLatencyP99Us=g_executionLatency.OrderPercentile(0.99);
   double entrySlipP95=0.0;
   double exitSlipP95=0.0;
   if(g_spreadCost.FillSlippagePercentile(0.95,entrySlipP95))
      observation.entrySlippagePoints=entrySlipP95;
   if(g_spreadCost.ExitSlippagePercentile(0.95,exitSlipP95))
      observation.exitSlippagePoints=exitSlipP95;
   observation.brokerMaxOrderVolume=g_brokerSnapshot.volumeMaximum;
   observation.brokerMinOrderVolume=g_brokerSnapshot.volumeMinimum;
   observation.brokerVolumeStep=g_brokerSnapshot.volumeStep;
   observation.brokerVolumeLimit=g_brokerSnapshot.volumeLimit;
   // MT5 has no universal property for broker-wide open-position or request-rate caps.
   // Leave these unknown until verified from broker documentation or measured limits.
   observation.brokerMaxOpenPositions=0;
   observation.brokerMaxPendingOrders=0;
   observation.brokerMaxRequestsPerSecond=0;
   observation.brokerOrderLimitsVerified=false;

   double equity=AccountInfoDouble(ACCOUNT_EQUITY);
   observation.freeMargin=AccountInfoDouble(ACCOUNT_MARGIN_FREE);
   observation.requiredMargin=0.0;
   observation.marginCalculationVerified=false;
   observation.referenceVolumeLots=g_brokerSnapshot.volumeMinimum;
   observation.grossNotional=0.0;
   observation.effectiveLeverage=0.0;
   string profitCurrency=SymbolInfoString(_Symbol,SYMBOL_CURRENCY_PROFIT);
   double contractSize=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_CONTRACT_SIZE);
   if(quoteOk && equity>0.0 && contractSize>0.0 &&
      observation.referenceVolumeLots>0.0 &&
      profitCurrency!="" && profitCurrency==observation.accountCurrency)
     {
      double midPrice=(quote.bid+quote.ask)*0.5;
      observation.grossNotional=contractSize*observation.referenceVolumeLots*midPrice;
      if(MathIsValidNumber(observation.grossNotional) && observation.grossNotional>0.0)
         observation.effectiveLeverage=observation.grossNotional/equity;
     }
   if(quoteOk && observation.referenceVolumeLots>0.0)
     {
      double required=0.0;
      if(OrderCalcMargin(ORDER_TYPE_BUY,_Symbol,observation.referenceVolumeLots,
                         quote.ask,required) &&
         MathIsValidNumber(required) && required>=0.0)
        {
         observation.requiredMargin=required;
         observation.marginCalculationVerified=true;
        }
     }

   if(quoteOk)
     {
      observation.bid=quote.bid;
      observation.ask=quote.ask;
      observation.point=SymbolInfoDouble(_Symbol,SYMBOL_POINT);
      observation.quoteTimeMsc=quote.time_msc;

      bool fresh=((nowMsc>=(ulong)quote.time_msc) &&
                  (nowMsc-(ulong)quote.time_msc)<=(ulong)InpGapQuoteFreshnessMs);
      if(fresh)
        {
         bool reopening=false;
         if(g_gapLastQuoteTimeMsc>0 &&
            quote.time_msc>g_gapLastQuoteTimeMsc &&
            (quote.time_msc-g_gapLastQuoteTimeMsc)>=(long)InpGapReopenStaleSeconds*1000)
           {
            reopening=true;
            g_gapReopenUntil=serverNow+InpGapReopenObservationSeconds;
           }
         if(g_gapReopenUntil>serverNow) reopening=true;
         observation.window=reopening
            ? AX_GAP_WINDOW_MARKET_REOPEN : AX_GAP_WINDOW_REGULAR_SESSION;
         observation.marketStatus=reopening
            ? AX_GAP_MARKET_REOPENING : AX_GAP_MARKET_OPEN;
         // This verifies the observed classification only. It does not certify
         // that the broker advertises a special Gap Hour product or promotion.
         observation.brokerWindowVerified=true;
         g_gapLastQuoteTimeMsc=quote.time_msc;
        }
     }

   observation.executionCostAssessmentVerified=false;
   observation.executionCostAcceptable=false;
   if(quoteOk && observation.point>0.0 && g_regime.CurrentAtr()>0.0)
     {
      SAxSpreadCostAssessment assessment;
      double atrPoints=g_regime.CurrentAtr()/observation.point;
      bool costOk=g_spreadCost.Assess(quote.bid,quote.ask,observation.point,
                                      atrPoints,InpEmergencySlPoints,
                                      observation.referenceVolumeLots,
                                      SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE),
                                      SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_VALUE),
                                      InpCommissionPerLot,InpSlippageToleranceBufferPts,
                                      assessment);
      observation.executionCostAssessmentVerified=
         (assessment.status==AX_SCI_READY || assessment.status==AX_SCI_COST_TOO_HIGH);
      observation.executionCostAcceptable=costOk;
      observation.observedRoundTripCost=assessment.estimatedRoundTripCost;
      observation.expectedGrossProfit=assessment.expectedGrossProfit;
     }

   ENUM_AX_GAP_STATE previousState=g_gapSnapshot.state;
   ENUM_AX_GAP_WINDOW previousWindow=g_gapSnapshot.window;
   string previousReason=g_gapSnapshot.reason;
   g_gapIntelligence.Evaluate(observation,nowMsc,g_gapSnapshot);

   int analysisInterval=(int)MathMax(1,InpGapObservationIntervalSeconds);
   if(g_gapAnalyticsReady &&
      (g_gapLastAnalysisTime==0 || serverNow-g_gapLastAnalysisTime>=analysisInterval))
     {
      if(g_gapAnalytics.Record(observation,g_gapSnapshot))
         g_gapLastAnalysisTime=serverNow;
     }

   int summaryInterval=(int)MathMax(60,InpGapAnalyticsSummaryIntervalSeconds);
   if(g_gapAnalyticsReady &&
      (g_gapLastSummaryTime==0 || serverNow-g_gapLastSummaryTime>=summaryInterval))
     {
      if(g_gapAnalytics.WriteSummary(serverNow))
         g_gapLastSummaryTime=serverNow;
     }

   int journalInterval=(int)MathMax(1,InpGapObservationIntervalSeconds);
   if(g_gapJournalReady &&
      (g_gapLastJournalTime==0 || serverNow-g_gapLastJournalTime>=journalInterval))
     {
      if(!g_gapJournal.Record(observation,g_gapSnapshot))
        {
         g_gapJournalReady=false;
         Print("AUTOPSY X GAP JOURNAL: persistence failed; observation remains in memory only.");
        }
      else
         g_gapLastJournalTime=serverNow;
     }
   if(InpVerboseLogging &&
      (g_gapSnapshot.state!=previousState ||
       g_gapSnapshot.window!=previousWindow ||
       g_gapSnapshot.reason!=previousReason))
      PrintFormat("AUTOPSY X GAP HOUR: state=%d window=%d market=%d symbol=%s spread=%.5f leverage=1:%I64d margin=%.5f free=%.2f commission_verified=%s costs_verified=%s reason=%s",
                  (int)g_gapSnapshot.state,(int)g_gapSnapshot.window,
                  (int)g_gapSnapshot.marketStatus,_Symbol,
                  g_gapSnapshot.spreadPoints,g_gapSnapshot.accountLeverage,
                  g_gapSnapshot.requiredMargin,g_gapSnapshot.freeMargin,
                  g_gapSnapshot.commissionVerified?"yes":"no",
                  g_gapSnapshot.executionCostAssessmentVerified?"yes":"no",
                  g_gapSnapshot.reason);
   // 'ready' is intentionally observational. No entry, batch, or risk gate
   // consumes it until a separately reviewed integration is approved.
  }

//====================================================================
// LIFECYCLE
//====================================================================

// Run shadow inference independently for every configured portfolio symbol.
// The engine checks each symbol's closed-bar timestamp and only infers once
// per new completed bar. Predictions are logged, never passed to the scorer.
void AxUpdateOnnxShadowPortfolio(void)
  {
   if(!InpEnableOnnxShadowInference || !g_onnxIntelligence.IsReady())
      return;

   string symbols[];
   int count=0;
   if(StringLen(InpPortfolioSymbols)==0)
     {
      if(ArrayResize(symbols,1)!=1) return;
      symbols[0]=_Symbol;
      count=1;
     }
   else
     {
      string tokens[];
      ushort separator=StringGetCharacter(",",0);
      int tokenCount=StringSplit(InpPortfolioSymbols,separator,tokens);
      if(tokenCount<=0) return;
      if(ArrayResize(symbols,tokenCount)!=tokenCount) return;
      for(int i=0;i<tokenCount;i++)
        {
         string symbol=tokens[i];
         StringTrimLeft(symbol);
         StringTrimRight(symbol);
         if(symbol=="") continue;
         bool duplicate=false;
         for(int j=0;j<count;j++)
            if(symbols[j]==symbol) duplicate=true;
         if(duplicate) continue;
         symbols[count++]=symbol;
        }
     }

   for(int i=0;i<count;i++)
     {
      string symbol=symbols[i];
      if(symbol=="") continue;
      SAxOnnxPrediction prediction;
      if(g_onnxIntelligence.PredictClosedBar(symbol,InpRegimeTimeframe,prediction))
        {
         if(InpVerboseLogging)
            PrintFormat("AUTOPSY X ONNX SHADOW: symbol=%s tf=%d bar=%s up_10=%.4f up_20=%.4f version=%s",
                        symbol,(int)InpRegimeTimeframe,
                        TimeToString(prediction.barTime,TIME_DATE|TIME_MINUTES),
                        prediction.directionUp10Probability,
                        prediction.directionUp20Probability,
                        prediction.modelVersion);
        }
      else if(InpVerboseLogging)
         PrintFormat("AUTOPSY X ONNX SHADOW UNAVAILABLE: symbol=%s tf=%d reason=%s",
                     symbol,(int)InpRegimeTimeframe,prediction.reason);
     }
  }

int AxConfiguredPortfolioSymbolCount(void)
  {
   string configured=InpPortfolioSymbols;
   if(StringLen(configured)==0) return(1);
   string tokens[];
   ushort separator=StringGetCharacter(",",0);
   int tokenCount=StringSplit(configured,separator,tokens);
   if(tokenCount<=0) return(1);
   string uniqueSymbols[];
   int uniqueCount=0;
   for(int i=0;i<tokenCount;i++)
     {
      string symbol=tokens[i];
      StringTrimLeft(symbol);
      StringTrimRight(symbol);
      if(symbol=="") continue;
      bool duplicate=false;
      for(int j=0;j<uniqueCount;j++)
         if(uniqueSymbols[j]==symbol) duplicate=true;
      if(duplicate) continue;
      int next=uniqueCount+1;
      if(ArrayResize(uniqueSymbols,next)!=next) return(1);
      uniqueSymbols[uniqueCount++]=symbol;
     }
   return(uniqueCount>0?uniqueCount:1);
  }


bool AxRefreshPeriodCashFlowBaselines(void)
  {
   if(!g_accountFlipCapitalLedgerV2ShadowReady ||
      !g_accountFlipCapitalLedgerV2.IsActiveJournalLoaded())
     {
      g_risk.SetPeriodCashFlows(0,0,0.0,0,0,0.0,false);
      g_multiSymbolRiskRegistry.SetPeriodCashFlows(0,0,0.0,0,0,0.0,false);
      return(false);
     }
   datetime now=TimeCurrent();
   if(now<=0)
     {
      g_risk.SetPeriodCashFlows(0,0,0.0,0,0,0.0,false);
      g_multiSymbolRiskRegistry.SetPeriodCashFlows(0,0,0.0,0,0,0.0,false);
      return(false);
     }
   MqlDateTime dt; TimeToStruct(now,dt);
   datetime dayStart=now-(dt.hour*3600+dt.min*60+dt.sec);
   datetime weekStart=dayStart-((dt.day_of_week+6)%7)*86400;
   datetime dayCapturedAt=g_risk.DayBaselineCapturedAt();
   datetime weekCapturedAt=g_risk.WeekBaselineCapturedAt();
   double dayFlows=0.0,weekFlows=0.0;
   bool ready=(dayCapturedAt>0 && weekCapturedAt>0) &&
              g_accountFlipCapitalLedgerV2.NetBalanceCashFlowsSince(dayCapturedAt+1,dayFlows) &&
              g_accountFlipCapitalLedgerV2.NetBalanceCashFlowsSince(weekCapturedAt+1,weekFlows) &&
              MathIsValidNumber(dayFlows) && MathIsValidNumber(weekFlows);
   g_risk.SetPeriodCashFlows(dayStart,dayCapturedAt,dayFlows,weekStart,weekCapturedAt,weekFlows,ready);
   g_multiSymbolRiskRegistry.SetPeriodCashFlows(dayStart,dayCapturedAt,dayFlows,weekStart,weekCapturedAt,weekFlows,ready);
   if(!ready) Print("FLIPDEMON CASH-FLOW NORMALIZATION unavailable; risk gates remain fail-closed.");
   return(ready);
  }

int OnInit(void)
  {
   if(InpEnableOnnxShadowInference)
     {
      if(!g_onnxIntelligence.InitFromFile(InpOnnxModelFile,AX_ONNX_MODEL_VERSION))
         Print("AUTOPSY X ONNX: model unavailable or incompatible; continuing without inference. Core EA initialization is unaffected.");
     }
   if(InpEnableOpenAIAdvisory)
     {
      if(InpOpenAIRefreshSeconds<=0 || InpOpenAIPollSeconds<=0 ||
         !g_openAiBridge.Configure(InpOpenAIBridgeUrl,InpOpenAIBridgeKey,
                                  InpOpenAIRequestTimeoutMs))
         PrintFormat("AUTOPSY X GPT ADVISORY DISABLED: invalid bridge configuration (%s). Trading policy is unchanged.",
                     g_openAiBridge.LastReason());
      else
        {
         g_openAiReady=true;
         Print("AUTOPSY X GPT ADVISORY configured. Results are observational only; local execution gates remain authoritative.");
        }
     }
   // Configure the account-wide calculator before startup reconciliation or any Scan call.

   // Account-wide order approval is serialized across every FLIPDEMON instance
   // attached to this MT5 terminal. Separate terminals require an external coordinator.
   if(!g_accountRiskCoordinator.Init())
     {
      Print("FLIPDEMON: account risk coordinator initialization failed; refusing to start.");
      return(INIT_FAILED);
     }

   // No broker-name allowlist is used. Broker names are descriptive metadata; each configured portfolio symbol receives its own capability and order preflight.
   // Account-wide capability is separated from the chart symbol. A portfolio
   // instance may be attached to any chart, so every configured market is
   // validated by its own adapter and broker preflight instead of inheriting
   // the chart symbol's metadata.
   bool multiSymbolUniverseRequested=(AxConfiguredPortfolioSymbolCount()>1);
   if(multiSymbolUniverseRequested)
     {
      if(!g_brokerCompatibility.CaptureAccountOnly(g_brokerSnapshot))
        {
         PrintFormat("FLIPDEMON UBCE: account capability snapshot failed closed (%s).",
                     g_brokerSnapshot.validationReason);
         return(INIT_FAILED);
        }
      g_brokerCompatibility.Log(g_brokerSnapshot);
      Print("FLIPDEMON UBCE: multi-symbol mode uses account-level capability capture; each portfolio symbol is validated independently.");
     }
   else
     {
      if(!g_brokerCompatibility.Capture(_Symbol,g_brokerSnapshot))
        {
         PrintFormat("FLIPDEMON UBCE: compatibility snapshot failed closed (%s).",
                     g_brokerSnapshot.validationReason);
         return(INIT_FAILED);
        }
      g_brokerCompatibility.Log(g_brokerSnapshot);
      // Retain detailed diagnostics and stricter single-symbol preflight.
      if(!AxLogBrokerCompatibility())
         return(INIT_FAILED);
     }

   // Unsupported position-management models must block LIVE execution, not analysis.
   // ANALYSIS_ONLY sends no broker orders and must remain attachable for observation,
   // diagnostics and research on hedging/exchange accounts.
   if(InpExecutionMode==AX_EXEC_LIVE &&
      g_brokerSnapshot.positionManagementCapability!=AX_CAPABILITY_SUPPORTED)
     {
      PrintFormat("AUTOPSY X: LIVE execution refused because position lifecycle is unsupported (%s). Analysis-only attachment remains available.",
                  g_brokerSnapshot.positionManagementReason);
      return(INIT_FAILED);
     }
   if(InpExecutionMode!=AX_EXEC_LIVE &&
      g_brokerSnapshot.positionManagementCapability!=AX_CAPABILITY_SUPPORTED)
      PrintFormat("AUTOPSY X: non-live attachment permitted; broker position-management capability remains unsupported (%s). No live execution is enabled.",
                  g_brokerSnapshot.positionManagementReason);

   // Real broker orders require the authenticated cross-terminal coordinator. Analysis and
   // paper modes remain usable without a remote service; LIVE mode fails initialization closed.
   if(InpExecutionMode==AX_EXEC_LIVE)
     {
      string coordinatorInitError;
      if(!g_distributedRiskCoordinator.Init(InpRiskCoordinatorUrl,InpRiskCoordinatorKey,
                                            InpRiskCoordinatorTimeoutMs,_Symbol,InpMagicNumber,
                                            coordinatorInitError))
        {
         PrintFormat("FLIPDEMON DISTRIBUTED RISK: LIVE mode refused (%s).",coordinatorInitError);
         return(INIT_FAILED);
        }
      SAxAccountRiskSnapshot startupRisk;
      bool startupWithinCap=false;
      bool startupSnapshotKnown=(g_accountRisk.Scan(startupRisk) && startupRisk.exposureKnown);
      if(startupSnapshotKnown)
         startupSnapshotKnown=AxStampAdaptiveSurvivalBudget(startupRisk,coordinatorInitError);
      if(!startupSnapshotKnown)
        {
         g_distributedRecoveryPending=true;
         g_accountRiskIntegrityLock=true;
         PrintFormat("FLIPDEMON DISTRIBUTED RISK: startup snapshot unavailable; EA remains attached in LOCKED RECOVERY MODE (%s).",
                     startupRisk.failureReason);
        }
      else
        {
         // A prior terminal session may have stopped after the server committed a
         // reservation. Keep the EA attached and retry from OnTimer if recovery is
         // temporarily unavailable. Entry checks remain hard-blocked meanwhile.
         if(!g_distributedRiskCoordinator.RecoverPending(startupRisk,coordinatorInitError))
           {
            g_distributedRecoveryPending=true;
            g_accountRiskIntegrityLock=true;
            PrintFormat("FLIPDEMON DISTRIBUTED RISK: unresolved prior reservation; LOCKED RECOVERY MODE, retrying broker reconciliation (%s).",
                        coordinatorInitError);
           }
         if(!g_distributedRecoveryPending)
           {
            if(!g_distributedRiskCoordinator.Reconcile(startupRisk,startupWithinCap,coordinatorInitError))
              {
               g_distributedRecoveryPending=true;
               g_accountRiskIntegrityLock=true;
               PrintFormat("FLIPDEMON DISTRIBUTED RISK: startup central reconciliation unavailable; LOCKED RECOVERY MODE (%s).",
                           coordinatorInitError);
              }
            else if(!startupWithinCap)
              {
               g_accountRiskIntegrityLock=true;
               Print("FLIPDEMON DISTRIBUTED RISK: broker exposure is above the account risk budget; existing positions remain managed, new entries locked.");
              }
            else
               Print("FLIPDEMON DISTRIBUTED RISK: authenticated broker snapshot reconciled; LIVE entries may request reservations.");
           }
        }
     }

   // demo execution is typically near-instant with near-zero slippage - it will not surface the
   // live-only problems this EA specifically defends against (spread spikes, slow fills, real
   // slippage). Detected once here purely to label the dashboard/log honestly; behavior itself
   // doesn't branch on it - the execution-quality circuit breaker runs unconditionally and simply
   // won't have much to react to on a demo feed.
   long tradeMode = AccountInfoInteger(ACCOUNT_TRADE_MODE);
   g_isLiveAccount = (tradeMode==ACCOUNT_TRADE_MODE_REAL);
   PrintFormat("AUTOPSY X: account mode = %s",g_isLiveAccount?"LIVE":(tradeMode==ACCOUNT_TRADE_MODE_CONTEST?"CONTEST":"DEMO"));

   if(!g_md.Init(_Symbol))
     {
      Print("AUTOPSY X: failed to initialize market data for ",_Symbol);
      return(INIT_FAILED);
     }
   string portfolioSymbols=InpPortfolioSymbols;
   if(StringLen(portfolioSymbols)==0) portfolioSymbols=_Symbol;
   if(!g_multiSymbolPortfolio.Init(portfolioSymbols,InpPrecisionTimeframe,
                                   InpRegimeTimeframe,InpStructuralMomentumTimeframe,
                                   InpMinScoreToAct,InpMinGapToAct,InpMinConfidenceToEnter,
                                   InpPrecisionMinBodyRatio,InpPrecisionMinRangeAtr,
                                   InpPrecisionCloseLocation,InpEnableMarketSnapshots,InpMagicNumber,
                                   InpEnableStructuralMomentumIntelligence,
                                   InpStructuralMomentumScoreWeight))
     {
      PrintFormat("AUTOPSY X MULTI-SYMBOL SCAN: initialization failed (%s).",g_multiSymbolPortfolio.LastError());
      return(INIT_FAILED);
     }

   // Every configured symbol receives its own durable pre-order intent journal.
   // An order must never be submitted unless its PREPARE record can be flushed
   // and later reconciled against exact broker order/deal history.
   g_multiSymbolCampaignIntentReady=
      g_multiSymbolCampaignIntentRegistry.Init(portfolioSymbols,InpMagicNumber);
   if(!g_multiSymbolCampaignIntentReady)
      PrintFormat("FLIPDEMON CAMPAIGN INTENT ERROR: portfolio intent journals unavailable (%s); execution must remain locked.",
                  g_multiSymbolCampaignIntentRegistry.FailureReason());
   else
     {
      int intentBound=0,intentRejected=0,intentAmbiguous=0;
      if(!g_multiSymbolCampaignIntentRegistry.ReconcilePreparedOrders(
            0,intentBound,intentRejected,intentAmbiguous))
         g_multiSymbolCampaignIntentReady=false;
      PrintFormat("FLIPDEMON PORTFOLIO INTENT RECOVERY: ready=%s bound=%d rejected=%d ambiguous=%d unresolved=%d reason=%s",
                  g_multiSymbolCampaignIntentReady?"YES":"NO",
                  intentBound,intentRejected,intentAmbiguous,
                  g_multiSymbolCampaignIntentRegistry.PreparedIntentCount(),
                  g_multiSymbolCampaignIntentRegistry.FailureReason());
     }
   string dealJournalSymbols=portfolioSymbols;
   if(!g_campaignDealFillJournal.Init(InpMagicNumber,dealJournalSymbols))
     {
      g_multiSymbolCampaignIntentReady=false;
      Print("FLIPDEMON DEAL FILL JOURNAL ERROR: durable per-deal ledger unavailable; portfolio entry recovery locked.");
     }
   g_campaignIntentRecoveryBlocked=
      (!g_multiSymbolCampaignIntentReady ||
       !g_campaignDealFillJournal.IsReady() ||
       g_multiSymbolCampaignIntentRegistry.HasUnresolvedIntent());
   // Prepare an isolated broker adapter for every configured symbol. This does not
   // authorize multi-symbol trading: signal, risk, campaign and exit orchestration
   // must also be symbol-scoped before the execution-mode guard can be removed.
   if(!g_multiSymbolExecutionRouter.Init(portfolioSymbols,InpMagicNumber,
                                          InpDeviationPoints,InpMaxExecRetries))
     {
      string adapterFailure=g_multiSymbolExecutionRouter.FailureReason();
      PrintFormat("FLIPDEMON MULTI-SYMBOL EXECUTION ADAPTER UNAVAILABLE: %s",
                  adapterFailure);
      g_multiSymbolExecutionRouter.Release();
      // ANALYSIS_ONLY must still be able to scan symbols whose broker execution
      // policy is unavailable. PAPER/LIVE remain blocked by the portfolio guard.
     }
   // A single configured symbol that differs from the chart symbol is not a
   // valid execution universe for this chart-bound decision funnel. Without this
   // check the EA could scan one selected market while trading the chart market.
   if(g_multiSymbolPortfolio.SymbolCount()==1 &&
      InpExecutionMode!=AX_EXEC_ANALYSIS_ONLY &&
      !g_multiSymbolPortfolio.ContainsSymbol(_Symbol))
     {
      PrintFormat("FLIPDEMON EXECUTION BLOCKED: chart symbol %s is outside the configured portfolio universe. Select the chart symbol or use ANALYSIS_ONLY for off-chart scanning.",_Symbol);
      g_multiSymbolExecutionRouter.Release();
      g_multiSymbolPortfolio.Release();
      return(INIT_FAILED);
     }
   // PAPER has an independent virtual-fill journal and campaign manager. It
   // never calls CTrade, OrderSend or the broker execution router.
   if(InpExecutionMode==AX_EXEC_PAPER)
     {
      if(!g_multiSymbolPaperExecution.Init(portfolioSymbols,InpMagicNumber) ||
         !g_multiSymbolPaperExecution.IsPersisting())
        {
         PrintFormat("FLIPDEMON MULTI-SYMBOL PAPER INIT FAILED: durable virtual campaign journal unavailable (%s).",
                     g_multiSymbolPaperExecution.FailureReason());
         g_multiSymbolExecutionRouter.Release();
         g_multiSymbolPortfolio.Release();
         return(INIT_FAILED);
        }
      PrintFormat("FLIPDEMON MULTI-SYMBOL PAPER READY: symbols=%s active_campaigns=%d journal=%s. Virtual fills only; no broker orders.",
                  portfolioSymbols,g_multiSymbolPaperExecution.ActiveCount(),
                  g_multiSymbolPaperExecution.FileName());
     }
   if(InpExecutionMode==AX_EXEC_LIVE && !g_multiSymbolExecutionRouter.IsReady())
     {
      PrintFormat("FLIPDEMON MULTI-SYMBOL LIVE BLOCKED: symbol execution adapters are unavailable (%s).",
                  g_multiSymbolExecutionRouter.FailureReason());
      g_multiSymbolPortfolio.Release();
      return(INIT_FAILED);
     }
   if(InpExecutionMode==AX_EXEC_ANALYSIS_ONLY)
      PrintFormat("AUTOPSY X MULTI-SYMBOL SCAN: contexts=%d direction_ready=%d symbols=%s. ANALYSIS_ONLY, no broker orders.",
                  g_multiSymbolPortfolio.SymbolCount(),g_multiSymbolPortfolio.ReadyCount(),portfolioSymbols);
   else if(InpExecutionMode==AX_EXEC_PAPER)
      PrintFormat("AUTOPSY X MULTI-SYMBOL PAPER: contexts=%d direction_ready=%d symbols=%s. Durable virtual fills and full-campaign exits are active.",
                  g_multiSymbolPortfolio.SymbolCount(),g_multiSymbolPortfolio.ReadyCount(),portfolioSymbols);
   else
      PrintFormat("AUTOPSY X MULTI-SYMBOL LIVE: contexts=%d direction_ready=%d symbols=%s. Broker execution, monetary sizing, reservations, durable intents and ticket-owned lifecycle are enabled.",
                  g_multiSymbolPortfolio.SymbolCount(),g_multiSymbolPortfolio.ReadyCount(),portfolioSymbols);
   // Snapshot export is observational. Failure to open the file must never alter execution eligibility.
   if(!g_marketSnapshotRecorder.Init(_Symbol,InpMagicNumber,InpEnableMarketSnapshots))
      Print("AUTOPSY X SNAPSHOT: recorder unavailable; strategy continues without snapshot export.");
   bool mtfMaReady=false;
   if(InpEnableMultiTimeframeMA)
     {
      mtfMaReady=g_multiTimeframeMA.Configure(_Symbol,PERIOD_M15,PERIOD_H1,PERIOD_H4,
                                               InpMultiTimeframeMAPeriod,
                                               InpMultiTimeframeMAHistoryBars);
      if(mtfMaReady) g_multiTimeframeMA.Update();
      PrintFormat("AUTOPSY X MTF MA: %s methods=SMA,EMA,DEMA,TEMA,WMA,VWMA,HMA,LSMA,ALMA,T3 timeframes=M15/H1/H4",
                  mtfMaReady?"READY":"UNAVAILABLE");
     }
   if(InpEnableAdvancedTrendSuite)
     {
      bool shadowReady=g_shadowRiver.ConfigurePoints(InpShadowRiverSensitivityPoints,g_md.Point(),
                                                       InpShadowRiverReversalMultiplier);
      bool alphaReady=g_alphaTrend.Init(_Symbol,InpAdvancedSignalTimeframe,
                                        InpAlphaTrendPeriod,InpAlphaTrendMultiplier);
      bool mfiReady=g_mfi.Init(_Symbol,InpAdvancedSignalTimeframe,InpMfiPeriod);
      bool slingReady=g_slingshot.Init(_Symbol,InpAdvancedSignalTimeframe,
                                       InpSlingshotFastEMA,InpSlingshotSlowEMA);
      bool chandelierReady=g_chandelier.Init(_Symbol,InpAdvancedSignalTimeframe,
                                             InpChandelierLookback,InpChandelierAtrPeriod,
                                             InpChandelierAtrMultiplier);
      bool openCloseReady=g_openCloseCross.Init(_Symbol,InpOpenCloseCrossTimeframe,
                                                InpOpenCloseCrossPeriod);
      if(openCloseReady) openCloseReady=g_openCloseCross.Update(true);
      g_executionFeedback.Configure(0.10);
      g_alphaTrend.Update(true);
      g_mfi.Update(true);
      g_slingshot.Update(true);
      PrintFormat("AUTOPSY X ADVANCED SUITE: ShadowRiver=%s AlphaTrend=%s MFI=%s EMA38/62=%s Chandelier=%s OpenCloseDEMA=%s. Analysis-only.",
                  shadowReady?"READY":"UNAVAILABLE",alphaReady?"READY":"UNAVAILABLE",
                  mfiReady?"READY":"UNAVAILABLE",slingReady?"READY":"UNAVAILABLE",
                  chandelierReady?"READY":"UNAVAILABLE",openCloseReady?"READY":"UNAVAILABLE");
     }
   g_spreadCost.Configure(InpSpreadCostMinSamples,InpSpreadCostMaxCostToGross,
                          InpSpreadCostMaxSpreadToAtr);
   if(!g_spreadCost.BindSymbol(_Symbol))
     {
      PrintFormat("FLIPDEMON EXECUTION CALIBRATION: chart observer could not bind to %s; new entries remain blocked by missing symbol-matched stress evidence.",_Symbol);
      return(INIT_FAILED);
     }
   if(!AxInitPortfolioSpreadCostRegistry(portfolioSymbols))
     {
      Print("FLIPDEMON EXECUTION CALIBRATION: per-symbol spread registry initialization failed; portfolio execution remains locked.");
      return(INIT_FAILED);
     }
   g_gapIntelligence.Configure(InpGapQuoteFreshnessMs);
   g_gapJournalReady=g_gapJournal.Init(_Symbol,InpMagicNumber);
   g_gapAnalyticsReady=g_gapAnalytics.Init(g_brokerSnapshot.brokerCompany,
                                               g_brokerSnapshot.tradeServer,
                                               g_brokerSnapshot.accountProfile,
                                               _Symbol,InpMagicNumber);
   if(!g_gapAnalyticsReady)
      Print("AUTOPSY X GAP ANALYTICS: initialization failed; raw observation journal remains available.");
   if(!g_gapJournalReady)
      Print("AUTOPSY X GAP JOURNAL: daily CSV unavailable; broker observation continues without persistence.");
   else
      PrintFormat("AUTOPSY X GAP JOURNAL: daily CSV ready file=%s",g_gapJournal.FileName());
   g_executionQualityJournalReady=g_executionQualityJournal.Init(_Symbol,InpMagicNumber);
   if(g_executionQualityJournalReady)
     {
      int restoredEntrySamples=0,restoredExitSamples=0;
      if(g_executionQualityJournal.RestoreRecentSamples(
            g_spreadCost,TimeCurrent(),InpExecutionStressMaxSampleAgeSeconds,
            restoredEntrySamples,restoredExitSamples))
         PrintFormat("FLIPDEMON EXECUTION CALIBRATION: restored recent samples entry=%d exit=%d from %s; stale, future, malformed and foreign rows excluded.",
                     restoredEntrySamples,restoredExitSamples,
                     g_executionQualityJournal.FileName());
      else
         Print("FLIPDEMON EXECUTION CALIBRATION: journal recovery unavailable; in-memory calibration starts empty.");
     }
   bool executionMarkoutReady=g_executionMarkout.Init(_Symbol,InpMagicNumber);
   if(!executionMarkoutReady)
      Print("AUTOPSY X MARKOUT WARNING: fill markout journal unavailable; execution and risk decisions are unchanged.");
   else
      PrintFormat("AUTOPSY X MARKOUT: ready file=%s",g_executionMarkout.FileName());
   if(!AxInitPortfolioExecutionQualityJournals())
      Print("FLIPDEMON EXECUTION CALIBRATION WARNING: one or more symbol journals are unavailable; affected symbols remain blocked until durable evidence is available.");
   if(!g_executionQualityJournalReady)
      Print("FLIPDEMON EXECUTION JOURNAL WARNING: durable execution telemetry unavailable; trading decisions are unchanged.");
   else
      PrintFormat("FLIPDEMON EXECUTION JOURNAL: ready file=%s",g_executionQualityJournal.FileName());
   // This event stream records every configured portfolio symbol, not just
   // the chart symbol. Give the shared CSV an explicit portfolio identity.
   g_iq200TelemetryReady=g_iq200Telemetry.Init("PORTFOLIO",InpMagicNumber);
   if(!g_iq200TelemetryReady)
      Print("AX IQ200 TELEMETRY WARNING: event stream unavailable; execution and risk decisions are unchanged.");
   else
      PrintFormat("AX IQ200 TELEMETRY: schema v1 ready file=%s",g_iq200Telemetry.FileName());
   if(!g_regime.Init(_Symbol,InpRegimeTimeframe))
     {
      Print("AUTOPSY X: failed to initialize regime engine (ATR handle)");
      return(INIT_FAILED);
     }
   if(!g_regimeHtf.Init(_Symbol,InpHtfTimeframe))
     {
      Print("AUTOPSY X: failed to initialize HTF regime engine (ATR handle)");
      return(INIT_FAILED);
     }
   g_reflexiveMetricsReady=g_reflexiveMetrics.Configure(
      InpReflexiveVelocityWindowMs,InpReflexiveMinEfficiency,
      InpReflexiveEquilibriumEfficiency,InpReflexiveMinAtrAcceleration,
      InpReflexiveMinVelocityAtrPerSecond,InpReflexiveMinFlowPersistencePct,
      InpReflexiveMinAbsImbalance,InpReflexiveMinDirectionalCoveragePct,
      InpReflexiveMaxSpreadToAtr,InpReflexiveMinRangeExpansion,
      InpReflexiveRangeLookback);
   if(!g_reflexiveMetricsReady)
      Print("FLIPDEMON REFLEXIVE METRICS: invalid research configuration; snapshot unavailable, existing trading decisions unchanged.");
   g_brokenPegDetectorReady=InpEnableBrokenPegAnalysis &&
      g_brokenPegDetector.Configure(InpBrokenPegCompressionBars,
         InpBrokenPegMaxCompressionAtr,InpBrokenPegBoundaryToleranceAtr,
         InpBrokenPegBreakoutBufferAtr,InpBrokenPegMinTickVolumeRatio,
         InpBrokenPegMinBodyRatio);
   if(InpEnableBrokenPegAnalysis && !g_brokenPegDetectorReady)
      Print("FLIPDEMON BROKEN PEG: invalid configuration; observational detector disabled, trading decisions unchanged.");
   if(InpEnableRegimeClassificationAnalysis)
     {
      g_macroRegime.Configure(60.0,40.0,20,PERIOD_M5,50.0);
      g_regimeIntelligence.Configure(20);
      g_regimeClassifier.Configure(InpRegimePersistenceBars,InpRegimePersistenceStability,
                                   InpRegimePersistenceMomentum,2.0);
      g_volatility.Configure(20.0,80.0,95.0,InpRegimeShockAccelPct);
      g_volatilityReady = g_volatility.Init(_Symbol,InpRegimeTimeframe,
                                             AX_VOL_ATR_PERIOD_DEFAULT,100);
      if(!g_volatilityReady)
         Print("FLIPDEMON REGIME RESEARCH: volatility ATR handle unavailable; R1-R8 output will remain unavailable and order flow is unchanged.");
      if(InpEnableRegimeResearchJournal)
        {
         g_regimeJournalReady=g_regimeJournal.Init(_Symbol,InpRegimeTimeframe);
         if(!g_regimeJournalReady)
            Print("FLIPDEMON REGIME JOURNAL WARNING: research journal unavailable; regime analysis continues without persistence and trade execution is unchanged.");
         else
            PrintFormat("FLIPDEMON REGIME JOURNAL: ready file=%s last_timestamp=%s",
                        g_regimeJournal.FileName(),
                        g_regimeJournal.LastTimestamp()>0 ? TimeToString(g_regimeJournal.LastTimestamp(),TIME_DATE|TIME_MINUTES) : "NONE");
        }
     }
   if(!g_structure.Init(_Symbol,InpRegimeTimeframe,300) ||
      !g_holdingStructureW1.Init(_Symbol,PERIOD_W1,300) ||
      !g_holdingStructureD1.Init(_Symbol,PERIOD_D1,300) ||
      !g_holdingStructureH4.Init(_Symbol,PERIOD_H4,300) ||
      !g_holdingStructureH1.Init(_Symbol,PERIOD_H1,300))
     {
      Print("AUTOPSY X: failed to initialize closed-bar structure readers for swing holding");
      return(INIT_FAILED);
     }
   if(InpEnableStructuralMomentumIntelligence)
     {
      g_structuralMomentumReady=g_structuralMomentum.Init(_Symbol,InpStructuralMomentumTimeframe,InpStructuralMomentumAlerts);
      if(!g_structuralMomentumReady)
         Print("AUTOPSY X STRUCTURAL MOMENTUM: unavailable; existing signal engines remain active.");
     }
   AxUpdateHoldingStructures();
   if(InpEnableDashboardTelemetry &&
      (MQLInfoInteger(MQL_TESTER)!=0 || MQLInfoInteger(MQL_OPTIMIZATION)!=0))
      Print("AUTOPSY X DASHBOARD TELEMETRY: disabled in Strategy Tester/optimization; simulated positions must never enter the live broker dashboard.");
   else if(InpEnableDashboardTelemetry && InpMacroBridgeUrl!="" && InpMacroBridgeKey!="")
     {
      g_dashboardTelemetryReady=g_dashboardTelemetry.Configure(
         InpMacroBridgeUrl,InpMacroBridgeKey,InpDashboardTelemetryTimeoutMs,
         InpDashboardTelemetryRefreshSeconds);
      if(!g_dashboardTelemetryReady)
         PrintFormat("AUTOPSY X DASHBOARD TELEMETRY: publisher disabled (%s).",
                     g_dashboardTelemetry.LastError());
      else
         Print("AUTOPSY X DASHBOARD TELEMETRY: authenticated read-only portfolio publisher ready. Add bridge HTTPS host to MT5 WebRequest allowlist.");
     }
   else if(InpEnableDashboardTelemetry)
      Print("AUTOPSY X DASHBOARD TELEMETRY: waiting for the existing macro bridge URL and bridge key; no telemetry is sent.");

   if(InpMacroBridgeUrl!="" || InpMacroBridgeKey!="")
     {
      if(!g_multiSymbolMacroHolding.Configure(portfolioSymbols,InpMacroBridgeUrl,InpMacroBridgeKey,
            InpMacroRequestTimeoutMs,InpMacroEvidenceMaxAgeSeconds,
            InpMacroMinimumHistorySamples,InpMacroMinimumConfidence))
         PrintFormat("AUTOPSY X MACRO HOLDING: portfolio bridge disabled (%s).",
                     g_multiSymbolMacroHolding.LastError());
      else
         PrintFormat("AUTOPSY X MACRO HOLDING: independent authenticated adapters configured for %d portfolio symbols. Add bridge host to MT5 WebRequest allowlist.",
                     g_multiSymbolMacroHolding.SymbolCount());
     }
   else
      Print("AUTOPSY X MACRO HOLDING: no bridge credentials configured; macro evidence remains neutral and structural holding remains active.");
   if(InpEnablePurePriceActionDiagnostics)
     {
      g_purePriceActionReady=g_purePriceAction.Init(_Symbol,InpRegimeTimeframe,InpPurePriceActionLookback,InpEnablePurePriceActionJournal);
      if(!g_purePriceActionReady)
         Print("AUTOPSY X: pure price-action diagnostics unavailable; no trading decision is affected.");
     }
   if(!g_w1Institutional.Init(_Symbol,260,30))
      PrintFormat("AUTOPSY X: W1 institutional data unavailable at startup; all new directional entries remain blocked (%s).",
                  g_w1Institutional.Summary());
   if(!g_d1Institutional.Init(_Symbol,180,30))
      PrintFormat("AUTOPSY X: D1 institutional data unavailable at startup; all new directional entries remain blocked (%s).",
                  g_d1Institutional.Summary());
   if(InpUsePremiumDiscountEngine && !g_premiumDiscount.Init(_Symbol,180,2))
      Print("AUTOPSY X: premium/discount range history unavailable at startup; location score remains neutral until valid completed-bar ranges form.");
   if(InpUseFvgRetestEngine && !g_fvg.Init(_Symbol,InpFvgTimeframe,InpFvgLookbackBars,
      InpFvgMaxAgeBars,InpFvgMinGapAtr,InpFvgMinDisplacementBodyRatio))
      Print("AUTOPSY X: ICT FVG retest engine unavailable; FVG score contribution remains zero.");
   if(InpUseOrderBlockEngine && !g_orderBlock.Init(_Symbol,InpRegimeTimeframe,
      InpOrderBlockLookbackBars,InpOrderBlockMaxAgeBars,InpOrderBlockOriginSearchBars,
      InpOrderBlockMinDisplacementBodyRatio))
      Print("AUTOPSY X: order block engine unavailable; order-block score contribution remains zero.");
   if(InpEnableMarketMakerModel && !g_marketMakerModel.Init(_Symbol,PERIOD_H4,
      InpMMXMConfirmationTimeframe,InpMMXMMaxOriginAgeBars,
      InpMMXMMinConsolidationBars,InpMMXMMaxConsolidationBars,
      InpMMXMMaxConsolidationAtr,InpMMXMBreakoutBufferAtr,
      InpMMXMReversalLookbackBars,InpMMXMMinDisplacementAtr,
      InpMMXMMinBodyRatio,InpMMXMTerminalZonePercent))
      Print("AUTOPSY X: Market Maker Buy/Sell Model initialization failed; model evidence unavailable.");
   if(InpEnableDailyExtremeProjection && !g_dailyExtremeProjection.Init(_Symbol,
      InpDailyExtremeAsiaStartNewYorkHour,InpDailyExtremeAsiaEndNewYorkHour,
      InpDailyExtremeCBDRStartNewYorkHour,InpDailyExtremeCBDREndNewYorkHour,
      InpDailyExtremeConfluenceToleranceADR,InpDailyExtremeBrokerUtcOffsetMinutes))
      PrintFormat("AUTOPSY X: New York IPDA projection unavailable (%s). Check UTC clock, broker offset and M1 history.",
                  g_dailyExtremeProjection.Summary());
   else if(InpEnableDailyExtremeProjection)
      PrintFormat("AUTOPSY X NEW YORK IPDA CLOCK: %s | Asia NY=%02d-%02d (prior evening) CBDR NY=%02d-%02d | broker offset mode=%s | observational only",
         g_dailyExtremeProjection.Summary(),InpDailyExtremeAsiaStartNewYorkHour,
         InpDailyExtremeAsiaEndNewYorkHour,InpDailyExtremeCBDRStartNewYorkHour,
         InpDailyExtremeCBDREndNewYorkHour,(InpDailyExtremeBrokerUtcOffsetMinutes==9999 ? "AUTO LIVE" : "MANUAL TESTER/REPLAY"));
   if(!g_h4TrendBreakout.Init(_Symbol,PERIOD_H4,400,20))
      PrintFormat("AUTOPSY X: H4 EMA400/range breakout data unavailable; H4 filter will fail closed when required (%s).",
                  g_h4TrendBreakout.Summary());
   if(!g_vpMacd.Init(_Symbol,InpRegimeTimeframe,InpVPMACDFastPeriod,InpVPMACDSlowPeriod,InpVPMACDSignalPeriod))
      Print("AUTOPSY X: VP-MACD initialization failed; its vote will remain unavailable.");
   else if(!g_vpMacd.Update())
      Print("AUTOPSY X: VP-MACD warming up; waiting for completed-bar volume history.");
   if(!g_newsDefense.Init(_Symbol,InpNewsMinutesBefore,InpNewsMinutesAfter,InpNewsRefreshSeconds))
      Print("AUTOPSY X: News Defense initialization failed; calendar state remains unavailable.");
   else if(!g_newsDefense.Update(true))
      PrintFormat("AUTOPSY X: News Defense data unavailable at startup (%s). LIVE entries will fail closed.",g_newsDefense.Reason());
   g_compositeDirection.Configure(55.0,InpHtfMinR2ToBlock,InpExecutionMode==AX_EXEC_LIVE);
   if(!g_liq.Init(_Symbol,InpRegimeTimeframe))
      Print("AUTOPSY X LIQUIDITY WARNING: liquidity engine initialization failed; liquidity levels remain unavailable.");
   g_liq.RefreshLevels();
   g_regime.Update();
   g_regimeHtf.Update();
   g_structure.Update();
   if(g_structuralMomentumReady) g_structuralMomentum.Update(true);
   if(g_purePriceActionReady)
     {
      g_purePriceAction.Update(true);
      if(InpVerboseLogging) Print("AUTOPSY X SHADOW: ",g_purePriceAction.Summary());
     }
   g_w1Institutional.Update(true);
   g_d1Institutional.Update(true);
   if(InpUsePremiumDiscountEngine) g_premiumDiscount.Update(true);
   if(InpEnableMarketMakerModel)
     {
      SAxPremiumDiscountSnapshot mmxmH4Range;
      ZeroMemory(mmxmH4Range);
      g_premiumDiscount.Read(PERIOD_H4,mmxmH4Range);
      g_marketMakerModel.Update(mmxmH4Range,true);
      PrintFormat("AUTOPSY X ICT MARKET MAKER MODEL: %s",g_marketMakerModel.Summary());
     }
   if(InpEnableDailyExtremeProjection) g_dailyExtremeProjection.Update(true);
   g_h4TrendBreakout.Update(true);
   g_vpMacd.Update();
   // Respect the calendar engine's refresh interval after the forced startup read.
   g_newsDefense.Update(false);

   g_volProfile.Init(_Symbol,InpVolumeProfileBars,InpVolumeProfileBinPoints,g_md.Point(),InpRegimeTimeframe);
   g_volProfile.Refresh();
   g_footprint.Configure(InpFootprintBinPoints,InpFootprintImbalanceRatio,InpFootprintStackedLevels,g_md.Point());
   // market depth is unavailable on most retail forex/CFD symbols via MT5 - this is expected, not
   // an error, and the dashboard/score both degrade to "N/A"/no contribution when it's not there
   if(InpUseHeatmap) g_heatmap.Init(_Symbol);

   g_scorer.Configure(InpMinScoreToAct,InpMinGapToAct);
   g_advancedSessionOrb.SetChartIdentity(_Symbol,InpMagicNumber);
   g_advancedSessionOrb.Configure(InpEnableAdvancedSessionORB,InpORBRangeMinutes,
                                  InpORBBreakoutTimeframe,InpORBAsiaServerHour,
                                  InpORBLondonServerHour,InpORBNewYorkServerHour,
                                  InpORBBufferPoints,InpORBMinBodyRatio,
                                  InpORBMinCloseLocation,InpORBMinVolumeRatio,
                                  InpORBMinRangePoints,InpORBMaxRangePoints);
   PrintFormat("AUTOPSY X ADVANCED ORB: %s | range=%dmin | breakoutTF=%s | server sessions=%02d/%02d/%02d",
               InpEnableAdvancedSessionORB?"ENABLED":"DISABLED",
               InpORBRangeMinutes,EnumToString(InpORBBreakoutTimeframe),
               InpORBAsiaServerHour,InpORBLondonServerHour,InpORBNewYorkServerHour);
   g_flip.Configure(InpFlipRequiredConfirmations,InpFlipMinConfidence);
   g_chop.Configure(InpAntiChopBaseCooldownSec,InpAntiChopMaxCooldownSec);
   g_risk.Configure(InpDailyLossLimitPercent,InpMaxConsecutiveLosses,
                     InpMaxFlipsPerDay,InpMaxTradesPerRollingPeriod,
                     InpRollingPeriodSeconds,InpMaxSpreadPoints,InpMaxSlippagePoints,
                     InpMinFreeMarginPercent,InpWeeklyLossLimitPercent,
                     InpMaxExecutionFailures);
   if(!g_multiSymbolRiskRegistry.Init(portfolioSymbols,
                                             InpDailyLossLimitPercent,InpMaxConsecutiveLosses,
                                             InpMaxFlipsPerDay,InpMaxTradesPerRollingPeriod,
                                             InpRollingPeriodSeconds,InpMaxSpreadPoints,
                                             InpMaxSlippagePoints,InpMinFreeMarginPercent,
                                             InpWeeklyLossLimitPercent,InpMaxExecutionFailures))
     {
      PrintFormat("FLIPDEMON MULTI-SYMBOL RISK REGISTRY INIT FAILED: %s",
                  g_multiSymbolRiskRegistry.FailureReason());
      return(INIT_FAILED);
     }

   if(!g_emergency.Configure(InpExecutionMode,InpEnableTrading,InpEnableLong,InpEnableShort,
                              (long)AccountInfoInteger(ACCOUNT_LOGIN),InpMagicNumber))
     {
      Print("FLIPDEMON INIT FAILED: persistent emergency kill-latch could not be verified; execution remains blocked.");
      return(INIT_FAILED);
     }

      g_entryEngine.Configure(InpMinConfidenceToEnter);
   g_executionEligibility.Configure(1.2,0.0);
   if(!g_executionAnomalyMonitor.Configure(InpEnableExecutionTransportGuard,
                                             InpExecutionCriticalFailureThreshold,
                                             InpExecutionAnomalyWindowSeconds))
     {
      Print("FLIPDEMON INIT FAILED: execution transport guard configuration is invalid.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(InpHftLatencyMinimumSamples<2 || InpHftLatencyMinimumSamples>256 ||
      !MathIsValidNumber(InpHftLatencyDegradationMultiple) ||
      InpHftLatencyDegradationMultiple<=1.0 ||
      InpHftLatencyMinimumExcessMicroseconds==0 ||
      InpHftLatencyRecoveryProbeSeconds<1 || InpHftLatencyRecoveryProbeSeconds>300)
     {
      Print("FLIPDEMON INIT FAILED: adaptive HFT latency policy configuration is invalid.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   PrintFormat("FLIPDEMON HFT LATENCY POLICY: minimum_samples=%d p95_multiple=%.2f minimum_excess=%I64u us recovery_probe=%d seconds; cold-start remains unblocked until enough execution samples exist.",
               InpHftLatencyMinimumSamples,InpHftLatencyDegradationMultiple,
               InpHftLatencyMinimumExcessMicroseconds,InpHftLatencyRecoveryProbeSeconds);
   PrintFormat("FLIPDEMON HFT EXECUTION GUARD: enabled=%s critical_failures=%d window_seconds=%d; existing campaign exits remain enabled.",
               InpEnableExecutionTransportGuard?"YES":"NO",
               InpExecutionCriticalFailureThreshold,InpExecutionAnomalyWindowSeconds);
   bool executionAdapterReady=g_exec.Init(_Symbol,InpMagicNumber,InpDeviationPoints,InpMaxExecRetries);
   bool chartExecutionRequired=(g_multiSymbolPortfolio.SymbolCount()<=1);
   if(!executionAdapterReady && InpExecutionMode==AX_EXEC_LIVE)
     {
      if(chartExecutionRequired)
        {
         Print("FLIPDEMON INIT FAILED: LIVE execution requires a supported broker filling policy for single-symbol chart execution.");
         return(INIT_FAILED);
        }
      Print("FLIPDEMON: chart-symbol adapter unavailable; multi-symbol LIVE uses the independently initialized portfolio symbol adapters.");
     }
   if(!executionAdapterReady && InpExecutionMode!=AX_EXEC_LIVE)
      Print("AUTOPSY X: execution adapter unavailable; non-live analysis/paper attachment continues without broker order capability.");
   g_exit.Configure(InpEmergencySlPoints,InpUseAtrStops,InpAtrStopMultiplier);
   // sniper thresholds are configured in points but tracked internally in raw price units
   g_sniper.Configure(InpSniperPullbackPoints*g_md.Point(),InpSniperResumePoints*g_md.Point(),
                       InpSniperMaxWaitSeconds,InpSniperMaxChasePoints*g_md.Point());

   g_afe.Configure(InpUseAdaptiveFlipEngine,InpAfeCautionDdPct,InpAfeDefensiveDdPct,InpAfeLockedDdPct,
                    InpAfeCautionMultiplier,InpAfeDefensiveMultiplier,InpAfeMaxRiskOfRuinPct,
                    InpAfeRuinThresholdPct,InpAfeMinExpectedValueR,InpAfeMinAccountHealth,
                    InpAfeMinTradesForStats,InpAfeAssumedRewardRisk,
                    InpCommissionPerLot,InpSlippageToleranceBufferPts,
                    InpImpactCoefficientK,InpImpactRelevanceThresholdLots,
                    InpVWAPAlignmentBonus);
   g_afe.Init(_Symbol,InpMagicNumber);

   g_accountFlip.Configure(InpEnableAccountFlipEngine,InpAccountFlipStartingEquity,
                           InpAccountFlipTargetEquity,InpAccountFlipTargetWindowMinDays,
                           InpAccountFlipTargetWindowMaxDays);
   if(!g_accountFlip.Init(InpMagicNumber))
      Print("FLIPDEMON ACCOUNT GROWTH: invalid equity configuration or persistent state unavailable; new entries will fail closed.");

   // Capital growth evidence is broker-history based, cash-flow separated and
   // persisted independently from the existing entry-fill quality journal.
   if(!g_accountFlipCapitalLedger.Init(InpMagicNumber) ||
      !g_accountFlipCapitalLedger.ReconcileHistory(0))
      Print("FLIPDEMON CAPITAL LEDGER: broker history or durable journal unavailable; progressive growth authority remains disabled.");
   else
     {
      PrintFormat("FLIPDEMON CAPITAL LEDGER: reconciled deal records=%d realised_net=%.2f external_flows=%.2f. Floating P/L excluded.",
                  g_accountFlipCapitalLedger.RecordCount(),
                  g_accountFlipCapitalLedger.RealizedNet(),
                  g_accountFlipCapitalLedger.ExternalFlows());
      if(!g_accountFlip.BindCapitalLedger(g_accountFlipCapitalLedger.RealizedNet(),
                                          g_accountFlipCapitalLedger.ExternalFlows()))
         Print("FLIPDEMON ACCOUNT GROWTH: realised-P/L baseline unavailable or inconsistent; progressive growth evidence quarantined.");
      else
         PrintFormat("FLIPDEMON ACCOUNT GROWTH: baseline bound. realised_growth=%.2f external_flow_change=%.2f. Cash flows are excluded from trading performance.",
                     g_accountFlip.RealizedGrowthNet(),
                     g_accountFlip.ExternalFlowChange());
     }
    // V2 shadow startup: verify the current V1 snapshot, initialize the
    // identity-bound active journal, then reconcile it against broker history.
    // V1 remains the sole accounting authority during this validation phase.
    g_accountFlipCapitalLedgerV2ShadowReady=false;
    if(g_accountFlipCapitalLedger.IsReady())
      {
       long migrationLogin=AccountInfoInteger(ACCOUNT_LOGIN);
       string migrationServer=AccountInfoString(ACCOUNT_SERVER);
       string migrationIdentity="";
       string stageFileName="";
       string markerFileName="";
       SAxCapitalLedgerRecordV2 migratedRecords[];
       SAxCapitalLedgerRecordV2 restartVerifiedRecords[];
       string restartMigrationIdentity="";
       string restartStageFileName="";
       string restartMarkerFileName="";
       string activeFileName="";
       double migratedStrategyNet=0.0;
       double migratedExternalFlows=0.0;
       double migratedStandaloneCosts=0.0;
       double restartStrategyNet=0.0;
       double restartExternalFlows=0.0;
       bool activeShadowReady=false;
       long activeSequence=0;
       double activeStrategyNet=0.0;
       double activeExternalFlows=0.0;
       double activeStandaloneCosts=0.0;
       if(g_accountFlipCapitalLedgerV2.Configure(migrationLogin,InpMagicNumber,migrationServer) &&
          g_accountFlipCapitalLedgerV2.AcquireMigrationLock())
         {
          bool migrationSnapshotVerified=
             g_accountFlipCapitalLedgerV2.LoadLegacyV1JournalReadOnly(
                g_accountFlipCapitalLedger.JournalFileName(),
                migrationIdentity,migratedRecords,
                migratedStrategyNet,migratedExternalFlows) &&
             g_accountFlipCapitalLedgerV2.BuildMigrationArtifactNames(
                migrationIdentity,stageFileName,markerFileName) &&
             g_accountFlipCapitalLedgerV2.WriteLegacyV2StageExclusive(
                stageFileName,migrationIdentity,migratedRecords,
                migratedStrategyNet,migratedExternalFlows) &&
             g_accountFlipCapitalLedgerV2.PublishLegacyV2MigrationMarker(
                stageFileName,markerFileName,migrationIdentity,migratedRecords,
                migratedStrategyNet,migratedExternalFlows) &&
             g_accountFlipCapitalLedgerV2.VerifyCurrentV1MigrationReadOnly(
                g_accountFlipCapitalLedger.JournalFileName(),
                restartMigrationIdentity,restartStageFileName,restartMarkerFileName,
                restartVerifiedRecords,restartStrategyNet,restartExternalFlows) &&
             restartMigrationIdentity==migrationIdentity &&
             restartStageFileName==stageFileName &&
             restartMarkerFileName==markerFileName &&
             restartStrategyNet==migratedStrategyNet &&
             restartExternalFlows==migratedExternalFlows;
          if(migrationSnapshotVerified &&
             g_accountFlipCapitalLedgerV2.InitializeActiveJournal(
                restartMigrationIdentity,restartVerifiedRecords,
                restartStrategyNet,restartExternalFlows,0.0) &&
             g_accountFlipCapitalLedgerV2.CarryForwardStandaloneCosts(
                restartMigrationIdentity) &&
             g_accountFlipCapitalLedgerV2.ReconcileActiveHistory(0) &&
             g_accountFlipCapitalLedgerV2.BuildActiveJournalFileName(
                restartMigrationIdentity,activeFileName))
            {
             activeShadowReady=true;
             activeSequence=g_accountFlipCapitalLedgerV2.ActiveJournalSequence();
             activeStrategyNet=g_accountFlipCapitalLedgerV2.ActiveStrategyNet();
             activeExternalFlows=g_accountFlipCapitalLedgerV2.ActiveExternalFlows();
             activeStandaloneCosts=g_accountFlipCapitalLedgerV2.ActiveStandaloneCosts();
            }
          if(!activeShadowReady)
             g_accountFlipCapitalLedgerV2.CloseActiveJournal();
          g_accountFlipCapitalLedgerV2.ReleaseMigrationLock();
         }
       if(activeShadowReady)
         {
          g_accountFlipCapitalLedgerV2ShadowReady=true;
          double v2RealizedNet=0.0;
          bool v2AccountingReady=
             g_accountFlipCapitalLedgerV2.ActiveAccountedRealizedNet(v2RealizedNet);
          bool growthBound=false;
          if(v2AccountingReady)
            {
             if(g_accountFlip.GrowthEvidenceReady())
                growthBound=g_accountFlip.MigrateCapitalLedgerBaseline(
                   g_accountFlipCapitalLedger.RealizedNet(),
                   g_accountFlipCapitalLedger.ExternalFlows(),
                   v2RealizedNet,
                   g_accountFlipCapitalLedgerV2.ActiveExternalFlows());
             else
                growthBound=g_accountFlip.BindCapitalLedger(
                   v2RealizedNet,g_accountFlipCapitalLedgerV2.ActiveExternalFlows());
            }
          if(!growthBound)
            {
             g_accountFlip.InvalidateCapitalLedger();
             g_accountRiskIntegrityLock=true;
             Print("FLIPDEMON ACCOUNT GROWTH: V2 cost attribution or baseline migration unavailable; growth evidence quarantined.");
            }
          PrintFormat("FLIPDEMON CAPITAL LEDGER V2: active journal initialized and broker history reconciled. identity=%s file=%s sequence=%I64d realised_net=%.17g external_flows=%.17g standalone_costs=%.17g accounting_consumer=%s.",
                      restartMigrationIdentity,activeFileName,
                      activeSequence,v2RealizedNet,activeExternalFlows,activeStandaloneCosts,
                      growthBound?"V2":"QUARANTINED");
         }
       else
         {
          g_accountFlipCapitalLedgerV2ShadowReady=false;
          Print("FLIPDEMON CAPITAL LEDGER V2: active journal initialization or broker reconciliation failed; V2 accounting consumers remain unavailable.");
         }
      }

g_vwap.Configure(InpVWAPMode,InpVWAPRollingBars,InpVWAPSydneyHour,InpVWAPTokyoHour,
                     InpVWAPLondonHour,InpVWAPNewYorkHour,InpVWAPDeadbandATRMult);
   if(!g_multiSymbolVwap.Init(portfolioSymbols,InpRegimeTimeframe,14,
                               InpVWAPMode,InpVWAPRollingBars,
                               InpVWAPSydneyHour,InpVWAPTokyoHour,
                               InpVWAPLondonHour,InpVWAPNewYorkHour,
                               InpVWAPDeadbandATRMult))
      PrintFormat("FLIPDEMON MULTI-SYMBOL VWAP: initialization failed (%s); VWAP-gated portfolio adds remain blocked.",
                  g_multiSymbolVwap.FailureReason());
   g_advancedVwapReady=g_multiSymbolAdvancedVwap.Init(
      portfolioSymbols,InpRegimeTimeframe,InpHtfTimeframe,PERIOD_H4,240,3,3,10,20,1.0);
   if(!g_advancedVwapReady || !g_multiSymbolAdvancedVwap.Contains(_Symbol))
      PrintFormat("AUTOPSY X ADVANCED VWAP: portfolio registry unavailable (%s); advanced VWAP score evidence remains unavailable.",
                  g_multiSymbolAdvancedVwap.FailureReason());
   else
      PrintFormat("AUTOPSY X ADVANCED VWAP: %d independent symbol engines configured | execution=%s confirmation=%s macro=H4 | swing anchors, MTF, weighted bands, MVWAP/EMA crossover, slope, acceptance, reclaim and extension regime.",
                  g_multiSymbolAdvancedVwap.SymbolCount(),
                  EnumToString(InpRegimeTimeframe),EnumToString(InpHtfTimeframe));
   g_ouResearchReady=false;
   if(InpEnableSwingOUResearch)
     {
      int ouIntervalSeconds=PeriodSeconds(InpRegimeTimeframe);
      const bool ouModelConfigured=g_ouResearch.Configure(30,0.20,InpSwingOUMaxBetaDrift);
      g_ouResearchReady=(ouModelConfigured && ouIntervalSeconds>0 &&
                         g_vwapResidualSampler.Configure(InpSwingOUResearchSamples,ouIntervalSeconds));
      if(!g_ouResearchReady)
         Print("AUTOPSY X OU RESEARCH: disabled, invalid timeframe interval or sample configuration.");
     }
   if(InpUseContinuationIntelligence)
     {
      bool continuationReady=g_continuationIntelligence.Init(_Symbol,InpRegimeTimeframe,InpContinuationADXPeriod);
      g_continuationIntelligence.ConfigureTrendThreshold(InpContinuationADXTrendThreshold);
      g_continuationIntelligence.ConfigureOvernight(InpOvernightStartServerHour,InpOvernightEndServerHour);
      if(!continuationReady) Print("AUTOPSY X CONTINUATION INTELLIGENCE: ADX unavailable; evidence disabled.");
      else PrintFormat("AUTOPSY X CONTINUATION INTELLIGENCE: ADX(%d), overnight %02d:00-%02d:00 server time; evidence engines ready.",InpContinuationADXPeriod,InpOvernightStartServerHour,InpOvernightEndServerHour);
     }

   if(!g_autopsy.Init("AutopsyX_FlipDemon_Extreme",_Symbol,InpMagicNumber))
      Print("AUTOPSY X: warning - could not open trade autopsy CSV log");

   // Load and reconcile restart state before allowing any new entry. A corrupt/unreadable
   // registry does not stop management of a broker position already open, but it does keep
   // new entries disabled. An untracked live position is managed defensively, never assigned
   // a fabricated historical setup thesis.
   int recoveryMatched=0, recoveryUntracked=0, recoveryStale=0;
   g_recoveryInitialized = g_restartRecovery.Init("FlipDemon_Extreme_HFT",portfolioSymbols,InpMagicNumber);
   if(g_recoveryInitialized)
     {
      // Keep stale setup rows until the virtual-exit ledger has reconciled any
      // closed-while-offline position against its exact broker deal history.
      g_restartRecovery.ReconcileAll(InpMagicNumber,recoveryMatched,recoveryUntracked,recoveryStale,false);
      g_recoveryReady = g_restartRecovery.IsPersisting() && recoveryUntracked==0;
      PrintFormat("FLIPDEMON RECOVERY: matched=%d untracked=%d stale_removed=%d persistence=%s entries=%s",
                  recoveryMatched,recoveryUntracked,recoveryStale,
                  g_restartRecovery.IsPersisting()?"OK":"FAILED",
                  g_recoveryReady?"ENABLED":"BLOCKED");
     }
   else
     {
      g_recoveryReady = false;
      Print("FLIPDEMON RECOVERY ERROR: registry initialization failed. Existing positions will still be managed; new entries are blocked.");
     }

   g_positionStateRegistryReady=g_positionStateRegistry.Init("FlipDemon_Extreme_HFT",portfolioSymbols,InpMagicNumber);
   if(!g_positionStateRegistryReady || !g_positionStateRegistry.IsPersisting())
     {
      g_recoveryReady=false;
      PrintFormat("FLIPDEMON POSITION STATE ERROR: durable per-position ledger unavailable (%s); existing broker positions remain protected, new entries blocked.",
                  g_positionStateRegistry.FailureReason());
     }
   else
      PrintFormat("FLIPDEMON POSITION STATE: loaded %d durable position records.",
                  g_positionStateRegistry.Count());

   g_virtualExitInitialized=g_virtualExitRegistry.Init("FlipDemon_Extreme_HFT",portfolioSymbols,InpMagicNumber);
   if(!g_virtualExitInitialized || !g_virtualExitRegistry.IsPersisting())
     {
      g_virtualExitReady=false;
      Print("FLIPDEMON VIRTUAL EXIT ERROR: persistent state registry unavailable; existing broker positions remain managed, new entries blocked.");
     }
   else
     {
      g_virtualExitReady=true;
      PrintFormat("FLIPDEMON VIRTUAL EXIT: registry loaded (%d records); virtual execution remains disabled in this phase.",g_virtualExitRegistry.Count());
     }

   // This ledger is independent of the legacy single-position trade journal.
   // It is required before ticket-specific hedging partial-close accounting can run.
   g_hedgingPartialLedgerReady=g_hedgingPartialCloseLedger.Init(
                                  "FlipDemon_Extreme_HFT",portfolioSymbols,InpMagicNumber);
   if(!g_hedgingPartialLedgerReady || !g_hedgingPartialCloseLedger.IsPersisting())
     {
      g_hedgingPartialLedgerReady=false;
      Print("FLIPDEMON HEDGING PARTIAL LEDGER ERROR: durable per-position ledger unavailable; multi-position partial-close lifecycle remains quarantined.");
     }
   else
      PrintFormat("FLIPDEMON HEDGING PARTIAL LEDGER: loaded %d durable slices.",
                  g_hedgingPartialCloseLedger.Count());

   // Final liquidation accounting is separate from partial slices and the
   // legacy single-position journal. Full-close recovery remains quarantined
   // until this account-scoped ledger is available and reconciled.
   g_hedgingFullCloseLedgerReady=g_hedgingFullCloseLedger.Init(
                                    "FlipDemon_Extreme_HFT",portfolioSymbols,InpMagicNumber);
   if(!g_hedgingFullCloseLedgerReady || !g_hedgingFullCloseLedger.IsPersisting())
     {
      g_hedgingFullCloseLedgerReady=false;
      Print("FLIPDEMON HEDGING FULL-CLOSE LEDGER ERROR: durable final-liquidation journal unavailable; multi-position full-close lifecycle remains quarantined.");
     }
   else
     {
      PrintFormat("FLIPDEMON HEDGING FULL-CLOSE LEDGER: loaded %d final position records.",
                  g_hedgingFullCloseLedger.Count());
      if(!AxReplayPortfolioClosedCampaignOutcomes())
        {
         g_recoveryReady=false;
         g_hedgingLifecycleLock=true;
         g_engineState=AX_ENGINE_PAUSED;
         Print("FLIPDEMON PORTFOLIO RISK RECOVERY FAILED: new entries remain blocked until every durable campaign outcome is applied.");
         return(INIT_FAILED);
        }
     }

   AxRefreshPeriodCashFlowBaselines();
   g_risk.OnTickHousekeeping();
   g_multiSymbolRiskRegistry.OnTickHousekeepingAll();
   AxReconcileExistingPosition();

   // Establish the complete broker-owned position set before trusting single-position state.
   // Multiple hedging legs remain blocked from new entries until per-position exits are evaluated.
   if(!g_hedgingPositionManager.RefreshAll(InpMagicNumber))
     {
      g_hedgingLifecycleLock=true;
      g_pyramidReady=false;
      g_recoveryReady=false;
      PrintFormat("FLIPDEMON POSITION SNAPSHOT ERROR: %s; new execution remains blocked.",
                  g_hedgingPositionManager.FailureReason());
     }
   else if(g_hedgingPositionManager.HasMultiplePositions())
     {
      // Multi-leg recovery is now handled by the per-identifier state registry
      // and ticket-specific exit managers below. Do not convert a valid multi-leg
      // snapshot into a sticky integrity lock, or the EA could never resume after
      // the campaign naturally returns to one or zero live positions.
      g_pyramidReady=false;
      PrintFormat("FLIPDEMON HEDGING RECOVERY: %d EA-owned positions detected; each leg must pass durable state and exit-ledger reconciliation before management is enabled.",
                  g_hedgingPositionManager.Count());
      if(!g_hedgingPositionManager.AllProtected())
         PrintFormat("FLIPDEMON HEDGING WARNING: at least one live leg lacks a valid broker-side stop (%s).",
                     g_hedgingPositionManager.FailureReason());
     }
   // Rehydrate complete state by stable POSITION_IDENTIFIER. Never invent
   // historical signal metadata for a broker position absent from the ledger.
   if(g_positionStateRegistryReady && g_positionStateRegistry.IsPersisting())
     {
      for(int stateIndex=0;stateIndex<g_hedgingPositionManager.Count();stateIndex++)
        {
         SAxManagedPosition liveStatePosition;
         SAxPositionLifecycleRecord savedStateRecord;
         if(!g_hedgingPositionManager.GetAt(stateIndex,liveStatePosition) ||
            !g_positionStateRegistry.FindByIdentifier(liveStatePosition.positionIdentifier,savedStateRecord) ||
            savedStateRecord.symbol!=liveStatePosition.symbol ||
            savedStateRecord.magic!=liveStatePosition.magic)
           {
            g_recoveryReady=false;
            g_hedgingLifecycleLock=true;
            PrintFormat("FLIPDEMON POSITION STATE RECOVERY: no valid durable state for live identifier=%I64u ticket=%I64u; no synthetic state created.",
                        liveStatePosition.positionIdentifier,liveStatePosition.ticket);
            continue;
           }
         if(savedStateRecord.ticket!=liveStatePosition.ticket)
           {
            savedStateRecord.ticket=liveStatePosition.ticket;
            savedStateRecord.state.ticket=liveStatePosition.ticket;
            if(!g_positionStateRegistry.Upsert(savedStateRecord.positionIdentifier,
                 savedStateRecord.ticket,savedStateRecord.symbol,savedStateRecord.magic,
                 savedStateRecord.state))
              {
               g_recoveryReady=false;
               g_hedgingLifecycleLock=true;
               PrintFormat("FLIPDEMON POSITION STATE RECOVERY: ticket refresh could not be persisted for identifier=%I64u.",
                           savedStateRecord.positionIdentifier);
               continue;
              }
           }
         if(g_hedgingPositionManager.Count()==1)
           {
            g_posState=savedStateRecord.state;
            g_positionIdentifier=savedStateRecord.positionIdentifier;
            g_haveOpenPosition=true;
           }
        }
     }
   else if(g_hedgingPositionManager.Count()>0)
     {
      g_recoveryReady=false;
      g_hedgingLifecycleLock=true;
     }

   if(g_virtualExitInitialized && g_virtualExitRegistry.IsPersisting())
     {
      bool startupFullCloseResolved=AxRecoverLockedHedgingFullCloseActions();
      bool startupPartialCloseResolved=false;
      // On hedging accounts, resolve independent per-position partial actions
      // even if another identifier remains quarantined by full-close recovery.
      // This never unlocks the unresolved identifier or permits new execution.
      if(startupFullCloseResolved ||
         AccountInfoInteger(ACCOUNT_MARGIN_MODE)==ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
         startupPartialCloseResolved=AxRecoverLockedPartialCloseActions();

      if(startupFullCloseResolved && startupPartialCloseResolved)
         AxReconcileVirtualExitTickets(true);
      else
         Print("FLIPDEMON VIRTUAL EXIT: unresolved full/partial close recovery blocked startup reconciliation; independently verifiable hedging actions were still checked and broker protection remains active.");
     }

   // Recover campaign tiers only from broker-confirmed position deals. This
   // prepares the durable ledger; scale-in execution remains separately gated.
   bool pyramidRegistryReady=g_pyramidCampaignRegistry.Init("FlipDemon_Extreme_HFT",portfolioSymbols,InpMagicNumber);
   bool pyramidEngineReady=g_pyramidEngine.Init(_Symbol,PERIOD_H1,MODE_EMA,100);
   g_multiSymbolPyramidEnginesReady=g_multiSymbolPyramidEngines.Init(portfolioSymbols,PERIOD_H1,MODE_EMA,100);
   g_precisionEntryReady=g_precisionEntry.Init(_Symbol,InpPrecisionTimeframe,20,50,14,
                                                InpPrecisionMinBodyRatio,InpPrecisionMinRangeAtr,
                                                InpPrecisionCloseLocation);
   if(!g_precisionEntryReady)
      Print("FLIPDEMON PRECISION: M15 confirmation data unavailable; fresh entries and pyramid adds remain blocked.");
   int pyramidPositions=0,pyramidRecovered=0,pyramidUnresolved=0;
   if(pyramidRegistryReady)
     {
      for(int p=0;p<PositionsTotal();p++)
        {
         ulong positionTicket=PositionGetTicket(p);
         if(positionTicket==0) continue;
         if((ulong)PositionGetInteger(POSITION_MAGIC)!=InpMagicNumber)
            continue;
         pyramidPositions++;
         bool recovered=false;
         if(g_pyramidCampaignRegistry.ReconcileLivePosition(positionTicket,recovered) && recovered)
            pyramidRecovered++;
         else
           {
            pyramidUnresolved++;
            PrintFormat("FLIPDEMON PYRAMID: position ticket=%I64u could not be reconstructed from broker deal history; scale-ins remain blocked.",
                        positionTicket);
           }
        }
     }
   g_pyramidReady=(pyramidRegistryReady && pyramidEngineReady &&
                   g_multiSymbolPyramidEnginesReady && pyramidUnresolved==0);
   if(g_pyramidReady && !AxReconcilePyramidCampaignTickets(true))
      g_pyramidReady=false;
   PrintFormat("FLIPDEMON PYRAMID RECOVERY: registry=%s chart_engine=%s portfolio_engines=%s live=%d recovered=%d unresolved=%d scale_in_state=%s",
               pyramidRegistryReady?"OK":"FAILED",pyramidEngineReady?"OK":"FAILED",
               g_multiSymbolPyramidEnginesReady?"OK":"FAILED",
               pyramidPositions,pyramidRecovered,pyramidUnresolved,
               g_pyramidReady?"READY":"BLOCKED");

   if(InpShowDashboard)
      g_dash.Init(_Symbol);
   // Recovery must keep running even when the optional dashboard is disabled.
   // IQ200 persistence and recovery require the timer even when the dashboard is hidden.
   if(!EventSetMillisecondTimer(100))
     {
      Print("AUTOPSY X INITIALIZATION ERROR: recovery timer could not be started; initialization aborted.");
      return(INIT_FAILED);
     }

   g_engineState = AX_ENGINE_ACTIVE;
   PrintFormat("AUTOPSY X FLIPDEMON EXTREME initialized on %s | mode=%d | sizing=adaptive monetary survival",_Symbol,(int)InpMode);
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   g_structuralMomentum.Release();
   g_structuralMomentumReady=false;
   g_openAiBridge.Release();
   g_openAiReady=false;
   ArrayResize(g_openAiSubmittedSymbols,0);
   ArrayResize(g_openAiSubmittedBars,0);
   g_onnxIntelligence.Release();
   g_multiSymbolMacroHolding.Release();
   g_accountFlip.Deinit();
   g_accountFlipCapitalLedgerV2.CloseActiveJournal();
   g_accountFlipCapitalLedgerV2.ReleaseMigrationLock();
   g_accountFlipCapitalLedgerV2ShadowReady=false;
   g_accountFlipCapitalLedger.Deinit();
   g_campaignDealFillJournal.Deinit();
   g_multiSymbolCampaignIntentRegistry.Deinit();
   g_multiSymbolPaperExecution.Deinit();
   g_multiSymbolVwap.Release();
   g_multiSymbolAdvancedVwap.Release();
   g_multiSymbolPortfolio.Release();
   g_multiSymbolPyramidEngines.Release();
   g_multiSymbolPyramidEnginesReady=false;
   datetime gapSummaryTime=TimeTradeServer();
   if(gapSummaryTime<=0) gapSummaryTime=TimeCurrent();
   if(g_gapAnalyticsReady && !g_gapAnalytics.WriteSummary(gapSummaryTime))
      Print("AUTOPSY X GAP ANALYTICS WARNING: final summary could not be persisted.");
   g_gapAnalytics.Deinit();
   g_continuationIntelligence.Deinit();
   g_gapJournal.Deinit();
   g_marketSnapshotRecorder.Deinit();
   g_advancedSessionOrb.Cleanup();
   EventKillTimer();
   g_executionLatency.Report();
   g_executionAnomalyMonitor.Report();
   g_executionMarkout.Deinit();
   g_executionQualityJournal.Deinit();
   if(g_iq200TelemetryReady)
     {
      g_iq200Telemetry.Flush(AX_IQ200_QUEUE_CAPACITY);
      PrintFormat("FLIPDEMON BROKER ENTRY THROUGHPUT: confirmed_deal_slices=%I64u confirmed_volume=%.4f peak_deal_slices_per_second=%I64u first_deal_time_msc=%I64d last_deal_time_msc=%I64d. This is broker-confirmed entry-deal throughput, not order-request rate or completed-order count.",
                  g_iq200Telemetry.ConfirmedEntryDealCount(),
                  g_iq200Telemetry.ConfirmedEntryVolume(),
                  g_iq200Telemetry.PeakConfirmedEntryDealsPerSecond(),
                  g_iq200Telemetry.FirstConfirmedEntryTimeMsc(),
                  g_iq200Telemetry.LastConfirmedEntryTimeMsc());
     }
   g_iq200Telemetry.Deinit();
   g_dashboardTelemetry.Release();
   g_dashboardTelemetryReady=false;
   g_distributedRiskCoordinator.Shutdown();
   if(!g_accountRiskCoordinator.Release())
      Print("FLIPDEMON COORDINATION ERROR: account mutex release failed during deinitialization.");
   if(InpShowDashboard)
      g_dash.RemoveAll();
   g_regimeJournal.Deinit();
   g_autopsy.ReportVWAPAlignment(InpMinTradesForValidation);
   g_autopsy.Deinit();
   g_regime.Deinit();
   g_regimeHtf.Deinit();
   g_volatility.Deinit();
   g_macroRegime.Deinit();
   g_heatmap.Deinit();
   g_alphaTrend.Deinit();
   g_mfi.Deinit();
   g_slingshot.Deinit();
   g_chandelier.Deinit();
   g_openCloseCross.Deinit();
   g_h4TrendBreakout.Release();
   g_precisionEntry.Release();
   g_pyramidEngine.Release();
   g_multiSymbolPyramidEngines.Release();
   g_pyramidCampaignRegistry.Deinit();
  }

// Evaluate every independently recovered hedging leg against its durable campaign thesis.
// One valid exit decision liquidates every ticket in that matching campaign at full volume.
bool AxManageHedgingSignalExitTickets(bool &closeAttempted,const bool offChartOnly=false)
  {
   closeAttempted=false;
   if(!g_hedgingPositionManager.IsComplete() ||
      !g_positionStateRegistryReady || !g_positionStateRegistry.IsPersisting() ||
      !g_virtualExitInitialized || !g_virtualExitRegistry.IsPersisting() ||
      !g_hedgingFullCloseLedgerReady || !g_hedgingFullCloseLedger.IsPersisting())
      return(false);

   // Every managed campaign uses its own qualified higher-timeframe thesis.
   bool campaignExitTriggered=false;
   string exitSymbol="";
   string exitCampaignId="";
   for(int i=0;i<g_hedgingPositionManager.Count();i++)
     {
      SAxManagedPosition live;
      if(!g_hedgingPositionManager.GetAt(i,live))
         return(false);
      if(offChartOnly && live.symbol==_Symbol)
         continue;
      SAxPositionLifecycleRecord saved;
      double tickSize=SymbolInfoDouble(live.symbol,SYMBOL_TRADE_TICK_SIZE);
      if(!g_positionStateRegistry.FindByIdentifier(live.positionIdentifier,saved) ||
         !saved.state.active || saved.positionIdentifier!=live.positionIdentifier ||
         saved.ticket!=live.ticket || saved.state.ticket!=live.ticket ||
         saved.symbol!=live.symbol || saved.magic!=live.magic ||
         saved.state.dir!=live.direction || saved.state.campaignId=="" ||
         tickSize<=0.0 ||
         MathAbs(saved.state.entryPrice-live.openPrice)>MathMax(tickSize*2.0,0.0000001))
        {
         g_recoveryReady=false;
         g_hedgingLifecycleLock=true;
         g_engineState=AX_ENGINE_PAUSED;
         PrintFormat("FLIPDEMON CAMPAIGN EXIT: durable state mismatch for position id=%I64u ticket=%I64u; liquidation blocked.",
                     live.positionIdentifier,live.ticket);
         return(false);
        }

      SAxExitDecision decision;
      if(live.symbol==_Symbol && g_multiSymbolPortfolio.SymbolCount()<=1)
        {
         bool structureThesisInvalidated=AxHoldingThesisInvalidated(live.direction);
         decision=g_exit.Evaluate(saved.state,structureThesisInvalidated);
         if(!decision.shouldExit && AxMacroConfirmedStructureExit(live.direction))
           {
            decision.shouldExit=true;
            decision.reason=AX_EXIT_MACRO_STRUCTURE_REVERSAL;
           }
        }
      else
        {
         // Macro evidence is advisory. Symbol-owned W1/D1/H4 retain exit authority.
         AxUpdateMacroHoldingAssessment(live.symbol,live.direction);
         if(!g_multiSymbolPortfolio.EvaluateHoldingExit(
               live.symbol,saved.state,g_exit,
               g_macroHoldingAssessment,decision))
           {
            g_recoveryReady=false;
            PrintFormat("FLIPDEMON PORTFOLIO EXIT: symbol-owned W1/D1/H4 context unavailable for %s position=%I64u; broker protection retained and new entries blocked.",
                        live.symbol,live.positionIdentifier);
            return(false);
           }
        }
if(decision.shouldExit)
        {
         campaignExitTriggered=true;
         exitSymbol=live.symbol;
         exitCampaignId=saved.state.campaignId;
         PrintFormat("FLIPDEMON CAMPAIGN EXIT TRIGGERED: reason=%d direction=%s trigger_ticket=%I64u symbol=%s campaign=%s; liquidating that campaign only.",
                     (int)decision.reason,live.direction==AX_DIR_BUY?"BUY":"SELL",
                     live.ticket,live.symbol,exitCampaignId);
         break;
        }
     }
   if(!campaignExitTriggered) return(true);

   // Liquidate only the triggering symbol/campaign. Other symbols and independent
   // campaigns retain their own lifecycle and are never swept by this signal.
   while(true)
     {
      bool matchingLegFound=false;
      SAxManagedPosition live;
      for(int i=0;i<g_hedgingPositionManager.Count();i++)
        {
         SAxManagedPosition candidate;
         SAxPositionLifecycleRecord candidateState;
         if(!g_hedgingPositionManager.GetAt(i,candidate))
            return(false);
         if(candidate.symbol!=exitSymbol)
            continue;
         if(!g_positionStateRegistry.FindByIdentifier(candidate.positionIdentifier,candidateState) ||
            !candidateState.state.active || candidateState.symbol!=candidate.symbol ||
            candidateState.ticket!=candidate.ticket || candidateState.state.campaignId!=exitCampaignId)
           {
            g_recoveryReady=false;
            g_hedgingLifecycleLock=true;
            g_engineState=AX_ENGINE_PAUSED;
            PrintFormat("FLIPDEMON CAMPAIGN EXIT: matching campaign leg %I64u has no exact durable state; liquidation paused.",
                        candidate.positionIdentifier);
            return(false);
           }
         live=candidate;
         matchingLegFound=true;
         break;
        }
      if(!matchingLegFound)
         break;

      closeAttempted=true;
      if(!AxCloseHedgingPositionByTicket(live))
        {
         g_engineState=AX_ENGINE_PAUSED;
         PrintFormat("FLIPDEMON CAMPAIGN EXIT INCOMPLETE: ticket=%I64u symbol=%s remains under recovery; opposite entries blocked.",
                     live.ticket,live.symbol);
         return(false);
        }
      if(!g_hedgingPositionManager.RefreshAll(InpMagicNumber))
        {
         g_hedgingLifecycleLock=true;
         g_recoveryReady=false;
         g_engineState=AX_ENGINE_PAUSED;
         return(false);
        }
      SAxManagedPosition stillLive;
      if(g_hedgingPositionManager.FindByIdentifier(live.positionIdentifier,stillLive))
        {
         g_hedgingLifecycleLock=true;
         g_recoveryReady=false;
         g_engineState=AX_ENGINE_PAUSED;
         PrintFormat("FLIPDEMON CAMPAIGN EXIT INCOMPLETE: broker still reports ticket=%I64u; no new campaign may start.",
                     live.ticket);
         return(false);
        }
     }
   PrintFormat("FLIPDEMON CAMPAIGN EXIT COMPLETE: symbol=%s campaign=%s fully closed at full volume; other campaigns were not touched.",
               exitSymbol,exitCampaignId);
   return(true);
  }

// Forward declaration: the exact-ticket close implementation follows the
// campaign-level signal and risk-shutdown controllers.
bool AxCloseHedgingPositionByTicket(const SAxManagedPosition &live);

// Close one exact hedging leg during an account-level kill or daily-loss shutdown.
// The next tick refreshes the broker set and advances to the next leg.
bool AxCloseOneHedgingPositionForRiskShutdown(void)
  {
   if(!g_hedgingPositionManager.RefreshAll(InpMagicNumber))
     {
      g_hedgingLifecycleLock=true;
      g_recoveryReady=false;
      g_engineState=AX_ENGINE_PAUSED;
      Print("FLIPDEMON HEDGING RISK SHUTDOWN: broker position snapshot incomplete; no close request sent.");
      return(false);
     }
   if(g_hedgingPositionManager.Count()==0) return(true);
   SAxManagedPosition live;
   if(!g_hedgingPositionManager.GetAt(0,live))
      return(false);
   return(AxCloseHedgingPositionByTicket(live));
  }

// Exact-ticket full liquidation entry point used by signal and risk-shutdown
// controllers. Every close is guarded by durable action state and broker confirmation.
bool AxCloseHedgingPositionByTicket(const SAxManagedPosition &live)
  {
   if(!g_hedgingPositionManager.IsComplete() ||
      !g_virtualExitInitialized || !g_virtualExitRegistry.IsPersisting() ||
      !g_hedgingFullCloseLedgerReady || !g_hedgingFullCloseLedger.IsPersisting() ||
      live.ticket==0 || live.positionIdentifier==0 || live.symbol=="" ||
      live.magic!=InpMagicNumber || !PositionSelectByTicket(live.ticket) ||
      (ulong)PositionGetInteger(POSITION_IDENTIFIER)!=live.positionIdentifier ||
      (ulong)PositionGetInteger(POSITION_MAGIC)!=live.magic ||
      PositionGetString(POSITION_SYMBOL)!=live.symbol)
      return(false);

   SAxVirtualExitRecord saved;
   if(!g_virtualExitRegistry.Find(live.positionIdentifier,saved) ||
      saved.actionLocked || saved.ticket!=live.ticket || saved.symbol!=live.symbol ||
      saved.dir!=live.direction || saved.entryTime<=0 || saved.entryPrice<=0.0 ||
      saved.entryVolume<=0.0)
      return(false);

   const double baselineVolume=PositionGetDouble(POSITION_VOLUME);
   const double volumeStep=SymbolInfoDouble(live.symbol,SYMBOL_VOLUME_STEP);
   const double volumeTolerance=MathMax(volumeStep*0.51,0.0000001);
   if(baselineVolume<=0.0 || MathAbs(baselineVolume-live.volume)>volumeTolerance)
      return(false);

   if(!g_virtualExitRegistry.BeginFullCloseAction(live.positionIdentifier,baselineVolume) ||
      !g_virtualExitRegistry.IsPersisting())
      return(false);
   SAxVirtualExitRecord actionState;
   if(!g_virtualExitRegistry.Find(live.positionIdentifier,actionState) ||
      !actionState.actionLocked || actionState.actionCode!=4 ||
      MathAbs(actionState.actionBaselineVolume-baselineVolume)>volumeTolerance ||
      actionState.actionStartedAt<=0)
      return(false);

   // Persist the executable quote before submission so a restart cannot
   // replace the original benchmark with a later chart or callback quote.
   bool exitBenchmarkCaptured=AxCapturePortfolioExitBenchmark(live);
   if(!exitBenchmarkCaptured)
      PrintFormat("FLIPDEMON EXIT CALIBRATION: benchmark capture unavailable for %s id=%I64u; close remains governed by broker and lifecycle checks.",
                  live.symbol,live.positionIdentifier);

   string closeError="";
   bool outcomeUncertain=false;
   bool closeSubmitted=false;
   if(live.symbol==_Symbol)
      closeSubmitted=g_exec.ClosePositionByTicket(live.symbol,live.ticket,
                       live.positionIdentifier,live.magic,closeError,outcomeUncertain);
   else if(g_multiSymbolExecutionRouter.IsReady() &&
           g_multiSymbolExecutionRouter.Contains(live.symbol))
      closeSubmitted=g_multiSymbolExecutionRouter.ClosePosition(
                       live.symbol,live.ticket,live.positionIdentifier,
                       live.magic,closeError,outcomeUncertain);
   else
      closeError="SYMBOL_SPECIFIC_EXECUTION_ADAPTER_NOT_READY";
   if(!closeSubmitted)
     {
      if(!outcomeUncertain)
        {
         if(!g_virtualExitRegistry.ResolveAction(live.positionIdentifier,4) ||
            !g_virtualExitRegistry.IsPersisting())
           {
            g_virtualExitReady=false;
            g_hedgingLifecycleLock=true;
            g_engineState=AX_ENGINE_PAUSED;
            return(false);
           }
         PrintFormat("FLIPDEMON HEDGING FULL CLOSE: broker definitively rejected ticket=%I64u (%s).",
                     live.ticket,closeError);
         return(true);
        }
      g_virtualExitReady=false;
      g_hedgingLifecycleLock=true;
      g_recoveryReady=false;
      g_accountRiskReconciliationPending=true;
      g_engineState=AX_ENGINE_PAUSED;
      PrintFormat("FLIPDEMON HEDGING FULL-CLOSE QUARANTINE: ticket=%I64u id=%I64u outcome uncertain; action lock retained, no retry (%s).",
                  live.ticket,live.positionIdentifier,closeError);
      return(false);
     }

   if(!g_hedgingPositionManager.RefreshAll(InpMagicNumber))
     {
      g_virtualExitReady=false;
      g_hedgingLifecycleLock=true;
      g_recoveryReady=false;
      g_engineState=AX_ENGINE_PAUSED;
      Print("FLIPDEMON HEDGING FULL-CLOSE: post-request broker snapshot incomplete; action lock retained.");
      return(false);
     }
   SAxManagedPosition stillLive;
   if(g_hedgingPositionManager.FindByIdentifier(live.positionIdentifier,stillLive))
     {
      g_virtualExitReady=false;
      g_hedgingLifecycleLock=true;
      g_recoveryReady=false;
      g_engineState=AX_ENGINE_PAUSED;
      PrintFormat("FLIPDEMON HEDGING FULL-CLOSE QUARANTINE: broker reported success but exact position id=%I64u is still present.",
                  live.positionIdentifier);
      return(false);
     }

   if(!AxFinalizeHedgingFullClose(actionState))
     {
      g_virtualExitReady=false;
      g_hedgingLifecycleLock=true;
      g_recoveryReady=false;
      g_engineState=AX_ENGINE_PAUSED;
      PrintFormat("FLIPDEMON HEDGING FULL-CLOSE QUARANTINE: final journal/registry commit incomplete for id=%I64u; action evidence retained.",
                  live.positionIdentifier);
      return(false);
     }
   return(true);
  }

// Enforce each hedging leg's persisted virtual SL/TP through its exact-ticket
// full-close transaction path. One close is attempted per tick; the broker
// snapshot is refreshed by the close routine before another leg can be considered.
bool AxManageHedgingVirtualExitTickets(void)
  {
   if(!g_hedgingPositionManager.IsComplete() ||
      !g_virtualExitInitialized || !g_virtualExitRegistry.IsPersisting() ||
      !g_hedgingFullCloseLedgerReady || !g_hedgingFullCloseLedger.IsPersisting())
      return(false);

   for(int i=0;i<g_hedgingPositionManager.Count();i++)
     {
      SAxManagedPosition live;
      if(!g_hedgingPositionManager.GetAt(i,live))
         return(false);
      SAxPositionLifecycleRecord positionState;
      if(!g_positionStateRegistryReady ||
         !g_positionStateRegistry.FindByIdentifier(live.positionIdentifier,positionState) ||
         !positionState.state.active || positionState.ticket!=live.ticket ||
         positionState.symbol!=live.symbol || positionState.magic!=live.magic ||
         positionState.state.dir!=live.direction)
         return(false);

      SAxVirtualExitRecord saved;
      if(!g_virtualExitRegistry.Find(live.positionIdentifier,saved) ||
         saved.actionLocked || saved.ticket!=live.ticket ||
         saved.symbol!=live.symbol || saved.dir!=live.direction ||
         saved.virtualSlPrice<=0.0)
         return(false);

      MqlTick quote;
      if(!SymbolInfoTick(live.symbol,quote) || quote.bid<=0.0 ||
         quote.ask<quote.bid || quote.ask<=0.0)
         return(false);

      bool stopHit=(live.direction==AX_DIR_BUY)
                   ?(quote.bid<=saved.virtualSlPrice)
                   :(live.direction==AX_DIR_SELL)
                     ?(quote.ask>=saved.virtualSlPrice):false;
      bool targetHit=(saved.virtualTpPrice>0.0 &&
                      ((live.direction==AX_DIR_BUY && quote.bid>=saved.virtualTpPrice) ||
                       (live.direction==AX_DIR_SELL && quote.ask<=saved.virtualTpPrice)));
      if(!stopHit && !targetHit) continue;

      if(!AxCloseHedgingPositionByTicket(live))
         return(false);

      // The close helper can return after a definitive broker rejection.
      // Verify the exact stable identifier before treating the leg as closed.
      if(!g_hedgingPositionManager.RefreshAll(InpMagicNumber))
         return(false);
      SAxManagedPosition stillLive;
      if(g_hedgingPositionManager.FindByIdentifier(live.positionIdentifier,stillLive))
        {
         if(InpVerboseLogging)
            PrintFormat("FLIPDEMON HEDGING VIRTUAL EXIT: broker did not close identifier=%I64u on this attempt; no duplicate request issued in this tick.",
                        live.positionIdentifier);
         return(true);
        }
      PrintFormat("FLIPDEMON HEDGING VIRTUAL EXIT CONFIRMED: identifier=%I64u ticket=%I64u reason=%s.",
                  live.positionIdentifier,live.ticket,stopHit?"VIRTUAL_SL":"VIRTUAL_TP");
      return(true);
     }
   return(true);
  }

// Execute one profitable-only scale-out per hedging leg. This path is deliberately
// separate from the legacy g_posState journal and is only called for multi-leg accounts.
//====================================================================
// MAIN TICK LOOP: SCAN -> SCORE -> ATTACK -> MANAGE -> FLIP -> EXIT -> REASSESS
//====================================================================
void AxProcessTick(void)
  {
   bool snapshotCaptured=false;
   bool multiPositionLifecycleActive=false;
   if(!g_md.OnTickUpdate()) return;
   MqlTick fastCognitionTick;
   if(SymbolInfoTick(_Symbol,fastCognitionTick))
      g_multiSymbolPortfolio.ObserveFastTick(_Symbol,fastCognitionTick,g_md.Point());
   AxUpdateOnnxShadowPortfolio();

   // Resolve broker-confirmed fill markouts from the accepted quote stream.
   // This telemetry never changes execution, exits, or risk sizing.
   if(g_executionMarkout.IsReady())
     {
      MqlTick markoutTick;
      if(SymbolInfoTick(_Symbol,markoutTick))
         g_executionMarkout.Update(markoutTick.time_msc,markoutTick.bid,
                                   markoutTick.ask,g_md.Point());
     }

   // Observational Hawkes update. This consumes the accepted tick only and has no execution authority.
   g_hawkesEventIntensity.Update(g_md);
   g_hawkesEventIntensity.Snapshot(g_hawkesSnapshot);

   // Capture every valid accepted tick before downstream integrity/risk gates can return early.
   // The decision snapshot is attached later if this tick reaches score evaluation.
   if(InpEnableMarketSnapshots)
     {
      MqlTick rawSnapshotTick;
      if(SymbolInfoTick(_Symbol,rawSnapshotTick))
         snapshotCaptured=g_marketSnapshotRecorder.Record(rawSnapshotTick,g_lastScore,
            (int)g_engineState,g_pendingActive,g_haveOpenPosition,(int)g_posState.dir,
            AccountInfoDouble(ACCOUNT_EQUITY),AccountInfoDouble(ACCOUNT_BALANCE),
            AccountInfoDouble(ACCOUNT_MARGIN_FREE),AccountInfoDouble(ACCOUNT_MARGIN_LEVEL),
            g_regimeClassificationAvailable,g_regimeClassification.timestamp,
            (int)g_regimeClassification.regime,g_regimeClassification.regimeConfidence,
            (g_volatilityReady && g_volatility.SuperTrendAvailable()),
            (g_volatilityReady && g_volatility.SuperTrendAvailable())?g_volatility.SuperTrendDirection():0,
            (g_volatilityReady && g_volatility.SuperTrendAvailable())?g_volatility.SuperTrendValue():0.0,
            (g_volatilityReady && g_volatility.SuperTrendAvailable())?g_volatility.SuperTrendMultiplier():0.0,
            (g_volatilityReady && g_volatility.SuperTrendAvailable())?g_volatility.SuperTrendBarTime():0);
     }
   // Check the weekly close timestamp before any entry or pyramid decision.
   // Update() performs no history copy unless a new W1 candle has closed.
   g_w1Institutional.Update();
   g_d1Institutional.Update();
       if(InpUsePremiumDiscountEngine) g_premiumDiscount.Update();
   if(InpEnableMarketMakerModel)
     {
      SAxPremiumDiscountSnapshot mmxmH4Range;
      ZeroMemory(mmxmH4Range);
      g_premiumDiscount.Read(PERIOD_H4,mmxmH4Range);
      if(g_marketMakerModel.Update(mmxmH4Range) && InpVerboseLogging)
         PrintFormat("AUTOPSY X ICT MARKET MAKER MODEL: %s",g_marketMakerModel.Summary());
     }
   if(InpEnableDailyExtremeProjection && g_dailyExtremeProjection.Update() && InpVerboseLogging)
      PrintFormat("AUTOPSY X DAILY EXTREME PROJECTION: %s",g_dailyExtremeProjection.Summary());
   g_h4TrendBreakout.Update(); // internally throttled to the latest completed H4 bar
   g_spreadCost.Observe(g_md.CurrentBid(),g_md.CurrentAsk(),g_md.Point());
   // Calendar refresh is internally throttled, never queried on every tick.
   g_newsDefense.Update(false);
   AxRefreshPeriodCashFlowBaselines();
   g_risk.OnTickHousekeeping();
   g_multiSymbolRiskRegistry.OnTickHousekeepingAll();
   g_afe.OnTickHousekeeping();
   g_accountFlip.OnTickHousekeeping();

   // Refresh broker tickets each valid tick. Never run the legacy single-position
   // exit manager against an arbitrary leg in a multi-position hedging campaign.
   if(!g_hedgingPositionManager.RefreshAll(InpMagicNumber))
     {
      g_pyramidReady=false;
      if(InpVerboseLogging)
         PrintFormat("FLIPDEMON POSITION SNAPSHOT: incomplete (%s); execution remains blocked.",
                     g_hedgingPositionManager.FailureReason());
      return;
     }
   // Recover full-liquidation actionCode=4 first, then partial actionCode=3.
   // Both paths reconcile broker history and never resend an uncertain request.
   bool tickFullCloseResolved=AxRecoverLockedHedgingFullCloseActions();
   bool tickPartialCloseResolved=false;
   // Do not starve independent hedging partial-close recovery behind an
   // unresolved full-close identifier. The tick remains blocked below.
   if(tickFullCloseResolved ||
      AccountInfoInteger(ACCOUNT_MARGIN_MODE)==ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
      tickPartialCloseResolved=AxRecoverLockedPartialCloseActions();
   if(!tickFullCloseResolved || !tickPartialCloseResolved) return;
   if(!AxReconcileVirtualExitTickets(false)) return;
   if(!AxReconcilePyramidCampaignTickets(false)) return;

   // A single off-chart position is already a portfolio lifecycle, not a
   // legacy chart-symbol position. Detect it before any chart-only manager runs.
   // Multi-symbol mode has one lifecycle owner: the portfolio controller. Even a single
   // chart-symbol position must bypass the legacy chart manager, because the timer
   // already evaluates every configured symbol and owns full-campaign exits.
   // This also prevents tick-side and timer-side managers racing on the same ticket.
   bool portfolioPositionLifecycleRequired=(g_multiSymbolPortfolio.SymbolCount()>1 ||
                                             g_hedgingPositionManager.HasMultiplePositions());
   for(int positionIndex=0;positionIndex<g_hedgingPositionManager.Count();positionIndex++)
     {
      SAxManagedPosition portfolioPosition;
      if(!g_hedgingPositionManager.GetAt(positionIndex,portfolioPosition))
         return;
      if(portfolioPosition.symbol!=_Symbol)
         portfolioPositionLifecycleRequired=true;
     }

   // Persisted virtual SL/TP is symbol/ticket scoped and protects even one
   // off-chart position. Break-even remains in the existing multi-leg path.
   if(portfolioPositionLifecycleRequired)
     {
      if(!AxManageHedgingVirtualExitTickets())
        {
         g_virtualExitReady=false;
         g_hedgingLifecycleLock=true;
         g_engineState=AX_ENGINE_PAUSED;
         Print("FLIPDEMON PORTFOLIO VIRTUAL EXIT: ticket-specific full-close orchestration failed; campaign quarantined.");
         return;
        }
      if(!g_hedgingPositionManager.RefreshAll(InpMagicNumber) ||
         !AxReconcileVirtualExitTickets(false))
        {
         g_virtualExitReady=false;
         g_hedgingLifecycleLock=true;
         g_engineState=AX_ENGINE_PAUSED;
         Print("FLIPDEMON PORTFOLIO LIFECYCLE: post-management broker reconciliation failed; campaign quarantined.");
         return;
        }
     }

   // Audit every leg against its durable exit and campaign records. Ticket-specific
   // protective exits remain active; signal exits are evaluated after this tick's
   // blended score is available, with new entries held until the campaign resolves.
   SAxHedgingCampaignSnapshot hedgingSnapshot;
   if(!g_hedgingCampaignLifecycle.Evaluate(g_hedgingPositionManager,
                                            g_positionStateRegistry,
                                            g_virtualExitRegistry,
                                            g_pyramidCampaignRegistry,
                                            hedgingSnapshot))
     {
      g_hedgingLifecycleLock=true;
      g_pyramidReady=false;
      g_engineState=AX_ENGINE_PAUSED;
      PrintFormat("FLIPDEMON HEDGING LIFECYCLE AUDIT FAILED: %s; all new execution remains blocked.",
                  hedgingSnapshot.failureReason);
      return;
     }
   if(portfolioPositionLifecycleRequired)
     {
      // A verified multi-symbol or multi-leg snapshot is an operating condition,
      // not a state corruption event. The portfolio controller owns its exits.
      g_pyramidReady=false;
      g_engineState=AX_ENGINE_PAUSED;
      if(InpVerboseLogging)
         PrintFormat("FLIPDEMON PORTFOLIO POSITION MANAGEMENT: %d live legs reconciled; symbol-owned exits remain active; fresh entries stay blocked pending campaign evaluation.",
                     g_hedgingPositionManager.Count());
      multiPositionLifecycleActive=true;
     }
   // Rehydrate the legacy single-position controller when a managed multi-leg
   // campaign has reduced to one remaining position. The registry is authoritative;
   // never reuse the state of a leg that has already closed.
   if(g_hedgingPositionManager.Count()==1 && !portfolioPositionLifecycleRequired)
     {
      SAxManagedPosition remainingPosition;
      SAxPositionLifecycleRecord remainingState;
      if(!g_hedgingPositionManager.GetAt(0,remainingPosition) ||
         !g_positionStateRegistryReady || !g_positionStateRegistry.IsPersisting() ||
         !g_positionStateRegistry.FindByIdentifier(remainingPosition.positionIdentifier,remainingState) ||
         !remainingState.state.active ||
         remainingState.positionIdentifier!=remainingPosition.positionIdentifier ||
         remainingState.ticket!=remainingPosition.ticket ||
         remainingState.symbol!=remainingPosition.symbol ||
         remainingState.magic!=remainingPosition.magic ||
         remainingState.state.dir!=remainingPosition.direction)
        {
         g_recoveryReady=false;
         g_hedgingLifecycleLock=true;
         g_engineState=AX_ENGINE_PAUSED;
         Print("FLIPDEMON POSITION HANDOFF: remaining position has no exact durable state; legacy exits and new entries remain blocked.");
         return;
        }
      g_posState=remainingState.state;
      g_positionIdentifier=remainingState.positionIdentifier;
      g_haveOpenPosition=true;
     }
   else if(g_hedgingPositionManager.Count()==0)
     {
      g_haveOpenPosition=false;
      g_positionIdentifier=0;
      g_posState.active=false;
     }

   if(g_hedgingLifecycleLock)
     {
      g_engineState=AX_ENGINE_PAUSED;
      return;
     }

   // Broker transactions can arrive in several callbacks and in an order that differs
   // from the original request. Re-scan the actual account snapshot on the next valid tick.
   // Keep the dirty flag set on an unknown snapshot so the next tick retries reconciliation.
   if(g_accountRiskReconciliationPending)
     {
      SAxAccountRiskSnapshot transactionRisk;
      string transactionBudgetReason="";
      if(!g_accountRisk.Scan(transactionRisk) || !transactionRisk.exposureKnown ||
         !AxStampAdaptiveSurvivalBudget(transactionRisk,transactionBudgetReason))
        {
         g_accountRiskIntegrityLock=true;
         if(InpVerboseLogging) PrintFormat("FLIPDEMON TRANSACTION RECONCILIATION: exposure unknown; entries locked; %s",transactionRisk.failureReason);
        }
      else
        {
         bool distributedWithinCap=true;
         string distributedReconcileError="";
         bool distributedReconciled=(InpExecutionMode!=AX_EXEC_LIVE ||
            g_distributedRiskCoordinator.Reconcile(transactionRisk,distributedWithinCap,distributedReconcileError));
         if(!distributedReconciled)
           {
            g_accountRiskIntegrityLock=true;
            if(InpVerboseLogging)
               PrintFormat("FLIPDEMON DISTRIBUTED RISK: transaction snapshot not accepted; entries locked and retry retained (%s).",
                           distributedReconcileError);
           }
         else
           {
            double transactionCapacityMoney=0.0;
            string transactionCapacityReason="";
            bool transactionCapacityOk=AxAdaptiveSurvivalBudgetWithinCapacity(
               transactionCapacityMoney,transactionCapacityReason);
            g_accountRiskReconciliationPending=false;
            if(!transactionCapacityOk || !distributedWithinCap)
              {
               g_accountRiskIntegrityLock=true;
               PrintFormat("FLIPDEMON TRANSACTION RECONCILIATION: adaptive monetary capacity failed; localRisk=%.2f localCapacity=%.2f reason=%s centralWithinCap=%s; new entries locked.",
                           transactionRisk.existingRiskMoney,transactionCapacityMoney,
                           transactionCapacityReason,distributedWithinCap?"true":"false");
              }
            else if(g_accountRiskIntegrityLock)
              {
               g_accountRiskIntegrityLock=false;
               Print("FLIPDEMON TRANSACTION RECONCILIATION: local and central broker snapshots clean; account risk lock cleared.");
              }
           }
        }
     }

   // A confirmed entry deal only schedules reconciliation. The next tick reads the
   // broker's actual net position, not request/result volume, and records the campaign
   // only when its protective stop is present on the correct side of the market.
   if(g_pyramidReconcilePending)
     {
      bool foundCampaignPosition=false;
      for(int p=0;p<PositionsTotal();p++)
        {
         ulong positionTicket=PositionGetTicket(p);
         if(positionTicket==0) continue;
         if(PositionGetString(POSITION_SYMBOL)!=_Symbol ||
            (ulong)PositionGetInteger(POSITION_MAGIC)!=InpMagicNumber)
            continue;

         foundCampaignPosition=true;
         double positionOpen=PositionGetDouble(POSITION_PRICE_OPEN);
         double positionSl=PositionGetDouble(POSITION_SL);
         long positionType=PositionGetInteger(POSITION_TYPE);
         bool protectedPosition=(positionSl>0.0 &&
            ((positionType==POSITION_TYPE_BUY && positionSl<positionOpen) ||
             (positionType==POSITION_TYPE_SELL && positionSl>positionOpen)));
         if(!protectedPosition)
           {
            g_pyramidReady=false;
            if(InpVerboseLogging)
               PrintFormat("FLIPDEMON PYRAMID: confirmed fill awaits a valid protective stop; ticket=%I64u. Scale-ins blocked.",
                           positionTicket);
            break;
           }

         bool reconciled=false;
         if(g_pyramidCampaignRegistry.IsPersisting() &&
            g_pyramidEngine.Ready() &&
            g_pyramidCampaignRegistry.ReconcileLivePosition(positionTicket,reconciled) &&
            reconciled)
           {
            g_pyramidReady=true;
            g_pyramidReconcilePending=false;
            PrintFormat("FLIPDEMON PYRAMID: broker-confirmed campaign reconciled; ticket=%I64u volume=%.8f SL=%.8f. No tier is inferred from request acceptance.",
                        positionTicket,PositionGetDouble(POSITION_VOLUME),positionSl);
           }
         else
           {
            g_pyramidReady=false;
            if(InpVerboseLogging)
               PrintFormat("FLIPDEMON PYRAMID: broker history/registry reconciliation incomplete for ticket=%I64u; retrying and keeping scale-ins blocked.",
                           positionTicket);
           }
         break;
        }
      // No matching position yet can mean the transaction callback arrived before the
      // terminal's position snapshot caught up. Retain the pending flag and retry next tick.
      if(!foundCampaignPosition)
         g_pyramidReady=false;
     }

   //--- roll the "poor fills today" counter at broker midnight, same day boundary RiskEngine uses ---
   MqlDateTime dtNow; TimeToStruct(TimeCurrent(),dtNow);
   datetime today = TimeCurrent()-(dtNow.hour*3600+dtNow.min*60+dtNow.sec);
   if(today!=g_lastStatsDay) { g_lastStatsDay=today; g_poorFillsToday=0; }

   // A netting reversal preserves POSITION_IDENTIFIER but replaces POSITION_TICKET.
   // Until close/open allocation and campaign reassignment are implemented, the new broker
   // position is deliberately left untouched. In particular, never run old-side flip/exit
   // logic against the residual opposite position. Account-wide risk reconciliation above
   // continues to observe the broker's actual position and new entries remain locked.
   if(g_nettingReversalQuarantined)
     {
      g_engineState=AX_ENGINE_PAUSED;
      return;
     }

   //--- position may have closed externally (SL/TP hit, manual intervention) ---
   // Resolve delayed scale-out accounting before processing the next signal.

   if(g_haveOpenPosition && !PositionSelectByTicket(g_posState.ticket))
      AxRecordExternalClose();

   //--- SCAN: cheap per-tick microstructure/momentum update ---
   g_mom.Update(g_md);
   g_micro.Update(_Symbol,g_md,g_mom);
   if(InpGapContinuousExecutionEnabled)
     {
      g_gapExecution.AssessContinuousMarket(g_md.CurrentBid(),g_md.CurrentAsk(),g_md.Point(),
         g_micro.Rolling100SpreadAvgPts(),g_micro.RollingSpreadSampleCount(),
         InpGapContinuousMinSpreadSamples,InpMaxSpreadPoints,
         InpGapContinuousNormalizationMultiple,g_gapMarketCondition);
      if(g_gapMarketCondition.state!=g_gapMarketLastState)
        {
         if(InpVerboseLogging)
            PrintFormat("AUTOPSY X GAP CONTINUOUS: state=%d spread=%.2f baseline=%.2f samples=%d allowed=%s reason=%s.",
                        (int)g_gapMarketCondition.state,g_gapMarketCondition.currentSpreadPoints,
                        g_gapMarketCondition.baselineSpreadPoints,g_gapMarketCondition.samples,
                        g_gapMarketCondition.executionConditionsAcceptable?"yes":"no",
                        g_gapMarketCondition.reason);
         g_gapMarketLastState=g_gapMarketCondition.state;
        }
     }
   else
     {
      g_gapMarketCondition.executionConditionsAcceptable=true;
      g_gapMarketCondition.reason="CONTINUOUS_GAP_MODE_DISABLED";
     }
   SAxGapExecutionSignal gapSignal;
   g_gapExecution.Update(_Symbol,TimeTradeServer(),g_md.CurrentBid(),g_md.CurrentAsk(),g_md.Point(),
                         InpGapPostGapSignalEnabled,InpGapPostGapMinPoints,
                         InpGapPostGapWaitSeconds,InpGapPostGapMaxAgeSeconds,
                         InpGapPostGapMaxSpreadPoints,InpGapSpreadNormalizationMultiple,
                         InpGapPostGapMinFollowThroughPoints,InpGapPostGapMinSweepPenetrationPoints,
                         InpGapPostGapAllowSweepReversal,InpGapRolloverSignalEnabled,InpGapRolloverStartMinute,
                         InpGapRolloverEndMinute,InpGapRolloverSpikeMultiple,
                         g_micro.Rolling100SpreadAvgPts(),g_micro.RollingSpreadSampleCount(),
                         gapSignal);
   if(gapSignal.state!=g_gapExecutionLastState || gapSignal.rolloverSpikeObserved)
     {
      if(InpVerboseLogging && (gapSignal.postGapReady || gapSignal.rolloverSpikeObserved ||
                               gapSignal.state==AX_GAP_EXEC_POST_GAP_EXPIRED))
         PrintFormat("AUTOPSY X GAP EXECUTION QUALIFIER: state=%d setup=%d dir=%s gap=%.2f pts spread=%.2f baseline=%.2f elapsed=%I64u ms confirm=%.2f pts rollover_spike=%s reason=%s. Signal-only; no order submitted.",
                     (int)gapSignal.state,(int)gapSignal.setupType,AxDirToString(gapSignal.direction),gapSignal.gapPoints,
                     gapSignal.currentSpreadPoints,gapSignal.baselineSpreadPoints,
                     gapSignal.waitElapsedMs,gapSignal.confirmationDistancePoints,
                     gapSignal.rolloverSpikeObserved?"yes":"no",gapSignal.reason);
      g_gapExecutionLastState=gapSignal.state;
     }
   g_gapExecutionSignal=gapSignal;

   // Emergency protection uses the broker's live account margin level, not the
   // leverage label. A breach closes the EA's exact managed position through the
   // existing reconciled close lifecycle, then stops processing this tick.
   double emergencyMarginLevel=0.0;
   if(g_haveOpenPosition && g_posState.active && g_posState.ticket>0 &&
      g_marginGuard.EmergencyMarginLevelBreached(InpEmergencyMarginLevel,emergencyMarginLevel))
     {
      PrintFormat("FLIPDEMON EMERGENCY MARGIN: level=%.2f%% threshold=%.2f%% ticket=%I64u; requesting reconciled protective close.",
                  emergencyMarginLevel,InpEmergencyMarginLevel,g_posState.ticket);
      if(!AxCloseAndRecord(AX_EXIT_RISK_SHUTDOWN))
         g_engineState=AX_ENGINE_PAUSED;
      return;
     }
   if(InpEnableAdvancedTrendSuite)
     {
      ENUM_AX_SHADOW_EVENT shadowEvent=g_shadowRiver.Update(g_md.CurrentMid(),TimeCurrent());
      if(InpVerboseLogging && shadowEvent!=AX_SHADOW_NONE)
         PrintFormat("AUTOPSY X SHADOW RIVER: event=%d direction=%d extreme=%.10f events=%I64u",
                     (int)shadowEvent,g_shadowRiver.Direction(),g_shadowRiver.ExtremePrice(),
                     g_shadowRiver.EventCount());
      // Refresh against the completed signal bar. If a buffer is temporarily
      // unavailable, retry on subsequent ticks instead of suppressing retries for
      // the entire bar. A reading is current only when its barTime matches this bar.
      datetime advancedClosedBar=iTime(_Symbol,InpAdvancedSignalTimeframe,1);
      if(advancedClosedBar>0)
        {
         SAxAdvancedReading alphaBefore=g_alphaTrend.Read();
         SAxAdvancedReading mfiBefore=g_mfi.Read();
         SAxAdvancedReading slingBefore=g_slingshot.Read();
         bool advancedReadingsCurrent=
            alphaBefore.available && alphaBefore.barTime==advancedClosedBar &&
            mfiBefore.available && mfiBefore.barTime==advancedClosedBar &&
            slingBefore.available && slingBefore.barTime==advancedClosedBar;
         if(!advancedReadingsCurrent || advancedClosedBar!=g_lastAdvancedSignalBar)
           {
            g_alphaTrend.Update();
            g_mfi.Update();
            g_slingshot.Update();
            SAxAdvancedReading alphaAfter=g_alphaTrend.Read();
            SAxAdvancedReading mfiAfter=g_mfi.Read();
            SAxAdvancedReading slingAfter=g_slingshot.Read();
            if(alphaAfter.available && alphaAfter.barTime==advancedClosedBar &&
               mfiAfter.available && mfiAfter.barTime==advancedClosedBar &&
               slingAfter.available && slingAfter.barTime==advancedClosedBar)
               g_lastAdvancedSignalBar=advancedClosedBar;
           }
        }
      if(g_haveOpenPosition)
         g_chandelier.Update(g_posState.dir);
     }

   //--- order flow: session CVD + rolling imbalance/absorption, every tick (O(window) scan, same ---
   //--- performance category as Microstructure's own per-tick loop above) ---
   g_orderFlow.Update(g_md);
   g_hasbrouckImpact.Update(g_md); // Refit every four accepted ticks; diagnostic only
   if(InpEnableMarketSnapshots)
     {
      SAxHasbrouckSnapshot hasbrouckSnapshot;
      g_hasbrouckImpact.Snapshot(hasbrouckSnapshot);
      if(hasbrouckSnapshot.available)
         g_marketSnapshotRecorder.UpdateLatestHasbrouck(
            true,hasbrouckSnapshot.sourceSequence,hasbrouckSnapshot.observationCount,
            hasbrouckSnapshot.immediateImpactPoints,
            hasbrouckSnapshot.cumulativeImpactPoints12);
     }
   if(InpUseOrderFlow)
     {
      // guard barTime>0 the same way the regime/HTF bar-tracking blocks below do - a transient 0
      // from iTime (history-cache eviction/feed hiccup) must never be treated as a new bar boundary,
      // or Footprint would snapshot a partially-filled bar early and then double-count the real
      // boundary once iTime recovers, splitting one bar's grid across two history entries
      datetime fpBarTime = iTime(_Symbol,InpFootprintTimeframe,0);
      if(fpBarTime>0)
         g_footprint.OnTick(fpBarTime,g_md.CurrentMid(),g_orderFlow.LastTickBuyVol(),g_orderFlow.LastTickSellVol());
     }
   g_pulse.Update(g_mom,g_micro,g_regime,g_orderFlow);

   //--- refresh structural regime/liquidity/volume-profile levels only on a new bar - not every tick ---
   bool isNewBarThisTick = false;
   datetime barTime = iTime(_Symbol,InpRegimeTimeframe,0);
   if(barTime!=g_lastBarTime && barTime>0)
     {
      isNewBarThisTick = true;
      g_lastBarTime = barTime;
      g_regime.Update();
      ArraySetAsSeries(g_reflexiveRates,true);
      // Current closed bar plus the prior-close sample needed to calculate
      // gap-inclusive true range for each baseline observation.
      int reflexiveRequiredBars=InpReflexiveRangeLookback+3;
      int reflexiveBarsCopied=CopyRates(_Symbol,InpRegimeTimeframe,0,
                                        reflexiveRequiredBars,
                                        g_reflexiveRates);
      g_reflexiveRatesReady=(reflexiveBarsCopied>=reflexiveRequiredBars);
      ArraySetAsSeries(g_brokenPegRates,true);
      int brokenPegRequiredBars=(int)MathMax(InpBrokenPegCompressionBars+2,22);
      int brokenPegBarsCopied=0;
      g_brokenPegRatesReady=false;
      if(g_brokenPegDetectorReady)
        {
         brokenPegBarsCopied=CopyRates(_Symbol,InpRegimeTimeframe,0,
                                       brokenPegRequiredBars,g_brokenPegRates);
         g_brokenPegRatesReady=(brokenPegBarsCopied>=brokenPegRequiredBars);
        }
      if(InpEnableRegimeClassificationAnalysis)
        {
         if(g_volatilityReady) g_volatility.Update();
         bool intelSampled = g_regimeIntelligence.Sample(_Symbol,InpRegimeTimeframe,
                                                         g_regime,g_macroRegime,
                                                         InpMacroReferenceSymbol,g_regimeIntelSnapshot);
         if(intelSampled)
           {
            bool regimeDataReady = g_volatilityReady && g_volatility.CurrentAtr()>0.0
                                   && g_regime.CurrentAtr()>0.0;
            string regimeDataReason = regimeDataReady ? "" : "Volatility or base-regime history unavailable";
            if(g_regimeClassifier.Sample(_Symbol,InpRegimeTimeframe,regimeDataReady,
                                         regimeDataReason,g_regime,g_volatility,g_mom,
                                         g_regimeIntelSnapshot,g_regimeClassification))
              {
               g_regimeClassificationAvailable = g_regimeClassification.dataQualityOk;
               g_adaptiveMarketRegime.Update(g_regimeClassification);
               if(InpEnableRegimeResearchJournal && g_regimeJournalReady)
                 {
                  if(!g_regimeJournal.Record(g_regimeClassification,g_regimeIntelSnapshot,g_regime,g_volatility))
                    {
                     g_regimeJournalReady=g_regimeJournal.IsPersisting();
                     Print("FLIPDEMON REGIME JOURNAL WARNING: bar record was not durably confirmed; journal disabled for this session. Trading decisions remain unchanged.");
                    }
                 }
               if(InpVerboseLogging)
                  PrintFormat("FLIPDEMON REGIME RESEARCH: %s | confidence=%.1f | age=%d bars | transition=%s | macro=%s | evidence=%s",
                              AxRegimeClassToString(g_regimeClassification.regime),
                              g_regimeClassification.regimeConfidence,
                              g_regimeClassification.regimeAgeBars,
                              g_regimeClassification.transitionDetected ? g_regimeClassification.transitionDescription : "NONE",
                              g_regimeIntelSnapshot.macroDataAvailable ? "AVAILABLE" : "UNAVAILABLE",
                              g_regimeClassification.dataQualityOk ? "VALID" : g_regimeClassification.dataQualityReason);
              }
           }
        }
      g_structure.Update();
      AxUpdateHoldingStructures();
      if(g_purePriceActionReady)
        {
         g_purePriceAction.Update();
         if(InpVerboseLogging) Print("AUTOPSY X SHADOW: ",g_purePriceAction.Summary());
        }
      if(InpUseOrderBlockEngine)
         g_orderBlock.Update(g_md.CurrentMid(),g_structure.LastEvent(),
                             g_structure.LastEventTime(),g_structure.IsDisplacement());
      g_w1Institutional.Update();
      g_d1Institutional.Update();
       if(InpUsePremiumDiscountEngine) g_premiumDiscount.Update();
      g_vpMacd.Update();
      g_liq.RefreshLevels();
      g_volProfile.Refresh();
      g_adaptiveConfMultiplier = AxAdaptiveConfidenceMultiplier();
      g_entryEngine.Configure(InpMinConfidenceToEnter*g_adaptiveConfMultiplier);

      // VWAP Trend Engine (Zarattini & Aziz 2023) - refreshed at the same once-per-bar cadence as
      // regime/liquidity above, reusing the ATR CRegimeEngine just updated rather than computing a
      // second volatility read. g_vwapValue stays -1 (unavailable) rather than 0 when the engine
      // can't compute a real reading - AxBuildEntryReason/the dashboard/g_vwapTrend all treat that
      // as "no read", never as a price of zero.
      double closedBarCloseCandidate = iClose(_Symbol,InpRegimeTimeframe,1);
      if(closedBarCloseCandidate>0)
        {
         g_lastClosedBarClose = closedBarCloseCandidate;
         g_vwapValue = g_vwap.GetVWAP(_Symbol,InpRegimeTimeframe);
         g_vwapTrend = g_vwap.ClassifyVWAPTrend(g_lastClosedBarClose,g_vwapValue,g_regime.CurrentAtr());
         bool advancedChartRead=false;
         if(g_advancedVwapReady)
           {
            g_multiSymbolAdvancedVwap.UpdateAll();
            advancedChartRead=g_multiSymbolAdvancedVwap.Read(_Symbol,g_advancedVwapSnapshot);
           }
         if(g_advancedVwapReady && advancedChartRead)
           {
            if(InpVerboseLogging)
               PrintFormat("AUTOPSY X ADV VWAP: symbol=%s regime=%s dynamic=%.10f swingHigh=%.10f swingLow=%.10f MTF=%d/%d slopeATR=%.3f distanceATR=%.3f acceptance=%.2f reclaim=%s rejection=%s bandsZ=%.2f cross=%s confluence=%d/10.",
                           _Symbol,g_advancedVwapSnapshot.regime,
                           g_advancedVwapSnapshot.dynamicSwingVwap,
                           g_advancedVwapSnapshot.swingHighAnchoredVwap,
                           g_advancedVwapSnapshot.swingLowAnchoredVwap,
                           g_advancedVwapSnapshot.mtfBullishVotes,
                           g_advancedVwapSnapshot.mtfBearishVotes,
                           g_advancedVwapSnapshot.vwapSlopeAtr,
                           g_advancedVwapSnapshot.priceDistanceAtr,
                           g_advancedVwapSnapshot.acceptanceRatio,
                           g_advancedVwapSnapshot.bullishReclaim?"YES":"NO",
                           g_advancedVwapSnapshot.bearishRejection?"YES":"NO",
                           g_advancedVwapSnapshot.bandZScore,
                           g_advancedVwapSnapshot.crossoverDirection==AX_DIR_BUY ? "BULLISH" :
                           g_advancedVwapSnapshot.crossoverDirection==AX_DIR_SELL ? "BEARISH" : "NONE",
                           g_advancedVwapSnapshot.confluenceScore);
           }
         else if(g_advancedVwapReady && InpVerboseLogging)
           {
            Print("AUTOPSY X ADV VWAP: chart-symbol data unavailable or incomplete; no confluence evidence emitted.");
           }
         if(g_ouResearchReady)
           {
            datetime ouClosedBarTime=iTime(_Symbol,InpRegimeTimeframe,1);
            if(g_vwapResidualSampler.Push(ouClosedBarTime,g_lastClosedBarClose,g_vwapValue) &&
               g_vwapResidualSampler.Ready())
              {
               double ouResiduals[];
               int ouCopied=g_vwapResidualSampler.CopyObservations(ouResiduals);
               if(ouCopied>=30)
                 {
                  SAxOUResult ouCandidate;
                  if(g_ouResearch.Evaluate(ouResiduals,(double)g_vwapResidualSampler.IntervalSeconds(),ouCandidate))
                    {
                     g_ouResearchResult=ouCandidate;
                     if(g_ouResearchResult.state!=g_lastOuResearchState)
                       {
                        PrintFormat("AUTOPSY X OU RESEARCH: state=%d samples=%d beta=%.5f halves=%.5f/%.5f drift=%.5f halfLife=%.1fs z=%.3f R2=%.3f reason=%s. OBSERVATIONAL ONLY.",
                                    g_ouResearchResult.state,g_ouResearchResult.sampleCount,
                                    g_ouResearchResult.autoregressiveCoefficient,
                                    g_ouResearchResult.firstHalfBeta,g_ouResearchResult.secondHalfBeta,
                                    g_ouResearchResult.betaDrift,g_ouResearchResult.halfLifeSeconds,
                                    g_ouResearchResult.currentZScore,g_ouResearchResult.rSquared,
                                    g_ouResearchResult.reason);
                        g_lastOuResearchState=g_ouResearchResult.state;
                       }
                    }
                 }
              }
           }
        }
      else
        {
         // iClose() returning 0 means the closed bar's price genuinely isn't available yet (a
         // fresh history cache right after EA start, a brief feed/history gap) - MQL5 documents
         // this as a real, non-error return value, not an exception. A zero price is never a real
         // market price, so it must never be trusted as one: force everything downstream that
         // depends on it back to "unavailable" rather than let a spurious 0 corrupt the trend
         // classification or arm/fire the mechanical VWAP exit off bad data.
         g_vwapValue = -1.0;
         g_vwapTrend = "NEUTRAL";
        }
      if(InpUseContinuationIntelligence)
         g_continuationIntelligence.Update(TimeTradeServer()>0?TimeTradeServer():TimeCurrent(),g_vwapValue,g_regime.CurrentAtr(),g_vwapTrend,true);
     }
   //--- HTF confluence structure refreshes on its own, slower bar clock ---
   datetime htfBarTime = iTime(_Symbol,InpHtfTimeframe,0);
   if(htfBarTime!=g_lastHtfBarTime && htfBarTime>0)
     {
      g_lastHtfBarTime = htfBarTime;
      g_regimeHtf.Update();
     }
   g_liq.UpdateTick(g_md.CurrentBid(),g_md.CurrentAsk(),g_mom.DisplacementPts(),g_md.Point());
   if(InpUseFvgRetestEngine) g_fvg.Update(g_md.CurrentMid());
   if(InpUseOrderBlockEngine)
      g_orderBlock.Update(g_md.CurrentMid(),g_structure.LastEvent(),
                          g_structure.LastEventTime(),g_structure.IsDisplacement());
   // Classification consumes the last CLOSED bar only and is guarded internally against
   // repeated ticks. It labels reversal, continuation or unconfirmed sweep evidence; it does
   // not alter the scorer, execution decision or account-risk controls.
   datetime liquidityClosedBarTime=iTime(_Symbol,InpRegimeTimeframe,1);
   double liquidityClosedBarOpen=iOpen(_Symbol,InpRegimeTimeframe,1);
   double liquidityClosedBarClose=iClose(_Symbol,InpRegimeTimeframe,1);
   double liquidityPoint=g_md.Point();
   if(liquidityPoint>0.0 && liquidityClosedBarTime>0 &&
      liquidityClosedBarOpen>0.0 && liquidityClosedBarClose>0.0)
     {
      // Use the signed body of the SAME completed candle. Tick momentum is live and may point
      // the other way, so it must never confirm a historical closed-bar liquidity event.
      double closedBarDisplacementPts=(liquidityClosedBarClose-liquidityClosedBarOpen)/liquidityPoint;
      ENUM_AX_STRUCTURE_EVENT closedBarStructureEvent=AX_STRUCT_NONE;
      if(g_structure.LastEventTime()==liquidityClosedBarTime)
         closedBarStructureEvent=g_structure.LastEvent();
      g_liq.ClassifyClosedBar(liquidityClosedBarClose,closedBarDisplacementPts,
                              g_structure.IsDisplacement(),closedBarStructureEvent,
                              liquidityClosedBarTime);
     }
   // Observational reflexive snapshot: consumes existing market, order-flow and regime
   // outputs. It does not change scores, trade permission, sizing or execution.
   if(g_reflexiveMetricsReady)
     {
      int reflexiveRateCount=(g_reflexiveRatesReady ?
                              ArraySize(g_reflexiveRates) : 0);
      g_reflexiveMetrics.Evaluate(g_md,g_orderFlow,g_regime,g_reflexiveRates,
                                  reflexiveRateCount,g_reflexiveSnapshot);
     }

   // Broken Peg consumes the same closed-bar clock, existing equal-liquidity
   // levels and reflexive snapshot. Only its bounded score evidence is consumed
   // later; it cannot grant permission or modify sizing and order state.
   if(g_brokenPegDetectorReady && g_brokenPegRatesReady && g_reflexiveMetricsReady)
     {
      SAxBrokenPegSnapshot brokenPegObservation;
      int brokenPegRateCount=ArraySize(g_brokenPegRates);
      double brokenPegSpread=g_md.CurrentAsk()-g_md.CurrentBid();
      if(g_brokenPegDetector.EvaluateClosedBar(
            g_brokenPegRates,brokenPegRateCount,g_liq,g_reflexiveSnapshot,
            g_regime.CurrentAtr(),brokenPegSpread,brokenPegObservation))
        {
         g_brokenPegSnapshot=brokenPegObservation;
         if(InpVerboseLogging)
            PrintFormat("AUTOPSY X BROKEN PEG SHADOW | state=%d direction=%d compression_atr=%.3f volume_ratio=%.2f body_ratio=%.2f reason=%s",
               (int)g_brokenPegSnapshot.state,g_brokenPegSnapshot.direction,
               g_brokenPegSnapshot.compressionAtr,g_brokenPegSnapshot.tickVolumeRatio,
               g_brokenPegSnapshot.bodyRatio,g_brokenPegSnapshot.reason);
        }
     }

   datetime orbServerTime=TimeTradeServer();
   if(orbServerTime<=0) orbServerTime=TimeCurrent();
   g_advancedSessionOrb.Update(_Symbol,orbServerTime,g_md.Point());

   // Supervisory evidence shadow pass. Existing timestamped reads only.
   // No effect on score, entry, execution or account-risk authority.
   if(isNewBarThisTick)
     {
      g_evidenceArbitrator.Clear();
      SAxW1Snapshot w1EvidenceSnapshot=g_w1Institutional.Snapshot();
      SAxD1Snapshot d1EvidenceSnapshot=g_d1Institutional.Snapshot();
      g_institutionalEvidenceAdapter.AddW1(w1EvidenceSnapshot,g_evidenceArbitrator);
      g_institutionalEvidenceAdapter.AddD1(d1EvidenceSnapshot,g_evidenceArbitrator);
      int structureEvidenceAge=PeriodSeconds(InpRegimeTimeframe)*3;
      if(structureEvidenceAge<=0) structureEvidenceAge=3600;
      g_institutionalEvidenceAdapter.AddStructureEvent(
         g_structure.LastEvent(),g_structure.LastEventTime(),
         structureEvidenceAge,g_evidenceArbitrator);
      SAxArbitrationResult shadowResult=g_evidenceArbitrator.Resolve(TimeCurrent());
      if(InpVerboseLogging)
         PrintFormat("AUTOPSY X EVIDENCE SHADOW: direction=%s strength=%.1f conflict=%.3f fresh=%d stale=%d unavailable=%d groups=%d reason=%s",
                     shadowResult.direction==AX_DIR_BUY?"BUY":
                     shadowResult.direction==AX_DIR_SELL?"SELL":"WAIT",
                     shadowResult.directionalStrength,shadowResult.conflictRatio,
                     shadowResult.freshEvidenceCount,shadowResult.staleEvidenceCount,
                     shadowResult.unavailableEvidenceCount,
                     shadowResult.independentGroupCount,shadowResult.reason);
     }

   //--- SCORE ---
   SAxScore score = g_scorer.Evaluate(g_md,g_mom,g_micro,g_liq,g_regime);
   if(InpEnableAdvancedTrendSuite)
     {
      SAxAdvancedReading alphaRead=g_alphaTrend.Read();
      SAxAdvancedReading mfiRead=g_mfi.Read();
      SAxAdvancedReading slingRead=g_slingshot.Read();
      SAxUltimateTrendAlpha trendAlpha=g_ultimateTrendAlpha.Evaluate(
         g_w1Institutional.AllowsDirection(AX_DIR_BUY),
         g_w1Institutional.AllowsDirection(AX_DIR_SELL),
         g_d1Institutional.AllowsDirection(AX_DIR_BUY),
         g_d1Institutional.AllowsDirection(AX_DIR_SELL),
         g_h4TrendBreakout.Bias(),alphaRead,mfiRead,slingRead,g_shadowRiver.Direction());

      AxApplyAdvancedTrendScoreBonus(score,trendAlpha);
      g_openCloseCross.Update();
      SAxAdvancedReading openCloseRead=g_openCloseCross.Read();
      AxApplyOpenCloseCrossScoreBonus(score,openCloseRead);
      if(InpEnableMultiTimeframeMA && mtfMaReady)
        {
         g_multiTimeframeMA.Update();
         SAxMultiTimeframeMARead maRead=g_multiTimeframeMA.Read();
         AxApplyMultiTimeframeMAScoreBonus(score,maRead);
         AxApplyUltimateMAMFIScoreBonus(score,maRead,mfiRead);
        }
      if(InpVerboseLogging && isNewBarThisTick)
        {
         SAxUltimateTrendAlpha alphaSnapshot=g_ultimateTrendAlpha.Last();
         SAxAdaptiveRegimePosture regimePosture=g_adaptiveMarketRegime.Read();
         double chandelierStop=0.0;
         bool chandelierAvailable=g_haveOpenPosition && g_chandelier.Stop(g_posState.dir,chandelierStop);
         PrintFormat("AUTOPSY X ULTIMATE TREND ALPHA: available=%s direction=%s score(B/S)=%.1f/%.1f confidence=%.1f | adaptive regime=%s research multiplier=%.2f | Chandelier=%s %.10f",
                     alphaSnapshot.available?"YES":"NO",
                     alphaSnapshot.direction==AX_DIR_BUY?"BUY":alphaSnapshot.direction==AX_DIR_SELL?"SELL":"NONE",
                     alphaSnapshot.buyScore,alphaSnapshot.sellScore,alphaSnapshot.confidence,
                     regimePosture.label,regimePosture.researchMultiplier,
                     chandelierAvailable?"READY":"UNAVAILABLE",chandelierStop);
        }
     }
   AxApplyAdvancedVWAPScoreBonus(score);
   AxApplyReflexiveBrokenPegScoreBonus(score);
   AxApplyOrderFlowBonus(score);
   AxApplyH4BreakoutBonus(score);
   AxApplyAdvancedORBScoreBonus(score);
   AxApplyPremiumDiscountScoreBonus(score);
   AxApplyFvgRetestScoreBonus(score);
   AxApplyOrderBlockScoreBonus(score);
    AxApplyMarketMakerModelScoreBonus(score);
   AxApplyContinuationIntelligenceBonus(score);
   if(g_structuralMomentumReady)
      g_structuralMomentum.ApplyConfirmation(score,InpStructuralMomentumScoreWeight);
   g_lastScore = score; // dashboard reads this, not g_scorer.Last(), so it shows the blended score
   // Attach the exact same-tick blended decision to the raw snapshot captured at handler entry.
   if(snapshotCaptured)
      g_marketSnapshotRecorder.UpdateLastDecision(g_lastScore,(int)g_engineState,
         g_pendingActive,g_haveOpenPosition,(int)g_posState.dir,
         AccountInfoDouble(ACCOUNT_EQUITY),AccountInfoDouble(ACCOUNT_BALANCE),
         AccountInfoDouble(ACCOUNT_MARGIN_FREE),AccountInfoDouble(ACCOUNT_MARGIN_LEVEL),
         g_regimeClassificationAvailable,g_regimeClassification.timestamp,
         (int)g_regimeClassification.regime,g_regimeClassification.regimeConfidence,
         (g_volatilityReady && g_volatility.SuperTrendAvailable()),
         (g_volatilityReady && g_volatility.SuperTrendAvailable())?g_volatility.SuperTrendDirection():0,
         (g_volatilityReady && g_volatility.SuperTrendAvailable())?g_volatility.SuperTrendValue():0.0,
         (g_volatilityReady && g_volatility.SuperTrendAvailable())?g_volatility.SuperTrendMultiplier():0.0,
         (g_volatilityReady && g_volatility.SuperTrendAvailable())?g_volatility.SuperTrendBarTime():0);
   g_accuracy.OnTickUpdate(g_md.CurrentMid());
   //--- sample into the accuracy engine on signal-direction change or at most once/second -   ---
   //--- registering every tick of a sustained signal would saturate the ring buffer on fast-  ---
   //--- ticking symbols before the longer horizons (10s/30s) get a chance to resolve          ---
   if(score.action!=AX_DIR_NONE)
     {
      bool changed = (score.action!=g_lastAccSignalDir);
      bool throttleElapsed = (TimeCurrent()-g_lastAccSignalTime)>=1;
      if(changed || throttleElapsed)
        {
         g_accuracy.RegisterSignal(TimeCurrent(),g_md.CurrentMid(),score.action);
         g_lastAccSignalDir  = score.action;
         g_lastAccSignalTime = TimeCurrent();
        }
     }
   else
      g_lastAccSignalDir = AX_DIR_NONE;

   //--- KILL SWITCH / catastrophic execution guard ---
   if(g_consecutiveExecFailures>=InpMaxConsecutiveExecFailures && !g_risk.IsKilled())
      g_risk.ActivateKillSwitch("Catastrophic execution failures");

   if(g_risk.IsKilled())
     {
      g_engineState = AX_ENGINE_KILLED;
      if(multiPositionLifecycleActive && InpCloseAllOnKill)
        {
         if(!AxCloseOneHedgingPositionForRiskShutdown())
            Print("FLIPDEMON HEDGING KILL SHUTDOWN: one-leg close did not complete; durable action state retained.");
         return;
        }
      if(g_haveOpenPosition && InpCloseAllOnKill)
         AxCloseAndRecord(AX_EXIT_MANUAL_KILL);
      return;
     }

   //--- RISK SHUTDOWN: daily loss limit ---
   if(g_risk.DailyLossLimitBreached())
     {
      g_engineState = AX_ENGINE_PAUSED;
      if(multiPositionLifecycleActive)
        {
         if(!AxCloseOneHedgingPositionForRiskShutdown())
            Print("FLIPDEMON HEDGING DAILY-LOSS SHUTDOWN: one-leg close did not complete; durable action state retained.");
         return;
        }
      if(g_haveOpenPosition)
         AxCloseAndRecord(AX_EXIT_RISK_SHUTDOWN);
      return;
     }

   // Multi-leg signal exits run after this tick's blended score and accuracy
   // snapshot, but before legacy single-position management or any entry route.
   if(multiPositionLifecycleActive)
     {
      bool hedgingCloseAttempted=false;
      if(!AxManageHedgingSignalExitTickets(hedgingCloseAttempted))
         return;
      if(hedgingCloseAttempted)
         return; // close path refreshed broker state; re-evaluate remaining legs next tick

      SAxHedgingCampaignGroup campaignGroups[];
      int campaignGroupCount=0;
      string campaignGroupFailure="";
      if(!g_hedgingCampaignLifecycle.BuildGroups(
            g_hedgingPositionManager,g_positionStateRegistry,
            g_virtualExitRegistry,g_pyramidCampaignRegistry,
            campaignGroups,campaignGroupCount,campaignGroupFailure))
        {
         g_hedgingLifecycleLock=true;
         g_pyramidReady=false;
         g_engineState=AX_ENGINE_PAUSED;
         PrintFormat("FLIPDEMON CAMPAIGN GROUP EVALUATION FAILED: %s; all new execution remains blocked.",
                     campaignGroupFailure);
         return;
        }
      if(InpVerboseLogging)
         for(int groupIndex=0;groupIndex<campaignGroupCount;groupIndex++)
            PrintFormat("FLIPDEMON CAMPAIGN GROUP: id=%s direction=%s legs=%d tiers=%d lots=%.8f floatingPnl=%.2f parentTicket=%I64u latestDeal=%I64u.",
                        campaignGroups[groupIndex].campaignId,
                        campaignGroups[groupIndex].direction==AX_DIR_BUY?"BUY":"SELL",
                        campaignGroups[groupIndex].legCount,
                        campaignGroups[groupIndex].tierCount,
                        campaignGroups[groupIndex].grossLots,
                        campaignGroups[groupIndex].floatingPnl,
                        campaignGroups[groupIndex].parentTicket,
                        campaignGroups[groupIndex].latestTierDealTicket);
      // A healthy portfolio campaign is not a global entry lock. The timer-side
      // controller has already reconciled every live leg, evaluated symbol-owned
      // exits and audited durable campaign state. Keep the portfolio controller
      // eligible to consider another independent symbol opportunity. Genuine
      // risk, recovery and lifecycle faults return above and retain their locks.
      g_engineState=AX_ENGINE_ACTIVE;
      return;
     }

   //--- MANAGE / FLIP / EXIT ---
   if(g_haveOpenPosition)
     {
      g_engineState = AX_ENGINE_MANAGING;
      if(g_tradeLifecycle.SetupId()==g_posState.setupId &&
         g_tradeLifecycle.State()==AX_LIFECYCLE_POSITION_ACTIVE &&
         !g_tradeLifecycle.TransitionTo(AX_LIFECYCLE_POSITION_MANAGED))
        {
         g_recoveryReady=false;
         PrintFormat("FLIPDEMON LIFECYCLE ERROR: active setup %s could not enter POSITION_MANAGED (%s); new entries blocked.",
                     g_posState.setupId,g_tradeLifecycle.LastError());
        }

      // Pyramid candidate preflight. ANALYSIS_ONLY and PAPER_EXECUTION only log the
       // candidate; broker submission is separately opt-in and guarded by AX_EXEC_LIVE.
       // A candidate must be profitable, directionally valid on completed H1 bars,
       // beyond the last broker-confirmed tier by an ATR gap, and inside the fresh
       // configured account-wide stop-risk budget.
       datetime pyramidClosedBar=iTime(_Symbol,PERIOD_H1,1);
      if(InpEnablePyramidDecision && g_pyramidReady && !g_pyramidReconcilePending &&
         !g_accountRiskIntegrityLock && !g_nettingReversalQuarantined &&
         pyramidClosedBar>0 && pyramidClosedBar!=g_lastPyramidDecisionBar)
        {
         g_lastPyramidDecisionBar=pyramidClosedBar;
         SAxPyramidCampaignRecord campaign;
         if(g_pyramidCampaignRegistry.Find(g_positionIdentifier,campaign) &&
            campaign.active &&
            campaign.positionIdentifier==g_positionIdentifier &&
            campaign.symbol==_Symbol &&
            PositionSelectByTicket(g_posState.ticket) &&
            (ulong)PositionGetInteger(POSITION_IDENTIFIER)==g_positionIdentifier &&
            PositionGetString(POSITION_SYMBOL)==campaign.symbol &&
            (ulong)PositionGetInteger(POSITION_MAGIC)==InpMagicNumber)
           {
            double basketProfit=PositionGetDouble(POSITION_PROFIT)+PositionGetDouble(POSITION_SWAP);
            ENUM_AX_DIR closedTrend=AX_DIR_NONE;
            bool trendCrossed=false;
            bool trendRead=g_multiSymbolPyramidEngines.ReadClosedTrend(campaign.symbol,closedTrend,trendCrossed);
            double atr=0.0;
            bool atrRead=g_multiSymbolPyramidEngines.ReadClosedAtr(campaign.symbol,atr);
            double requiredGap=atrRead?atr*InpPyramidAtrGapMultiplier:0.0;
            SAxPortfolioSymbolSnapshot progressionSnapshot;
            double pyramidProgression=0.0;
            if(g_multiSymbolPortfolio.GetSnapshot(campaign.symbol,progressionSnapshot) &&
               progressionSnapshot.signalReady)
               pyramidProgression=AxOpportunityPyramidMultiplier(
                  progressionSnapshot.score,campaign.dir);
            double candidateLots=0.0;
            if(pyramidProgression>1.0)
               candidateLots=g_multiSymbolPyramidEngines.CalculateTierVolume(
                  campaign.symbol,campaign.baseTierLots,campaign.tierCount+1,
                  AX_PYRAMID_MULTIPLIER,pyramidProgression,0.0,"");
            double volStep=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
            double volMin=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN);
            double volMax=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MAX);
            if(volStep>0.0 && candidateLots>0.0)
               candidateLots=MathFloor((candidateLots+1e-10)/volStep)*volStep;
            candidateLots=MathMin(candidateLots,volMax);
            candidateLots=NormalizeDouble(candidateLots,8);
            MqlTick pyramidTick;
            bool quoteOk=SymbolInfoTick(_Symbol,pyramidTick) &&
                         pyramidTick.bid>0.0 && pyramidTick.ask>=pyramidTick.bid;
            double closedH1=iClose(_Symbol,PERIOD_H1,1);
            bool trigger=(quoteOk && g_multiSymbolPyramidEngines.TierTriggerReached(
               campaign.symbol,campaign.dir,AX_PYRAMID_ATR_GAP,campaign.lastTierFillPrice,
               pyramidTick.bid,pyramidTick.ask,requiredGap,closedH1));
            bool pyramidVwapAligned=(!InpRequireVWAPDirection) ||
                                    (campaign.dir==AX_DIR_BUY && g_vwapValue>0.0 && g_vwapTrend=="BULLISH") ||
                                    (campaign.dir==AX_DIR_SELL && g_vwapValue>0.0 && g_vwapTrend=="BEARISH");
            bool eligible=(g_precisionEntryReady && g_precisionEntry.AllowsDirection(campaign.dir) &&
                           trendRead && atrRead && closedTrend==campaign.dir && pyramidVwapAligned &&
                           basketProfit>=InpPyramidMinProfitMoney &&
                           candidateLots>=volMin && candidateLots>campaign.lastTierFilledLots+volStep*0.25 &&
                           candidateLots<=volMax && trigger &&
                           campaign.lastTriggerBarTime!=pyramidClosedBar);
            if(eligible)
              {
               double stop=PositionGetDouble(POSITION_SL);
               double grossSurvivalCapacityMoney=0.0;
               double remainingNewRiskMoney=0.0;
               double reservedSurvivalRiskMoney=0.0;
               string pyramidRiskReason="";
               int survivalSnapshotMaximumAge=(int)MathMax(1,InpExecutionStressMaxSampleAgeSeconds);
               bool survivalCapacityReady=
                  g_adaptiveSurvivalCapacity.CalculateKnownRemainingRiskMoney(
                     g_risk,g_afe,g_accountRisk,g_distributedRiskCoordinator,
                     (InpExecutionMode==AX_EXEC_LIVE),survivalSnapshotMaximumAge,
                     grossSurvivalCapacityMoney,remainingNewRiskMoney,
                     reservedSurvivalRiskMoney,pyramidRiskReason,
                      (InpExecutionMode==AX_EXEC_LIVE),InpPortfolioCorrelationTimeframe,InpPortfolioCorrelationLookback,InpPortfolioCorrelationMinimumSamples);
               SAxRiskSizingDecision pyramidSizingDecision;
               double survivalAllowedLots=0.0;
               double pyramidAllocation=0.0;
               string pyramidAllocationReason="";
               SAxPortfolioSymbolSnapshot pyramidSnapshot;
               bool opportunityReady=(g_multiSymbolPortfolio.GetSnapshot(campaign.symbol,pyramidSnapshot) &&
                  pyramidSnapshot.signalReady && pyramidSnapshot.score.action==campaign.dir &&
                  AxCalculateOpportunityAllocation(pyramidSnapshot.score,
                     pyramidAllocation,pyramidAllocationReason));
               double pyramidRiskBudget=remainingNewRiskMoney*pyramidAllocation;
               bool symbolSizingReady=false;
               if(survivalCapacityReady && opportunityReady &&
                  MathIsValidNumber(pyramidRiskBudget) && pyramidRiskBudget>0.0)
                  symbolSizingReady=g_multiSymbolRiskRegistry.CalculateLotSizeFromMoney(
                     campaign.symbol,
                     (campaign.dir==AX_DIR_BUY)?pyramidTick.ask:pyramidTick.bid,
                     stop,campaign.dir,pyramidRiskBudget,pyramidSizingDecision,
                     survivalAllowedLots);
               if(!survivalCapacityReady)
                  pyramidRiskReason="MONETARY_SURVIVAL_CAPACITY_UNAVAILABLE: "+pyramidRiskReason;
               else if(!symbolSizingReady)
                  pyramidRiskReason="SYMBOL_RISK_SIZING_UNAVAILABLE: "+
                                    pyramidSizingDecision.rejectionReason;
               candidateLots=MathMin(candidateLots,survivalAllowedLots);
               if(volStep>0.0 && candidateLots>0.0)
                  candidateLots=MathFloor((candidateLots+1e-10)/volStep)*volStep;
               candidateLots=NormalizeDouble(candidateLots,8);
               SAxAccountRiskDecision pyramidRiskDecision;
               if(candidateLots>=volMin &&
                  g_accountRisk.EvaluateMonetaryWithReservations(
                     campaign.symbol,campaign.dir,candidateLots,stop,InpDeviationPoints,
                     grossSurvivalCapacityMoney,reservedSurvivalRiskMoney,
                     pyramidRiskDecision,pyramidRiskReason))
                 {
                  PrintFormat("FLIPDEMON PYRAMID CANDIDATE: tier=%d/%s direction=%s addLots=%.8f basketPnl=%.2f lastTierFill=%.8f requiredGap=%.8f proposedStopRiskMoney=%.2f.",
                               campaign.tierCount+1,
                               "UNLIMITED",
                               campaign.dir==AX_DIR_BUY?"BUY":"SELL",candidateLots,
                               basketProfit,campaign.lastTierFillPrice,requiredGap,
                               pyramidRiskDecision.proposedRiskMoney);
                  if(InpEnablePyramidExecution)
                     AxAttemptPyramidNettingAdd(campaign,candidateLots,pyramidClosedBar);
                 }
               else if(InpVerboseLogging)
                  PrintFormat("FLIPDEMON PYRAMID CANDIDATE BLOCKED: %s",pyramidRiskReason);
              }
           }
        }

      g_exit.UpdateExcursion(g_posState,g_md.CurrentBid(),g_md.CurrentAsk(),
                              g_md.TickValue(),g_md.TickSize());
      bool holdingStructureInvalidated=AxHoldingThesisInvalidated(g_posState.dir);
      SAxExitDecision dec=g_exit.Evaluate(g_posState,holdingStructureInvalidated);
      // Apply the same macro-confirmed W1/D1/H4 reversal rule used by the
      // ticket-owned portfolio lifecycle to the legacy single-position path.
      if(!dec.shouldExit && AxMacroConfirmedStructureExit(g_posState.dir))
        {
         dec.shouldExit=true;
         dec.reason=AX_EXIT_MACRO_STRUCTURE_REVERSAL;
        }
      if(dec.shouldExit)
         AxCloseAndRecord(dec.reason);
     }
   else
     {
      //--- ATTACK: evaluate a fresh entry. Two modes:
      //--- sniper mode arms on a confirmed signal and waits for a genuine pullback-then-resume
      //--- before committing capital (better price, no chasing); legacy mode uses a plain
      //--- one-tick confirmation delay. Either way, conditions are re-verified immediately
      //--- before committing capital.
      // A confirmed Gap Hour setup is an independent trigger, but never an
      // independent execution path. Require the live composite score to agree,
      // then send it through the same preflight and AxAttemptEntry risk pipeline.
      // Keep the ready event latched while the directional score is not aligned;
      // the gap engine expires/resets it on its own M1 lifecycle.
      if(gapSignal.postGapReady)
        {
         string gapEntryReason="";
         bool gapDirectionConfirmed=(gapSignal.direction!=AX_DIR_NONE &&
                                     score.action==gapSignal.direction);
         bool gapPreflightOk=false;
         if(!gapDirectionConfirmed)
            gapEntryReason="GAP_DIRECTION_NOT_CONFIRMED_BY_LIVE_SCORE";
         else
           {
            int gapSessionStart=InpSessionStartHour;
            int gapSessionEnd=InpSessionEndHour;
            int gapRolloverAvoidance=InpAvoidRolloverMinutes;
            if(InpGapHourBypassSessionHours)
              {
               gapSessionStart=0;
               gapSessionEnd=0;
              }
            if(InpGapHourAllowRollover)
               gapRolloverAvoidance=0;
            gapPreflightOk=(AxSpreadCostAllowed(gapEntryReason) &&
                            g_entryEngine.PreFlightCheck(_Symbol,g_md,score,g_risk,g_chop,
                                                         InpEmergencySlPoints,0,0.0,
                                                         gapSessionStart,gapSessionEnd,
                                                         gapRolloverAvoidance,gapEntryReason));
            if(gapPreflightOk && !AxHtfConfluenceOk(gapSignal.direction))
              {
               gapPreflightOk=false;
               gapEntryReason="GAP_HTF_CONFLUENCE_NOT_CONFIRMED";
              }
           }
         if(gapPreflightOk)
           {
            g_engineState=AX_ENGINE_ATTACKING;
            bool gapEntryAccepted=AxAttemptEntry(gapSignal.direction,score,0,"GAP_HOUR",true);
            // Consume after the complete shared entry pipeline has been attempted,
            // whether accepted or rejected, so a single M1 event cannot duplicate orders.
            if(!g_gapExecution.ConsumePostGapSignal())
               Print("FLIPDEMON GAP EXECUTION ERROR: qualified event could not be consumed.");
            if(InpVerboseLogging)
               PrintFormat("FLIPDEMON GAP EXECUTION: %s direction=%s setup=%d gap=%.2f pts reason=%s.",
                           gapEntryAccepted?"ENTRY_PIPELINE_ACCEPTED":"ENTRY_PIPELINE_REJECTED",
                           AxDirToString(gapSignal.direction),(int)gapSignal.setupType,
                           gapSignal.gapPoints,gapSignal.reason);
           }
         else if(InpVerboseLogging)
            PrintFormat("FLIPDEMON GAP EXECUTION: qualified event is waiting for entry confirmation (%s).",
                        gapEntryReason);
        }
      else if(InpUseSniperEntry)
        {
         if(g_sniper.IsArmed())
           {
            bool expired;
            bool triggered = g_sniper.OnTick(g_md.CurrentMid(),expired);
            if(triggered)
              {
               string finalReason;
               if(AxSpreadCostAllowed(finalReason) &&
                  g_entryEngine.FinalConfirm(g_md,g_pendingScore,score,InpMaxSpreadPoints,finalReason) &&
                  AxHtfConfluenceOk(g_pendingScore.action))
                 {
                  g_engineState = AX_ENGINE_ATTACKING;
                  AxAttemptEntry(g_pendingScore.action,score,0,"SNIPER");
                 }
               else if(InpVerboseLogging) PrintFormat("AUTOPSY X: sniper trigger cancelled (%s)",finalReason);
              }
            else if(expired)
              {
               if(InpVerboseLogging) Print("AUTOPSY X: sniper entry expired - no valid retest, standing down");
              }
            else
              {
               g_engineState = AX_ENGINE_ACTIVE; // waiting for the precise retest
              }
           }
         else
           {
            string reason;
            double stopDistPts = InpEmergencySlPoints;
            bool ok = AxSpreadCostAllowed(reason)
                      && g_entryEngine.PreFlightCheck(_Symbol,g_md,score,g_risk,g_chop,stopDistPts,0,0.0,
                                                    InpSessionStartHour,InpSessionEndHour,
                                                    InpAvoidRolloverMinutes,reason)
                      && AxHtfConfluenceOk(score.action);
            if(ok)
              {
               g_sniper.Arm(score.action,g_md.CurrentMid());
               g_pendingScore = score; // remember direction/score for FinalConfirm's "original" baseline
               g_engineState  = AX_ENGINE_ACTIVE;
              }
            else
              {
               g_engineState = g_chop.IsInCooldown() ? AX_ENGINE_COOLDOWN : AX_ENGINE_ACTIVE;
              }
           }
        }
      else
        {
         if(g_pendingActive && (TimeCurrent()-g_pendingTime)>AX_PENDING_MAX_AGE_SEC)
            g_pendingActive = false; // missed move - never chase

         if(g_pendingActive)
           {
            string finalReason;
            if(AxSpreadCostAllowed(finalReason) &&
               g_entryEngine.FinalConfirm(g_md,g_pendingScore,score,InpMaxSpreadPoints,finalReason) &&
               AxHtfConfluenceOk(score.action))
              {
               g_engineState = AX_ENGINE_ATTACKING;
               AxAttemptEntry(score.action,score,0,"ENTRY");
              }
            else if(InpVerboseLogging) PrintFormat("AUTOPSY X: entry cancelled (%s)",finalReason);
            g_pendingActive = false;
           }
         else
           {
            string reason;
            double stopDistPts = InpEmergencySlPoints;
            bool ok = AxSpreadCostAllowed(reason)
                      && g_entryEngine.PreFlightCheck(_Symbol,g_md,score,g_risk,g_chop,stopDistPts,0,0.0,
                                                    InpSessionStartHour,InpSessionEndHour,
                                                    InpAvoidRolloverMinutes,reason)
                      && AxHtfConfluenceOk(score.action);
            if(ok)
              {
               g_pendingActive = true;
               g_pendingScore  = score;
               g_pendingTime   = TimeCurrent();
               g_engineState   = AX_ENGINE_ACTIVE;
              }
            else
              {
               g_engineState = g_chop.IsInCooldown() ? AX_ENGINE_COOLDOWN : AX_ENGINE_ACTIVE;
              }
           }
        }
     }
  }

// Native event wrapper records the complete handler duration even when the
// processing function exits early. No logging, sorting or file I/O occurs here.
// Queue an unmanaged portfolio pending order for cancellation outside the
// transaction callback. The callback must stay short and must not send requests.
void AxQueueUnmanagedPortfolioOrder(const ulong ticket)
  {
   if(ticket==0) return;
   int count=ArraySize(g_unmanagedPortfolioOrderTickets);
   for(int i=0;i<count;i++)
      if(g_unmanagedPortfolioOrderTickets[i]==ticket) return;
   if(ArrayResize(g_unmanagedPortfolioOrderTickets,count+1)!=count+1)
     {
      g_recoveryReady=false;
      g_accountRiskIntegrityLock=true;
      PrintFormat("FLIPDEMON MULTI-SYMBOL QUARANTINE ERROR: unable to queue pending order=%I64u for cancellation. New execution remains locked.",ticket);
      return;
     }
   g_unmanagedPortfolioOrderTickets[count]=ticket;
  }

// Discover unmanaged pending orders that were already present when the EA
// attached or were created while transaction notifications were unavailable.
void AxQueueUnmanagedPortfolioOrdersFromBroker(void)
  {
   for(int orderIndex=OrdersTotal()-1;orderIndex>=0;orderIndex--)
     {
      ulong ticket=OrderGetTicket(orderIndex);
      if(ticket==0) continue;
      string symbol=OrderGetString(ORDER_SYMBOL);
      ulong magic=(ulong)OrderGetInteger(ORDER_MAGIC);
      ENUM_ORDER_TYPE orderType=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      bool pendingType=(orderType>=ORDER_TYPE_BUY_LIMIT &&
                        orderType<=ORDER_TYPE_SELL_STOP_LIMIT);
      if(magic==InpMagicNumber && symbol!=_Symbol &&
         g_multiSymbolPortfolio.ContainsSymbol(symbol) && pendingType)
        {
         g_recoveryReady=false;
         g_accountRiskIntegrityLock=true;
         g_accountRiskReconciliationPending=true;
         AxQueueUnmanagedPortfolioOrder(ticket);
        }
     }
  }

// Cancel only a still-live pending order after rechecking its broker identity.
// If the broker outcome is ambiguous, retain the ticket and inspect it again on
// the next tick. Never treat a request callback as proof that the order is gone.
void AxCancelUnmanagedPortfolioOrders(void)
  {
   int index=0;
   while(index<ArraySize(g_unmanagedPortfolioOrderTickets))
     {
      ulong ticket=g_unmanagedPortfolioOrderTickets[index];
      if(ticket==0 || !OrderSelect(ticket))
        {
         int last=ArraySize(g_unmanagedPortfolioOrderTickets)-1;
         if(index!=last) g_unmanagedPortfolioOrderTickets[index]=g_unmanagedPortfolioOrderTickets[last];
         ArrayResize(g_unmanagedPortfolioOrderTickets,last);
         continue;
        }

      string symbol=OrderGetString(ORDER_SYMBOL);
      ulong magic=(ulong)OrderGetInteger(ORDER_MAGIC);
      ENUM_ORDER_TYPE orderType=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      bool pendingType=(orderType>=ORDER_TYPE_BUY_LIMIT &&
                        orderType<=ORDER_TYPE_SELL_STOP_LIMIT);
      if(magic!=InpMagicNumber || symbol==_Symbol ||
         !g_multiSymbolPortfolio.ContainsSymbol(symbol) || !pendingType)
        {
         int last=ArraySize(g_unmanagedPortfolioOrderTickets)-1;
         if(index!=last) g_unmanagedPortfolioOrderTickets[index]=g_unmanagedPortfolioOrderTickets[last];
         ArrayResize(g_unmanagedPortfolioOrderTickets,last);
         continue;
        }

      MqlTradeRequest cancelRequest;
      MqlTradeResult cancelResult;
      ZeroMemory(cancelRequest);
      ZeroMemory(cancelResult);
      cancelRequest.action=TRADE_ACTION_REMOVE;
      cancelRequest.order=ticket;
      cancelRequest.symbol=symbol;
      cancelRequest.magic=InpMagicNumber;
      bool sent=OrderSend(cancelRequest,cancelResult);
      if(sent && cancelResult.retcode==TRADE_RETCODE_DONE)
        {
         PrintFormat("FLIPDEMON MULTI-SYMBOL QUARANTINE: cancellation accepted for unmanaged pending order=%I64u symbol=%s retcode=%u. Broker disappearance will be confirmed on a later tick.",ticket,symbol,cancelResult.retcode);
        }
      else if(InpVerboseLogging)
        {
         PrintFormat("FLIPDEMON MULTI-SYMBOL QUARANTINE: pending-order cancellation remains unresolved order=%I64u symbol=%s sent=%s retcode=%u. Ticket retained for broker-state retry.",ticket,symbol,sent?"true":"false",cancelResult.retcode);
        }
      // Keep the queue entry until OrderSelect confirms the order has disappeared.
      index++;
     }
  }

void OnTick(void)
  {
   ulong tickStartUs=GetMicrosecondCount();
   AxQueueUnmanagedPortfolioOrdersFromBroker();
   AxCancelUnmanagedPortfolioOrders();
   g_multiSymbolPortfolio.UpdateAll(false);
   // The engine self-throttles on its own completed-bar timestamp, so M15
   // confirmation remains current even when the regime clock is slower/faster.
   if(g_structuralMomentumReady) g_structuralMomentum.Update();
   if(g_advancedVwapReady)
      g_multiSymbolAdvancedVwap.UpdateAll();
   AxObservePortfolioSpreadCosts();
   AxProcessTick();
   g_executionLatency.RecordTick(GetMicrosecondCount()-tickStartUs);
  }

//====================================================================
// TIMER: dashboard redraw only - never in the hot tick path
//====================================================================
// Netting pyramid positions retain one POSITION_IDENTIFIER while their
// opening history contains one order per tier. Reconcile every order to its
// own durable intent, then update the existing campaign state without replacing
// the original entry thesis with the broker's new volume-weighted average price.
bool AxPersistConfirmedNettingPyramidFills(
   const ulong positionTicket,const ulong positionId,const string symbol,
   const ulong magic,const ENUM_AX_DIR direction,const double liveVolume,
   const bool haveExistingState,const SAxPositionLifecycleRecord &existingState)
  {
   if(AccountInfoInteger(ACCOUNT_MARGIN_MODE)==ACCOUNT_MARGIN_MODE_RETAIL_HEDGING ||
      positionTicket==0 || positionId==0 || symbol=="" || magic!=InpMagicNumber ||
      (haveExistingState &&
       (!existingState.state.active || existingState.positionIdentifier!=positionId ||
        existingState.symbol!=symbol || existingState.magic!=magic ||
        existingState.state.dir!=direction ||
        existingState.state.campaignId=="" || existingState.state.setupId=="")) ||
      !MathIsValidNumber(liveVolume) || liveVolume<=0.0 ||
      !HistorySelectByPosition((long)positionId))
      return(false);

   double step=SymbolInfoDouble(symbol,SYMBOL_VOLUME_STEP);
   double tolerance=MathMax(step*0.51,0.00000001);
   if(step<=0.0) return(false);

   ulong orderTickets[];
   SAxCampaignIntent orderIntents[];
   double orderVolumes[];
   ArrayResize(orderTickets,0);
   ArrayResize(orderIntents,0);
   ArrayResize(orderVolumes,0);
   int baseOrderCount=0;
   int baseOrderIndex=-1;
   double totalEntryVolume=0.0;
   double totalExitVolume=0.0;
   double baseOrderPriceValue=0.0;
   double baseOrderFilledVolume=0.0;
   ulong firstBaseDeal=0;
   datetime firstBaseDealTime=0;
   int totalDeals=HistoryDealsTotal();

   for(int i=0;i<totalDeals;i++)
     {
      ulong deal=HistoryDealGetTicket(i);
      if(deal==0) return(false);
      if((ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID)!=positionId)
         continue;
      if(HistoryDealGetString(deal,DEAL_SYMBOL)!=symbol ||
         (ulong)HistoryDealGetInteger(deal,DEAL_MAGIC)!=magic)
         return(false);

      long entry=HistoryDealGetInteger(deal,DEAL_ENTRY);
      long dealType=HistoryDealGetInteger(deal,DEAL_TYPE);
      double volume=HistoryDealGetDouble(deal,DEAL_VOLUME);
      if(volume<=0.0 || !MathIsValidNumber(volume)) return(false);

      if(entry==DEAL_ENTRY_INOUT)
         return(false); // A reversal cannot inherit the existing campaign.
      if(entry==DEAL_ENTRY_IN)
        {
         bool directionMatches=(direction==AX_DIR_BUY && dealType==DEAL_TYPE_BUY) ||
                               (direction==AX_DIR_SELL && dealType==DEAL_TYPE_SELL);
         ulong order=(ulong)HistoryDealGetInteger(deal,DEAL_ORDER);
         if(!directionMatches || order==0) return(false);

         SAxCampaignIntent intent;
         if(!g_multiSymbolCampaignIntentRegistry.FindByOrderTicket(order,intent) ||
            intent.status!="BOUND" || intent.orderTicket!=order ||
            intent.symbol!=symbol ||
            (haveExistingState && intent.campaignId!=existingState.state.campaignId) ||
            intent.direction!=((direction==AX_DIR_BUY)?"BUY":"SELL") ||
            intent.intentId=="")
            return(false);

         bool isPersistedLegacyBase=(haveExistingState &&
            intent.intentKind=="LEGACY_UNCLASSIFIED" &&
            intent.intentId==existingState.state.setupId &&
            intent.campaignId==existingState.state.campaignId);
         if(intent.intentKind=="FRESH_ENTRY" || isPersistedLegacyBase)
           {
            if(intent.parentCampaignId!="" || intent.parentPositionIdentifier!=0)
               return(false);
            if(haveExistingState && intent.campaignId!=existingState.state.campaignId)
               return(false);
           }
         else if(intent.intentKind=="PYRAMID_ADD")
           {
            if(intent.parentCampaignId!=intent.campaignId ||
               (haveExistingState &&
                intent.parentCampaignId!=existingState.state.campaignId) ||
               intent.parentPositionIdentifier!=positionId)
               return(false);
           }
         else
            return(false);

         int orderIndex=-1;
         for(int n=0;n<ArraySize(orderTickets);n++)
            if(orderTickets[n]==order) { orderIndex=n; break; }
         if(orderIndex<0)
           {
            orderIndex=ArraySize(orderTickets);
            int next=orderIndex+1;
            if(ArrayResize(orderTickets,next)!=next ||
               ArrayResize(orderIntents,next)!=next ||
               ArrayResize(orderVolumes,next)!=next)
               return(false);
            orderTickets[orderIndex]=order;
            orderIntents[orderIndex]=intent;
            orderVolumes[orderIndex]=0.0;
            if(intent.intentKind=="FRESH_ENTRY" || isPersistedLegacyBase)
               baseOrderCount++;
           }
         else if(orderIntents[orderIndex].intentId!=intent.intentId)
            return(false);

         orderVolumes[orderIndex]+=volume;
         totalEntryVolume+=volume;
         if(intent.intentKind=="FRESH_ENTRY" || isPersistedLegacyBase)
           {
            if(baseOrderIndex>=0 && baseOrderIndex!=orderIndex)
               return(false);
            baseOrderIndex=orderIndex;
            baseOrderPriceValue+=HistoryDealGetDouble(deal,DEAL_PRICE)*volume;
            baseOrderFilledVolume+=volume;
            datetime dealTime=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
            if(firstBaseDeal==0 || dealTime<firstBaseDealTime)
              {
               firstBaseDeal=deal;
               firstBaseDealTime=dealTime;
              }
           }
        }
      else if(entry==DEAL_ENTRY_OUT || entry==DEAL_ENTRY_OUT_BY)
        {
         long expectedCloseType=(direction==AX_DIR_BUY)?DEAL_TYPE_SELL:DEAL_TYPE_BUY;
         if(dealType!=expectedCloseType) return(false);
         totalExitVolume+=volume;
        }
     }

   if(baseOrderCount!=1 || baseOrderIndex<0 || firstBaseDeal==0 ||
      firstBaseDealTime<=0 || ArraySize(orderTickets)<2 ||
      MathAbs(totalEntryVolume-totalExitVolume-liveVolume)>tolerance)
      return(false);

   SAxCampaignIntent baseIntent=orderIntents[baseOrderIndex];
   if(baseIntent.intentKind!="FRESH_ENTRY" &&
      !(haveExistingState && baseIntent.intentKind=="LEGACY_UNCLASSIFIED" &&
        baseIntent.intentId==existingState.state.setupId &&
        baseIntent.campaignId==existingState.state.campaignId))
      return(false);
   if(haveExistingState &&
      (baseIntent.intentId!=existingState.state.setupId ||
       baseIntent.campaignId!=existingState.state.campaignId))
      return(false);
   if(!haveExistingState && baseIntent.campaignId=="")
      return(false);
   for(int orderIndex=0;orderIndex<ArraySize(orderIntents);orderIndex++)
      if(orderIntents[orderIndex].campaignId!=baseIntent.campaignId)
         return(false);

   // The deal ledger is keyed by deal ticket and intent. Replaying this loop after
   // a restart is idempotent, while an order/deal reassignment is rejected.
   for(int i=0;i<totalDeals;i++)
     {
      ulong deal=HistoryDealGetTicket(i);
      if(deal==0 ||
         (ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID)!=positionId ||
         HistoryDealGetInteger(deal,DEAL_ENTRY)!=DEAL_ENTRY_IN)
         continue;
      ulong order=(ulong)HistoryDealGetInteger(deal,DEAL_ORDER);
      int orderIndex=-1;
      for(int n=0;n<ArraySize(orderTickets);n++)
         if(orderTickets[n]==order) { orderIndex=n; break; }
      if(orderIndex<0) return(false);

      SAxCampaignDealFill fill;
      fill.dealTicket=deal;
      fill.orderTicket=order;
      fill.positionIdentifier=positionId;
      fill.symbol=symbol;
      fill.direction=(direction==AX_DIR_BUY)?"BUY":"SELL";
      fill.volume=HistoryDealGetDouble(deal,DEAL_VOLUME);
      fill.price=HistoryDealGetDouble(deal,DEAL_PRICE);
      fill.timeMsc=HistoryDealGetInteger(deal,DEAL_TIME_MSC);
      fill.intentId=orderIntents[orderIndex].intentId;
      fill.benchmarkBid=orderIntents[orderIndex].benchmarkBid;
      fill.benchmarkAsk=orderIntents[orderIndex].benchmarkAsk;
      fill.benchmarkPoint=orderIntents[orderIndex].benchmarkPoint;
      fill.benchmarkTimeMsc=orderIntents[orderIndex].benchmarkTimeMsc;
      fill.benchmarkExecutablePrice=orderIntents[orderIndex].benchmarkExecutablePrice;
      fill.adverseSlippagePoints=0.0;
      fill.favorableSlippagePoints=0.0;
      bool benchmarkQuoteValid=
         (fill.direction=="BUY" &&
          MathIsValidNumber(fill.benchmarkAsk) && fill.benchmarkAsk>0.0) ||
         (fill.direction=="SELL" &&
          MathIsValidNumber(fill.benchmarkBid) && fill.benchmarkBid>0.0);
      if(fill.benchmarkTimeMsc>0 && benchmarkQuoteValid &&
         MathIsValidNumber(fill.benchmarkPoint) && fill.benchmarkPoint>0.0 &&
         MathIsValidNumber(fill.price) && fill.price>0.0)
        {
         double signedSlippage=(fill.direction=="BUY")?
            (fill.price-fill.benchmarkAsk)/fill.benchmarkPoint:
            (fill.benchmarkBid-fill.price)/fill.benchmarkPoint;
         if(MathIsValidNumber(signedSlippage))
           {
            fill.adverseSlippagePoints=MathMax(0.0,signedSlippage);
            fill.favorableSlippagePoints=MathMax(0.0,-signedSlippage);
           }
        }
      if(!g_campaignDealFillJournal.Record(fill))
         return(false);
     }

   for(int n=0;n<ArraySize(orderTickets);n++)
     {
      double journalVolume=0.0;
      int journalDeals=0;
      if(orderVolumes[n]>orderIntents[n].requestedVolume+tolerance ||
         !g_campaignDealFillJournal.AggregateOrder(orderTickets[n],
            orderIntents[n].intentId,journalVolume,journalDeals) ||
         MathAbs(journalVolume-orderVolumes[n])>tolerance)
         return(false);
     }

   ulong liveTicket=positionTicket;
   if(!PositionSelectByTicket(liveTicket) ||
      (ulong)PositionGetInteger(POSITION_IDENTIFIER)!=positionId ||
      PositionGetString(POSITION_SYMBOL)!=symbol ||
      (ulong)PositionGetInteger(POSITION_MAGIC)!=magic)
      return(false);
   double brokerStop=PositionGetDouble(POSITION_SL);
   double brokerTarget=PositionGetDouble(POSITION_TP);
   double tickSize=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
   double baseEntryPrice=(baseOrderFilledVolume>0.0)?
                         baseOrderPriceValue/baseOrderFilledVolume:0.0;
   double originalStop=haveExistingState?existingState.state.originalSlPrice:
                                         baseIntent.intendedStop;
   double brokerOpen=PositionGetDouble(POSITION_PRICE_OPEN);
   bool protectedPosition=(brokerStop>0.0 &&
      ((direction==AX_DIR_BUY && brokerStop<brokerOpen) ||
       (direction==AX_DIR_SELL && brokerStop>brokerOpen)));
   bool originalStopValid=(direction==AX_DIR_BUY)?
                          originalStop<baseEntryPrice-tickSize*0.5:
                          originalStop>baseEntryPrice+tickSize*0.5;
   if(tickSize<=0.0 || !protectedPosition || !originalStopValid ||
      baseEntryPrice<=0.0 || baseOrderFilledVolume<=0.0)
      return(false);

   SAxPositionState state;
   if(haveExistingState)
      state=existingState.state;
   else
     {
      ZeroMemory(state);
      state.entryTime=firstBaseDealTime;
      state.entryPrice=baseEntryPrice;
      state.dir=direction;
      state.lots=liveVolume;
      state.initialSlPrice=brokerStop;
      state.initialTpPrice=brokerTarget;
      state.originalSlPrice=originalStop;
      state.bestFavorablePrice=baseEntryPrice;
      state.entryReason="NETTING_PYRAMID_RECOVERED";
      state.setupId=baseIntent.intentId;
      state.campaignId=baseIntent.campaignId;
      state.entryModel="PORTFOLIO_SELECTED_OPPORTUNITY";
      state.entryDealId=firstBaseDeal;
      state.vwapStateAtEntry="NOT_CAPTURED";
      state.vpMacdStateAtEntry="NOT_CAPTURED";
      state.orderFlowStateAtEntry="NOT_CAPTURED";
      state.structureStateAtEntry="NOT_CAPTURED";
      state.liquidityStateAtEntry="NOT_CAPTURED";
      state.newsStateAtEntry="NOT_CAPTURED";
      state.sessionAtEntry="NOT_CAPTURED";
      state.active=true;
      state.partialTaken=false;
      state.lastAccountedDealTicket=0;
      state.vwapAlignedAtEntry=false;
      state.afeCapitalState=(ENUM_AX_CAPITAL_STATE)0;
     }
   state.ticket=liveTicket;
   state.lots=liveVolume;
   state.initialSlPrice=brokerStop;
   state.initialTpPrice=brokerTarget;
   state.active=true;
   if(!g_positionStateRegistry.Upsert(positionId,liveTicket,symbol,magic,state) ||
      !g_positionStateRegistry.IsPersisting())
      return(false);

   SAxOpenSetupRecord setup;
   bool haveSetup=g_restartRecovery.FindByPositionIdentifier(positionId,setup);
   if(haveSetup &&
      (setup.symbol!=symbol || setup.setupId!=baseIntent.intentId ||
       setup.campaignId!=baseIntent.campaignId || setup.dir!=direction))
      return(false);
   if(!haveSetup &&
      !g_restartRecovery.RecordOpenSetup(liveTicket,positionId,baseIntent.intentId,
         baseIntent.campaignId,symbol,direction,state.entryTime,0.0,0.0,0.0,0.0,0.0,0.0,
         state.entryModel))
      return(false);

   SAxVirtualExitRecord exitRecord;
   bool haveExit=g_virtualExitRegistry.Find(positionId,exitRecord);
   if(haveExit &&
      (exitRecord.symbol!=symbol || exitRecord.dir!=direction ||
       MathAbs(exitRecord.initialSlPrice-originalStop)>tickSize*0.51 ||
       MathAbs(exitRecord.entryPrice-state.entryPrice)>tickSize*2.0 ||
       MathAbs(exitRecord.entryVolume-baseOrderFilledVolume)>tolerance))
      return(false);
   if(!haveExit)
     {
      ZeroMemory(exitRecord);
      exitRecord.ticket=liveTicket;
      exitRecord.positionIdentifier=positionId;
      exitRecord.symbol=symbol;
      exitRecord.dir=direction;
      exitRecord.initialSlPrice=originalStop;
      exitRecord.emergencySlPrice=brokerStop;
      exitRecord.virtualSlPrice=brokerStop;
      exitRecord.virtualTpPrice=brokerTarget;
      exitRecord.originalRiskDistance=MathAbs(state.entryPrice-originalStop);
      exitRecord.entryTime=state.entryTime;
      exitRecord.updatedAt=TimeCurrent();
      exitRecord.entryPrice=state.entryPrice;
      exitRecord.entryVolume=baseOrderFilledVolume;
      if(!g_virtualExitRegistry.Save(exitRecord) ||
         !g_virtualExitRegistry.IsPersisting())
         return(false);
     }
   else if(exitRecord.ticket!=liveTicket)
     {
      exitRecord.ticket=liveTicket;
      if(!g_virtualExitRegistry.Save(exitRecord) ||
         !g_virtualExitRegistry.IsPersisting())
         return(false);
     }

   bool campaignRecovered=false;
   if(!g_pyramidCampaignRegistry.ReconcileLivePosition(liveTicket,campaignRecovered) ||
      !campaignRecovered || !g_pyramidCampaignRegistry.IsPersisting())
      return(false);
   if(!g_multiSymbolRiskRegistry.RegisterExecutionSuccessOnce(symbol,positionId))
      return(false);

   PrintFormat("FLIPDEMON NETTING PYRAMID RECOVERED: symbol=%s ticket=%I64u positionId=%I64u campaign=%s orders=%d entryVolume=%.8f exitVolume=%.8f liveVolume=%.8f.",
      symbol,liveTicket,positionId,baseIntent.campaignId,ArraySize(orderTickets),
      totalEntryVolume,totalExitVolume,liveVolume);
   return(true);
  }

// Rebuild a portfolio position's durable lifecycle records only from a broker
// position whose opening deal order is bound to an exact persisted campaign intent.
// This runs on the timer, never inside OnTradeTransaction.
bool AxPersistConfirmedPortfolioPosition(const ulong positionTicket)
  {
   if(positionTicket==0 || !PositionSelectByTicket(positionTicket))
      return(false);
   string symbol=PositionGetString(POSITION_SYMBOL);
   ulong magic=(ulong)PositionGetInteger(POSITION_MAGIC);
   ulong positionId=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
   if(magic!=InpMagicNumber || positionId==0 ||
      !g_multiSymbolPortfolio.ContainsSymbol(symbol) ||
      !g_positionStateRegistryReady || !g_positionStateRegistry.IsPersisting() ||
      !g_virtualExitInitialized || !g_virtualExitRegistry.IsPersisting() ||
      !g_recoveryInitialized || !g_restartRecovery.IsPersisting() ||
      !g_multiSymbolCampaignIntentReady ||
      !g_multiSymbolCampaignIntentRegistry.IsReady() ||
      !g_multiSymbolExecutionRouter.IsReady())
      return(false);

   // A previously persisted state is authoritative. Do not overwrite its
   // original risk or entry thesis with a later broker snapshot.
   SAxPositionLifecycleRecord existingState;
   bool haveState=g_positionStateRegistry.FindByIdentifier(positionId,existingState);
   if(haveState &&
      (existingState.symbol!=symbol || existingState.magic!=magic ||
       !existingState.state.active || existingState.positionIdentifier!=positionId))
      return(false);

   // A netting pyramid has multiple opening orders on one stable position ID.
   // Route that case through intent-per-order reconciliation, not the fresh-entry
   // single-opening-order rule below.
   if(AccountInfoInteger(ACCOUNT_MARGIN_MODE)!=ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
     {
      if(!HistorySelectByPosition((long)positionId))
         return(false);
      ulong firstOrder=0;
      bool multipleOpeningOrders=false;
      for(int n=0;n<HistoryDealsTotal();n++)
        {
         ulong deal=HistoryDealGetTicket(n);
         if(deal==0 || HistoryDealGetInteger(deal,DEAL_ENTRY)!=DEAL_ENTRY_IN)
            continue;
         ulong dealOrder=(ulong)HistoryDealGetInteger(deal,DEAL_ORDER);
         if(dealOrder==0) return(false);
         if(firstOrder==0) firstOrder=dealOrder;
         else if(firstOrder!=dealOrder) multipleOpeningOrders=true;
        }
      if(multipleOpeningOrders)
        {
         ENUM_AX_DIR liveDirection=(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY)
                                    ?AX_DIR_BUY:AX_DIR_SELL;
         double liveVolume=PositionGetDouble(POSITION_VOLUME);
         return(AxPersistConfirmedNettingPyramidFills(positionTicket,positionId,
            symbol,magic,liveDirection,liveVolume,haveState,existingState));
        }
     }

   // Continue through all three ledgers even when position state already exists.
   // A prior interrupted write may have persisted only one or two of them.
   if(!HistorySelectByPosition(positionId))
      return(false);
   int deals=HistoryDealsTotal();
   ulong openingOrder=0,firstEntryDeal=0;
   double entryVolume=0.0;
   datetime entryTime=0;
   ENUM_AX_DIR direction=(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY)
                         ?AX_DIR_BUY:AX_DIR_SELL;
   long expectedDealType=(direction==AX_DIR_BUY)?DEAL_TYPE_BUY:DEAL_TYPE_SELL;
   for(int i=0;i<deals;i++)
     {
      ulong deal=HistoryDealGetTicket(i);
      if(deal==0)
         continue;
      long dealEntry=HistoryDealGetInteger(deal,DEAL_ENTRY);
      if(dealEntry==DEAL_ENTRY_INOUT)
         return(false); // A netting reversal cannot inherit the prior campaign intent.
      if(dealEntry!=DEAL_ENTRY_IN)
         continue;
      if(HistoryDealGetString(deal,DEAL_SYMBOL)!=symbol ||
         (ulong)HistoryDealGetInteger(deal,DEAL_MAGIC)!=magic ||
         HistoryDealGetInteger(deal,DEAL_TYPE)!=expectedDealType)
         return(false);
      ulong dealOrder=(ulong)HistoryDealGetInteger(deal,DEAL_ORDER);
      if(dealOrder==0 || (openingOrder>0 && openingOrder!=dealOrder))
         return(false); // Netting position contains more than one campaign/order.
      openingOrder=dealOrder;
      double volume=HistoryDealGetDouble(deal,DEAL_VOLUME);
      if(!MathIsValidNumber(volume) || volume<=0.0)
         return(false);
      entryVolume+=volume;
      if(firstEntryDeal==0 || HistoryDealGetInteger(deal,DEAL_TIME_MSC)<
                              HistoryDealGetInteger(firstEntryDeal,DEAL_TIME_MSC))
        {
         firstEntryDeal=deal;
         entryTime=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
        }
     }
   if(openingOrder==0 || firstEntryDeal==0 || entryTime<=0)
      return(false);

   SAxCampaignIntent intent;
   if(!g_multiSymbolCampaignIntentRegistry.FindByOrderTicket(openingOrder,intent) ||
      intent.status!="BOUND" || intent.orderTicket!=openingOrder ||
      intent.symbol!=symbol || intent.campaignId=="" ||
      intent.intentId=="" ||
      (InpExecutionMode==AX_EXEC_LIVE && intent.reservationId=="") ||
      intent.direction!=((direction==AX_DIR_BUY)?"BUY":"SELL"))
      return(false);

   bool persistedLegacyBase=(intent.intentKind=="LEGACY_UNCLASSIFIED" && haveState &&
      existingState.state.setupId==intent.intentId &&
      existingState.state.campaignId==intent.campaignId);
   if(intent.intentKind=="FRESH_ENTRY")
     {
      if(intent.parentCampaignId!="" || intent.parentPositionIdentifier!=0)
         return(false);
     }
   else if(intent.intentKind=="PYRAMID_ADD")
     {
      if(intent.parentCampaignId!=intent.campaignId ||
         intent.parentPositionIdentifier==0 ||
         (AccountInfoInteger(ACCOUNT_MARGIN_MODE)==ACCOUNT_MARGIN_MODE_RETAIL_HEDGING &&
          intent.parentPositionIdentifier==positionId))
         return(false);

      // A hedging pyramid leg is a separate broker position. Its intent must
      // still resolve to the exact active parent campaign, not merely carry a
      // non-zero parent identifier supplied by an old or malformed journal row.
      if(AccountInfoInteger(ACCOUNT_MARGIN_MODE)==ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
        {
         SAxPositionLifecycleRecord parentLifecycle;
         if(!g_positionStateRegistry.FindByIdentifier(
               intent.parentPositionIdentifier,parentLifecycle) ||
            !parentLifecycle.state.active ||
            parentLifecycle.positionIdentifier!=intent.parentPositionIdentifier ||
            parentLifecycle.symbol!=symbol || parentLifecycle.magic!=magic ||
            parentLifecycle.state.dir!=direction ||
            parentLifecycle.state.campaignId!=intent.parentCampaignId ||
            parentLifecycle.state.campaignId!=intent.campaignId)
            return(false);
        }
     }
   else if(!persistedLegacyBase)
      return(false);

   // Persist every broker-confirmed opening deal separately. A single request may
   // produce multiple fills; the stable deal ticket makes replay idempotent.
   if(!g_campaignDealFillJournal.IsReady())
      return(false);
   for(int d=0;d<deals;d++)
     {
      ulong dealTicket=HistoryDealGetTicket(d);
      if(dealTicket==0 ||
         HistoryDealGetInteger(dealTicket,DEAL_ENTRY)!=DEAL_ENTRY_IN)
         continue;
      long dealType=HistoryDealGetInteger(dealTicket,DEAL_TYPE);
      string dealDirection=(dealType==DEAL_TYPE_BUY)?"BUY":
                           (dealType==DEAL_TYPE_SELL)?"SELL":"";
      SAxCampaignDealFill fill;
      fill.dealTicket=dealTicket;
      fill.orderTicket=(ulong)HistoryDealGetInteger(dealTicket,DEAL_ORDER);
      fill.positionIdentifier=(ulong)HistoryDealGetInteger(dealTicket,DEAL_POSITION_ID);
      fill.symbol=HistoryDealGetString(dealTicket,DEAL_SYMBOL);
      fill.direction=dealDirection;
      fill.volume=HistoryDealGetDouble(dealTicket,DEAL_VOLUME);
      fill.price=HistoryDealGetDouble(dealTicket,DEAL_PRICE);
      fill.timeMsc=HistoryDealGetInteger(dealTicket,DEAL_TIME_MSC);
      fill.intentId=intent.intentId;
      fill.benchmarkBid=intent.benchmarkBid;
      fill.benchmarkAsk=intent.benchmarkAsk;
      fill.benchmarkPoint=intent.benchmarkPoint;
      fill.benchmarkTimeMsc=intent.benchmarkTimeMsc;
      fill.benchmarkExecutablePrice=intent.benchmarkExecutablePrice;
      fill.adverseSlippagePoints=0.0;
      fill.favorableSlippagePoints=0.0;
      bool benchmarkQuoteValid=
         (fill.direction=="BUY" &&
          MathIsValidNumber(fill.benchmarkAsk) && fill.benchmarkAsk>0.0) ||
         (fill.direction=="SELL" &&
          MathIsValidNumber(fill.benchmarkBid) && fill.benchmarkBid>0.0);
      if(fill.benchmarkTimeMsc>0 && benchmarkQuoteValid &&
         MathIsValidNumber(fill.benchmarkPoint) && fill.benchmarkPoint>0.0 &&
         MathIsValidNumber(fill.price) && fill.price>0.0)
        {
         double signedSlippage=(fill.direction=="BUY")?
            (fill.price-fill.benchmarkAsk)/fill.benchmarkPoint:
            (fill.benchmarkBid-fill.price)/fill.benchmarkPoint;
         if(MathIsValidNumber(signedSlippage))
           {
            fill.adverseSlippagePoints=MathMax(0.0,signedSlippage);
            fill.favorableSlippagePoints=MathMax(0.0,-signedSlippage);
           }
        }
      if(fill.orderTicket!=openingOrder || fill.positionIdentifier!=positionId ||
         fill.symbol!=symbol || fill.direction!=intent.direction ||
         !g_campaignDealFillJournal.Record(fill))
        {
         g_portfolioFillReconciliationBlocked=true;
         PrintFormat("FLIPDEMON DEAL FILL JOURNAL ERROR: deal=%I64u order=%I64u intent=%s; new entries remain locked.",
                     dealTicket,fill.orderTicket,intent.intentId);
         return(false);
        }
     }
   double volumeStep=SymbolInfoDouble(symbol,SYMBOL_VOLUME_STEP);
   if(volumeStep<=0.0) volumeStep=0.00000001;
   double journaledEntryVolume=0.0;
   int journaledDealCount=0;
   if(!g_campaignDealFillJournal.AggregateOrder(openingOrder,intent.intentId,
                                                journaledEntryVolume,journaledDealCount) ||
      MathAbs(journaledEntryVolume-entryVolume)>MathMax(volumeStep*0.51,0.00000001))
     {
      g_portfolioFillReconciliationBlocked=true;
      PrintFormat("FLIPDEMON DEAL FILL RECONCILIATION ERROR: order=%I64u history_volume=%.8f journal_volume=%.8f deals=%d.",
                  openingOrder,entryVolume,journaledEntryVolume,journaledDealCount);
      return(false);
     }

   ulong liveTicket=(ulong)PositionGetInteger(POSITION_TICKET);
   double entryPrice=PositionGetDouble(POSITION_PRICE_OPEN);
   double liveVolume=PositionGetDouble(POSITION_VOLUME);
   double brokerStop=PositionGetDouble(POSITION_SL);
   double brokerTarget=PositionGetDouble(POSITION_TP);
   double tickSize=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
   // Async requests are not handed to campaign management until the broker's
   // exact position retains the approved protective stop. Repair is ticket-specific;
   // an unrepairable unprotected fill triggers one exact full-position emergency close.
   bool asyncProtectionUncertain=false;
   string asyncProtectionReason="";
   if(!haveState &&
      !g_multiSymbolExecutionRouter.EnsurePostFillProtection(
         symbol,direction,liveTicket,intent.intendedStop,brokerTarget,
         asyncProtectionUncertain,asyncProtectionReason))
     {
      g_portfolioFillReconciliationBlocked=true;
      g_accountRiskIntegrityLock=true;
      PrintFormat("FLIPDEMON ASYNC FILL PROTECTION UNCONFIRMED: symbol=%s ticket=%I64u uncertain=%s reason=%s. Campaign handover blocked.",
                  symbol,liveTicket,asyncProtectionUncertain?"true":"false",
                  asyncProtectionReason);
      return(false);
     }
   if(!PositionSelectByTicket(liveTicket))
      return(false);
   brokerStop=PositionGetDouble(POSITION_SL);
   brokerTarget=PositionGetDouble(POSITION_TP);
   if(tickSize<=0.0 || liveTicket==0 || entryPrice<=0.0 ||
      brokerStop<=0.0 || liveVolume<=0.0 ||
      MathAbs(liveVolume-entryVolume)>MathMax(volumeStep*0.51,0.00000001) ||
      entryVolume>intent.requestedVolume+MathMax(volumeStep*0.51,0.00000001))
      return(false);
   if(haveState &&
      (existingState.state.dir!=direction ||
       (intent.intentKind!="PYRAMID_ADD" &&
        existingState.state.setupId!=intent.intentId) ||
       (intent.intentKind=="PYRAMID_ADD" && existingState.state.setupId=="") ||
       existingState.state.campaignId!=intent.campaignId ||
       existingState.state.entryPrice<=0.0 ||
       MathAbs(existingState.state.entryPrice-entryPrice)>tickSize*2.0))
      return(false);
   double originalStop=haveState?existingState.state.originalSlPrice:intent.intendedStop;
   bool originalStopOnLossSide=(direction==AX_DIR_BUY)
                               ?originalStop<entryPrice-tickSize*0.5
                               :originalStop>entryPrice+tickSize*0.5;
   bool brokerStopOnProtectiveSide=(direction==AX_DIR_BUY)
                                  ?brokerStop<entryPrice+tickSize*0.5
                                  :brokerStop>entryPrice-tickSize*0.5;
   if(!originalStopOnLossSide || !brokerStopOnProtectiveSide ||
      (!haveState && MathAbs(brokerStop-intent.intendedStop)>tickSize*0.51))
      return(false);

   SAxPositionState state;
   if(haveState)
      state=existingState.state;
   else
     {
      ZeroMemory(state);
      state.entryTime=entryTime;
      state.entryPrice=entryPrice;
      state.dir=direction;
      state.lots=liveVolume;
      state.initialSlPrice=brokerStop;
      state.initialTpPrice=brokerTarget;
      state.originalSlPrice=originalStop;
      state.bestFavorablePrice=entryPrice;
      state.entryReason=(intent.intentKind=="PYRAMID_ADD")?"PYRAMID_CONTINUATION":"PORTFOLIO_CONFIRMED_FILL";
      state.setupId=intent.intentId;
      state.campaignId=intent.campaignId;
      state.entryModel="PORTFOLIO_SELECTED_OPPORTUNITY";
      state.entryDealId=firstEntryDeal;
      state.vwapStateAtEntry="NOT_CAPTURED";
      state.vpMacdStateAtEntry="NOT_CAPTURED";
      state.orderFlowStateAtEntry="NOT_CAPTURED";
      state.structureStateAtEntry="NOT_CAPTURED";
      state.liquidityStateAtEntry="NOT_CAPTURED";
      state.newsStateAtEntry="NOT_CAPTURED";
      state.sessionAtEntry="NOT_CAPTURED";
      state.active=true;
      state.partialTaken=false;
      state.lastAccountedDealTicket=0;
      state.vwapAlignedAtEntry=false;
      state.afeCapitalState=(ENUM_AX_CAPITAL_STATE)0;
     }
   state.ticket=liveTicket;
   state.lots=liveVolume;
   state.initialSlPrice=brokerStop;
   state.initialTpPrice=brokerTarget;
   state.active=true;
   if(state.originalSlPrice<=0.0)
      return(false);
   if(!g_positionStateRegistry.Upsert(positionId,liveTicket,symbol,magic,state) ||
      !g_positionStateRegistry.IsPersisting())
     {
      g_portfolioFillReconciliationBlocked=true;
      PrintFormat("FLIPDEMON PORTFOLIO FILL RECOVERY: position-state persistence failed for %s id=%I64u.",
                  symbol,positionId);
      return(false);
     }

   SAxOpenSetupRecord savedSetup;
   bool haveSetup=g_restartRecovery.FindByPositionIdentifier(positionId,savedSetup);
   if(haveSetup &&
      (savedSetup.symbol!=symbol || savedSetup.setupId!=state.setupId ||
       savedSetup.campaignId!=intent.campaignId || savedSetup.dir!=direction))
      return(false);
   if(!haveSetup &&
      !g_restartRecovery.RecordOpenSetup(liveTicket,positionId,state.setupId,
          intent.campaignId,symbol,direction,entryTime,0.0,0.0,0.0,0.0,0.0,0.0,
          state.entryModel))
     {
      g_portfolioFillReconciliationBlocked=true;
      PrintFormat("FLIPDEMON PORTFOLIO FILL RECOVERY: restart record persistence failed for %s id=%I64u.",
                  symbol,positionId);
      return(false);
     }

   SAxVirtualExitRecord exitRecord;
   bool haveExit=g_virtualExitRegistry.Find(positionId,exitRecord);
   if(haveExit &&
      (exitRecord.symbol!=symbol || exitRecord.dir!=direction ||
       exitRecord.initialSlPrice<=0.0 ||
       MathAbs(exitRecord.initialSlPrice-originalStop)>tickSize*0.51 ||
       MathAbs(exitRecord.entryPrice-entryPrice)>tickSize*2.0 ||
       MathAbs(exitRecord.entryVolume-entryVolume)>MathMax(volumeStep*0.51,0.00000001) ||
       MathAbs(exitRecord.emergencySlPrice-brokerStop)>tickSize*0.51))
      return(false);
   if(!haveExit)
     {
      ZeroMemory(exitRecord);
      exitRecord.ticket=liveTicket;
      exitRecord.positionIdentifier=positionId;
      exitRecord.symbol=symbol;
      exitRecord.dir=direction;
      exitRecord.initialSlPrice=originalStop;
      exitRecord.emergencySlPrice=brokerStop;
      exitRecord.virtualSlPrice=brokerStop;
      exitRecord.virtualTpPrice=brokerTarget;
      exitRecord.originalRiskDistance=MathAbs(entryPrice-originalStop);
      exitRecord.entryTime=state.entryTime;
      exitRecord.updatedAt=TimeCurrent();
      exitRecord.entryPrice=entryPrice;
      exitRecord.entryVolume=liveVolume;
      if(!g_virtualExitRegistry.Save(exitRecord) ||
         !g_virtualExitRegistry.IsPersisting())
        {
         g_portfolioFillReconciliationBlocked=true;
         PrintFormat("FLIPDEMON PORTFOLIO FILL RECOVERY: virtual-exit persistence failed for %s id=%I64u.",
                     symbol,positionId);
         return(false);
        }
     }

   if(!g_multiSymbolRiskRegistry.RegisterExecutionSuccessOnce(symbol,positionId))
     {
      PrintFormat("FLIPDEMON PORTFOLIO FILL RISK ACCOUNTING PENDING: symbol=%s identifier=%I64u; entry counters were not updated.",
                  symbol,positionId);
      return(false);
     }
   PrintFormat("FLIPDEMON PORTFOLIO FILL RECOVERED: symbol=%s ticket=%I64u identifier=%I64u campaign=%s deal=%I64u. Durable position, setup, protection and symbol-risk records confirmed.",
               symbol,liveTicket,positionId,intent.campaignId,firstEntryDeal);
   return(true);
  }

void AxReconcileConfirmedPortfolioFills(void)
  {
   if(!g_multiSymbolCampaignIntentReady ||
      !g_multiSymbolCampaignIntentRegistry.IsReady() ||
      !g_positionStateRegistryReady ||
      !g_virtualExitInitialized ||
      !g_recoveryInitialized)
     {
      g_portfolioFillReconciliationBlocked=true;
      return;
     }
   bool allPortfolioFillsPersisted=true;
   for(int i=PositionsTotal()-1;i>=0;i--)
     {
      ulong ticket=PositionGetTicket(i);
      if(ticket==0 || !PositionSelectByTicket(ticket))
         continue;
      string symbol=PositionGetString(POSITION_SYMBOL);
      if((ulong)PositionGetInteger(POSITION_MAGIC)!=InpMagicNumber ||
         !g_multiSymbolPortfolio.ContainsSymbol(symbol))
         continue;
      // Re-run the idempotent handover for every position. A previous
      // interruption may have persisted position state but not its restart or
      // virtual-exit companion record.
      if(!AxPersistConfirmedPortfolioPosition(ticket))
        {
         allPortfolioFillsPersisted=false;
         // Keep the portfolio-specific retry latch and account-risk lock.
         // A separate campaign-audit fault owns the sticky hedging lifecycle lock;
         // transient fill persistence must remain eligible for idempotent retry.
         g_accountRiskIntegrityLock=true;
         PrintFormat("FLIPDEMON PORTFOLIO FILL PENDING: symbol=%s ticket=%I64u remains quarantined until every durable lifecycle record is verified.",
                     symbol,ticket);
        }
     }
   g_portfolioFillReconciliationBlocked=!allPortfolioFillsPersisted;
  }

// Timer-side position controller for off-chart symbols. MT5 OnTick is tied
// to the chart symbol, so off-chart campaigns must not wait for a chart tick
// before their own quote, virtual protection and W1/D1/H4 holding exits run.
bool AxProcessOffChartPositionLifecycle(void)
  {
   bool multiSymbolMode=(g_multiSymbolPortfolio.SymbolCount()>1);
   if(!g_hedgingPositionManager.RefreshAll(InpMagicNumber))
      return(false);

   if(multiSymbolMode)
     {
      // In portfolio mode the timer owns all campaign recovery, including
      // chart-symbol positions. No campaign may depend on a chart tick.
      if(!AxRecoverLockedHedgingFullCloseActions() ||
         !AxRecoverLockedPartialCloseActions() ||
         !AxReconcilePyramidCampaignTickets(false) ||
         !g_hedgingPositionManager.RefreshAll(InpMagicNumber))
         return(false);
     }

   bool hasManagedPosition=false;
   bool hasOffChartPosition=false;
   for(int i=0;i<g_hedgingPositionManager.Count();i++)
     {
      SAxManagedPosition live;
      if(!g_hedgingPositionManager.GetAt(i,live))
         return(false);
      if(multiSymbolMode || live.symbol!=_Symbol)
         hasManagedPosition=true;
      if(live.symbol!=_Symbol)
         hasOffChartPosition=true;
     }
   if(!hasManagedPosition)
      return(true);

   // Account-level shutdowns must not wait for another chart-symbol tick.
   AxRefreshPeriodCashFlowBaselines();
   g_risk.OnTickHousekeeping();
   g_multiSymbolRiskRegistry.OnTickHousekeepingAll();
   // Close one exact position per timer cycle and reconcile before advancing.
   if(g_risk.IsKilled() || g_risk.DailyLossLimitBreached())
     {
      if(!AxCloseOneHedgingPositionForRiskShutdown())
         return(false);
      return(true);
     }
   if(!g_positionStateRegistryReady || !g_positionStateRegistry.IsPersisting() ||
      !g_virtualExitInitialized || !g_virtualExitRegistry.IsPersisting() ||
      !g_hedgingFullCloseLedgerReady || !g_hedgingFullCloseLedger.IsPersisting())
      return(false);
   if(!AxReconcileVirtualExitTickets(false))
      return(false);
   if(!AxManageHedgingVirtualExitTickets())
      return(false);
   if(!g_hedgingPositionManager.RefreshAll(InpMagicNumber) ||
      !AxReconcileVirtualExitTickets(false))
      return(false);

   bool closeAttempted=false;
   if(!AxManageHedgingSignalExitTickets(closeAttempted,!multiSymbolMode))
      return(false);
   if(closeAttempted)
      return(true);

   SAxHedgingCampaignSnapshot snapshot;
   if(!g_hedgingCampaignLifecycle.Evaluate(g_hedgingPositionManager,
                                            g_positionStateRegistry,
                                            g_virtualExitRegistry,
                                            g_pyramidCampaignRegistry,
                                            snapshot))
     {
      g_hedgingLifecycleLock=true;
      g_recoveryReady=false;
      PrintFormat("FLIPDEMON TIMER PORTFOLIO AUDIT FAILED: %s; broker protection remains active and new entries blocked.",
                  snapshot.failureReason);
      return(false);
     }
   if(multiSymbolMode && !AxEvaluatePortfolioPyramidCampaigns())
      return(false);
   return(true);
  }


bool AxExecutePortfolioPaperOpportunity(const SAxAIOpportunity &opportunity,
                                         const double entryPrice,const double stopLoss,
                                         const double takeProfit,const double lots,
                                         const double availableRiskMoney)
  {
   if(InpExecutionMode!=AX_EXEC_PAPER ||
      g_multiSymbolPortfolio.SymbolCount()<=1 ||
      !g_multiSymbolPaperExecution.IsPersisting() ||
      g_risk.IsKilled() || g_risk.DailyLossLimitBreached() ||
      g_accountRiskIntegrityLock || g_accountRiskReconciliationPending ||
      g_distributedRecoveryPending || g_campaignIntentRecoveryBlocked ||
      g_portfolioFillReconciliationBlocked || !g_recoveryReady ||
      !g_multiSymbolCampaignIntentReady ||
      !g_multiSymbolCampaignIntentRegistry.IsReady() ||
      g_multiSymbolCampaignIntentRegistry.HasUnresolvedIntent() ||
      g_engineState!=AX_ENGINE_ACTIVE)
      return(false);
   string gateReason="";
   if(!g_emergency.CanEnterPaperDirection(opportunity.direction,gateReason) ||
      !g_multiSymbolPortfolio.SignalAllowsDirection(opportunity.symbol,opportunity.direction))
      return(false);
   string reason="";
   bool opened=g_multiSymbolPaperExecution.Open(
      opportunity.symbol,(int)opportunity.direction,entryPrice,stopLoss,
      takeProfit,lots,availableRiskMoney,InpCommissionPerLot,reason);
   if(!opened && InpVerboseLogging)
      PrintFormat("FLIPDEMON PAPER ENTRY BLOCKED symbol=%s reason=%s",
                  opportunity.symbol,reason);
   else if(opened)
      PrintFormat("FLIPDEMON PAPER FILL symbol=%s direction=%s lots=%.8f entry=%.10f sl=%.10f tp=%.10f active=%d",
                  opportunity.symbol,AxDirToString(opportunity.direction),lots,
                  entryPrice,stopLoss,takeProfit,g_multiSymbolPaperExecution.ActiveCount());
   return(opened);
  }


bool AxExecutePortfolioOpportunity(const SAxAIOpportunity &opportunity)
  {
   // LIVE is broker-backed; account type does not replace broker, risk or
   // lifecycle authorization. The operator selects LIVE explicitly.
   if(InpExecutionMode!=AX_EXEC_LIVE)
      return(false);
   // Portfolio LIVE remains demo-only until native compilation, controlled
   // Strategy Tester coverage and broker execution recovery are evidenced.
   if(AccountInfoInteger(ACCOUNT_TRADE_MODE)!=ACCOUNT_TRADE_MODE_DEMO)
     {
      Print("FLIPDEMON PORTFOLIO LIVE BLOCKED: demo account required until execution validation is complete.");
      return(false);
     }
   string symbol=opportunity.symbol;
   ENUM_AX_DIR direction=opportunity.direction;
   if(symbol=="" || (direction!=AX_DIR_BUY && direction!=AX_DIR_SELL) ||
      g_multiSymbolPortfolio.SymbolCount()<=1 ||
      opportunity.signalTime<=0 || TimeCurrent()<opportunity.signalTime ||
      (TimeCurrent()-opportunity.signalTime)>120) return(false);

   string executionGuardReason="";
   if(!AxHftExecutionCanSubmit(executionGuardReason))
     {
      if(InpVerboseLogging)
         PrintFormat("FLIPDEMON HFT PORTFOLIO ENTRY HOLD: symbol=%s reason=%s. Existing campaigns remain managed.",
                     symbol,executionGuardReason);
      return(false);
     }

   string entryGateReason="";
   if(!g_emergency.CanEnterDirection(direction,entryGateReason))
     {
      if(InpVerboseLogging)
         PrintFormat("FLIPDEMON PORTFOLIO ENTRY BLOCKED symbol=%s reason=%s",
                     symbol,entryGateReason);
      return(false);
     }
   if(g_risk.IsKilled() || g_risk.DailyLossLimitBreached())
     {
      if(InpVerboseLogging)
         PrintFormat("FLIPDEMON PORTFOLIO ENTRY BLOCKED symbol=%s reason=GLOBAL_RISK_SHUTDOWN",
                     symbol);
      return(false);
     }
   if(!g_multiSymbolPortfolio.SignalAllowsDirection(symbol,direction))
     {
      if(InpVerboseLogging)
         PrintFormat("FLIPDEMON PORTFOLIO ENTRY BLOCKED symbol=%s reason=SYMBOL_SIGNAL_AUTHORITY_REJECTED",
                     symbol);
      return(false);
     }

   SAxAdvancedVwapSnapshot symbolAdvancedVwap;
   ZeroMemory(symbolAdvancedVwap);
   if(InpRequireVWAPDirection)
     {
      double symbolVwap=-1.0;
      string symbolVwapTrend="NEUTRAL";
      datetime vwapBarTime=0;
      int vwapMaxAge=MathMax(1,PeriodSeconds(InpRegimeTimeframe)*2);
      datetime vwapNow=TimeCurrent();
      if(!g_multiSymbolVwap.Read(symbol,InpRegimeTimeframe,
                                 symbolVwap,symbolVwapTrend,vwapBarTime) ||
         vwapBarTime<=0 || vwapNow<vwapBarTime ||
         (vwapNow-vwapBarTime)>vwapMaxAge || symbolVwap<=0.0)
        {
         if(InpVerboseLogging)
            PrintFormat("FLIPDEMON PORTFOLIO ENTRY BLOCKED symbol=%s reason=SYMBOL_VWAP_UNAVAILABLE_OR_STALE",
                        symbol);
         return(false);
        }
      bool baseVwapAligned=(direction==AX_DIR_BUY)?
                           symbolVwapTrend=="BULLISH":
                           symbolVwapTrend=="BEARISH";
      if(!baseVwapAligned)
        {
         if(InpVerboseLogging)
            PrintFormat("FLIPDEMON PORTFOLIO ENTRY BLOCKED symbol=%s reason=BASE_VWAP_DIRECTION_CONFLICT trend=%s",
                        symbol,symbolVwapTrend);
         return(false);
        }
      if(!g_multiSymbolAdvancedVwap.Read(symbol,symbolAdvancedVwap) ||
         !symbolAdvancedVwap.available ||
         symbolAdvancedVwap.barTime!=vwapBarTime ||
         vwapNow<symbolAdvancedVwap.barTime ||
         (vwapNow-symbolAdvancedVwap.barTime)>vwapMaxAge)
        {
         if(InpVerboseLogging)
            PrintFormat("FLIPDEMON PORTFOLIO ENTRY BLOCKED symbol=%s reason=ADVANCED_VWAP_CONTEXT_UNAVAILABLE_OR_STALE",
                        symbol);
         return(false);
        }
      if(symbolAdvancedVwap.regime=="EXTENDED")
        {
         if(InpVerboseLogging)
            PrintFormat("FLIPDEMON PORTFOLIO ENTRY BLOCKED symbol=%s reason=VWAP_EXTENSION_TOO_FAR distanceATR=%.3f",
                        symbol,symbolAdvancedVwap.priceDistanceAtr);
         return(false);
        }
      bool strongVwapConflict=(direction==AX_DIR_BUY)?
         (symbolAdvancedVwap.confluenceScore<=-4):
         (symbolAdvancedVwap.confluenceScore>=4);
      if(strongVwapConflict)
        {
         if(InpVerboseLogging)
            PrintFormat("FLIPDEMON PORTFOLIO ENTRY BLOCKED symbol=%s reason=ADVANCED_VWAP_CONFLUENCE_CONFLICT score=%d",
                        symbol,symbolAdvancedVwap.confluenceScore);
         return(false);
        }
     }

   if(g_accountRiskIntegrityLock || g_distributedRecoveryPending ||
      g_campaignIntentRecoveryBlocked || g_accountRiskReconciliationPending ||
      g_portfolioFillReconciliationBlocked ||
      !g_recoveryReady || g_hedgingLifecycleLock ||
      g_engineState!=AX_ENGINE_ACTIVE || !g_autopsy.IsPersisting() ||
      !g_multiSymbolPortfolio.IsInitialized() || !g_multiSymbolRiskRegistry.IsReady() ||
      !g_multiSymbolExecutionRouter.IsReady() ||
      !g_multiSymbolCampaignIntentReady ||
      !g_multiSymbolCampaignIntentRegistry.IsReady() ||
      g_multiSymbolCampaignIntentRegistry.HasUnresolvedIntent() ||
      !g_positionStateRegistryReady || !g_positionStateRegistry.IsPersisting() ||
      !g_virtualExitInitialized || !g_virtualExitRegistry.IsPersisting() ||
      !g_recoveryInitialized || !g_restartRecovery.IsPersisting() ||
      !g_hedgingFullCloseLedgerReady || !g_hedgingFullCloseLedger.IsPersisting())
     {
      if(InpVerboseLogging)
         PrintFormat("FLIPDEMON PORTFOLIO ENTRY BLOCKED symbol=%s reason=ACCOUNT_OR_LIFECYCLE_NOT_READY",symbol);
      return(false);
     }
   if(!g_accountRiskCoordinator.TryAcquire())
     {
      if(InpVerboseLogging)
         PrintFormat("FLIPDEMON PORTFOLIO ENTRY DEFERRED symbol=%s reason=ACCOUNT_MUTEX_BUSY",symbol);
      return(false);
     }

   bool reservationActive=false,entryCompleted=false,lifecyclePersisted=false;
   string reservationId="",failureReason="";
   string instanceId=g_distributedRiskCoordinator.InstanceId();
   double entryPrice=0.0,stopLoss=0.0,takeProfit=0.0,spreadPoints=0.0;
   double grossCapacity=0.0,remainingCapacity=0.0,reservedCapacity=0.0,lots=0.0;
   double opportunityBudget=0.0;
   double portfolioExecutionStressMoney=0.0;
   int deviationPoints=0;
   SAxRiskSizingDecision sizing;
   SAxAccountRiskDecision accountDecision;
   bool requireReservations=(InpExecutionMode==AX_EXEC_LIVE);
   int capacityAge=(int)MathMax(1,InpExecutionStressMaxSampleAgeSeconds);

   if(!g_multiSymbolPortfolio.BuildEntryPlan(symbol,direction,g_exit,
                                              entryPrice,stopLoss,takeProfit,spreadPoints))
      failureReason="FRESH_SYMBOL_ENTRY_PLAN_FAILED";
   else if(!g_multiSymbolRiskRegistry.PreTradeAllowed(symbol,spreadPoints,failureReason))
      failureReason="SYMBOL_RISK_GATE:"+failureReason;
   else
     {
      long marginMode=AccountInfoInteger(ACCOUNT_MARGIN_MODE);
      bool nettingAccount=(marginMode==ACCOUNT_MARGIN_MODE_RETAIL_NETTING ||
                           marginMode==ACCOUNT_MARGIN_MODE_EXCHANGE);
      // Netting brokers merge every order on a symbol into one position. Until
      // multiple campaign intents can share one broker POSITION_IDENTIFIER
      // without corrupting attribution, require that symbol to be flat.
      // Hedging accounts retain independent same-direction tickets with no EA cap.
      for(int positionIndex=PositionsTotal()-1;positionIndex>=0;positionIndex--)
        {
         ulong existingTicket=PositionGetTicket(positionIndex);
         if(existingTicket==0 || !PositionSelectByTicket(existingTicket) ||
            PositionGetString(POSITION_SYMBOL)!=symbol)
            continue;
         ulong existingMagic=(ulong)PositionGetInteger(POSITION_MAGIC);
         if(nettingAccount)
           {
            failureReason=(existingMagic==InpMagicNumber)
                          ?"NETTING_SYMBOL_ALREADY_HAS_ACTIVE_PORTFOLIO_CAMPAIGN"
                          :"NETTING_SYMBOL_HAS_FOREIGN_POSITION";
            break;
           }
         if(existingMagic!=InpMagicNumber)
            continue;
         long existingType=PositionGetInteger(POSITION_TYPE);
         if((direction==AX_DIR_BUY && existingType==POSITION_TYPE_SELL) ||
            (direction==AX_DIR_SELL && existingType==POSITION_TYPE_BUY))
           {
            failureReason="MIXED_DIRECTION_CAMPAIGN_BLOCKED";
            break;
           }
        }
     }
   if(failureReason=="")
     {
      if(!g_adaptiveSurvivalCapacity.CalculateKnownRemainingRiskMoney(
              g_risk,g_afe,g_accountRisk,g_distributedRiskCoordinator,
                 requireReservations,capacityAge,grossCapacity,remainingCapacity,
                 reservedCapacity,failureReason,
                  false,InpPortfolioCorrelationTimeframe,InpPortfolioCorrelationLookback,InpPortfolioCorrelationMinimumSamples))
         failureReason="MONETARY_SURVIVAL_CAPACITY:"+failureReason;
      else
        {
         SAxPortfolioSymbolSnapshot entrySnapshot;
         double opportunityAllocation=0.0;
         string opportunityAllocationReason="";
         SAxScore allocationScore;
         if(!g_multiSymbolPortfolio.GetSnapshot(symbol,entrySnapshot) ||
            !entrySnapshot.signalReady || entrySnapshot.score.action!=direction)
            failureReason="OPPORTUNITY_ALLOCATION:SYMBOL_SIGNAL_SNAPSHOT_UNAVAILABLE";
         else
           {
            allocationScore=entrySnapshot.score;
            // VWAP confluence changes only the quality share allocated from
            // already-approved survival capacity. It cannot create capacity,
            // change direction or bypass the monetary risk and broker gates.
            bool vwapConfluenceAligned=
               (direction==AX_DIR_BUY && symbolAdvancedVwap.confluenceScore>0) ||
               (direction==AX_DIR_SELL && symbolAdvancedVwap.confluenceScore<0);
            if(InpRequireVWAPDirection && vwapConfluenceAligned)
              {
               double vwapBonus=AxClampD(InpAdvancedVWAPScoreWeight,0.0,8.0)*
                  AxClampD(MathAbs((double)symbolAdvancedVwap.confluenceScore)/10.0,0.0,1.0);
               if(direction==AX_DIR_BUY)
                  allocationScore.buyScore=AxClampD(allocationScore.buyScore+vwapBonus,0.0,100.0);
               else
                  allocationScore.sellScore=AxClampD(allocationScore.sellScore+vwapBonus,0.0,100.0);
               allocationScore.scoreGap=MathAbs(allocationScore.buyScore-allocationScore.sellScore);
               allocationScore.confidence=AxClampD(allocationScore.scoreGap*1.15,0.0,100.0);
              }
            if(!AxCalculateOpportunityAllocation(allocationScore,
                  opportunityAllocation,opportunityAllocationReason))
               failureReason="OPPORTUNITY_ALLOCATION:"+opportunityAllocationReason;
           }
         if(failureReason=="")
           {
            opportunityBudget=remainingCapacity*opportunityAllocation;
            if(!MathIsValidNumber(opportunityBudget) || opportunityBudget<=0.0 ||
               !g_multiSymbolPortfolio.CalculateLotSizeFromMoney(
                  g_multiSymbolRiskRegistry,symbol,entryPrice,stopLoss,direction,
                  opportunityBudget,sizing,lots))
               failureReason="ADAPTIVE_SYMBOL_SIZING:"+sizing.rejectionReason;
           }
        }
      if(failureReason=="")
        {
         if(lots<=0.0)
            failureReason="ADAPTIVE_SYMBOL_SIZING:"+sizing.rejectionReason;
         else
           {
            // The multi-symbol LIVE path previously sized from stop loss alone.
            // Require symbol-matched confirmed entry and exit slippage evidence
            // and charge its account-currency stress cost against this
            // opportunity's allocation before any reservation or order send.
            if(!g_multiSymbolPortfolio.ContainsSymbol(symbol))
               failureReason="PORTFOLIO_SYMBOL_NOT_REGISTERED";
            else
              {
               ENUM_ORDER_TYPE stressType=(direction==AX_DIR_BUY)
                                          ?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
               bool stressApproved=false;
               // Recalculate volume against stop risk plus measured execution
               // stress. Each pass uses a fresh estimate for the revised lots.
               // If broker normalization stops reducing volume, fail closed.
               for(int stressPass=0;stressPass<12 && failureReason=="";stressPass++)
                 {
                  int stressPositions=0,stressPending=0;
                  string stressCurrency="",stressReason="";
                  if(!AxEstimateAccountPortfolioExecutionStress(
                        symbol,stressType,lots,InpSpreadCostMinSamples,
                        InpExecutionStressMaxSampleAgeSeconds,requireReservations,
                        portfolioExecutionStressMoney,stressPositions,
                        stressPending,stressCurrency,stressReason))
                    {
                     failureReason="ACCOUNT_PORTFOLIO_EXECUTION_STRESS:"+stressReason;
                     break;
                    }

                  // The complete survival allowance now includes the measured
                  // account-wide execution reserve for this exact candidate
                  // volume. Candidate stop risk is tested against what remains.
                  double completeGross=0.0,completeRemaining=0.0,completeReserved=0.0;
                  string completeReason="";
                  if(!g_adaptiveSurvivalCapacity.CalculateKnownRemainingRiskMoney(
                        g_risk,g_afe,g_accountRisk,g_distributedRiskCoordinator,
                        requireReservations,capacityAge,completeGross,
                        completeRemaining,completeReserved,completeReason,true,
                        InpPortfolioCorrelationTimeframe,InpPortfolioCorrelationLookback,
                        InpPortfolioCorrelationMinimumSamples,true,
                        portfolioExecutionStressMoney,stressCurrency))
                    {
                     failureReason="COMPLETE_SURVIVAL_WITH_EXECUTION_RESERVE:"+completeReason;
                     break;
                    }
                  grossCapacity=completeGross;
                  remainingCapacity=completeRemaining;
                  reservedCapacity=completeReserved;
                  opportunityBudget=remainingCapacity*opportunityAllocation;
                  if(!MathIsValidNumber(opportunityBudget) || opportunityBudget<=0.0)
                    {
                     failureReason="NO_REMAINING_SURVIVAL_ALLOWANCE_AFTER_EXECUTION_RESERVE";
                     break;
                    }

                  double stopProfit=0.0;
                  MqlTick stressQuote;
                  double executable=(SymbolInfoTick(symbol,stressQuote) &&
                     stressQuote.bid>0.0 && stressQuote.ask>=stressQuote.bid)
                     ?((direction==AX_DIR_BUY)?stressQuote.ask:stressQuote.bid):0.0;
                  if(executable<=0.0 ||
                     !OrderCalcProfit(stressType,symbol,lots,executable,stopLoss,stopProfit) ||
                     !MathIsValidNumber(stopProfit) || stopProfit>=0.0)
                    {
                     failureReason="PORTFOLIO_STOP_RISK_REVALUATION_FAILED";
                     break;
                    }
                  double candidateStopRisk=MathAbs(stopProfit);
                  if(!MathIsValidNumber(candidateStopRisk))
                    {
                     failureReason="PORTFOLIO_CANDIDATE_STOP_RISK_INVALID";
                     break;
                    }
                  if(candidateStopRisk<=opportunityBudget+0.01)
                    {
                     stressApproved=true;
                     break;
                    }
                  double previousLots=lots,adjustedLots=0.0;
                  SAxRiskSizingDecision adjustedSizing;
                  if(!g_multiSymbolPortfolio.CalculateLotSizeFromMoney(
                        g_multiSymbolRiskRegistry,symbol,entryPrice,stopLoss,direction,
                        opportunityBudget,adjustedSizing,adjustedLots) ||
                     !MathIsValidNumber(adjustedLots) || adjustedLots<=0.0 ||
                     adjustedLots>=previousLots)
                    {
                     failureReason="PORTFOLIO_STOP_RISK_CANNOT_BE_RESIZED_WITHIN_COMPLETE_ALLOWANCE";
                     break;
                    }
                  lots=adjustedLots;
                  sizing=adjustedSizing;
                 }
               if(!stressApproved && failureReason=="")
                  failureReason="PORTFOLIO_ALL_IN_RISK_RESIZE_DID_NOT_CONVERGE";
              }
            if(failureReason=="")
              {
               deviationPoints=(int)MathMax(InpDeviationPoints,
                               MathRound(spreadPoints*InpDeviationSpreadMultiplier));
               string accountReason="";
               if(!g_accountRisk.EvaluateMonetaryWithReservations(
                     symbol,direction,lots,stopLoss,deviationPoints,grossCapacity,
                     reservedCapacity,accountDecision,accountReason))
                  failureReason="ACCOUNT_MONETARY_GATE:"+accountReason;
               else
                 {
                  string brokerReason="";
                  if(!g_multiSymbolBrokerPreflight.ValidateMarketEntry(
                        symbol,direction,lots,stopLoss,takeProfit,deviationPoints,5,brokerReason))
                     failureReason="BROKER_PREFLIGHT:"+brokerReason;
                  else
                     g_multiSymbolExecutionRouter.SetDeviationPoints(symbol,deviationPoints);
                 }
              }
           }
        }
     }

   string directionText=(direction==AX_DIR_BUY)?"BUY":"SELL";
   string intentId=StringFormat("AXMS-%s-%I64d-%s",symbol,
                                (long)opportunity.signalTime,directionText);
   if(failureReason=="")
     {
      if(opportunity.signalTime<=0)
         failureReason="PORTFOLIO_SIGNAL_TIMESTAMP_INVALID";
      else
        {
         SAxCampaignIntent priorIntent;
         if(g_multiSymbolCampaignIntentRegistry.FindByIntentId(symbol,intentId,priorIntent))
            failureReason="PORTFOLIO_SIGNAL_ALREADY_JOURNALED";
        }
     }

   SAxCampaignIntent intent;
   if(failureReason=="")
     {
      intent.intentId=intentId;
      intent.campaignId=intentId;
      intent.signalKey=StringFormat("%s:%I64d:%s",symbol,
                                    (long)opportunity.signalTime,directionText);
      intent.symbol=symbol;
      intent.direction=directionText;
      intent.requestedVolume=lots;
      intent.intendedStop=stopLoss;
      intent.riskBudgetMoney=accountDecision.proposedRiskMoney;
      intent.createdAt=TimeCurrent();
      intent.orderTicket=0;
      intent.reservationId="";
      intent.status="PREPARED";
      intent.intentKind="FRESH_ENTRY";
      intent.parentCampaignId="";
      intent.parentPositionIdentifier=0;
      if(!g_multiSymbolCampaignIntentRegistry.CreateIntent(intent))
         failureReason="DURABLE_PORTFOLIO_PREPARE_FAILED:"+
                       g_multiSymbolCampaignIntentRegistry.FailureReason();
     }

   if(failureReason=="" && requireReservations)
     {
      SAxAccountRiskSnapshot reservationSnapshot;
      string reservationError="";
      double reservationExecutionStressMoney=0.0;
      int reservationStressPositions=0,reservationStressPending=0;
      string reservationStressCurrency="",reservationStressReason="";
      ENUM_ORDER_TYPE reservationStressType=(direction==AX_DIR_BUY)
                                             ?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
      bool reservationStressKnown=AxEstimateAccountPortfolioExecutionStress(
         symbol,reservationStressType,lots,InpSpreadCostMinSamples,
         InpExecutionStressMaxSampleAgeSeconds,true,
         reservationExecutionStressMoney,reservationStressPositions,
         reservationStressPending,reservationStressCurrency,
         reservationStressReason);
      if(!reservationStressKnown)
         reservationError="FINAL_DISPATCH_EXECUTION_STRESS:"+reservationStressReason;
      string finalAccountReason="";
      if(!reservationStressKnown ||
         !g_accountRisk.Scan(reservationSnapshot) || !reservationSnapshot.exposureKnown ||
         !AxStampAdaptiveSurvivalBudget(reservationSnapshot,reservationError,true,
            reservationExecutionStressMoney,reservationStressCurrency) ||
         !g_accountRisk.EvaluateMonetaryWithReservations(
            symbol,direction,lots,stopLoss,deviationPoints,grossCapacity,
            reservedCapacity,accountDecision,finalAccountReason) ||
         !MathIsValidNumber(accountDecision.proposedRiskMoney) ||
         accountDecision.proposedRiskMoney>
            reservationSnapshot.remainingRiskBudgetMoney+0.01 ||
         !g_distributedRiskCoordinator.Reserve(accountDecision,reservationSnapshot,
                                                symbol,intentId,instanceId,reservationId,reservationError))
        {
         if(reservationError=="")
            reservationError="FINAL_CANDIDATE_RISK_EXCEEDS_STAMPED_SURVIVAL_ALLOWANCE";
         failureReason="DISTRIBUTED_RISK_RESERVATION_FAILED:"+reservationError;
         // No broker request has been sent. Retire the prepared intent even if
         // the reservation response is ambiguous; the coordinator recovery
         // journal independently retains and resolves any possibly-created claim.
         SAxCampaignIntent noSendIntent;
         if(g_multiSymbolCampaignIntentRegistry.FindByIntentId(symbol,intentId,noSendIntent) &&
            noSendIntent.status=="PREPARED" && noSendIntent.orderTicket==0)
            if(!g_multiSymbolCampaignIntentRegistry.RejectIntent(symbol,intentId))
              {
               g_campaignIntentRecoveryBlocked=true;
               g_recoveryReady=false;
              }
         if(g_distributedRiskCoordinator.HasPendingJournal())
           {
            g_distributedRecoveryPending=true;
            g_accountRiskIntegrityLock=true;
            EventSetMillisecondTimer(100);
           }
        }
      else
        {
         reservationActive=true;
         if(!g_multiSymbolCampaignIntentRegistry.AttachReservation(
               symbol,intentId,reservationId))
           {
            failureReason="DISTRIBUTED_RISK_INTENT_LINK_FAILED:"+
                          g_multiSymbolCampaignIntentRegistry.FailureReason();
            SAxCampaignIntent noSendIntent;
            if(g_multiSymbolCampaignIntentRegistry.FindByIntentId(symbol,intentId,noSendIntent) &&
               noSendIntent.status=="PREPARED" && noSendIntent.orderTicket==0)
               if(!g_multiSymbolCampaignIntentRegistry.RejectIntent(symbol,intentId))
                 {
                  g_campaignIntentRecoveryBlocked=true;
                  g_recoveryReady=false;
                 }
            string noSendError="";
            if(!g_distributedRiskCoordinator.MarkExecutionRejected(noSendError))
              {
               g_distributedNoSendPending=true;
               g_distributedRecoveryPending=true;
               g_accountRiskIntegrityLock=true;
               EventSetMillisecondTimer(100);
              }
           }
         if(failureReason=="" &&
            !g_distributedRiskCoordinator.AttachIntentIdentity(intentId,reservationError))
           {
            failureReason="DISTRIBUTED_RISK_INTENT_IDENTITY_PERSISTENCE_FAILED:"+reservationError;
            g_distributedRecoveryPending=true;
            g_accountRiskIntegrityLock=true;
            EventSetMillisecondTimer(100);
           }
         if(failureReason=="" &&
            !g_distributedRiskCoordinator.MarkExecutionUncertain(reservationError))
           {
            failureReason="DISTRIBUTED_RISK_EXECUTION_MARKER_FAILED:"+reservationError;
            // No send has occurred. Persist a definitive no-send outcome if
            // possible, then let the common release path clear the reservation.
            string noSendError="";
            if(!g_distributedRiskCoordinator.MarkExecutionRejected(noSendError))
              {
               g_distributedNoSendPending=true;
               g_distributedRecoveryPending=true;
               g_accountRiskIntegrityLock=true;
               EventSetMillisecondTimer(100);
              }
            SAxCampaignIntent noSendIntent;
            if(g_multiSymbolCampaignIntentRegistry.FindByIntentId(symbol,intentId,noSendIntent) &&
               noSendIntent.status=="PREPARED" && noSendIntent.orderTicket==0)
               if(!g_multiSymbolCampaignIntentRegistry.RejectIntent(symbol,intentId))
                 {
                  g_campaignIntentRecoveryBlocked=true;
                  g_recoveryReady=false;
                 }
           }
        }
     }

   // Revalidate signal age at the actual dispatch boundary. Broker preflight,
   // durable intent writes and distributed reservation can consume time after
   // the opportunity was ranked. A signal valid at ranking must not be sent
   // after its freshness window has expired.
   if(failureReason=="")
     {
      datetime dispatchTime=TimeCurrent();
      if(opportunity.signalTime<=0 || dispatchTime<opportunity.signalTime ||
         (dispatchTime-opportunity.signalTime)>120)
         failureReason="PORTFOLIO_SIGNAL_EXPIRED_BEFORE_ORDER_SUBMISSION";
      else if(!g_multiSymbolPortfolio.SignalAllowsDirection(symbol,direction))
         failureReason="PORTFOLIO_SIGNAL_AUTHORITY_INVALIDATED_BEFORE_ORDER_SUBMISSION";
     }

   // The entry plan and broker preflight used earlier quotes. Recheck the
   // executable side immediately before dispatch and reject material drift
   // rather than silently spending the original risk budget at a worse price.
   if(failureReason=="")
     {
      MqlTick dispatchQuote;
      datetime quoteClock=TimeTradeServer();
      if(quoteClock<=0) quoteClock=TimeCurrent();
      if(!SymbolInfoTick(symbol,dispatchQuote) ||
         dispatchQuote.bid<=0.0 || dispatchQuote.ask<=0.0 ||
         dispatchQuote.ask<dispatchQuote.bid || dispatchQuote.time<=0 ||
         quoteClock<=0 || dispatchQuote.time>quoteClock ||
         (quoteClock-dispatchQuote.time)>5)
         failureReason="PORTFOLIO_DISPATCH_QUOTE_INVALID_OR_STALE";
      else
        {
         double dispatchPrice=(direction==AX_DIR_BUY)?dispatchQuote.ask:dispatchQuote.bid;
         double dispatchPoint=SymbolInfoDouble(symbol,SYMBOL_POINT);
         double dispatchTickSize=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
         double maxDriftPoints=(double)MathMax(1,deviationPoints);
         if(dispatchPoint<=0.0 || dispatchTickSize<=0.0 ||
            !MathIsValidNumber(dispatchPrice) || dispatchPrice<=0.0 ||
            !MathIsValidNumber(entryPrice) || entryPrice<=0.0 ||
            MathAbs(dispatchPrice-entryPrice)>
               maxDriftPoints*dispatchPoint+dispatchTickSize*0.5)
            failureReason="PORTFOLIO_EXECUTABLE_PRICE_MOVED_BEYOND_APPROVED_DEVIATION";
         else
           {
            // Revalue the exact requested volume at the executable quote using
            // MT5's account-currency profit model. Tick value and contract-size
            // shortcuts are not portable across FX, metals, indices and CFDs.
            ENUM_ORDER_TYPE dispatchOrderType=(direction==AX_DIR_BUY)
                                               ?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
            double dispatchStopProfit=0.0;
            if(!OrderCalcProfit(dispatchOrderType,symbol,lots,dispatchPrice,
                                stopLoss,dispatchStopProfit) ||
               !MathIsValidNumber(dispatchStopProfit) || dispatchStopProfit>=0.0)
               failureReason="PORTFOLIO_DISPATCH_STOP_RISK_CANNOT_BE_VALUED";
            else
              {
               double dispatchStopRisk=MathAbs(dispatchStopProfit);
               double riskTolerance=MathMax(0.01,accountDecision.proposedRiskMoney*0.000001);
               if(!MathIsValidNumber(dispatchStopRisk) ||
                  dispatchStopRisk>remainingCapacity+0.01)
                  failureReason="PORTFOLIO_DISPATCH_RISK_EXCEEDS_REMAINING_MONETARY_CAPACITY";
               else if(!MathIsValidNumber(accountDecision.proposedRiskMoney) ||
                       accountDecision.proposedRiskMoney<=0.0 ||
                       dispatchStopRisk>accountDecision.proposedRiskMoney+riskTolerance)
                  failureReason="PORTFOLIO_DISPATCH_RISK_EXCEEDS_APPROVED_RESERVATION";
               if(failureReason=="")
                 {
                  SAxExecutionStressEstimate dispatchStress;
                  if(!AxEstimatePortfolioExecutionStress(
                        symbol,dispatchOrderType,lots,InpSpreadCostMinSamples,
                        InpExecutionStressMaxSampleAgeSeconds,dispatchStress))
                     failureReason="PORTFOLIO_DISPATCH_EXECUTION_STRESS_UNAVAILABLE:"+
                                   dispatchStress.rejectionReason;
                  else
                    {
                     double dispatchAllInRisk=dispatchStopRisk+
                                               dispatchStress.totalStressMoney;
                     if(!MathIsValidNumber(dispatchAllInRisk) ||
                        !MathIsValidNumber(dispatchStress.totalStressMoney) ||
                        dispatchStress.totalStressMoney<0.0 ||
                        dispatchAllInRisk>opportunityBudget+0.01)
                        failureReason="PORTFOLIO_DISPATCH_ALL_IN_RISK_EXCEEDS_APPROVED_OPPORTUNITY_BUDGET";
                    }
                 }
              }
           }
        }
     }

   if(failureReason=="")
     {
      SAxPortfolioEntryResult entryResult;
      ulong portfolioOrderCallStartUs=GetMicrosecondCount();
      bool submitted=false;
      // LIVE broker execution must never fall back to synchronous CTrade submission.
      // The input only selects the async path for non-live diagnostic execution.
      if(InpExecutionMode==AX_EXEC_LIVE || InpEnableAsyncPortfolioSubmission)
         submitted=g_multiSymbolEntryController.ExecuteAsync(
            g_multiSymbolCampaignIntentRegistry,g_multiSymbolExecutionRouter,
            intent,direction,lots,stopLoss,takeProfit,intentId,
            entryResult,true,requireReservations);
      else
         submitted=g_multiSymbolEntryController.Execute(
            g_multiSymbolCampaignIntentRegistry,g_multiSymbolExecutionRouter,
            intent,direction,lots,stopLoss,takeProfit,g_iq200Telemetry,intentId,
            entryResult,true);
      g_executionLatency.RecordOrderCall(GetMicrosecondCount()-portfolioOrderCallStartUs);
      if(!submitted)
        {
         failureReason=entryResult.reason;
         if(entryResult.state==AX_PORTFOLIO_ENTRY_UNCERTAIN)
           {
            g_campaignIntentRecoveryBlocked=true;
            if(requireReservations)
              {
               g_accountRiskIntegrityLock=true;
               g_distributedRecoveryPending=true;
               EventSetMillisecondTimer(100);
              }
           }
         else
           {
            SAxCampaignIntent prepared;
            if(g_multiSymbolCampaignIntentRegistry.FindByIntentId(symbol,intentId,prepared) &&
               prepared.status=="PREPARED" && prepared.orderTicket==0)
               if(!g_multiSymbolCampaignIntentRegistry.RejectIntent(symbol,intentId))
                 {
                  g_campaignIntentRecoveryBlocked=true;
                  g_recoveryReady=false;
                 }
           }
        }
      else if(entryResult.state==AX_PORTFOLIO_ENTRY_CONFIRMED)
        {
         lifecyclePersisted=AxPersistConfirmedPortfolioPosition(entryResult.positionTicket);
         if(!lifecyclePersisted)
           {
            g_portfolioFillReconciliationBlocked=true;
            g_accountRiskIntegrityLock=true;
            failureReason="CONFIRMED_FILL_LIFECYCLE_PERSISTENCE_PENDING";
           }
         if(reservationActive)
           {
            SAxAccountRiskSnapshot settledSnapshot;
            string settlementError="";
            bool withinCap=false;
            if(!g_accountRisk.Scan(settledSnapshot) || !settledSnapshot.exposureKnown ||
               !AxStampAdaptiveSurvivalBudget(settledSnapshot,settlementError) ||
               !g_distributedRiskCoordinator.Settle(reservationId,instanceId,
                                                     settledSnapshot,withinCap,settlementError))
              {
               g_accountRiskIntegrityLock=true;
               g_distributedRecoveryPending=true;
               failureReason+=" DISTRIBUTED_SETTLEMENT_PENDING:"+settlementError;
               EventSetMillisecondTimer(100);
              }
            else
              {
               reservationActive=false;
               if(!withinCap)
                 {
                  g_accountRiskIntegrityLock=true;
                  failureReason+=" ACCOUNT_EXPOSURE_ABOVE_ADAPTIVE_CAPACITY";
                 }
              }
           }
         g_accountRiskReconciliationPending=true;
         if(g_multiSymbolCampaignIntentRegistry.HasUnresolvedIntent())
           {
            g_campaignIntentRecoveryBlocked=true;
            failureReason+=" PORTFOLIO_INTENT_REMAINS_UNRESOLVED";
           }
         else
            g_campaignIntentRecoveryBlocked=false;
         entryCompleted=(lifecyclePersisted &&
                         (!requireReservations || !reservationActive) &&
                         !g_accountRiskIntegrityLock &&
                         !g_campaignIntentRecoveryBlocked);
         if(entryCompleted)
            PrintFormat("FLIPDEMON PORTFOLIO ENTRY CONFIRMED: symbol=%s direction=%s order=%I64u position=%I64u lots=%.8f latency_ms=%d.",
                        symbol,directionText,entryResult.orderTicket,
                        entryResult.positionTicket,entryResult.actualLots,
                        entryResult.latencyMs);
        }
      else
         failureReason="ENTRY_CONTROLLER_RETURNED_NONCONFIRMED_STATE:"+entryResult.reason;
     }

   // Do not discard an uncertain send. A prepared intent with no broker request
   // can be rejected, but only when the distributed reservation is not unresolved.
   if(failureReason!="" && !g_distributedRecoveryPending &&
      !g_campaignIntentRecoveryBlocked)
     {
      SAxCampaignIntent stillPrepared;
      if(g_multiSymbolCampaignIntentRegistry.FindByIntentId(symbol,intentId,stillPrepared) &&
         stillPrepared.status=="PREPARED" && stillPrepared.orderTicket==0)
         if(!g_multiSymbolCampaignIntentRegistry.RejectIntent(symbol,intentId))
           {
            g_campaignIntentRecoveryBlocked=true;
            g_recoveryReady=false;
           }
     }

   if(reservationActive && !g_distributedRecoveryPending &&
      failureReason!="" && !g_campaignIntentRecoveryBlocked)
     {
      string releaseError="";
      SAxAccountRiskSnapshot rejectionSnapshot;
      if(!g_distributedRiskCoordinator.MarkExecutionRejected(releaseError) ||
         !g_accountRisk.Scan(rejectionSnapshot) || !rejectionSnapshot.exposureKnown ||
         !AxStampAdaptiveSurvivalBudget(rejectionSnapshot,releaseError) ||
         !g_distributedRiskCoordinator.Release(reservationId,instanceId,
                                                rejectionSnapshot,releaseError))
        {
         g_accountRiskIntegrityLock=true;
         g_distributedRecoveryPending=true;
         failureReason+=" RESERVATION_RELEASE_PENDING:"+releaseError;
         EventSetMillisecondTimer(100);
        }
      else
         reservationActive=false;
     }

   if(!g_accountRiskCoordinator.Release())
     {
      g_accountRiskIntegrityLock=true;
      entryCompleted=false;
      Print("FLIPDEMON PORTFOLIO ENTRY ERROR: account mutex release failed; new entries locked.");
     }
   if(failureReason!="" && InpVerboseLogging)
      PrintFormat("FLIPDEMON PORTFOLIO ENTRY NOT COMPLETED: symbol=%s reason=%s",
                  symbol,failureReason);
   return(entryCompleted);
  }


void AxReconcileAccountRiskOnTimer(void)
  {
   if(!g_accountRiskReconciliationPending) return;
   SAxAccountRiskSnapshot transactionRisk;
   string budgetReason="";
   if(!g_accountRisk.Scan(transactionRisk) || !transactionRisk.exposureKnown ||
      !AxStampAdaptiveSurvivalBudget(transactionRisk,budgetReason))
     {
      g_accountRiskIntegrityLock=true;
      if(InpVerboseLogging)
         PrintFormat("FLIPDEMON TIMER RISK RECONCILIATION: exposure unknown; entries locked (%s).",
                     transactionRisk.failureReason);
      return;
     }
   bool distributedWithinCap=true;
   string distributedError="";
   bool distributedOk=(InpExecutionMode!=AX_EXEC_LIVE ||
      g_distributedRiskCoordinator.Reconcile(transactionRisk,distributedWithinCap,distributedError));
   if(!distributedOk)
     {
      g_accountRiskIntegrityLock=true;
      if(InpVerboseLogging)
         PrintFormat("FLIPDEMON TIMER DISTRIBUTED RISK: reconciliation failed; entries remain locked (%s).",
                     distributedError);
      return;
     }
   double capacityMoney=0.0;
   string capacityReason="";
   bool capacityOk=AxAdaptiveSurvivalBudgetWithinCapacity(capacityMoney,capacityReason);
   g_accountRiskReconciliationPending=false;
   if(!capacityOk || !distributedWithinCap)
     {
      g_accountRiskIntegrityLock=true;
      PrintFormat("FLIPDEMON TIMER RISK RECONCILIATION: exposure=%.2f capacity=%.2f reason=%s centralWithinCap=%s; new entries locked.",
                  transactionRisk.existingRiskMoney,capacityMoney,capacityReason,
                  distributedWithinCap?"true":"false");
     }
   else if(g_accountRiskIntegrityLock && !g_distributedRecoveryPending)
     {
      g_accountRiskIntegrityLock=false;
      Print("FLIPDEMON TIMER RISK RECONCILIATION: fresh broker and distributed snapshots are clean; account risk lock cleared.");
     }
  }

// Runtime portfolio correlation is recorded from broker-confirmed open and
// pending exposure. It is deliberately diagnostic until replay evidence
// establishes a calibrated decision policy; it never invents a risk haircut.
void AxObservePortfolioCorrelation(void)
  {
   SAxSymbolExposure exposureRows[];
   SAxCurrencyExposure currencyRows[];
   bool currencyMappingComplete=true;
   string scanReason="";
   if(!g_accountRisk.ScanPortfolioExposure(exposureRows,currencyRows,
                                           currencyMappingComplete,scanReason))
     {
      if(InpVerboseLogging)
         PrintFormat("FLIPDEMON PORTFOLIO CORRELATION UNKNOWN: exposure scan failed (%s).",
                     scanReason);
      return;
     }

   int symbolCount=ArraySize(exposureRows);
   if(symbolCount<2)
      return;

   string symbols[];
   double correlationMatrix[];
   SAxPortfolioCorrelationSnapshot correlation;
   if(!g_accountRisk.EvaluatePortfolioCorrelation(
         exposureRows,InpPortfolioCorrelationTimeframe,
         InpPortfolioCorrelationLookback,
         InpPortfolioCorrelationMinimumSamples,
         symbols,correlationMatrix,correlation))
     {
      if(InpVerboseLogging)
         PrintFormat("FLIPDEMON PORTFOLIO CORRELATION UNKNOWN: symbols=%d reason=%s",
                     symbolCount,correlation.reason);
      return;
     }

   PrintFormat("FLIPDEMON PORTFOLIO CORRELATION OBSERVED: symbols=%d timeframe=%s lookback=%d minimum_samples=%d joint_scenarios=%d latest_common_bar=%s currency_mapping_complete=%s policy=OBSERVATION_ONLY",
               correlation.symbolCount,EnumToString(InpPortfolioCorrelationTimeframe),
               correlation.lookbackBars,correlation.minimumSamples,
               correlation.jointScenarioCount,
               TimeToString(correlation.latestCommonBar,TIME_DATE|TIME_MINUTES),
               currencyMappingComplete?"true":"false");
   for(int left=0;left<symbolCount;left++)
      for(int right=left+1;right<symbolCount;right++)
        {
         int matrixIndex=left*symbolCount+right;
         if(matrixIndex<0 || matrixIndex>=ArraySize(correlationMatrix))
            continue;
         PrintFormat("FLIPDEMON CORRELATION PAIR: %s/%s pearson=%.5f samples=%d",
                     symbols[left],symbols[right],
                     correlationMatrix[matrixIndex],
                     correlation.jointScenarioCount);
        }
  }

// Resolve one persisted distributed reservation only from the exact durable
// campaign intent, its bound terminal broker order, and reconciled opening deals.
bool AxResolveDistributedPendingIntent(const SAxAccountRiskSnapshot &snapshot,
                                       bool &withinCap,string &error)
  {
   withinCap=false;
   string intentId=g_distributedRiskCoordinator.PendingIntentId();
   string reservationId=g_distributedRiskCoordinator.PendingReservationId();
   if(intentId=="" || reservationId=="")
     {
      error="DISTRIBUTED_RISK_EXACT_INTENT_IDENTITY_MISSING";
      return(false);
     }

   SAxCampaignIntent intent;
   if(!g_multiSymbolCampaignIntentRegistry.FindByIntentIdAny(intentId,intent))
     {
      int bound=0,rejected=0,ambiguous=0;
      if(!g_multiSymbolCampaignIntentRegistry.ReconcilePreparedOrders(
            0,bound,rejected,ambiguous) ||
         !g_multiSymbolCampaignIntentRegistry.FindByIntentIdAny(intentId,intent))
        {
         error=StringFormat("DISTRIBUTED_RISK_INTENT_NOT_RECONCILED intent=%s ambiguous=%d",
                            intentId,ambiguous);
         return(false);
        }
     }

   if(intent.intentId!=intentId || intent.reservationId!=reservationId ||
      intent.symbol=="" || intent.campaignId=="" ||
      (intent.direction!="BUY" && intent.direction!="SELL"))
     {
      error="DISTRIBUTED_RISK_INTENT_RESERVATION_OR_METADATA_MISMATCH";
      return(false);
     }

   if(intent.status=="REJECTED")
      return(g_distributedRiskCoordinator.ResolveExactIntentRejection(
                intentId,snapshot,error));

   if(intent.status!="BOUND" || intent.orderTicket==0 ||
      intent.requestedVolume<=0.0 || !MathIsValidNumber(intent.requestedVolume))
     {
      error="DISTRIBUTED_RISK_INTENT_NOT_TERMINALLY_BOUND";
      return(false);
     }

   datetime historyFrom=intent.createdAt-10;
   datetime historyTo=TimeCurrent()+60;
   if(historyFrom<=0 || historyTo<=historyFrom ||
      !HistorySelect(historyFrom,historyTo) ||
      !HistoryOrderSelect(intent.orderTicket))
     {
      error="DISTRIBUTED_RISK_EXACT_ORDER_HISTORY_UNAVAILABLE";
      return(false);
     }

   long orderMagic=HistoryOrderGetInteger(intent.orderTicket,ORDER_MAGIC);
   string orderSymbol=HistoryOrderGetString(intent.orderTicket,ORDER_SYMBOL);
   string orderComment=HistoryOrderGetString(intent.orderTicket,ORDER_COMMENT);
   ENUM_ORDER_TYPE orderType=(ENUM_ORDER_TYPE)HistoryOrderGetInteger(
                                intent.orderTicket,ORDER_TYPE);
   ENUM_ORDER_STATE orderState=(ENUM_ORDER_STATE)HistoryOrderGetInteger(
                                  intent.orderTicket,ORDER_STATE);
   datetime orderSetupTime=(datetime)HistoryOrderGetInteger(
                              intent.orderTicket,ORDER_TIME_SETUP);
   double orderVolume=HistoryOrderGetDouble(intent.orderTicket,ORDER_VOLUME_INITIAL);
   double orderStop=HistoryOrderGetDouble(intent.orderTicket,ORDER_SL);
   bool sideMatches=(intent.direction=="BUY" && orderType==ORDER_TYPE_BUY) ||
                    (intent.direction=="SELL" && orderType==ORDER_TYPE_SELL);
   double volumeStep=SymbolInfoDouble(intent.symbol,SYMBOL_VOLUME_STEP);
   double tickSize=SymbolInfoDouble(intent.symbol,SYMBOL_TRADE_TICK_SIZE);
   if(volumeStep<=0.0) volumeStep=0.00000001;
   if(tickSize<=0.0) tickSize=SymbolInfoDouble(intent.symbol,SYMBOL_POINT);
   SAxCampaignIntent commentIntent;
   bool commentIdentityMatches=
      g_multiSymbolCampaignIntentRegistry.FindByBrokerComment(
         intent.symbol,orderComment,commentIntent) &&
      commentIntent.intentId==intentId;
   bool requestTicketMatches=(intent.requestOrderTicket==0 ||
                              intent.requestOrderTicket==intent.orderTicket);
   if(orderMagic!=(long)InpMagicNumber || orderSymbol!=intent.symbol ||
      !sideMatches || !commentIdentityMatches || !requestTicketMatches ||
      volumeStep<=0.0 || tickSize<=0.0 ||
      !MathIsValidNumber(orderVolume) ||
      MathAbs(orderVolume-intent.requestedVolume)>volumeStep*0.51 ||
      !MathIsValidNumber(orderStop) ||
      MathAbs(orderStop-intent.intendedStop)>tickSize*0.51 ||
      orderSetupTime<intent.createdAt-10 ||
      orderSetupTime>intent.createdAt+300)
     {
      error="DISTRIBUTED_RISK_EXACT_ORDER_METADATA_MISMATCH";
      return(false);
     }

   bool orderTerminal=(orderState==ORDER_STATE_FILLED ||
                       orderState==ORDER_STATE_CANCELED ||
                       orderState==ORDER_STATE_REJECTED ||
                       orderState==ORDER_STATE_EXPIRED);
   if(OrderSelect(intent.orderTicket) || !orderTerminal)
     {
      error="DISTRIBUTED_RISK_EXACT_ORDER_STILL_ACTIVE_OR_NONTERMINAL";
      return(false);
     }

   double historyFillVolume=0.0;
   ulong positionIdentifier=0;
   int historyDealCount=0;
   long expectedDealType=(intent.direction=="BUY")?DEAL_TYPE_BUY:DEAL_TYPE_SELL;
   for(int i=0;i<HistoryDealsTotal();i++)
     {
      ulong dealTicket=HistoryDealGetTicket(i);
      if(dealTicket==0 ||
         (ulong)HistoryDealGetInteger(dealTicket,DEAL_ORDER)!=intent.orderTicket)
         continue;
      if(HistoryDealGetInteger(dealTicket,DEAL_ENTRY)!=DEAL_ENTRY_IN ||
         HistoryDealGetInteger(dealTicket,DEAL_MAGIC)!=(long)InpMagicNumber ||
         HistoryDealGetString(dealTicket,DEAL_SYMBOL)!=intent.symbol ||
         HistoryDealGetInteger(dealTicket,DEAL_TYPE)!=expectedDealType)
        {
         error="DISTRIBUTED_RISK_EXACT_ORDER_HAS_CONFLICTING_DEAL";
         return(false);
        }
      ulong dealPosition=(ulong)HistoryDealGetInteger(dealTicket,DEAL_POSITION_ID);
      double dealVolume=HistoryDealGetDouble(dealTicket,DEAL_VOLUME);
      double dealPrice=HistoryDealGetDouble(dealTicket,DEAL_PRICE);
      long dealTimeMsc=HistoryDealGetInteger(dealTicket,DEAL_TIME_MSC);
      if(dealPosition==0 || !MathIsValidNumber(dealVolume) || dealVolume<=0.0 ||
         !MathIsValidNumber(dealPrice) || dealPrice<=0.0 || dealTimeMsc<=0 ||
         (positionIdentifier>0 && positionIdentifier!=dealPosition))
        {
         error="DISTRIBUTED_RISK_EXACT_OPENING_DEAL_INVALID_OR_CONFLICTING";
         return(false);
        }
      positionIdentifier=dealPosition;
      historyFillVolume+=dealVolume;
      historyDealCount++;

      SAxCampaignDealFill fill;
      fill.dealTicket=dealTicket;
      fill.orderTicket=intent.orderTicket;
      fill.positionIdentifier=dealPosition;
      fill.symbol=intent.symbol;
      fill.direction=intent.direction;
      fill.volume=dealVolume;
      fill.price=dealPrice;
      fill.timeMsc=dealTimeMsc;
      fill.intentId=intent.intentId;
      fill.benchmarkBid=intent.benchmarkBid;
      fill.benchmarkAsk=intent.benchmarkAsk;
      fill.benchmarkPoint=intent.benchmarkPoint;
      fill.benchmarkTimeMsc=intent.benchmarkTimeMsc;
      fill.benchmarkExecutablePrice=intent.benchmarkExecutablePrice;
      fill.adverseSlippagePoints=0.0;
      fill.favorableSlippagePoints=0.0;
      bool benchmarkQuoteValid=
         (fill.direction=="BUY" &&
          MathIsValidNumber(fill.benchmarkAsk) && fill.benchmarkAsk>0.0) ||
         (fill.direction=="SELL" &&
          MathIsValidNumber(fill.benchmarkBid) && fill.benchmarkBid>0.0);
      if(fill.benchmarkTimeMsc>0 && benchmarkQuoteValid &&
         MathIsValidNumber(fill.benchmarkPoint) && fill.benchmarkPoint>0.0 &&
         MathIsValidNumber(fill.price) && fill.price>0.0)
        {
         double signedSlippage=(fill.direction=="BUY")?
            (fill.price-fill.benchmarkAsk)/fill.benchmarkPoint:
            (fill.benchmarkBid-fill.price)/fill.benchmarkPoint;
         if(MathIsValidNumber(signedSlippage))
           {
            fill.adverseSlippagePoints=MathMax(0.0,signedSlippage);
            fill.favorableSlippagePoints=MathMax(0.0,-signedSlippage);
           }
        }
      if(!g_campaignDealFillJournal.Record(fill))
        {
         error="DISTRIBUTED_RISK_EXACT_DEAL_JOURNAL_WRITE_OR_CONFLICT";
         return(false);
        }
     }

   double journalFillVolume=0.0;
   int journalDealCount=0;
   bool haveJournalFills=g_campaignDealFillJournal.AggregateOrder(
                            intent.orderTicket,intent.intentId,
                            journalFillVolume,journalDealCount);
   double tolerance=MathMax(volumeStep*0.51,0.00000001);
   if(historyFillVolume>intent.requestedVolume+tolerance ||
      (historyDealCount>0 &&
       (!haveJournalFills ||
        MathAbs(journalFillVolume-historyFillVolume)>tolerance ||
        journalDealCount!=historyDealCount)) ||
      (historyDealCount==0 && haveJournalFills))
     {
      error="DISTRIBUTED_RISK_EXACT_ORDER_DEAL_LEDGER_MISMATCH";
      return(false);
     }

   bool zeroFillTerminal=(historyDealCount==0 &&
      (orderState==ORDER_STATE_CANCELED ||
       orderState==ORDER_STATE_REJECTED ||
       orderState==ORDER_STATE_EXPIRED));
   return(g_distributedRiskCoordinator.ResolveExactIntentOutcome(
             intentId,intent.orderTicket,historyFillVolume,intent.requestedVolume,
             true,zeroFillTerminal,snapshot,withinCap,error));
  }


bool AxOpenAIWasSubmitted(const string symbol,const datetime barTime)
  {
   for(int i=0;i<ArraySize(g_openAiSubmittedSymbols);i++)
      if(g_openAiSubmittedSymbols[i]==symbol &&
         i<ArraySize(g_openAiSubmittedBars) &&
         g_openAiSubmittedBars[i]==barTime)
         return(true);
   return(false);
  }

void AxOpenAIRecordSubmitted(const string symbol,const datetime barTime)
  {
   int count=ArraySize(g_openAiSubmittedSymbols);
   for(int i=0;i<count;i++)
      if(g_openAiSubmittedSymbols[i]==symbol)
        {
         if(i>=ArraySize(g_openAiSubmittedBars)) return;
         g_openAiSubmittedBars[i]=barTime;
         return;
        }
   if(ArrayResize(g_openAiSubmittedSymbols,count+1)!=count+1 ||
      ArrayResize(g_openAiSubmittedBars,count+1)!=count+1)
      return;
   g_openAiSubmittedSymbols[count]=symbol;
   g_openAiSubmittedBars[count]=barTime;
  }

// GPT is a slow-path critic. It only sees a bounded, completed-bar snapshot.
// Its result is logged for research and cannot authorize or veto broker actions.
void AxProcessOpenAIAdvisory(void)
  {
   if(!InpEnableOpenAIAdvisory || !g_openAiReady)
      return;
   datetime now=TimeGMT();
   if(g_openAiBridge.HasPending())
     {
      if(InpOpenAIPollSeconds>0 &&
         (g_openAiLastPollAt==0 || now-g_openAiLastPollAt>=InpOpenAIPollSeconds))
        {
         g_openAiLastPollAt=now;
         if(g_openAiBridge.Poll(now))
           {
            SAxOpenAIAssessment assessment;
            if(g_openAiBridge.GetLatest(assessment,now))
               PrintFormat("AUTOPSY X GPT ADVISORY: symbol=%s timeframe=%s direction=%s regime=%s confidence=%.1f recommendation=%s bar=%s authority=ADVISORY_ONLY summary=%s",
                           assessment.symbol,assessment.timeframe,
                           assessment.direction,assessment.regime,
                           assessment.confidence,assessment.recommendation,
                           TimeToString(assessment.barTime,TIME_DATE|TIME_MINUTES),
                           assessment.evidenceSummary);
           }
         else if(StringFind(g_openAiBridge.LastReason(),"FAILED")>=0 ||
                 StringFind(g_openAiBridge.LastReason(),"INVALID")>=0)
            PrintFormat("AUTOPSY X GPT ADVISORY: result rejected or unavailable (%s). No execution permission is created.",
                        g_openAiBridge.LastReason());
        }
      return;
     }

   if(InpOpenAIRefreshSeconds<=0 ||
      (g_openAiLastSubmitAt>0 && now-g_openAiLastSubmitAt<InpOpenAIRefreshSeconds))
      return;
   int symbolCount=g_multiSymbolPortfolio.SymbolCount();
   if(symbolCount<=0) return;
   int startIndex=g_openAiNextSymbolIndex%symbolCount;
   for(int attempt=0;attempt<symbolCount;attempt++)
     {
      int index=(startIndex+attempt)%symbolCount;
      SAxPortfolioSymbolSnapshot snapshot;
      if(!g_multiSymbolPortfolio.GetSnapshotAt(index,snapshot) ||
         !snapshot.initialized || !snapshot.directionReady ||
         snapshot.bid<=0.0 || snapshot.ask<snapshot.bid ||
         snapshot.score.time<=0)
         continue;
      datetime closedBar=iTime(snapshot.symbol,PERIOD_M15,1);
      if(closedBar<=0 || AxOpenAIWasSubmitted(snapshot.symbol,closedBar))
         continue;
      // iTime uses broker-server time; the bridge validates UTC epoch milliseconds.
      datetime closedBarUtc=closedBar-(TimeCurrent()-TimeGMT());
      if(closedBarUtc<=0) continue;
      MqlRates aiClosedBars[];
      ArraySetAsSeries(aiClosedBars,false);
      if(CopyRates(snapshot.symbol,PERIOD_M15,1,12,aiClosedBars)!=12)
         continue;
      if(g_openAiBridge.Submit(snapshot.symbol,PERIOD_M15,closedBarUtc,
                               snapshot.score,aiClosedBars,snapshot.bid,snapshot.ask,
                               snapshot.spreadPoints,snapshot.signalReady,
                               snapshot.directionReady,snapshot.allowsBuy,
                               snapshot.allowsSell,snapshot.trendAllowsBuy,
                               snapshot.trendAllowsSell))
        {
         g_openAiLastSubmitAt=now;
         g_openAiNextSymbolIndex=(index+1)%symbolCount;
         AxOpenAIRecordSubmitted(snapshot.symbol,closedBar);
         if(InpVerboseLogging)
            PrintFormat("AUTOPSY X GPT ADVISORY: queued symbol=%s bar=%s request=%s; no execution authority.",
                        snapshot.symbol,TimeToString(closedBar,TIME_DATE|TIME_MINUTES),
                        g_openAiBridge.PendingRequestId());
         return;
        }
      if(InpVerboseLogging)
         PrintFormat("AUTOPSY X GPT ADVISORY: submission deferred for %s (%s).",
                     snapshot.symbol,g_openAiBridge.LastReason());
     }
  }

void OnTimer(void)
  {
   // Fast lane: poll each off-chart symbol's latest quote without running indicators.
   g_multiSymbolPortfolio.PollFastCognitionAll();
   g_multiSymbolPortfolio.FlushFastTickCaptureAll(128);

   // Keep the existing portfolio/account maintenance cadence at one second.
   // The 100 ms timer exists only to improve off-chart quote sampling.
   ulong timerNowUs=GetMicrosecondCount();
   if(g_lastPortfolioSlowTimerUs>0 &&
      timerNowUs>=g_lastPortfolioSlowTimerUs &&
      timerNowUs-g_lastPortfolioSlowTimerUs<1000000)
      return;
   g_lastPortfolioSlowTimerUs=timerNowUs;

   g_multiSymbolPortfolio.UpdateAll(false);
   AxObservePortfolioSpreadCosts();

   AxUpdateOnnxShadowPortfolio();
   if(InpExecutionMode==AX_EXEC_PAPER &&
      g_multiSymbolPaperExecution.IsPersisting())
     {
      string paperSignalSymbols[];
      int paperSignalDirections[];
      int paperTrendDirections[];
      for(int paperSymbolIndex=0;
          paperSymbolIndex<g_multiSymbolPortfolio.SymbolCount();paperSymbolIndex++)
        {
         SAxPortfolioSymbolSnapshot paperSnapshot;
         if(!g_multiSymbolPortfolio.GetSnapshotAt(paperSymbolIndex,paperSnapshot) ||
            !paperSnapshot.initialized || !paperSnapshot.directionReady)
            continue;
         int paperDirection=paperSnapshot.signalReady?
            (paperSnapshot.allowsBuy?(int)AX_DIR_BUY:
             (paperSnapshot.allowsSell?(int)AX_DIR_SELL:0)):0;
         int paperTrendDirection=paperSnapshot.trendAllowsBuy?(int)AX_DIR_BUY:
                                 (paperSnapshot.trendAllowsSell?(int)AX_DIR_SELL:0);
         int paperCount=ArraySize(paperSignalSymbols);
         if(ArrayResize(paperSignalSymbols,paperCount+1)!=paperCount+1 ||
            ArrayResize(paperSignalDirections,paperCount+1)!=paperCount+1 ||
            ArrayResize(paperTrendDirections,paperCount+1)!=paperCount+1)
            break;
         paperSignalSymbols[paperCount]=paperSnapshot.symbol;
         paperSignalDirections[paperCount]=paperDirection;
         paperTrendDirections[paperCount]=paperTrendDirection;
        }
      if(!g_multiSymbolPaperExecution.Manage(
            paperSignalSymbols,paperSignalDirections,paperTrendDirections,
            InpCommissionPerLot))
         PrintFormat("FLIPDEMON PAPER MANAGEMENT LOCK: virtual campaign management failed (%s). New paper entries remain blocked.",
                     g_multiSymbolPaperExecution.FailureReason());
     }

   AxReconcileAccountRiskOnTimer();
   // Resolve crash-window broker order binding before persisting a fill.
   if(g_multiSymbolCampaignIntentReady &&
      g_multiSymbolCampaignIntentRegistry.PreparedIntentCount()>0)
     {
      int intentBound=0,intentRejected=0,intentAmbiguous=0;
      bool intentReconciled=g_multiSymbolCampaignIntentRegistry.ReconcilePreparedOrders(
                               0,intentBound,intentRejected,intentAmbiguous);
      if(!intentReconciled)
         g_multiSymbolCampaignIntentReady=false;
      bool unresolvedIntent=g_multiSymbolCampaignIntentRegistry.HasUnresolvedIntent();
      g_campaignIntentRecoveryBlocked=(!intentReconciled || unresolvedIntent);
      if(!intentReconciled || unresolvedIntent)
         PrintFormat("FLIPDEMON CAMPAIGN INTENT LOCK: unresolved broker order attribution bound=%d rejected=%d ambiguous=%d unresolved=%d reason=%s. No new entries.",
                     intentBound,intentRejected,intentAmbiguous,
                     g_multiSymbolCampaignIntentRegistry.PreparedIntentCount(),
                     g_multiSymbolCampaignIntentRegistry.FailureReason());
      else if(intentBound>0 || intentRejected>0)
         PrintFormat("FLIPDEMON CAMPAIGN INTENT RECOVERY: reconciled bound=%d rejected=%d; entry lock cleared.",
                     intentBound,intentRejected);
     }
   // Reconcile every confirmed broker position before managing campaigns.
   AxReconcileConfirmedPortfolioFills();

   // Existing campaigns own the first decision in each portfolio cycle.
   // A failed broker snapshot, exit evaluation or durable-state check must
   // stop this cycle before any new opportunity can reach an execution adapter.
   if(!AxProcessOffChartPositionLifecycle())
     {
      Print("FLIPDEMON TIMER PORTFOLIO LIFECYCLE: existing campaign management incomplete; entry selection skipped and new orders blocked for this cycle.");
      return;
     }

   datetime portfolioNow=TimeCurrent();
   bool reportPortfolioScan=(g_multiSymbolLastScanReport==0 ||
                             portfolioNow-g_multiSymbolLastScanReport>=60);
   if(reportPortfolioScan)
     {
      g_multiSymbolLastScanReport=portfolioNow;
      if(InpVerboseLogging)
        {
         for(int symbolIndex=0;symbolIndex<g_multiSymbolPortfolio.SymbolCount();symbolIndex++)
           {
            SAxPortfolioSymbolSnapshot symbolSnapshot;
            if(!g_multiSymbolPortfolio.GetSnapshotAt(symbolIndex,symbolSnapshot))
               continue;
            string candidate="NONE";
            if(symbolSnapshot.score.action==AX_DIR_BUY) candidate="BUY";
            else if(symbolSnapshot.score.action==AX_DIR_SELL) candidate="SELL";
            string signalGate="BLOCKED";
            if(symbolSnapshot.allowsBuy) signalGate="BUY_SIGNAL_GATE_PASS";
            else if(symbolSnapshot.allowsSell) signalGate="SELL_SIGNAL_GATE_PASS";
            int symbolDigits=(int)SymbolInfoInteger(symbolSnapshot.symbol,SYMBOL_DIGITS);
            string bidText=DoubleToString(symbolSnapshot.bid,symbolDigits);
            string askText=DoubleToString(symbolSnapshot.ask,symbolDigits);
            PrintFormat("FLIPDEMON PORTFOLIO SCAN symbol=%s bid=%s ask=%s spread=%.1f signal_ready=%s direction_ready=%s candidate=%s signal_gate=%s execution=OBSERVATION_ONLY buy=%.1f sell=%.1f confidence=%.1f fast_ready=%s velocity=%.2f acceleration=%.2f tick_rate=%.2f fast_events=%d reason=%s",
                        symbolSnapshot.symbol,bidText,askText,
                        symbolSnapshot.spreadPoints,
                        symbolSnapshot.signalReady?"YES":"NO",
                        symbolSnapshot.directionReady?"YES":"NO",
                        candidate,signalGate,
                        symbolSnapshot.score.buyScore,symbolSnapshot.score.sellScore,
                        symbolSnapshot.score.confidence,
                        symbolSnapshot.fastCognition.available?"YES":"NO",
                        symbolSnapshot.fastCognition.velocityPointsPerSecond,
                        symbolSnapshot.fastCognition.accelerationPointsPerSecond2,
                        symbolSnapshot.fastCognition.tickRatePerSecond,
                        symbolSnapshot.fastCognition.eventFlags,
                        symbolSnapshot.failureReason);
           }
        }
     }

   if(reportPortfolioScan)
      AxObservePortfolioCorrelation();

   // Rank all eligible symbols once per timer event. Rejected risk or broker
   // preflight candidates are skipped so they cannot starve the next valid market.
   // At most one fully approved candidate reaches the broker controller per cycle.
   SAxAIOpportunity portfolioOpportunities[];
   int portfolioOpportunityCount=
      g_multiSymbolPortfolio.GetRankedOpportunities(portfolioOpportunities,120);
   bool portfolioPlanApproved=false;
   if(portfolioOpportunityCount>0)
     {
      for(int candidateIndex=0;candidateIndex<portfolioOpportunityCount;candidateIndex++)
        {
         SAxAIOpportunity selectedOpportunity=portfolioOpportunities[candidateIndex];
         if(reportPortfolioScan && InpVerboseLogging)
            PrintFormat("FLIPDEMON AI OPPORTUNITY RANKED rank=%d/%d symbol=%s direction=%s intelligence=%.1f confidence=%.1f directional=%.1f signal_time=%s",
                        candidateIndex+1,portfolioOpportunityCount,
                        selectedOpportunity.symbol,
                        selectedOpportunity.direction==AX_DIR_BUY?"BUY":"SELL",
                        selectedOpportunity.intelligenceScore,
                        selectedOpportunity.confidence,
                        selectedOpportunity.directionalScore,
                        TimeToString(selectedOpportunity.signalTime,TIME_DATE|TIME_SECONDS));

         double candidateEntry=0.0,candidateStop=0.0,candidateTarget=0.0;
         double candidateSpread=0.0;
         if(!g_multiSymbolPortfolio.BuildEntryPlan(
               selectedOpportunity.symbol,selectedOpportunity.direction,g_exit,
               candidateEntry,candidateStop,candidateTarget,candidateSpread))
           {
            if(reportPortfolioScan && InpVerboseLogging)
               PrintFormat("FLIPDEMON SYMBOL ENTRY PLAN BLOCKED symbol=%s direction=%s reason=SYMBOL_OWNED_QUOTE_ATR_OR_STOP_VALIDATION_FAILED",
                           selectedOpportunity.symbol,
                           selectedOpportunity.direction==AX_DIR_BUY?"BUY":"SELL");
            continue;
           }

         if(reportPortfolioScan && InpVerboseLogging)
            PrintFormat("FLIPDEMON SYMBOL ENTRY PLAN READY symbol=%s direction=%s entry=%.10f sl=%.10f tp=%.10f spread=%.1f action=PLAN_ONLY",
                        selectedOpportunity.symbol,
                        selectedOpportunity.direction==AX_DIR_BUY?"BUY":"SELL",
                        candidateEntry,candidateStop,candidateTarget,candidateSpread);

         string symbolRiskGateReason="";
         if(!g_multiSymbolRiskRegistry.PreTradeAllowed(
               selectedOpportunity.symbol,candidateSpread,symbolRiskGateReason))
           {
            if(reportPortfolioScan && InpVerboseLogging)
               PrintFormat("FLIPDEMON SYMBOL RISK GATE BLOCKED symbol=%s reason=%s",
                           selectedOpportunity.symbol,symbolRiskGateReason);
            continue;
           }

         double grossCapacity=0.0,remainingCapacity=0.0,reservedCapacity=0.0;
         string capacityReason="";
         bool requireReservations=(InpExecutionMode==AX_EXEC_LIVE);
         int capacityAge=(int)MathMax(1,InpExecutionStressMaxSampleAgeSeconds);
         if(!g_adaptiveSurvivalCapacity.CalculateKnownRemainingRiskMoney(
               g_risk,g_afe,g_accountRisk,g_distributedRiskCoordinator,
               requireReservations,capacityAge,grossCapacity,
               remainingCapacity,reservedCapacity,capacityReason,
                (InpExecutionMode==AX_EXEC_LIVE),InpPortfolioCorrelationTimeframe,InpPortfolioCorrelationLookback,InpPortfolioCorrelationMinimumSamples))
           {
            if(reportPortfolioScan && InpVerboseLogging)
               PrintFormat("FLIPDEMON SYMBOL LOT PLAN BLOCKED symbol=%s reason=%s",
                           selectedOpportunity.symbol,capacityReason);
            continue;
           }

         double paperOpenRiskMoney=0.0;
         if(InpExecutionMode==AX_EXEC_PAPER &&
            (!g_multiSymbolPaperExecution.CalculateOpenStopRiskMoney(paperOpenRiskMoney,InpCommissionPerLot) ||
             paperOpenRiskMoney>remainingCapacity+0.01))
           {
            if(reportPortfolioScan && InpVerboseLogging)
               PrintFormat("FLIPDEMON PAPER CAPACITY BLOCKED symbol=%s reason=OPEN_VIRTUAL_STOP_RISK_UNAVAILABLE_OR_EXCEEDS_CAPACITY",
                           selectedOpportunity.symbol);
            continue;
           }
         if(InpExecutionMode==AX_EXEC_PAPER)
            remainingCapacity=MathMax(0.0,remainingCapacity-paperOpenRiskMoney);

         double opportunityAllocation=0.0;
         string opportunityAllocationReason="";
         if(!AxCalculateOpportunityAllocation(selectedOpportunity.score,
               opportunityAllocation,opportunityAllocationReason))
           {
            if(reportPortfolioScan && InpVerboseLogging)
               PrintFormat("FLIPDEMON SYMBOL OPPORTUNITY ALLOCATION BLOCKED symbol=%s reason=%s",
                           selectedOpportunity.symbol,opportunityAllocationReason);
            continue;
           }
         double opportunityBudget=remainingCapacity*opportunityAllocation;
         SAxRiskSizingDecision symbolSizing;
         double candidateLots=0.0;
         if(!MathIsValidNumber(opportunityBudget) || opportunityBudget<=0.0 ||
            !g_multiSymbolPortfolio.CalculateLotSizeFromMoney(
               g_multiSymbolRiskRegistry,selectedOpportunity.symbol,
               candidateEntry,candidateStop,selectedOpportunity.direction,
               opportunityBudget,symbolSizing,candidateLots))
           {
            if(reportPortfolioScan && InpVerboseLogging)
               PrintFormat("FLIPDEMON SYMBOL LOT PLAN BLOCKED symbol=%s reason=%s",
                           selectedOpportunity.symbol,symbolSizing.rejectionReason);
            continue;
           }

         // Measure the candidate against broker-confirmed directional exposure.
         // Positive alignment adds to existing correlated direction; negative
         // alignment offsets it. Unknown history is reported, never fabricated.
         double directionalCorrelationAlignment=0.0;
         double correlatedExistingStopRisk=0.0;
         string directionalCorrelationReason="";
         bool directionalCorrelationKnown=
            g_accountRisk.EvaluateCandidateDirectionalCorrelation(
               selectedOpportunity.symbol,selectedOpportunity.direction,
               InpPortfolioCorrelationTimeframe,InpPortfolioCorrelationLookback,
               InpPortfolioCorrelationMinimumSamples,
               directionalCorrelationAlignment,correlatedExistingStopRisk,
               directionalCorrelationReason);
         if(reportPortfolioScan && InpVerboseLogging)
           {
            if(directionalCorrelationKnown)
               PrintFormat("FLIPDEMON CANDIDATE DIRECTIONAL CORRELATION symbol=%s direction=%s alignment=%.5f existing_stop_risk=%.2f status=%s policy=OBSERVATION_ONLY",
                           selectedOpportunity.symbol,
                           selectedOpportunity.direction==AX_DIR_BUY?"BUY":"SELL",
                           directionalCorrelationAlignment,
                           correlatedExistingStopRisk,directionalCorrelationReason);
            else
               PrintFormat("FLIPDEMON CANDIDATE DIRECTIONAL CORRELATION UNKNOWN symbol=%s direction=%s reason=%s policy=OBSERVATION_ONLY",
                           selectedOpportunity.symbol,
                           selectedOpportunity.direction==AX_DIR_BUY?"BUY":"SELL",
                           directionalCorrelationReason);
           }

         // Per-symbol sizing is not sufficient by itself. Re-run the
         // account-wide monetary gate for this exact symbol, direction,
         // volume and stop before calling the plan risk-approved.
         int candidateDeviationPoints=(int)MathMax(
            InpDeviationPoints,
            MathRound(candidateSpread*InpDeviationSpreadMultiplier));
         SAxAccountRiskDecision portfolioAccountDecision;
         string portfolioAccountReason="";
         if(!g_accountRisk.EvaluateMonetaryWithReservations(
               selectedOpportunity.symbol,selectedOpportunity.direction,
               candidateLots,candidateStop,candidateDeviationPoints,
               grossCapacity,reservedCapacity,portfolioAccountDecision,
               portfolioAccountReason))
           {
            if(reportPortfolioScan && InpVerboseLogging)
               PrintFormat("FLIPDEMON PORTFOLIO ACCOUNT RISK BLOCKED symbol=%s lots=%.8f reason=%s",
                           selectedOpportunity.symbol,candidateLots,
                           portfolioAccountReason);
            continue;
           }

         // A monetary approval is not a broker-ready order. Validate this
         // symbol's live quote, permissions, volume grid, stop geometry and margin.
         string brokerPreflightReason="PAPER_QUOTE_AND_PROTECTIVE_LEVELS_VALIDATED";
         if(InpExecutionMode!=AX_EXEC_PAPER &&
            !g_multiSymbolBrokerPreflight.ValidateMarketEntry(
               selectedOpportunity.symbol,selectedOpportunity.direction,
               candidateLots,candidateStop,candidateTarget,
               candidateDeviationPoints,5,brokerPreflightReason))
           {
            if(reportPortfolioScan && InpVerboseLogging)
               PrintFormat("FLIPDEMON PORTFOLIO BROKER PREFLIGHT BLOCKED symbol=%s lots=%.8f reason=%s action=PLAN_ONLY",
                           selectedOpportunity.symbol,candidateLots,
                           brokerPreflightReason);
            continue;
           }

         if(reportPortfolioScan && InpVerboseLogging)
            PrintFormat("FLIPDEMON ADAPTIVE LOT PLAN READY symbol=%s lots=%.8f risk_money=%.2f risk_pct=%.4f account_risk=%s broker=%s action=%s",
                        selectedOpportunity.symbol,candidateLots,
                        symbolSizing.projectedRiskMoney,
                        symbolSizing.projectedRiskPercent,
                        portfolioAccountReason,brokerPreflightReason,
                        InpExecutionMode==AX_EXEC_ANALYSIS_ONLY?
                        "ANALYSIS_ONLY":"PORTFOLIO_CONTROLLER");

         string portfolioTargetReason="";
         if(g_accountFlip.SelectTarget(selectedOpportunity.score,portfolioTargetReason))
            PrintFormat("ACCOUNT FLIP TARGET INTELLIGENCE | symbol=%s baseline=%.2f selected_target=%.2f quality=%.1f horizon=%d-%d days reason=%s",
                        selectedOpportunity.symbol,g_accountFlip.StartingEquity(),
                        g_accountFlip.TargetEquity(),g_accountFlip.TargetSelectionQuality(),
                        g_accountFlip.TargetWindowMinDays(),g_accountFlip.TargetWindowMaxDays(),
                        portfolioTargetReason);
         else if(InpVerboseLogging && portfolioTargetReason!="")
            PrintFormat("ACCOUNT FLIP TARGET INTELLIGENCE | symbol=%s target unchanged %.2f reason=%s",
                        selectedOpportunity.symbol,g_accountFlip.TargetEquity(),portfolioTargetReason);

         portfolioPlanApproved=true;
         if(InpExecutionMode==AX_EXEC_PAPER &&
            g_multiSymbolPortfolio.SymbolCount()>1)
           {
            bool paperExecutionCompleted=
               AxExecutePortfolioPaperOpportunity(selectedOpportunity,candidateEntry,
                  candidateStop,candidateTarget,candidateLots,remainingCapacity);
            if(paperExecutionCompleted)
               break;
            // A failed append or in-memory journal update invalidates the
            // virtual-fill ledger. Do not attempt another campaign until it
            // has recovered. Ordinary symbol/quote/capacity rejection is safe
            // to skip because no virtual exposure was committed.
            if(!g_multiSymbolPaperExecution.IsPersisting())
               break;
            continue;
           }
         if(InpExecutionMode==AX_EXEC_LIVE &&
            g_multiSymbolPortfolio.SymbolCount()>1)
           {
            bool liveExecutionCompleted=
               AxExecutePortfolioOpportunity(selectedOpportunity);
            if(liveExecutionCompleted)
               break;
            // A definitive no-send/rejection can safely yield to the next
            // candidate. An uncertain broker outcome, unresolved intent,
            // failed fill persistence or risk reconciliation must stop the
            // cycle because another order could duplicate or exceed exposure.
            if(g_campaignIntentRecoveryBlocked ||
               g_multiSymbolCampaignIntentRegistry.HasUnresolvedIntent() ||
               g_distributedRecoveryPending || g_accountRiskIntegrityLock ||
               g_accountRiskReconciliationPending ||
               g_portfolioFillReconciliationBlocked || !g_recoveryReady)
               break;
            continue;
           }
         // ANALYSIS_ONLY reports the highest-ranked approved plan without
         // submitting an order.
         break;
        }
      if(!portfolioPlanApproved && reportPortfolioScan && InpVerboseLogging)
         Print("FLIPDEMON AI OPPORTUNITY SELECTOR: every ranked candidate failed its symbol, risk or broker preflight.");
     }
   else if(reportPortfolioScan && InpVerboseLogging)
      Print("FLIPDEMON AI OPPORTUNITY SELECTOR: no fresh, fully authorized symbol opportunity.");
   AxObserveGapHour();
   if(InpMacroBridgeUrl!="" && InpMacroBridgeKey!="" &&
      InpMacroRefreshSeconds>0 && g_multiSymbolMacroHolding.IsConfigured())
     {
      g_multiSymbolMacroHolding.RefreshDue(TimeCurrent(),InpMacroRefreshSeconds);
      if(g_haveOpenPosition && g_posState.active)
         AxUpdateMacroHoldingAssessment(_Symbol,g_posState.dir);
      for(int macroPositionIndex=0;
          macroPositionIndex<g_hedgingPositionManager.Count();macroPositionIndex++)
        {
         SAxManagedPosition macroPosition;
         if(!g_hedgingPositionManager.GetAt(macroPositionIndex,macroPosition))
            continue;
         if(macroPosition.symbol==_Symbol && g_haveOpenPosition)
            continue;
         AxUpdateMacroHoldingAssessment(macroPosition.symbol,macroPosition.direction);
        }
     }
   // Checkpoint only the legacy single-position snapshot outside the tick path.
   // Hedging legs persist through their identifier-keyed state, exit and close ledgers;
   // this timer must never checkpoint a multi-position campaign through g_posState.
   if(g_haveOpenPosition && g_posState.active && g_positionIdentifier>0 &&
      g_positionStateRegistryReady && PositionSelectByTicket(g_posState.ticket) &&
      (ulong)PositionGetInteger(POSITION_IDENTIFIER)==g_positionIdentifier)
     {
      if(!g_positionStateRegistry.Upsert(g_positionIdentifier,g_posState.ticket,_Symbol,
                                         InpMagicNumber,g_posState) ||
         !g_positionStateRegistry.IsPersisting())
        {
         g_recoveryReady=false;
         g_hedgingLifecycleLock=true;
         PrintFormat("FLIPDEMON POSITION STATE ERROR: timer checkpoint failed for identifier=%I64u; new entries blocked.",
                     g_positionIdentifier);
        }
     }
   // Flush bounded snapshot batches outside the tick handler to keep file I/O off the hot path.
   if(InpEnableMarketSnapshots) g_marketSnapshotRecorder.Flush(1024);

   // This recovery clock is independent of dashboard visibility. It never sends
   // orders; it only reconciles broker truth and resolves the persisted reservation.
   if(InpExecutionMode==AX_EXEC_LIVE && g_distributedRecoveryPending)
     {
      SAxAccountRiskSnapshot recoverySnapshot;
      string recoveryError="";
      if(!g_accountRisk.Scan(recoverySnapshot) || !recoverySnapshot.exposureKnown ||
         !AxStampAdaptiveSurvivalBudget(recoverySnapshot,recoveryError))
        {
         g_accountRiskIntegrityLock=true;
         if(InpVerboseLogging)
            PrintFormat("FLIPDEMON DISTRIBUTED RISK: recovery retry deferred; broker exposure is unknown (%s).",
                        recoverySnapshot.failureReason);
        }
      else
        {
         bool recoveredPending=false;
         if(g_distributedNoSendPending)
           {
            // The uncertainty marker failed before OrderSend. Resolve this known
            // no-send reservation as rejected, never as a possible broker fill.
            recoveredPending=g_distributedRiskCoordinator.ResolveNoSend(
                               recoverySnapshot,recoveryError);
            if(recoveredPending)
               g_distributedNoSendPending=false;
           }
         else if(g_distributedRiskCoordinator.PendingExecutionUncertain() &&
                 g_distributedRiskCoordinator.PendingIntentId()!="")
           {
            bool exactIntentWithinCap=false;
            recoveredPending=AxResolveDistributedPendingIntent(
                               recoverySnapshot,exactIntentWithinCap,recoveryError);
            if(recoveredPending)
               g_distributedRejectedCallbackPending=false;
           }
         else if(g_distributedRejectedCallbackPending)
           {
            // Legacy reservations without a persisted intent ID use the
            // definitive callback fallback and baseline exposure guard.
            recoveredPending=g_distributedRiskCoordinator.ResolveDefinitiveRejection(
                               recoverySnapshot,recoveryError);
            if(recoveredPending)
               g_distributedRejectedCallbackPending=false;
           }
         else
            recoveredPending=g_distributedRiskCoordinator.RecoverPending(
                               recoverySnapshot,recoveryError);

         if(!recoveredPending)
           {
            g_accountRiskIntegrityLock=true;
            if(InpVerboseLogging)
               PrintFormat("FLIPDEMON DISTRIBUTED RISK: recovery remains locked; next timer retry will reconcile again (%s).",
                           recoveryError);
           }
         else
           {
            bool recoveryWithinCap=false;
         if(!g_distributedRiskCoordinator.Reconcile(recoverySnapshot,recoveryWithinCap,recoveryError))
           {
            g_accountRiskIntegrityLock=true;
            if(InpVerboseLogging)
               PrintFormat("FLIPDEMON DISTRIBUTED RISK: reservation resolved but fresh central reconciliation failed; entries remain locked (%s).",
                           recoveryError);
           }
         else
           {
            g_distributedRecoveryPending=false;
            double recoveryCapacityMoney=0.0;
            string recoveryCapacityReason="";
            bool recoveryCapacityOk=AxAdaptiveSurvivalBudgetWithinCapacity(
               recoveryCapacityMoney,recoveryCapacityReason);
            if(!recoveryWithinCap || !recoveryCapacityOk)
              {
               g_accountRiskIntegrityLock=true;
               PrintFormat("FLIPDEMON DISTRIBUTED RISK: reservation recovery completed, but adaptive monetary exposure validation failed (%s). New entries stay locked.",
                           recoveryCapacityReason);
              }
            else
               PrintFormat("FLIPDEMON DISTRIBUTED RISK: terminal reservation recovered and broker exposure reconciled; capacity=%.2f.",
                           recoveryCapacityMoney);
           }
          }
        }
     }

   if(g_iq200TelemetryReady)
     {
      double markoutValues[];
      bool markoutValid[];
      g_iq200Telemetry.ProcessDueMarkouts(markoutValues,markoutValid);
      for(int markoutIndex=0;markoutIndex<ArraySize(markoutValues);markoutIndex++)
         if(markoutIndex<ArraySize(markoutValid) && markoutValid[markoutIndex])
            g_executionFeedback.RecordMarkout(markoutValues[markoutIndex]);
      g_iq200Telemetry.Flush(1024);
     }

   // Deliver only flushed, durable IQ200 rows. The publisher advances its
   // persistent cursor after the authenticated bridge confirms the batch.
   if(g_dashboardTelemetryReady && g_iq200TelemetryReady &&
      !g_dashboardTelemetry.PublishEvents(g_iq200Telemetry) && InpVerboseLogging)
      PrintFormat("AUTOPSY X TRADE EVENT TELEMETRY: delivery deferred (%s); journal rows remain available for replay.",
                  g_dashboardTelemetry.LastError());

   // Telemetry uses synchronous WebRequest. Run only after broker campaign
   // reconciliation, exits and entry decisions have completed for this cycle.
   if(g_dashboardTelemetryReady &&
      !g_dashboardTelemetry.Publish(g_multiSymbolPortfolio,g_positionStateRegistry) && InpVerboseLogging)
      PrintFormat("AUTOPSY X DASHBOARD TELEMETRY: publish failed (%s); next timer cycle will retry.",
                  g_dashboardTelemetry.LastError());

   // OpenAI polling/submission is deliberately after campaign reconciliation,
   // exits, entries and durable telemetry. Never call the model from the hot path.
   AxProcessOpenAIAdvisory();

   if(!InpShowDashboard) return;

   // DOM refresh is heavier than a tick read and doesn't need tick-rate freshness to stay useful -
   // the dashboard/timer's 1s cadence (the only periodic clock this EA runs) is the natural home for it
   if(InpUseHeatmap)
      g_heatmap.Update(g_md.CurrentBid(),g_md.CurrentAsk(),InpHeatmapRangePoints,g_md.Point());

   double floatingPnl = 0;
   double curPrice = g_md.CurrentMid();
   int holdSeconds = 0;
   if(g_haveOpenPosition && PositionSelect(_Symbol))
     {
      floatingPnl = PositionGetDouble(POSITION_PROFIT);
      curPrice    = PositionGetDouble(POSITION_PRICE_CURRENT);
      holdSeconds = (int)(TimeCurrent()-g_posState.entryTime);
     }

   SAxStatsSnapshot snap = g_stats.Compute(g_autopsy,g_risk.DayStartEquity()>0?g_risk.DayStartEquity():AccountInfoDouble(ACCOUNT_EQUITY));
   ENUM_AX_GATE gate = g_stats.EvaluateGate(snap,InpMinTradesForGateSignal,InpMinTradesForValidation,InpMaxAcceptableDrawdownPct);

   ENUM_AX_ENGINE_STATE displayState = g_engineState;
   if(g_risk.IsKilled()) displayState = AX_ENGINE_KILLED;
   else if(g_risk.DailyLockout()) displayState = AX_ENGINE_PAUSED;
   else if(g_chop.IsInCooldown()) displayState = AX_ENGINE_COOLDOWN;

   SAxDashboardExtras extras;
   extras.htfRegime             = g_regimeHtf.Regime();
   extras.htfSlope              = g_regimeHtf.Slope();
   extras.accuracy5s            = g_accuracy.Accuracy(2); // AxAccHorizonsSec index 2 == 5 seconds
   extras.accuracy30s           = g_accuracy.Accuracy(4); // index 4 == 30 seconds
   extras.flipAccuracy          = g_accuracy.FlipAccuracy();
   extras.grossProfitFactor     = snap.grossProfitFactor;
   extras.adaptiveMultiplier    = g_adaptiveConfMultiplier;
   extras.htfConfluenceEnabled  = InpRequireHtfConfluence;
   extras.isLiveAccount         = g_isLiveAccount;
   extras.avgSlippagePts        = (g_fillCount>0)? g_sumSlippagePts/g_fillCount : 0.0;
   extras.avgLatencyMs          = (g_fillCount>0)? g_sumLatencyMs/g_fillCount : 0.0;
   extras.poorFillsToday        = g_poorFillsToday;
   extras.consecutivePoorFills  = g_consecutivePoorFills;
   extras.sniperEnabled         = InpUseSniperEntry;
   extras.sniperArmed           = g_sniper.IsArmed();
   extras.sniperPullbackSeen    = g_sniper.PullbackSeen();
   extras.sniperSecondsWaiting  = g_sniper.SecondsWaiting();

   extras.orderFlowEnabled      = InpUseOrderFlow;
   extras.sessionCvd            = g_orderFlow.SessionCvd();
   extras.orderFlowImbalance    = g_orderFlow.ImbalanceRatio();
   extras.orderFlowPersistence  = g_orderFlow.FlowPersistence();
   extras.orderFlowAbsorptionStrength = g_orderFlow.AbsorptionStrength();
   extras.orderFlowDirectionalCoverage = g_orderFlow.DirectionalCoveragePct();
   extras.orderFlowEvidenceLabel = g_orderFlow.VolumeEvidenceLabel();
   extras.parentOrderPersistenceProxy = g_orderFlow.ParentOrderPersistenceProxy();
   extras.bullAbsorption        = g_orderFlow.BullishAbsorption();
   extras.bearAbsorption        = g_orderFlow.BearishAbsorption();
   extras.volProfileValid       = g_volProfile.IsValid();
   extras.volProfilePosition    = g_volProfile.Position(g_md.CurrentMid());
   extras.footprintStackedDir   = g_footprint.LastBarStackedDir();
   extras.pulseValue            = g_pulse.Value();
   extras.pulseDirection        = g_pulse.Direction();
   extras.pulseLabel            = g_pulse.Label();
   extras.heatmapEnabled        = InpUseHeatmap;
   extras.heatmapAvailable      = g_heatmap.IsAvailable();
   extras.heatmapBuyPressure    = g_heatmap.BuyWallPressure();
   extras.heatmapSellPressure   = g_heatmap.SellWallPressure();

   extras.afeEnabled             = InpUseAdaptiveFlipEngine;
   extras.afeState                = g_afe.State();
   extras.afeDrawdownFromPeakPct  = g_afe.DrawdownFromPeakPct();
   extras.afeRiskOfRuinPct        = g_afe.RiskOfRuinPct();
   extras.afeExpectedValueR       = g_afe.ExpectedValueR();
   extras.afeCostR                 = g_afe.CostR();
   extras.afeWinProbability       = g_afe.WinProbability();
   extras.afeAccountHealth        = g_afe.AccountHealth();
   extras.afeRiskMultiplier       = g_afe.LastRiskMultiplier();

   extras.impactCostEnabled       = InpUseImpactCostSizing;
   extras.impactCostPct           = g_posState.impactCostPct;

   extras.vwapTrend               = g_vwapTrend;
   extras.vwapValue               = g_vwapValue;
   extras.vwapAlignmentBonusEnabled = InpUseVWAPAlignmentBonus;
   //--- reflects THIS position's own armed state, not just the global toggle - the exact flag        ---
   //--- CExitEngine gates its VWAP exit branch on (code-review finding: the dashboard previously      ---
   //--- showed [EXIT ARMED] off the toggle alone, even when this position's own vwapAlignedAtEntry      ---
   //--- was false and the exit could never fire for it) ---
   extras.vwapAlignmentBonusForPosition = g_posState.active && g_posState.vwapAlignedAtEntry;

   extras.executionMode           = g_emergency.ExecutionMode();
   extras.enableTrading           = g_emergency.EnableTrading();
   extras.enableLong              = g_emergency.EnableLong();
   extras.enableShort             = g_emergency.EnableShort();
   extras.emergencyStopActive     = g_emergency.IsEmergencyStopActive();
   extras.emergencyStopReason     = g_emergency.EmergencyStopReason();

   extras.weeklyPnl               = g_risk.WeeklyPnL();
   extras.weeklyPnlPercent        = g_risk.WeeklyPnLPercent();
   extras.weeklyLockout           = g_risk.WeeklyLockout();
   extras.marginUsagePercent      = g_risk.MarginUsagePercent();

   // Closed-bar structure, volume-weighted MACD and news state feed the shared composite
   // entry gate. Thesis eligibility and setup lifecycle are active in AxAttemptEntry;
   // position registries, restart recovery and multi-position managers are active in their
   // management/reconciliation paths. This flag reports source integration, not MT5 runtime proof.
   extras.extendedEnginesIntegrated = true;

   g_dash.Render(InpMode,g_regime.Regime(),g_lastScore,g_mom.VelocityLabel(),
                 (g_mom.PersistentBull()?"BULLISH":g_mom.PersistentBear()?"BEARISH":"NEUTRAL"),
                 g_md.CurrentSpreadPts(),g_posState.dir,g_posState.entryPrice,curPrice,floatingPnl,
                 holdSeconds,g_risk.FlipsToday(),g_autopsy.Count(),snap,g_risk.DailyPnL(),
                 snap.maxDrawdownPercent,g_lastApprovedRiskPercent,displayState,gate,extras);
  }

//====================================================================
// CHART EVENTS: KILL ENGINE button
//====================================================================
// Broker-confirmed transaction observer. Campaign journaling below remains filtered to
// this EA's symbol+magic, while account-wide risk reconciliation observes every transaction.
void OnTradeTransaction(const MqlTradeTransaction &trans,const MqlTradeRequest &request,
                        const MqlTradeResult &result)
  {
   // Every account transaction can change aggregate exposure, including manual trades,
   // other EAs, partial fills, pending-order updates/cancellations and netting reversals.
   // Do not trust request volume or callback ordering: dirty the snapshot and reconcile
   // against broker positions plus remaining pending volume on the next valid tick.
   g_accountRiskReconciliationPending=true;

   string symbol=trans.symbol;
   ulong magic=0;
   bool relevant=false;
   bool portfolioExecutionRequest=false;
   bool portfolioIntentHistoryOrder=false;

   if(trans.type==TRADE_TRANSACTION_REQUEST)
     {
      symbol=request.symbol;
      magic=request.magic;
      relevant=(symbol==_Symbol && magic==InpMagicNumber);

      // The adapter persists request_id immediately after OrderSendAsync returns.
      // If this callback wins that race, fail closed. Broker comment/order/deal history
      // reconciliation can still recover the request, but no campaign handover is allowed.
      if(result.request_id>0 && request.action==TRADE_ACTION_DEAL &&
         magic==InpMagicNumber && g_multiSymbolCampaignIntentRegistry.IsReady())
        {
         SAxCampaignIntent requestIntent;
         if(!g_multiSymbolCampaignIntentRegistry.FindByRequestId(result.request_id,
                                                                  requestIntent))
           {
            if(g_multiSymbolPortfolio.ContainsSymbol(request.symbol))
              {
               g_campaignIntentRecoveryBlocked=true;
               g_recoveryReady=false;
               g_accountRiskIntegrityLock=true;
               PrintFormat("FLIPDEMON ASYNC REQUEST ID NOT YET DURABLE: request_id=%u symbol=%s. Callback race quarantined; history reconciliation required.",
                           result.request_id,request.symbol);
              }
           }
         else
           {
            // MT5 may deliver the same request transaction more than once.
            // A previously journaled definitive rejection is terminal; an exact
            // duplicate callback must remain idempotent rather than being treated
            // as a missing PREPARED intent and unnecessarily quarantining the EA.
            if(requestIntent.status=="REJECTED" &&
               requestIntent.requestRetcode==result.retcode &&
               requestIntent.requestOrderTicket==result.order)
              {
               PrintFormat("FLIPDEMON DUPLICATE ASYNC REJECTION CALLBACK IGNORED: request_id=%u intent=%s retcode=%u.",
                           result.request_id,requestIntent.intentId,result.retcode);
              }
            else
              {
            bool requestSideMatches=
               (requestIntent.direction=="BUY" && request.type==ORDER_TYPE_BUY) ||
               (requestIntent.direction=="SELL" && request.type==ORDER_TYPE_SELL);
            double requestStep=SymbolInfoDouble(request.symbol,SYMBOL_VOLUME_STEP);
            if(requestStep<=0.0) requestStep=0.00000001;
            bool requestMetadataMatches=(requestIntent.symbol==request.symbol &&
               requestIntent.status=="PREPARED" && requestIntent.orderTicket==0 &&
               requestIntent.requestId==result.request_id && requestSideMatches &&
               MathAbs(request.volume-requestIntent.requestedVolume)<=
                  MathMax(requestStep*0.51,0.00000001));
            if(!requestMetadataMatches)
              {
               g_campaignIntentRecoveryBlocked=true;
               g_recoveryReady=false;
               g_accountRiskIntegrityLock=true;
               PrintFormat("FLIPDEMON ASYNC REQUEST CORRELATION ERROR: request_id=%u does not match its durable campaign intent. New entries locked.",
                           result.request_id);
              }
            else if(!g_multiSymbolCampaignIntentRegistry.AttachRequestResponse(
                       request.symbol,requestIntent.intentId,result.retcode,result.order))
              {
               g_campaignIntentRecoveryBlocked=true;
               g_recoveryReady=false;
               g_accountRiskIntegrityLock=true;
               PrintFormat("FLIPDEMON ASYNC REQUEST RESPONSE PERSISTENCE FAILED: request_id=%u intent=%s. New entries locked.",
                           result.request_id,requestIntent.intentId);
              }
            else
              {
               bool requestAccepted=(result.retcode==TRADE_RETCODE_DONE ||
                                     result.retcode==TRADE_RETCODE_DONE_PARTIAL ||
                                     result.retcode==TRADE_RETCODE_PLACED);
               bool requestAmbiguous=(result.retcode==TRADE_RETCODE_TIMEOUT ||
                                      result.retcode==TRADE_RETCODE_CONNECTION ||
                                      result.retcode==0);
               if(!requestAccepted && !requestAmbiguous)
                 {
                  if(!g_multiSymbolCampaignIntentRegistry.RejectIntent(
                        request.symbol,requestIntent.intentId))
                    {
                     g_campaignIntentRecoveryBlocked=true;
                     g_recoveryReady=false;
                     g_accountRiskIntegrityLock=true;
                     PrintFormat("FLIPDEMON ASYNC DEFINITIVE REJECTION COULD NOT BE JOURNALED: request_id=%u intent=%s. New entries locked.",
                                 result.request_id,requestIntent.intentId);
                    }
                  else
                     PrintFormat("FLIPDEMON ASYNC REQUEST DEFINITIVELY REJECTED: request_id=%u intent=%s retcode=%u; no fill expected.",
                                 result.request_id,requestIntent.intentId,result.retcode);
                 }
               else
                  PrintFormat("FLIPDEMON ASYNC REQUEST CORRELATED AND PERSISTED: request_id=%u intent=%s symbol=%s retcode=%u order=%I64u. Fill and protection verification remain pending.",
                              result.request_id,requestIntent.intentId,request.symbol,
                              result.retcode,result.order);
              }
              }
           }
        }
      // Attribute definitive off-chart execution failures to the risk engine
      // that owns the requested symbol. Accepted or ambiguous responses are
      // left for exact broker order/deal reconciliation, never counted as failure.
      portfolioExecutionRequest=(magic==InpMagicNumber &&
                                  g_multiSymbolPortfolio.SymbolCount()>1 &&
                                  g_multiSymbolRiskRegistry.Contains(symbol) &&
                                  request.action==TRADE_ACTION_DEAL);
      if(portfolioExecutionRequest)
        {
         bool requestAccepted=(result.retcode==TRADE_RETCODE_DONE ||
                               result.retcode==TRADE_RETCODE_DONE_PARTIAL ||
                               result.retcode==TRADE_RETCODE_PLACED);
         bool requestAmbiguous=(result.retcode==TRADE_RETCODE_TIMEOUT ||
                                result.retcode==TRADE_RETCODE_CONNECTION ||
                                result.retcode==0);
         if(!requestAccepted && !requestAmbiguous)
            g_multiSymbolRiskRegistry.RegisterExecutionFailure(symbol);
        }
      bool ownedExecutionRequest=(magic==InpMagicNumber &&
                                   (symbol==_Symbol || g_multiSymbolPortfolio.ContainsSymbol(symbol)));
      if(ownedExecutionRequest)
        {
         bool newlyQuarantined=g_executionAnomalyMonitor.ObserveRequest(
                                  result.retcode,result.order,TimeTradeServer());
         if(newlyQuarantined)
            PrintFormat("FLIPDEMON HFT EXECUTION CIRCUIT BREAKER: repeated broker transport/lock failures detected. New entries and pyramid adds are paused for %d seconds; existing campaign exits remain active. symbol=%s retcode=%u order=%I64u.",
                        InpExecutionAnomalyWindowSeconds,symbol,result.retcode,result.order);
        }
     }
   else if(trans.type==TRADE_TRANSACTION_DEAL_ADD && trans.deal>0 && HistoryDealSelect(trans.deal))
     {
      if(!g_accountFlipCapitalLedger.ObserveBrokerDeal(trans.deal))
        {
         g_accountRiskIntegrityLock=true;
         PrintFormat("FLIPDEMON CAPITAL LEDGER ERROR: deal=%I64u could not be recorded; capital-growth evidence quarantined.",trans.deal);
        }
      // V1 records the broker event first for rollback compatibility. V2 then
      // appends under the same mutex and supplies the complete growth accounting.
       if(g_accountFlipCapitalLedgerV2ShadowReady &&
          g_accountFlipCapitalLedger.IsReady())
         {
          if(g_accountFlipCapitalLedgerV2.AcquireMigrationLock())
            {
             bool v2JournalRefreshed=
                g_accountFlipCapitalLedgerV2.RefreshActiveJournalUnderLock();
             bool v2DealRecorded=(v2JournalRefreshed &&
                g_accountFlipCapitalLedgerV2.ObserveBrokerDeal(trans.deal));
             g_accountFlipCapitalLedgerV2.ReleaseMigrationLock();
             double v2RealizedNet=0.0;
             if(!v2DealRecorded ||
                !g_accountFlipCapitalLedgerV2.ActiveAccountedRealizedNet(v2RealizedNet) ||
                !g_accountFlip.RefreshCapitalLedger(
                   v2RealizedNet,g_accountFlipCapitalLedgerV2.ActiveExternalFlows()))
               {
                g_accountRiskIntegrityLock=true;
                g_accountFlip.InvalidateCapitalLedger();
                PrintFormat("FLIPDEMON CAPITAL LEDGER V2: deal=%I64u failed durable accounting or cost attribution; growth evidence quarantined.",
                            trans.deal);
               }
            }
          else
            {
             g_accountRiskIntegrityLock=true;
             g_accountFlip.InvalidateCapitalLedger();
             PrintFormat("FLIPDEMON CAPITAL LEDGER V2: migration mutex unavailable for deal=%I64u; growth evidence quarantined.",
                         trans.deal);
            }
         }
       else if(g_accountFlip.GrowthEvidenceReady())
         {
          g_accountRiskIntegrityLock=true;
          g_accountFlip.InvalidateCapitalLedger();
          Print("FLIPDEMON ACCOUNT GROWTH: V2 accounting journal unavailable; growth evidence quarantined.");
         }

      symbol=HistoryDealGetString(trans.deal,DEAL_SYMBOL);
      magic=(ulong)HistoryDealGetInteger(trans.deal,DEAL_MAGIC);
      relevant=(symbol==_Symbol && magic==InpMagicNumber);

      // Portfolio success accounting is applied once by the durable position
      // handover, keyed by POSITION_IDENTIFIER. This callback only dirties risk.

      // Off-chart fills are handed to the timer-side exact-intent reconciler.
      // The controller binds the broker order after OrderSend returns. If the
      // intent or any lifecycle ledger is missing, the timer applies the lock.
      bool portfolioFill=(magic==InpMagicNumber && symbol!=_Symbol &&
                         g_multiSymbolPortfolio.ContainsSymbol(symbol));
      if(portfolioFill)
        {
         g_accountRiskReconciliationPending=true;
         PrintFormat("FLIPDEMON PORTFOLIO FILL OBSERVED: deal=%I64u symbol=%s position_identifier=%I64u queued for exact-intent and lifecycle reconciliation.",
                     trans.deal,symbol,
                     (ulong)HistoryDealGetInteger(trans.deal,DEAL_POSITION_ID));
        }

      // Entry deals dirty the campaign ledger. Do not register from request/result data:
      // defer until OnTick can read the actual broker position and validate its protective SL.
      if(relevant && HistoryDealGetInteger(trans.deal,DEAL_ENTRY)==DEAL_ENTRY_IN)
        {
         // Capture the actual broker deal, not request/result estimates. Direction
         // follows deal type; quote values are the latest callback-time context.
         long markoutDealType=HistoryDealGetInteger(trans.deal,DEAL_TYPE);
         int markoutDirection=(markoutDealType==DEAL_TYPE_BUY)?1:
                              (markoutDealType==DEAL_TYPE_SELL)?-1:0;
         long markoutFillTimeMsc=HistoryDealGetInteger(trans.deal,DEAL_TIME_MSC);
         double markoutFillPrice=HistoryDealGetDouble(trans.deal,DEAL_PRICE);
         double markoutFillVolume=HistoryDealGetDouble(trans.deal,DEAL_VOLUME);
         double markoutBid=SymbolInfoDouble(_Symbol,SYMBOL_BID);
         double markoutAsk=SymbolInfoDouble(_Symbol,SYMBOL_ASK);
         double markoutPoint=SymbolInfoDouble(_Symbol,SYMBOL_POINT);
         if(markoutDirection!=0)
            g_executionMarkout.ObserveConfirmedFill(trans.deal,
               (ulong)HistoryDealGetInteger(trans.deal,DEAL_POSITION_ID),
               markoutFillTimeMsc,markoutDirection,markoutFillPrice,
               markoutFillVolume,markoutBid,markoutAsk,markoutPoint);
         g_pyramidReady=false;
         g_pyramidReconcilePending=true;
        }

      // A DEAL_ADD is a broker-confirmed fill, but MT5 may deliver several deal/order
      // transactions for one request and their order is not guaranteed. Only finalize
      // when the deal is an exit, our tracked campaign is active, and the symbol no
      // longer has a live position. Partial closes leave a live position and are left
      // to the existing volume/history accounting path; entry deals never finalize.
      if(relevant && g_haveOpenPosition && g_posState.active &&
         g_positionIdentifier>0 &&
         (ulong)HistoryDealGetInteger(trans.deal,DEAL_POSITION_ID)==g_positionIdentifier)
        {
         long dealEntry=HistoryDealGetInteger(trans.deal,DEAL_ENTRY);
         bool isExit=(dealEntry==DEAL_ENTRY_OUT || dealEntry==DEAL_ENTRY_OUT_BY ||
                      dealEntry==DEAL_ENTRY_INOUT);
         if(dealEntry==DEAL_ENTRY_INOUT)
           {
            g_recoveryReady=false;
            g_nettingReversalQuarantined=true;
            g_accountRiskReconciliationPending=true;
            PrintFormat("FLIPDEMON RECONCILIATION ERROR: broker reported netting reversal deal %I64u; old campaign and residual opposite exposure are quarantined. No stale-side management will run.",trans.deal);
           }
         // INOUT changes the broker's net position ticket while preserving its
         // POSITION_IDENTIFIER. It is not a flat-position event. Keep the old campaign
         // quarantined instead of sending its deal history through ordinary close logic.
         if(isExit && dealEntry!=DEAL_ENTRY_INOUT && !PositionSelectByTicket(g_posState.ticket))
           {
            double closePrice=0,grossProfit=0,commission=0,swap=0;
            datetime closeTime=0;
            ulong lastDealTicket=0;
            double closedVolume=0.0;
            // Do not finalize on a transient history-cache miss: that would record a
            // zero-PnL fallback as a real result. Let OnTick retry the established
            // external-close path when complete close-deal history is available.
            if(AxFetchCloseFinancials(g_posState.ticket,g_posState.lastAccountedDealTicket,
                                      closePrice,grossProfit,commission,swap,closeTime,lastDealTicket,closedVolume))
              {
               ENUM_AX_EXIT_REASON exitReason=AxClassifyExternalCloseReason(
                  lastDealTicket,closePrice,g_posState.initialSlPrice,g_posState.initialTpPrice);
               PrintFormat("FLIPDEMON TRANSACTION: final exit deal=%I64u; financial history confirmed.",
                           trans.deal);
               AxFinalizeTrade(closePrice,grossProfit,commission,swap,closeTime,exitReason,lastDealTicket);
              }
            else
               PrintFormat("FLIPDEMON TRANSACTION: final exit deal=%I64u; history not ready, deferring reconciliation.",
                           trans.deal);
           }
        }
     }
   else if((trans.type==TRADE_TRANSACTION_ORDER_ADD ||
            trans.type==TRADE_TRANSACTION_ORDER_UPDATE) &&
           trans.order>0 && OrderSelect(trans.order))
     {
      // A pending order can become live exposure without another user action.
      // Quarantine it when its owner is this EA but its symbol has no campaign runtime.
      symbol=OrderGetString(ORDER_SYMBOL);
      magic=(ulong)OrderGetInteger(ORDER_MAGIC);
      relevant=(symbol==_Symbol && magic==InpMagicNumber);
      bool preparedPortfolioOrder=false;
      SAxCampaignIntent orderIntent;
      string brokerOrderComment=OrderGetString(ORDER_COMMENT);
      if(magic==InpMagicNumber && symbol!=_Symbol &&
         g_multiSymbolPortfolio.ContainsSymbol(symbol) &&
         g_multiSymbolCampaignIntentRegistry.FindByBrokerComment(
            symbol,brokerOrderComment,orderIntent))
        {
         ENUM_ORDER_TYPE orderType=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
         double orderVolume=OrderGetDouble(ORDER_VOLUME_INITIAL);
         double orderStop=OrderGetDouble(ORDER_SL);
         double volumeStep=SymbolInfoDouble(symbol,SYMBOL_VOLUME_STEP);
         double tickSize=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
         if(volumeStep<=0.0) volumeStep=SymbolInfoDouble(symbol,SYMBOL_VOLUME_MIN);
         if(tickSize<=0.0) tickSize=SymbolInfoDouble(symbol,SYMBOL_POINT);
         bool sideMatches=(orderIntent.direction=="BUY" && orderType==ORDER_TYPE_BUY) ||
                          (orderIntent.direction=="SELL" && orderType==ORDER_TYPE_SELL);
         bool ticketMatches=(orderIntent.status=="PREPARED" && orderIntent.orderTicket==0) ||
                            (orderIntent.status=="BOUND" && orderIntent.orderTicket==trans.order);
         preparedPortfolioOrder=(volumeStep>0.0 && tickSize>0.0 && sideMatches &&
            ticketMatches && orderIntent.symbol==symbol &&
            MathAbs(orderVolume-orderIntent.requestedVolume)<=volumeStep*0.51 &&
            MathAbs(orderStop-orderIntent.intendedStop)<=tickSize*0.51);
        }
      bool unmanagedPortfolioOrder=(magic==InpMagicNumber && symbol!=_Symbol &&
                                    g_multiSymbolPortfolio.ContainsSymbol(symbol) &&
                                    !preparedPortfolioOrder);
      if(unmanagedPortfolioOrder)
        {
         g_recoveryReady=false;
         g_accountRiskIntegrityLock=true;
         g_accountRiskReconciliationPending=true;
         AxQueueUnmanagedPortfolioOrder(trans.order);
         PrintFormat("FLIPDEMON MULTI-SYMBOL QUARANTINE: pending order=%I64u symbol=%s state=%d has no matching durable campaign intent. Cancellation queued; new execution locked.",
                     trans.order,symbol,(int)OrderGetInteger(ORDER_STATE));
        }
     }
   else if(trans.type==TRADE_TRANSACTION_HISTORY_ADD &&
           trans.order>0 && HistoryOrderSelect(trans.order))
     {
      // HISTORY_ADD is an order-history lifecycle event, not proof of a fill.
      // It only dirties/reconciles the broker snapshot. Deal tickets remain the
      // sole source for campaign volume, entry price and realized trade accounting.
      g_accountRiskReconciliationPending=true;
      symbol=HistoryOrderGetString(trans.order,ORDER_SYMBOL);
      magic=(ulong)HistoryOrderGetInteger(trans.order,ORDER_MAGIC);
      relevant=(symbol==_Symbol && magic==InpMagicNumber);

      // Some delayed broker outcomes arrive as order-history transactions rather
      // than a second REQUEST callback. Only a terminal rejected/cancelled/expired
      // order with this EA's exact comment can queue the same deferred resolution.
      long orderState=HistoryOrderGetInteger(trans.order,ORDER_STATE);
      string orderComment=HistoryOrderGetString(trans.order,ORDER_COMMENT);
      bool terminalWithoutFill=(orderState==ORDER_STATE_CANCELED ||
                                orderState==ORDER_STATE_REJECTED ||
                                orderState==ORDER_STATE_EXPIRED);
      SAxCampaignIntent historyIntent;
      if(magic==InpMagicNumber && symbol!=_Symbol &&
         g_multiSymbolPortfolio.ContainsSymbol(symbol) &&
         g_multiSymbolCampaignIntentRegistry.FindByBrokerComment(
            symbol,orderComment,historyIntent))
         portfolioIntentHistoryOrder=
            (historyIntent.status=="PREPARED" && historyIntent.orderTicket==0) ||
            (historyIntent.status=="BOUND" && historyIntent.orderTicket==trans.order);
      if((relevant || portfolioIntentHistoryOrder) &&
         StringFind(orderComment,"AXFDX")==0 && terminalWithoutFill &&
         g_distributedRecoveryPending && g_distributedRiskCoordinator.HasPendingJournal())
        {
         g_distributedRejectedCallbackPending=true;
         PrintFormat("FLIPDEMON DISTRIBUTED RISK: terminal order-history rejection/cancellation observed (order=%I64u state=%d); deferred snapshot reconciliation queued.",
                     trans.order,orderState);
        }
     }

   // Only a definitive response to this EA's own fresh market-deal request
   // can resolve an ambiguous reservation. Accepted/partial/placed and transport-
   // ambiguous responses are deliberately excluded. No HTTP or file I/O occurs
   // inside this callback; OnTimer performs the fresh snapshot and release.
   if(trans.type==TRADE_TRANSACTION_REQUEST &&
      (relevant || portfolioExecutionRequest) &&
      request.action==TRADE_ACTION_DEAL && StringFind(request.comment,"AXFDX")==0 &&
      g_distributedRiskCoordinator.HasPendingJournal())
     {
      bool accepted=(result.retcode==TRADE_RETCODE_DONE ||
                     result.retcode==TRADE_RETCODE_DONE_PARTIAL ||
                     result.retcode==TRADE_RETCODE_PLACED);
      bool ambiguous=(result.retcode==TRADE_RETCODE_TIMEOUT ||
                      result.retcode==TRADE_RETCODE_CONNECTION ||
                      result.retcode==0);
      if(!accepted && !ambiguous)
        {
         g_distributedRejectedCallbackPending=true;
         PrintFormat("FLIPDEMON DISTRIBUTED RISK: definitive broker rejection callback received (retcode=%u); deferred snapshot reconciliation queued.",
                     result.retcode);
        }
     }

   // Legacy chart-symbol finalization remains in this callback. Portfolio
   // fill ownership is reconciled by the timer against symbol-partitioned
   // intent, position, restart and exit ledgers. Telemetry records every
   // configured symbol with its own magic, order, deal and POSITION_IDENTIFIER.
   SAxPortfolioSymbolSnapshot telemetrySnapshot;
   bool portfolioRelevant=(magic==InpMagicNumber && StringLen(symbol)>0 &&
                           g_multiSymbolPortfolio.GetSnapshot(symbol,telemetrySnapshot));
   if(portfolioRelevant && g_iq200TelemetryReady)
     {
      SAxIQ200Event telemetryEvent;
      if(trans.type==TRADE_TRANSACTION_REQUEST)
        {
         g_iq200Telemetry.NewEvent(telemetryEvent,AX_IQ200_BROKER_ACK,symbol,magic);
         telemetryEvent.orderTicket=result.order;
         telemetryEvent.dealTicket=result.deal;
         telemetryEvent.decisionId=g_iq200Telemetry.DecisionIdForOrder(result.order);
         telemetryEvent.intentId=telemetryEvent.decisionId;
         telemetryEvent.retcode=result.retcode;
         telemetryEvent.retcodeExternal=result.retcode_external;
         telemetryEvent.requestedVolume=request.volume;
         telemetryEvent.requestedPrice=request.price;
         telemetryEvent.direction=(request.type==ORDER_TYPE_BUY)?1:
                                  (request.type==ORDER_TYPE_SELL)?-1:0;
         telemetryEvent.orderType=(int)request.type;
         telemetryEvent.reasonCode=(int)request.action;
         MqlTick ackTick;
         if(SymbolInfoTick(symbol,ackTick))
           {
            telemetryEvent.bid=ackTick.bid;
            telemetryEvent.ask=ackTick.ask;
            telemetryEvent.eventTimeMsc=(long)ackTick.time_msc;
            telemetryEvent.timeSource=1;
           }
         if(!g_iq200Telemetry.Enqueue(telemetryEvent))
             Print("FLIPDEMON IQ200 WARNING: telemetry event was not accepted by queue.");
        }
      else if(trans.type==TRADE_TRANSACTION_DEAL_ADD && trans.deal>0 &&
              HistoryDealSelect(trans.deal) &&
              HistoryDealGetInteger(trans.deal,DEAL_ENTRY)==DEAL_ENTRY_IN &&
              g_iq200Telemetry.RecordConfirmedEntryDeal(
                 trans.deal,
                 (long)HistoryDealGetInteger(trans.deal,DEAL_TIME_MSC),
                 HistoryDealGetDouble(trans.deal,DEAL_VOLUME)))
        {
         // Capture the current deal before selecting the complete position history.
         ulong dealOrder=(ulong)HistoryDealGetInteger(trans.deal,DEAL_ORDER);
         ulong positionId=(ulong)HistoryDealGetInteger(trans.deal,DEAL_POSITION_ID);
         double dealVolume=HistoryDealGetDouble(trans.deal,DEAL_VOLUME);
         double dealPrice=HistoryDealGetDouble(trans.deal,DEAL_PRICE);
         long dealType=HistoryDealGetInteger(trans.deal,DEAL_TYPE);
         long dealTimeMsc=HistoryDealGetInteger(trans.deal,DEAL_TIME_MSC);
         // Feed measured adverse execution slippage into the observational feedback engine.
         // If the broker does not retain a valid requested order price, skip the sample.
         double requestedOrderPrice=0.0;
         double symbolPoint=SymbolInfoDouble(symbol,SYMBOL_POINT);
         if(dealOrder>0 && HistoryOrderSelect(dealOrder))
            requestedOrderPrice=HistoryOrderGetDouble(dealOrder,ORDER_PRICE_OPEN);
         if(requestedOrderPrice>0.0 && symbolPoint>0.0 &&
            MathIsValidNumber(requestedOrderPrice) && MathIsValidNumber(dealPrice))
           {
            double signedSlippage=(dealType==DEAL_TYPE_BUY)
                                  ?(dealPrice-requestedOrderPrice)/symbolPoint
                                  :(requestedOrderPrice-dealPrice)/symbolPoint;
            // The feedback engine is still chart-symbol scoped. Do not mix
            // another portfolio symbol's slippage into its calibration state.
            if(relevant)
               g_executionFeedback.RecordFill(MathMax(0.0,signedSlippage));
           }

         // Reconcile cumulative entry volume for this exact order. A DEAL_ADD callback
         // is one execution slice, not proof that the whole order has filled.
         double cumulativeEntryVolume=0.0;
         double cumulativeEntryPriceValue=0.0;
         double requestedOrderVolume=0.0;
         if(dealOrder>0 && HistoryOrderSelect(dealOrder))
            requestedOrderVolume=HistoryOrderGetDouble(dealOrder,ORDER_VOLUME_INITIAL);
         if(positionId>0 && HistorySelectByPosition((long)positionId))
           {
            int positionDeals=HistoryDealsTotal();
            for(int dealIndex=0;dealIndex<positionDeals;dealIndex++)
              {
               ulong historyDeal=HistoryDealGetTicket(dealIndex);
               if(historyDeal==0 ||
                  (ulong)HistoryDealGetInteger(historyDeal,DEAL_ORDER)!=dealOrder ||
                  HistoryDealGetInteger(historyDeal,DEAL_ENTRY)!=DEAL_ENTRY_IN ||
                  HistoryDealGetString(historyDeal,DEAL_SYMBOL)!=symbol ||
                  (ulong)HistoryDealGetInteger(historyDeal,DEAL_MAGIC)!=magic)
                  continue;
               long historyType=HistoryDealGetInteger(historyDeal,DEAL_TYPE);
               if((dealType==DEAL_TYPE_BUY && historyType!=DEAL_TYPE_BUY) ||
                  (dealType==DEAL_TYPE_SELL && historyType!=DEAL_TYPE_SELL))
                  continue;
               double historyVolume=HistoryDealGetDouble(historyDeal,DEAL_VOLUME);
               double historyPrice=HistoryDealGetDouble(historyDeal,DEAL_PRICE);
               if(historyVolume>0.0 && historyPrice>0.0 &&
                  MathIsValidNumber(historyVolume) && MathIsValidNumber(historyPrice))
                 {
                  cumulativeEntryVolume+=historyVolume;
                  cumulativeEntryPriceValue+=historyVolume*historyPrice;
                 }
              }
           }
         double volumeStep=SymbolInfoDouble(symbol,SYMBOL_VOLUME_STEP);
         double volumeTolerance=MathMax(volumeStep*0.51,0.00000001);
         bool orderFullyFilled=(requestedOrderVolume>0.0 &&
                                cumulativeEntryVolume>0.0 &&
                                cumulativeEntryVolume+volumeTolerance>=requestedOrderVolume);
         int fillEventType=orderFullyFilled?AX_IQ200_DEAL_FILLED:AX_IQ200_DEAL_PARTIAL;

         g_iq200Telemetry.NewEvent(telemetryEvent,fillEventType,symbol,magic);
         telemetryEvent.orderTicket=dealOrder;
         telemetryEvent.dealTicket=trans.deal;
         telemetryEvent.decisionId=g_iq200Telemetry.DecisionIdForOrder(dealOrder);
         telemetryEvent.intentId=telemetryEvent.decisionId;
         telemetryEvent.positionIdentifier=positionId;
         telemetryEvent.requestedVolume=requestedOrderVolume;
         telemetryEvent.confirmedVolume=(cumulativeEntryVolume>0.0)?cumulativeEntryVolume:dealVolume;
         telemetryEvent.fillPrice=(cumulativeEntryVolume>0.0)
                                    ?cumulativeEntryPriceValue/cumulativeEntryVolume:dealPrice;
         telemetryEvent.direction=(dealType==DEAL_TYPE_BUY)?1:
                                  (dealType==DEAL_TYPE_SELL)?-1:0;
         telemetryEvent.eventTimeMsc=dealTimeMsc;
         telemetryEvent.timeSource=(dealTimeMsc>0)?1:2;
         if(dealTimeMsc<=0) telemetryEvent.missingMask|=8;
         MqlTick fillTick;
         telemetryEvent.pointSize=SymbolInfoDouble(symbol,SYMBOL_POINT);
         telemetryEvent.tickSize=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
         if(SymbolInfoTick(symbol,fillTick))
           {
            telemetryEvent.bid=fillTick.bid;
            telemetryEvent.ask=fillTick.ask;
           }
         if(requestedOrderVolume<=0.0)
            telemetryEvent.missingMask|=1;
         if(g_iq200Telemetry.Enqueue(telemetryEvent))
           {
            // Measure each confirmed deal at its own execution price and volume.
            // The CSV fill event above retains the cumulative order VWAP separately.
            SAxIQ200Event markoutBasis=telemetryEvent;
            markoutBasis.fillPrice=dealPrice;
            markoutBasis.confirmedVolume=dealVolume;
            g_iq200Telemetry.ScheduleMarkouts(markoutBasis);
           }
        }
      else if(trans.type==TRADE_TRANSACTION_DEAL_ADD && trans.deal>0 &&
              HistoryDealSelect(trans.deal) &&
              (HistoryDealGetInteger(trans.deal,DEAL_ENTRY)==DEAL_ENTRY_OUT ||
               HistoryDealGetInteger(trans.deal,DEAL_ENTRY)==DEAL_ENTRY_OUT_BY) &&
              trans.position>0 && !PositionSelectByTicket(trans.position) &&
              g_iq200Telemetry.MarkDealTicketSeen(trans.deal))
        {
         // A position-close event is emitted only after the broker position ticket
         // is absent. Partial exits are not mislabeled as completed campaigns.
         ulong closeOrder=(ulong)HistoryDealGetInteger(trans.deal,DEAL_ORDER);
         ulong positionId=(ulong)HistoryDealGetInteger(trans.deal,DEAL_POSITION_ID);
         double closeVolume=HistoryDealGetDouble(trans.deal,DEAL_VOLUME);
         double closePrice=HistoryDealGetDouble(trans.deal,DEAL_PRICE);
         long closeType=HistoryDealGetInteger(trans.deal,DEAL_TYPE);
         long closeTimeMsc=HistoryDealGetInteger(trans.deal,DEAL_TIME_MSC);
         g_iq200Telemetry.NewEvent(telemetryEvent,AX_IQ200_POSITION_CLOSED,symbol,magic);
         telemetryEvent.orderTicket=closeOrder;
         telemetryEvent.dealTicket=trans.deal;
         telemetryEvent.positionIdentifier=positionId;
         telemetryEvent.decisionId=g_iq200Telemetry.DecisionIdForOrder(closeOrder);
         telemetryEvent.intentId=telemetryEvent.decisionId;
         telemetryEvent.direction=(closeType==DEAL_TYPE_SELL)?1:-1;
         telemetryEvent.confirmedVolume=closeVolume;
         telemetryEvent.fillPrice=closePrice;
         telemetryEvent.pointSize=SymbolInfoDouble(symbol,SYMBOL_POINT);
         telemetryEvent.tickSize=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
         telemetryEvent.eventTimeMsc=closeTimeMsc;
         telemetryEvent.timeSource=1;
         if(closeVolume<=0.0 || closePrice<=0.0)
            telemetryEvent.missingMask|=4;
         if(!g_iq200Telemetry.Enqueue(telemetryEvent))
             Print("FLIPDEMON IQ200 WARNING: telemetry event was not accepted by queue.");
        }
      else if(trans.type==TRADE_TRANSACTION_HISTORY_ADD && trans.order>0 && HistoryOrderSelect(trans.order))
        {
         long observedState=HistoryOrderGetInteger(trans.order,ORDER_STATE);
         int observedEvent=-1;
         if(observedState==ORDER_STATE_CANCELED) observedEvent=AX_IQ200_ORDER_CANCELLED;
         else if(observedState==ORDER_STATE_REJECTED) observedEvent=AX_IQ200_ORDER_REJECTED;
         else if(observedState==ORDER_STATE_EXPIRED) observedEvent=AX_IQ200_ORDER_EXPIRED;
         if(observedEvent>=0)
           {
            g_iq200Telemetry.NewEvent(telemetryEvent,observedEvent,symbol,magic);
            telemetryEvent.orderTicket=trans.order;
            telemetryEvent.decisionId=g_iq200Telemetry.DecisionIdForOrder(trans.order);
            telemetryEvent.intentId=telemetryEvent.decisionId;
            telemetryEvent.orderType=(int)HistoryOrderGetInteger(trans.order,ORDER_TYPE);
            telemetryEvent.requestedVolume=HistoryOrderGetDouble(trans.order,ORDER_VOLUME_INITIAL);
            double remainingVolume=HistoryOrderGetDouble(trans.order,ORDER_VOLUME_CURRENT);
            telemetryEvent.confirmedVolume=MathMax(0.0,telemetryEvent.requestedVolume-remainingVolume);
            telemetryEvent.reasonCode=(int)observedState;
            if(!g_iq200Telemetry.Enqueue(telemetryEvent))
             Print("FLIPDEMON IQ200 WARNING: telemetry event was not accepted by queue.");
           }
        }
     }

   if(!relevant) return;
   PrintFormat("FLIPDEMON EXTREME HFT | %s",
               g_tradeReconciler.Classify(trans,request,result));
  }

void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
  {
   if(id!=CHARTEVENT_OBJECT_CLICK) return;
   if(!g_dash.IsKillButtonClick(sparam)) return;

   bool emergencyLatchPersisted=
      g_emergency.TriggerEmergencyStop("Manual KILL ENGINE button");
   if(!emergencyLatchPersisted)
      Print("FLIPDEMON CRITICAL: operator kill is active in memory but durable latch write failed; do not restart or remove the EA until persistence is restored.");
   g_risk.ActivateKillSwitch("Manual KILL ENGINE button");
   g_engineState = AX_ENGINE_KILLED;
   if(g_haveOpenPosition && InpCloseAllOnKill)
      AxCloseAndRecord(AX_EXIT_MANUAL_KILL);
   g_dash.ResetKillButtonState();
   Print("AUTOPSY X: KILL ENGINE activated - all new entries disabled");
  }
//+------------------------------------------------------------------+
