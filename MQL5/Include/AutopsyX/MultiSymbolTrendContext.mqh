//+------------------------------------------------------------------+
//| MultiSymbolTrendContext.mqh                                      |
//| Independent per-symbol market and directional authority context. |
//| This class is a building block for the one-chart portfolio host.  |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MULTISYMBOL_TREND_CONTEXT_MQH
#define AX_MULTISYMBOL_TREND_CONTEXT_MQH

#include "Defs.mqh"
#include "MarketData.mqh"
#include "W1InstitutionalDirection.mqh"
#include "D1InstitutionalLevels.mqh"
#include "H4TrendBreakoutEngine.mqh"
#include "PrecisionEntryEngine.mqh"
#include "Momentum.mqh"
#include "Microstructure.mqh"
#include "Liquidity.mqh"
#include "Regime.mqh"
#include "SignalScore.mqh"
#include "ExitEngine.mqh"
#include "MultiSymbolRiskRegistry.mqh"
#include "AdvancedTrendSuite.mqh"
#include "MultiTimeframeMAEngine.mqh"
#include "PremiumDiscountEngine.mqh"
#include "FairValueGapEngine.mqh"
#include "OrderBlockEngine.mqh"
#include "StructureEngine.mqh"
#include "VolumeProfile.mqh"
#include "OrderFlow.mqh"
#include "Footprint.mqh"
#include "MacroSwingHoldingIntelligence.mqh"

