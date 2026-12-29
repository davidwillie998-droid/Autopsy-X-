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
#include "StructuralMomentumIntelligence.mqh"
#include "ExitEngine.mqh"
#include "MultiSymbolRiskRegistry.mqh"
#include "AdvancedTrendSuite.mqh"
#include "MacroSwingHoldingIntelligence.mqh"
#include "UltraFastCognitiveEngine.mqh"
#include "FastTickCapture.mqh"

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
   CUltraFastCognitiveEngine     m_fastCognition;
   CFastTickCapture              m_fastTickCapture;
   long                          m_lastFastPollTimeMsc;
   double                        m_lastFastBid;
   double                        m_lastFastAsk;
   double                        m_lastFastLast;
   ulong                         m_lastFastVolume;
   uint                          m_lastFastFlags;
   CLiquidityEngine              m_liquidity;
   CRegimeEngine                 m_regime;
   CSignalScorer                 m_scorer;
   CStructuralMomentumIntelligence m_structuralMomentum;
   bool                           m_structuralReady;
   bool                           m_structuralRequired;
   double                         m_structuralMomentumScoreWeight;
   CAlphaTrendEngine              m_alphaTrend;
   CMFIEngine                     m_mfi;
   CSlingshotEMAEngine            m_slingshot;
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
      m_lastFastPollTimeMsc=0;
      m_lastFastBid=0.0;
      m_lastFastAsk=0.0;
      m_lastFastLast=0.0;
      m_lastFastVolume=0;
      m_lastFastFlags=0;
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
      m_lastAdvancedTrendBar=0;
      m_structuralReady=false;
      m_structuralRequired=false;
      m_structuralMomentumScoreWeight=6.0;
      m_failureReason="NOT_INITIALIZED";
     }

   bool Init(const string symbol,
             const ENUM_TIMEFRAMES precisionTimeframe,
             const ENUM_TIMEFRAMES regimeTimeframe,
             const ENUM_TIMEFRAMES structuralMomentumTimeframe,
             const double minScoreToAct,
             const double minGapToAct,
             const double minConfidenceToEnter,
             const double precisionMinBodyRatio,
             const double precisionMinRangeAtr,
             const double precisionCloseLocation,
             const bool captureFastTicks=false,
             const long captureMagic=0,
             const bool enableStructuralMomentum=true,
             const double structuralMomentumScoreWeight=6.0)
     {
      Release();
      if(StringLen(symbol)==0 || !SymbolSelect(symbol,true))
        {
         m_failureReason="SYMBOL_SELECTION_FAILED";
         return(false);
        }
      m_symbol=symbol;
      // Establish the symbol's market-data context before opening an
      // observational capture stream. A failed market initialization must not
      // leave a file handle or an empty capture artifact behind.
      if(!m_market.Init(m_symbol))
        {
         m_failureReason="MARKET_DATA_INIT_FAILED";
         return(false);
        }
      if(captureFastTicks && !m_fastTickCapture.Init(m_symbol,captureMagic,true))
         PrintFormat("AUTOPSY X FAST TICK CAPTURE: unavailable for %s (%s); cognition remains active.",m_symbol,m_fastTickCapture.LastError());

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
      m_structuralRequired=enableStructuralMomentum;
      m_structuralMomentumScoreWeight=(MathIsValidNumber(structuralMomentumScoreWeight) ?
         AxClampD(structuralMomentumScoreWeight,0.0,6.0) : 0.0);
      m_structuralReady=(enableStructuralMomentum &&
                         m_structuralMomentum.Init(m_symbol,structuralMomentumTimeframe,false));
      if(enableStructuralMomentum && !m_structuralReady)
         PrintFormat("FLIPDEMON STRUCTURAL MOMENTUM UNAVAILABLE symbol=%s; base signal analysis continues.",m_symbol);
      m_liquidityReady=m_liquidity.Init(m_symbol,regimeTimeframe);
      // Symbol-owned advanced trend evidence. Use completed H1 bars and the
      // same defaults exposed by the chart-bound advanced trend suite.
      bool alphaReady=m_alphaTrend.Init(m_symbol,PERIOD_H1,14,1.0);
      bool mfiReady=m_mfi.Init(m_symbol,PERIOD_H1,14);
      bool slingshotReady=m_slingshot.Init(m_symbol,PERIOD_H1,38,62);
      m_advancedTrendReady=(alphaReady && mfiReady && slingshotReady);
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
      m_structuralMomentum.Release();
      m_structuralReady=false;
      m_structuralRequired=false;
      m_advancedTrendReady=false;
      m_lastAdvancedTrendBar=0;
      m_regime.Deinit();
      m_momentum.Clear();
      m_microstructure.Clear();
      m_fastCognition.Reset();
      m_fastTickCapture.Deinit();
      m_lastFastPollTimeMsc=0;
      m_lastFastBid=0.0;
      m_lastFastAsk=0.0;
      m_lastFastLast=0.0;
      m_lastFastVolume=0;
      m_lastFastFlags=0;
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
      // Structural momentum has its own clock. Update() self-throttles on its
      // completed bar, independently of the regime timeframe selected above.
      if(m_structuralReady) m_structuralMomentum.Update();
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
         m_momentum.Update(m_market);
         m_microstructure.Update(m_symbol,m_market,m_momentum);
         if(m_liquidityReady)
            m_liquidity.UpdateTick(m_market.CurrentBid(),m_market.CurrentAsk(),
                                   m_momentum.DisplacementPts(),m_market.Point());
        }
      m_w1Ready=m_w1.Update(force);
      m_d1Ready=m_d1.Update(force);
      m_h4Ready=m_h4.Update(force);
      // PrecisionEntryEngine reads only completed bars in AllowsDirection().
      m_precisionReady=m_precision.Ready();
      m_signalReady=false;
      if(m_regimeReady && m_liquidityReady)
        {
         m_score=m_scorer.Evaluate(m_market,m_momentum,m_microstructure,m_liquidity,m_regime);
         if(m_structuralReady) m_structuralMomentum.ApplyConfirmation(m_score,m_structuralMomentumScoreWeight);
         m_signalReady=(m_market.Count()>=5 && m_regime.TradingAllowed());
        }
      // Enabled structural momentum is a required confirmation, not a best-effort
      // score bonus. Keep analysis running, but suppress this symbol's entry signal
      // until a current completed-bar snapshot exists.
      if(m_structuralRequired &&
         (!m_structuralReady || !m_structuralMomentum.IsCurrent()))
        {
         m_signalReady=false;
         m_failureReason="STRUCTURAL_MOMENTUM_SNAPSHOT_UNAVAILABLE_OR_STALE";
         return(false);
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
         !m_h4Ready || !m_precisionReady)
         return(false);
      if(!m_advancedTrendReady)
         return(false);
      SAxAdvancedReading alpha=m_alphaTrend.Read();
      SAxAdvancedReading mfi=m_mfi.Read();
      SAxAdvancedReading slingshot=m_slingshot.Read();
      if(!alpha.available || !mfi.available || !slingshot.available ||
         slingshot.direction!=direction ||
         (alpha.direction!=AX_DIR_NONE && alpha.direction!=direction) ||
         (mfi.direction!=AX_DIR_NONE && mfi.direction!=direction))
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

   bool PollFastCognition(void)
     {
      if(!m_initialized) return(false);
      MqlTick symbolTick;
      if(!SymbolInfoTick(m_symbol,symbolTick))
         return(false);
      double symbolPoint=SymbolInfoDouble(m_symbol,SYMBOL_POINT);
      if(symbolPoint<=0.0)
         return(false);
      return(ObserveFastTick(symbolTick,symbolPoint));
     }

   bool ObserveFastTick(const MqlTick &tick,const double point)
     {
      if(tick.time_msc<=0 || tick.time_msc<m_lastFastPollTimeMsc ||
         point<=0.0)
         return(false);
      if(tick.time_msc==m_lastFastPollTimeMsc &&
         tick.bid==m_lastFastBid && tick.ask==m_lastFastAsk &&
         tick.last==m_lastFastLast && tick.volume==m_lastFastVolume &&
         tick.flags==m_lastFastFlags)
         return(false);
      ulong observedUs=GetMicrosecondCount();
      if(!m_fastCognition.Observe(tick,point,observedUs))
         return(false);
      m_fastTickCapture.Enqueue(tick,point,observedUs);
      m_lastFastPollTimeMsc=tick.time_msc;
      m_lastFastBid=tick.bid;
      m_lastFastAsk=tick.ask;
      m_lastFastLast=tick.last;
      m_lastFastVolume=tick.volume;
      m_lastFastFlags=tick.flags;
      return(true);
     }

   int FlushFastTickCapture(const int maxRows=128)
     {
      return(m_fastTickCapture.Flush(maxRows));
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
   bool GetFastCognitiveState(SAxFastCognitiveState &state) const
     {
      return(m_fastCognition.GetState(state));
     }
   string FailureReason(void) const { return(m_failureReason); }
   string DirectionSummary(void) const
     {
      return(StringFormat("%s | %s | %s | %s",
                          m_w1.Summary(),m_d1.Summary(),
                          m_h4.Summary(),m_failureReason));
     }
  };

#endif // AX_MULTISYMBOL_TREND_CONTEXT_MQH