class CMultiSymbolTrendContext
  {
private:
   string                       m_symbol;
   CMarketData                  m_market;
   CW1InstitutionalDirection    m_w1;
   CD1InstitutionalLevels       m_d1;
   CH4TrendBreakoutEngine       m_h4;
   CPrecisionEntryEngine        m_precision;
   CMomentumEngine              m_momentum;
   CMicrostructureEngine         m_microstructure;
   CLiquidityEngine              m_liquidity;
   CRegimeEngine                 m_regime;
   CSignalScorer                 m_scorer;
   CAlphaTrendEngine              m_alphaTrend;
   CMFIEngine                     m_mfi;
   CSlingshotEMAEngine            m_slingshot;
   CMultiTimeframeMAEngine         m_multiTimeframeMA;
   CPremiumDiscountEngine          m_premiumDiscount;
   CFairValueGapEngine              m_fvg;
   COrderBlockEngine                m_orderBlock;
   CStructureEngine                 m_orderBlockStructure;
   CVolumeProfileEngine              m_volumeProfile;
   COrderFlowEngine                  m_orderFlow;
   CFootprintEngine                  m_footprint;
   bool                              m_orderFlowEnabled;
   bool                              m_orderFlowReady;
   bool                              m_footprintReady;
   ENUM_TIMEFRAMES                   m_footprintTimeframe;
   bool                              m_volumeProfileEnabled;
   bool                              m_volumeProfileReady;
   datetime                          m_lastVolumeProfileRefreshBar;
   bool                            m_orderBlockEnabled;
   bool                            m_orderBlockReady;
   ENUM_TIMEFRAMES                 m_orderBlockTimeframe;
   int                             m_orderBlockMaxAgeBars;
   datetime                        m_lastOrderBlockStructureBar;
   bool                            m_fvgEnabled;
   bool                            m_fvgReady;
   int                             m_fvgMaxAgeBars;
   bool                            m_premiumDiscountEnabled;
   bool                            m_premiumDiscountReady;
   bool                            m_multiTimeframeMAReady;
   bool                           m_advancedTrendReady;
   datetime                       m_lastAdvancedTrendBar;
   SAxScore                      m_score;
   datetime                      m_lastSignalBar;
   ENUM_TIMEFRAMES               m_regimeTimeframe;
   double                        m_minConfidenceToEnter;
   bool                          m_signalReady;
   bool                         m_initialized;
   bool                         m_w1Ready;
   bool                         m_d1Ready;
   bool                         m_h4Ready;
   bool                         m_precisionReady;
   bool                         m_regimeReady;
   bool                         m_liquidityReady;
   string                       m_failureReason;

public:
                              CMultiSymbolTrendContext(void)
     {
      m_symbol="";
      m_initialized=false;
      m_w1Ready=false;
      m_d1Ready=false;
      m_h4Ready=false;
      m_precisionReady=false;
      m_lastSignalBar=0;
      m_regimeTimeframe=PERIOD_M1;
      m_minConfidenceToEnter=0.0;
      m_signalReady=false;
      m_regimeReady=false;
      m_liquidityReady=false;
      m_advancedTrendReady=false;
      m_multiTimeframeMAReady=false;
      m_premiumDiscountEnabled=false;
      m_premiumDiscountReady=false;
      m_fvgEnabled=false;
      m_fvgReady=false;
      m_fvgMaxAgeBars=0;
      m_orderBlockEnabled=false;
      m_orderBlockReady=false;
      m_orderBlockTimeframe=PERIOD_M5;
      m_orderBlockMaxAgeBars=0;
      m_lastOrderBlockStructureBar=0;
      m_volumeProfileEnabled=false;
      m_orderFlowEnabled=false;
      m_orderFlowReady=false;
      m_footprintReady=false;
      m_footprintTimeframe=PERIOD_M1;
      m_volumeProfileReady=false;
      m_orderFlowReady=false;
      m_footprintReady=false;
      m_orderFlow.Clear();
      m_footprint.Clear();
      m_lastVolumeProfileRefreshBar=0;
      m_lastAdvancedTrendBar=0;
      m_failureReason="NOT_INITIALIZED";
     }

   bool Init(const string symbol,
             const ENUM_TIMEFRAMES precisionTimeframe,
             const ENUM_TIMEFRAMES regimeTimeframe,
             const double minScoreToAct,
             const double minGapToAct,
             const double minConfidenceToEnter,
             const double precisionMinBodyRatio,
             const double precisionMinRangeAtr,
             const double precisionCloseLocation,
             const bool enablePremiumDiscount=true,
             const bool enableFvg=false,
             const ENUM_TIMEFRAMES fvgTimeframe=PERIOD_M5,
             const int fvgLookbackBars=120,
             const int fvgMaxAgeBars=36,
             const double fvgMinGapAtr=0.05,
             const double fvgMinBodyRatio=0.55,
             const bool enableOrderBlock=false,
             const ENUM_TIMEFRAMES orderBlockTimeframe=PERIOD_M5,
             const int orderBlockLookbackBars=160,
             const int orderBlockMaxAgeBars=48,
             const int orderBlockOriginSearchBars=8,
             const double orderBlockMinBodyRatio=0.55,
             const bool enableVolumeProfile=false,
             const int volumeProfileBars=120,
             const double volumeProfileBinPoints=5.0,
             const ENUM_TIMEFRAMES volumeProfileTimeframe=PERIOD_M15,
             const bool enableOrderFlow=false,
             const double footprintBinPoints=3.0,
             const double footprintImbalanceRatio=0.70,
             const int footprintStackedLevels=3,
             const ENUM_TIMEFRAMES footprintTimeframe=PERIOD_M1)
     {
      Release();
      if(StringLen(symbol)==0 || !SymbolSelect(symbol,true))
        {
         m_failureReason="SYMBOL_SELECTION_FAILED";
         return(false);
        }
      m_symbol=symbol;
      if(!m_market.Init(m_symbol))
        {
         m_failureReason="MARKET_DATA_INIT_FAILED";
         return(false);
        }

      // Each context owns its own symbol-bound indicator and structure engines.
      // A missing timeframe history leaves that symbol directionally unavailable;
      // it never borrows the chart symbol's trend state.
      m_w1Ready=m_w1.Init(m_symbol,260,30);
      m_d1Ready=m_d1.Init(m_symbol,180,30);
      m_h4Ready=m_h4.Init(m_symbol,PERIOD_H4,400,20);
      m_precisionReady=m_precision.Init(m_symbol,precisionTimeframe,20,50,14,
                                         precisionMinBodyRatio,precisionMinRangeAtr,
                                         precisionCloseLocation);
      m_regimeTimeframe=regimeTimeframe;
      m_minConfidenceToEnter=minConfidenceToEnter;
      m_regimeReady=m_regime.Init(m_symbol,regimeTimeframe);
      m_liquidityReady=m_liquidity.Init(m_symbol,regimeTimeframe);
      // Symbol-owned advanced trend evidence. Use completed H1 bars and the
      // same defaults exposed by the chart-bound advanced trend suite.
      bool alphaReady=m_alphaTrend.Init(m_symbol,PERIOD_H1,14,1.0);
      bool mfiReady=m_mfi.Init(m_symbol,PERIOD_H1,14);
      bool slingshotReady=m_slingshot.Init(m_symbol,PERIOD_H1,38,62);
      m_advancedTrendReady=(alphaReady && mfiReady && slingshotReady);
      m_multiTimeframeMAReady=m_multiTimeframeMA.Configure(m_symbol,PERIOD_M15,PERIOD_H1,PERIOD_H4,20,160);
      m_premiumDiscountEnabled=enablePremiumDiscount;
      m_premiumDiscountReady=(!m_premiumDiscountEnabled || m_premiumDiscount.Init(m_symbol,180,2));
      m_fvgEnabled=enableFvg;
      m_fvgMaxAgeBars=fvgMaxAgeBars;
      m_fvgReady=(!m_fvgEnabled || m_fvg.Init(m_symbol,fvgTimeframe,
                                               fvgLookbackBars,fvgMaxAgeBars,
                                               fvgMinGapAtr,fvgMinBodyRatio));
      m_orderBlockEnabled=enableOrderBlock;
      m_orderBlockTimeframe=orderBlockTimeframe;
      m_orderBlockMaxAgeBars=orderBlockMaxAgeBars;
      m_lastOrderBlockStructureBar=0;
      bool structureReady=(!m_orderBlockEnabled ||
                           m_orderBlockStructure.Init(m_symbol,m_orderBlockTimeframe,
                                                      orderBlockLookbackBars));
      bool orderBlockReady=(!m_orderBlockEnabled ||
                            m_orderBlock.Init(m_symbol,m_orderBlockTimeframe,
                                              orderBlockLookbackBars,
                                              orderBlockMaxAgeBars,
                                              orderBlockOriginSearchBars,
                                              orderBlockMinBodyRatio));
      m_orderBlockReady=(structureReady && orderBlockReady);
      m_volumeProfileEnabled=enableVolumeProfile;
      m_lastVolumeProfileRefreshBar=0;
      m_volumeProfileReady=(!m_volumeProfileEnabled || m_volumeProfile.Init(m_symbol,volumeProfileBars,volumeProfileBinPoints,m_market.Point(),volumeProfileTimeframe));
      m_orderFlowEnabled=enableOrderFlow;
      m_orderFlow.Clear();
      m_footprint.Clear();
      m_footprintTimeframe=footprintTimeframe;
      m_footprint.Configure(footprintBinPoints,footprintImbalanceRatio,footprintStackedLevels,m_market.Point());
      m_orderFlowReady=!m_orderFlowEnabled;
      m_footprintReady=!m_orderFlowEnabled;
      if(m_multiTimeframeMAReady)
         m_multiTimeframeMAReady=m_multiTimeframeMA.Update();
      m_lastAdvancedTrendBar=0;
      if(!m_advancedTrendReady)
         PrintFormat("FLIPDEMON MULTI-SYMBOL ADVANCED TREND UNAVAILABLE symbol=%s AlphaTrend=%s MFI=%s SlingShot=%s",
                     m_symbol,alphaReady?"READY":"UNAVAILABLE",
                     mfiReady?"READY":"UNAVAILABLE",slingshotReady?"READY":"UNAVAILABLE");
      m_scorer.Configure(minScoreToAct,minGapToAct);
      if(m_regimeReady) m_regime.Update();
      if(m_liquidityReady)
        {
         m_liquidity.RefreshLevels();
         m_liquidity.RefreshHigherTimeframeLevels(m_symbol);
        }
      m_initialized=true;
      m_signalReady=false;
      if(!m_w1Ready || !m_d1Ready || !m_h4Ready || !m_precisionReady)
        {
         m_failureReason=StringFormat("DIRECTION_CONTEXT_INCOMPLETE W1=%s D1=%s H4=%s M15=%s",
                                      m_w1Ready?"READY":"UNAVAILABLE",
                                      m_d1Ready?"READY":"UNAVAILABLE",
                                      m_h4Ready?"READY":"UNAVAILABLE",
                                      m_precisionReady?"READY":"UNAVAILABLE");
         return(false);
        }
      m_failureReason="";
      return(true);
     }

   void Release(void)
     {
      m_h4.Release();
      m_precision.Release();
      m_alphaTrend.Deinit();
      m_mfi.Deinit();
      m_slingshot.Deinit();
      m_advancedTrendReady=false;
      m_multiTimeframeMAReady=false;
      m_premiumDiscountReady=false;
      m_fvgReady=false;
      m_orderBlockReady=false;
      m_volumeProfileReady=false;
      m_lastVolumeProfileRefreshBar=0;
      m_lastOrderBlockStructureBar=0;
      m_lastAdvancedTrendBar=0;
      m_regime.Deinit();
      m_momentum.Clear();
      m_microstructure.Clear();
      m_lastSignalBar=0;
      m_signalReady=false;
      m_initialized=false;
      m_w1Ready=false;
      m_d1Ready=false;
      m_h4Ready=false;
      m_precisionReady=false;
      m_regimeReady=false;
      m_liquidityReady=false;
     }

   bool Update(const bool force=false)
     {
      if(!m_initialized) return(false);
      bool newTick=m_market.OnTickUpdate();
      datetime advancedBar=iTime(m_symbol,PERIOD_H1,1);
      if(advancedBar>0 &&
         (force || advancedBar!=m_lastAdvancedTrendBar || !m_advancedTrendReady))
        {
         bool alphaUpdated=m_alphaTrend.Update(true);
         bool mfiUpdated=m_mfi.Update(true);
         bool slingshotUpdated=m_slingshot.Update(true);
         m_advancedTrendReady=(alphaUpdated && mfiUpdated && slingshotUpdated);
         if(m_advancedTrendReady)
            m_lastAdvancedTrendBar=advancedBar;
         // Retry failed history/buffer reads on subsequent updates. Entries
         // remain blocked until all three completed-bar readings are ready.
        }
      datetime signalBar=iTime(m_symbol,m_regimeTimeframe,0);
      if(signalBar>0 && (force || signalBar!=m_lastSignalBar))
        {
         m_lastSignalBar=signalBar;
         if(m_regimeReady) m_regime.Update();
         if(m_liquidityReady)
           {
            m_liquidity.RefreshLevels();
            m_liquidity.RefreshHigherTimeframeLevels(m_symbol);
           }
        }
      if(newTick)
        {
         if(m_orderFlowEnabled)
           {
            m_orderFlow.Update(m_market);
            datetime footprintBar=iTime(m_symbol,m_footprintTimeframe,0);
            if(footprintBar>0)
               m_footprint.OnTick(footprintBar,m_market.CurrentMid(),m_orderFlow.LastTickBuyVol(),m_orderFlow.LastTickSellVol());
            SAxTick newestTick;
            m_orderFlowReady=(m_market.GetSample(0,newestTick) && m_market.Count()>=5 &&
               newestTick.time>0 && m_orderFlow.DirectionalCoveragePct()>0.0 &&
               m_orderFlow.ValidPersistenceBuckets()>0);
            datetime completedFootprintBar=iTime(m_symbol,m_footprintTimeframe,1);
            m_footprintReady=(m_footprint.HaveHistory() && completedFootprintBar>0 &&
               m_footprint.LastCompletedBarTime()==completedFootprintBar);
           }
         m_momentum.Update(m_market);
         m_microstructure.Update(m_symbol,m_market,m_momentum);
         if(m_liquidityReady)
            m_liquidity.UpdateTick(m_market.CurrentBid(),m_market.CurrentAsk(),
                                   m_momentum.DisplacementPts(),m_market.Point());
        }
      bool mtfUpdated=m_multiTimeframeMA.Update();
      if(m_premiumDiscountEnabled)
         m_premiumDiscountReady=m_premiumDiscount.Update();
      if(m_fvgEnabled)
         m_fvgReady=m_fvg.Update(m_market.CurrentMid());
      if(m_volumeProfileEnabled)
        {
         datetime profileBar=iTime(m_symbol,PERIOD_M15,0);
         if(profileBar>0 && profileBar!=m_lastVolumeProfileRefreshBar)
           {
            m_volumeProfile.Refresh();
            m_lastVolumeProfileRefreshBar=profileBar;
           }
         datetime completedProfileBar=iTime(m_symbol,PERIOD_M15,1);
         m_volumeProfileReady=(m_volumeProfile.IsValid() && completedProfileBar>0 && m_volumeProfile.LastProfileBarTime()==completedProfileBar);
        }
      if(m_orderBlockEnabled)
        {
         datetime structureBar=iTime(m_symbol,m_orderBlockTimeframe,1);
         if(structureBar>0 && structureBar!=m_lastOrderBlockStructureBar)
           {
            m_orderBlockStructure.Update();
            m_lastOrderBlockStructureBar=structureBar;
           }
         if(m_orderBlockStructure.SnapshotValid())
            m_orderBlockReady=m_orderBlock.Update(
               m_market.CurrentMid(),m_orderBlockStructure.LastEvent(),
               m_orderBlockStructure.LastEventTime(),
               m_orderBlockStructure.IsDisplacement());
         else
            m_orderBlockReady=false;
        }
      if(m_orderFlowEnabled)
        {
         double flowBull=m_orderFlow.BullishScoreComponent(true);
         double flowBear=m_orderFlow.BearishScoreComponent(true);
         double footprintBull=m_footprint.BullishScoreComponent();
         double footprintBear=m_footprint.BearishScoreComponent();
         if((direction==AX_DIR_BUY && (flowBull<=flowBear || footprintBull<=footprintBear)) ||
            (direction==AX_DIR_SELL && (flowBear<=flowBull || footprintBear<=footprintBull))) return(false);
        }
      SAxMultiTimeframeMARead mtfRead=m_multiTimeframeMA.Read();
      m_multiTimeframeMAReady=(mtfUpdated && mtfRead.available && mtfRead.methodsEvaluated>=30);
      m_w1Ready=m_w1.Update(force);
      m_d1Ready=m_d1.Update(force);
      m_h4Ready=m_h4.Update(force);
      // PrecisionEntryEngine reads only completed bars in AllowsDirection().
      m_precisionReady=m_precision.Ready();
      m_signalReady=false;
      if(m_regimeReady && m_liquidityReady)
        {
         m_score=m_scorer.Evaluate(m_market,m_momentum,m_microstructure,m_liquidity,m_regime);
         m_signalReady=(m_market.Count()>=5 && m_regime.TradingAllowed());
        }
      if(!m_w1Ready || !m_d1Ready || !m_h4Ready || !m_precisionReady)
        {
         m_failureReason=StringFormat("DIRECTION_CONTEXT_UNAVAILABLE W1=%s D1=%s H4=%s M15=%s",
                                      m_w1Ready?"READY":"UNAVAILABLE",
                                      m_d1Ready?"READY":"UNAVAILABLE",
                                      m_h4Ready?"READY":"UNAVAILABLE",
                                      m_precisionReady?"READY":"UNAVAILABLE");
         return(false);
        }
      m_failureReason="";
      return(true);
     }

   bool AllowsDirection(const ENUM_AX_DIR direction) const
     {
      if(!m_initialized || !m_w1Ready || !m_d1Ready ||
         !m_h4Ready || !m_precisionReady ||
         (m_premiumDiscountEnabled && !m_premiumDiscountReady) ||
         (m_fvgEnabled && !m_fvgReady) ||
         (m_orderBlockEnabled && !m_orderBlockReady) ||
         (m_volumeProfileEnabled && !m_volumeProfileReady) ||
         (m_orderFlowEnabled && (!m_orderFlowReady || !m_footprintReady)))
         return(false);
      if(!m_advancedTrendReady || !m_multiTimeframeMAReady)
         return(false);
      SAxAdvancedReading alpha=m_alphaTrend.Read();
      SAxAdvancedReading mfi=m_mfi.Read();
      SAxAdvancedReading slingshot=m_slingshot.Read();
      datetime advancedClosedBar=iTime(m_symbol,PERIOD_H1,1);
      if(!alpha.available || !mfi.available || !slingshot.available ||
         advancedClosedBar<=0 || alpha.barTime!=advancedClosedBar ||
         mfi.barTime!=advancedClosedBar || slingshot.barTime!=advancedClosedBar ||
         alpha.direction!=direction || mfi.direction!=direction ||
         slingshot.direction!=direction)
         return(false);
      if(m_premiumDiscountEnabled)
        {
         SAxPremiumDiscountSnapshot pdH4,pdH1;
         datetime h4Closed=iTime(m_symbol,PERIOD_H4,1);
         datetime h1Closed=iTime(m_symbol,PERIOD_H1,1);
         if(!m_premiumDiscount.Read(PERIOD_H4,pdH4) ||
            !m_premiumDiscount.Read(PERIOD_H1,pdH1) ||
            h4Closed<=0 || h1Closed<=0 ||
            pdH4.lastClosedBarTime!=h4Closed ||
            pdH1.lastClosedBarTime!=h1Closed ||
            (direction==AX_DIR_BUY &&
             (pdH4.zone!=AX_PD_DISCOUNT || pdH1.zone!=AX_PD_DISCOUNT)) ||
            (direction==AX_DIR_SELL &&
             (pdH4.zone!=AX_PD_PREMIUM || pdH1.zone!=AX_PD_PREMIUM)))
            return(false);
        }
      if(m_fvgEnabled)
        {
         SAxFvgReading fvg;
         if(!m_fvg.Read(direction,fvg) || !fvg.available ||
            !fvg.touched || !fvg.priceInside ||
            fvg.direction!=direction || fvg.ageBars<0 ||
            fvg.ageBars>m_fvgMaxAgeBars)
            return(false);
        }
      if(m_orderBlockEnabled)
        {
         SAxOrderBlockReading orderBlock;
         if(!m_orderBlock.Read(orderBlock) || !orderBlock.available ||
            !orderBlock.priceInside || !orderBlock.retested ||
            orderBlock.direction!=direction || orderBlock.ageBars<0 ||
            orderBlock.ageBars>m_orderBlockMaxAgeBars)
            return(false);
        }
      if(m_volumeProfileEnabled)
        {
         double profilePrice=m_market.CurrentMid();
         int profilePosition=m_volumeProfile.Position(profilePrice);
         if(!MathIsValidNumber(profilePrice) || profilePrice<=0.0 ||
            (direction==AX_DIR_BUY && profilePosition!=1) ||
            (direction==AX_DIR_SELL && profilePosition!=-1)) return(false);
        }
      SAxMultiTimeframeMARead mtf=m_multiTimeframeMA.Read();
      datetime mtfClosedBar=iTime(m_symbol,PERIOD_M15,1);
      if(!mtf.available || mtfClosedBar<=0 || mtf.barTime!=mtfClosedBar ||
         mtf.methodsEvaluated<30 ||
         (direction==AX_DIR_BUY && (mtf.bullishVotes<30 || mtf.bearishVotes!=0)) ||
         (direction==AX_DIR_SELL && (mtf.bearishVotes<30 || mtf.bullishVotes!=0)))
         return(false);
      return(m_w1.AllowsDirection(direction) &&
             m_d1.AllowsDirection(direction) &&
             m_h4.AllowsDirection(direction) &&
             m_precision.AllowsDirection(direction));
     }

   bool GetSignal(SAxScore &score) const
     {
      score=m_score;
      return(m_initialized && m_signalReady);
     }
   bool SignalAllowsDirection(const ENUM_AX_DIR direction) const
     {
      if(!m_initialized || !m_signalReady || !AllowsDirection(direction))
         return(false);
      return(m_score.action==direction &&
             m_score.confidence>=m_minConfidenceToEnter);
     }
   // Build an executable entry plan exclusively from this symbol's own
   // quote, regime ATR and broker-normalized market metadata.
   bool BuildEntryPlan(const ENUM_AX_DIR direction,CExitEngine &exitEngine,
                       double &entryPrice,double &stopLoss,double &takeProfit,
                       double &spreadPoints) const
     {
      entryPrice=0.0;
      stopLoss=0.0;
      takeProfit=0.0;
      spreadPoints=0.0;
      if(!SignalAllowsDirection(direction))
         return(false);

      double bid=m_market.CurrentBid();
      double ask=m_market.CurrentAsk();
      double point=m_market.Point();
      if(!MathIsValidNumber(bid) || !MathIsValidNumber(ask) ||
         !MathIsValidNumber(point) || bid<=0.0 || ask<bid || point<=0.0)
         return(false);

      entryPrice=(direction==AX_DIR_BUY)?ask:bid;
      spreadPoints=(ask-bid)/point;
      double atr=m_regime.CurrentAtr();
      if(!MathIsValidNumber(atr) || atr<=0.0)
         return(false);

      exitEngine.ComputeInitialStops(m_market,direction,entryPrice,atr,
                                     stopLoss,takeProfit);
      if(!MathIsValidNumber(stopLoss) || !MathIsValidNumber(takeProfit) ||
         stopLoss<=0.0 || takeProfit<=0.0)
         return(false);
      if((direction==AX_DIR_BUY && (stopLoss>=entryPrice || takeProfit<=entryPrice)) ||
         (direction==AX_DIR_SELL && (stopLoss<=entryPrice || takeProfit>=entryPrice)))
         return(false);
      return(true);
     }

   // Size an opportunity using this context's persistent symbol-owned market data.
   // This prevents portfolio sizing from silently constructing or borrowing another
   // symbol's market-data adapter.
   bool CalculateLotSizeFromMoney(CMultiSymbolRiskRegistry &riskRegistry,
                                  const double entryPrice,const double stopPrice,
                                  const ENUM_AX_DIR direction,const double allowanceMoney,
                                  SAxRiskSizingDecision &decision,double &lotsOut) const
     {
      lotsOut=0.0;
      if(!m_initialized || m_market.Symbol()!=m_symbol)
        {
         decision.rejectionReason="SYMBOL_OWNED_MARKET_CONTEXT_NOT_READY";
         return(false);
        }
      return(riskRegistry.CalculateLotSizeFromMoney(m_symbol,m_market,
                                                     entryPrice,stopPrice,direction,
                                                     allowanceMoney,decision,lotsOut));
     }

   // Evaluate a held position against this symbol's own W1/D1/H4 qualification.
   // Two aligned structures preserve the thesis. A valid neutral read that
   // leaves fewer than two aligned and two opposing structures means trend death.
   // Two-of-three opposition requires macro confirmation; unanimous opposition exits.
   bool EvaluateHoldingExit(const SAxPositionState &state,CExitEngine &exitEngine,
                            const SAxMacroSwingAssessment &macroAssessment,
                            SAxExitDecision &decision) const
     {
      decision.shouldExit=false;
      decision.reason=AX_EXIT_NONE;
      if(!m_initialized || !m_w1Ready || !m_d1Ready || !m_h4Ready ||
         state.ticket==0 || !state.active ||
         (state.dir!=AX_DIR_BUY && state.dir!=AX_DIR_SELL))
         return(false);

      SAxW1Snapshot w1Snapshot=m_w1.Snapshot();
      SAxD1Snapshot d1Snapshot=m_d1.Snapshot();
      ENUM_AX_DIR h4Bias=m_h4.Bias();
      int alignedStructureCount=0;
      int opposingStructureCount=0;
      if(state.dir==AX_DIR_BUY)
        {
         if(w1Snapshot.bias==AX_W1_BULLISH) alignedStructureCount++;
         else if(w1Snapshot.bias==AX_W1_BEARISH) opposingStructureCount++;
         if(d1Snapshot.bias==AX_D1_BULLISH) alignedStructureCount++;
         else if(d1Snapshot.bias==AX_D1_BEARISH) opposingStructureCount++;
         if(h4Bias==AX_DIR_BUY) alignedStructureCount++;
         else if(h4Bias==AX_DIR_SELL) opposingStructureCount++;
        }
      else
        {
         if(w1Snapshot.bias==AX_W1_BEARISH) alignedStructureCount++;
         else if(w1Snapshot.bias==AX_W1_BULLISH) opposingStructureCount++;
         if(d1Snapshot.bias==AX_D1_BEARISH) alignedStructureCount++;
         else if(d1Snapshot.bias==AX_D1_BULLISH) opposingStructureCount++;
         if(h4Bias==AX_DIR_SELL) alignedStructureCount++;
         else if(h4Bias==AX_DIR_BUY) opposingStructureCount++;
        }

      bool macroConfirmsReversal=AxMacroConfirmsStructuralReversal(
         macroAssessment,opposingStructureCount);
      bool trendDied=(alignedStructureCount<2 && opposingStructureCount<2);
      bool unanimousReversal=(opposingStructureCount==3);
      bool macroConfirmedReversal=(opposingStructureCount>=2 && macroConfirmsReversal);
      bool thesisInvalidated=trendDied || unanimousReversal || macroConfirmedReversal;
      decision=exitEngine.Evaluate(state,thesisInvalidated);
      if(!decision.shouldExit && macroConfirmsReversal)
        {
         decision.shouldExit=true;
         decision.reason=AX_EXIT_MACRO_STRUCTURE_REVERSAL;
        }
      return(true);
     }

   string Symbol(void) const { return(m_symbol); }
   bool IsInitialized(void) const { return(m_initialized); }
   bool IsDirectionReady(void) const
     {
      return(m_initialized && m_w1Ready && m_d1Ready &&
             m_h4Ready && m_precisionReady);
     }
   double Bid(void) const { return(m_market.CurrentBid()); }
   double Ask(void) const { return(m_market.CurrentAsk()); }
   double SpreadPoints(void) const { return(m_market.CurrentSpreadPts()); }
   string FailureReason(void) const { return(m_failureReason); }
   string DirectionSummary(void) const
     {
      return(StringFormat("%s | %s | %s | %s",
                          m_w1.Summary(),m_d1.Summary(),
                          m_h4.Summary(),m_failureReason));
     }
  };

#endif // AX_MULTISYMBOL_TREND_CONTEXT_MQH
