//+------------------------------------------------------------------+
//| MultiSymbolPortfolioContext.mqh                                  |
//| Owns independent trend contexts for a configured symbol universe.|
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MULTISYMBOL_PORTFOLIO_CONTEXT_MQH
#define AX_MULTISYMBOL_PORTFOLIO_CONTEXT_MQH

#include "MultiSymbolTrendContext.mqh"
#include "MultiSymbolAIOpportunitySelector.mqh"
#include "MultiSymbolRiskRegistry.mqh"

// Read-only scan result. `allowsBuy`/`allowsSell` require both a local score action
// and that symbol's W1/D1/H4/M15, AlphaTrend/MFI/EMA38-62, and unanimous M15/H1/H4 ten-method MA authority; trend-only permissions remain separate.
struct SAxPortfolioSymbolSnapshot
  {
   string symbol;
   bool   initialized;
   bool   directionReady;
   bool   trendAllowsBuy;
   bool   trendAllowsSell;
   bool   signalReady;
   bool   allowsBuy;
   bool   allowsSell;
   SAxScore score;
   double bid;
   double ask;
   double spreadPoints;
   string failureReason;
  };

class CMultiSymbolPortfolioContext
  {
private:
   CMultiSymbolTrendContext m_contexts[];
   string                   m_symbols[];
   int                      m_count;
   int                      m_readyCount;
   bool                     m_initialized;
   string                   m_lastError;

   int FindSymbol(const string symbol) const
     {
      for(int i=0;i<m_count;i++)
         if(m_symbols[i]==symbol) return(i);
      return(-1);
     }

public:
                              CMultiSymbolPortfolioContext(void)
     {
      m_count=0;
      m_readyCount=0;
      m_initialized=false;
      m_lastError="NOT_INITIALIZED";
     }

   void Release(void)
     {
      for(int i=0;i<m_count;i++)
         m_contexts[i].Release();
      ArrayResize(m_contexts,0);
      ArrayResize(m_symbols,0);
      m_count=0;
      m_readyCount=0;
      m_initialized=false;
     }

   bool Init(const string csvSymbols,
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
      string tokens[];
      ushort separator=StringGetCharacter(",",0);
      int tokenCount=StringSplit(csvSymbols,separator,tokens);
      if(tokenCount<=0)
        {
         m_lastError="EMPTY_SYMBOL_UNIVERSE";
         return(false);
        }

      int viableContextCount=0;
      for(int token=0;token<tokenCount;token++)
        {
         string symbol=tokens[token];
         StringTrimLeft(symbol);
         StringTrimRight(symbol);
         if(StringLen(symbol)==0 || FindSymbol(symbol)>=0)
            continue;

         int next=m_count+1;
         if(ArrayResize(m_contexts,next)!=next ||
            ArrayResize(m_symbols,next)!=next)
           {
            m_lastError="PORTFOLIO_CONTEXT_ALLOCATION_FAILED";
            Release();
            return(false);
           }
         m_symbols[m_count]=symbol;
         bool ready=m_contexts[m_count].Init(symbol,precisionTimeframe,
                                              regimeTimeframe,minScoreToAct,minGapToAct,
                                              minConfidenceToEnter,precisionMinBodyRatio,
                                              precisionMinRangeAtr,
                                              precisionCloseLocation,
                                              enablePremiumDiscount,enableFvg,
                                              fvgTimeframe,fvgLookbackBars,
                                              fvgMaxAgeBars,fvgMinGapAtr,
                                              fvgMinBodyRatio,enableOrderBlock,
                                              orderBlockTimeframe,orderBlockLookbackBars,
                                              orderBlockMaxAgeBars,orderBlockOriginSearchBars,
                                              orderBlockMinBodyRatio,
                                              enableVolumeProfile,volumeProfileBars,volumeProfileBinPoints,volumeProfileTimeframe,
                                              enableOrderFlow,footprintBinPoints,footprintImbalanceRatio,
                                              footprintStackedLevels,footprintTimeframe);
         // Init can return false while history is still loading even though the
         // symbol-owned context is valid and can recover on later updates. Keep
         // those contexts. Do not retain a context whose own initialization failed:
         // it cannot update, yet would inflate SymbolCount and misstate the universe.
         bool contextInitialized=m_contexts[m_count].IsInitialized();
         if(contextInitialized)
            viableContextCount++;
         if(!ready)
            PrintFormat("FLIPDEMON MULTI-SYMBOL CONTEXT NOT READY symbol=%s initialized=%s reason=%s",
                        symbol,contextInitialized?"yes":"no",
                        m_contexts[m_count].FailureReason());
         if(!contextInitialized)
           {
            m_contexts[m_count].Release();
            m_symbols[m_count]="";
            PrintFormat("FLIPDEMON MULTI-SYMBOL CONTEXT EXCLUDED: symbol=%s could not initialize; it will not be counted as an active portfolio context.",
                        symbol);
            continue;
           }
         m_count++;
        }

      if(m_count<=0)
        {
         m_lastError="NO_VALID_SYMBOLS_IN_UNIVERSE";
         return(false);
        }
      if(viableContextCount<=0)
        {
         m_lastError="NO_INITIALIZED_SYMBOL_CONTEXTS";
         Release();
         m_lastError="NO_INITIALIZED_SYMBOL_CONTEXTS";
         return(false);
        }
      m_initialized=true;
      m_lastError="";
      UpdateAll(true);
      return(true);
     }

   int UpdateAll(const bool force=false)
     {
      if(!m_initialized) return(0);
      m_readyCount=0;
      for(int i=0;i<m_count;i++)
        {
         if(m_contexts[i].Update(force))
            m_readyCount++;
        }
      return(m_readyCount);
     }

   bool AllowsDirection(const string symbol,const ENUM_AX_DIR direction) const
     {
      int index=FindSymbol(symbol);
      if(index<0) return(false);
      return(m_contexts[index].AllowsDirection(direction));
     }

   // Entry authority includes this symbol's own signal action and confidence,
   // not merely its higher-timeframe trend permission.
   bool SignalAllowsDirection(const string symbol,const ENUM_AX_DIR direction) const
     {
      int index=FindSymbol(symbol);
      if(index<0) return(false);
      return(m_contexts[index].SignalAllowsDirection(direction));
     }

   // Resolve a symbol-owned quote, ATR and protective stop plan through
   // the registered context. No chart-symbol market data is consulted.
   bool BuildEntryPlan(const string symbol,const ENUM_AX_DIR direction,
                       CExitEngine &exitEngine,double &entryPrice,
                       double &stopLoss,double &takeProfit,
                       double &spreadPoints) const
     {
      entryPrice=0.0;
      stopLoss=0.0;
      takeProfit=0.0;
      spreadPoints=0.0;
      int index=FindSymbol(symbol);
      if(index<0 || !m_initialized)
         return(false);
      return(m_contexts[index].BuildEntryPlan(direction,exitEngine,
                                               entryPrice,stopLoss,
                                               takeProfit,spreadPoints));
     }

   // Route holding-exit evaluation to the context that owns the position symbol.
   bool EvaluateHoldingExit(const string symbol,const SAxPositionState &state,
                            CExitEngine &exitEngine,
                            const SAxMacroSwingAssessment &macroAssessment,
                            SAxExitDecision &decision) const
     {
      decision.shouldExit=false;
      decision.reason=AX_EXIT_NONE;
      int index=FindSymbol(symbol);
      if(index<0 || !m_initialized)
         return(false);
      return(m_contexts[index].EvaluateHoldingExit(state,exitEngine,
                                                     macroAssessment,decision));
     }

   bool IsSymbolReady(const string symbol) const
     {
      int index=FindSymbol(symbol);
      if(index<0) return(false);
      return(m_contexts[index].IsDirectionReady());
     }

   bool GetSymbolAt(const int index,string &symbol,bool &ready) const
     {
      if(index<0 || index>=m_count) return(false);
      symbol=m_symbols[index];
      ready=m_contexts[index].IsDirectionReady();
      return(true);
     }

   bool GetSnapshotAt(const int index,SAxPortfolioSymbolSnapshot &snapshot) const
     {
      snapshot.symbol="";
      snapshot.initialized=false;
      snapshot.directionReady=false;
      snapshot.trendAllowsBuy=false;
      snapshot.trendAllowsSell=false;
      snapshot.signalReady=false;
      snapshot.allowsBuy=false;
      snapshot.allowsSell=false;
      ZeroMemory(snapshot.score);
      snapshot.bid=0.0;
      snapshot.ask=0.0;
      snapshot.spreadPoints=0.0;
      snapshot.failureReason="INVALID_SYMBOL_INDEX";
      if(index<0 || index>=m_count) return(false);
      snapshot.symbol=m_symbols[index];
      snapshot.initialized=m_contexts[index].IsInitialized();
      snapshot.directionReady=m_contexts[index].IsDirectionReady();
      snapshot.trendAllowsBuy=m_contexts[index].AllowsDirection(AX_DIR_BUY);
      snapshot.trendAllowsSell=m_contexts[index].AllowsDirection(AX_DIR_SELL);
      snapshot.signalReady=m_contexts[index].GetSignal(snapshot.score);
      snapshot.allowsBuy=m_contexts[index].SignalAllowsDirection(AX_DIR_BUY);
      snapshot.allowsSell=m_contexts[index].SignalAllowsDirection(AX_DIR_SELL);
      snapshot.bid=m_contexts[index].Bid();
      snapshot.ask=m_contexts[index].Ask();
      snapshot.spreadPoints=m_contexts[index].SpreadPoints();
      snapshot.failureReason=m_contexts[index].FailureReason();
      return(true);
     }

   bool GetSnapshot(const string symbol,SAxPortfolioSymbolSnapshot &snapshot) const
     {
      int index=FindSymbol(symbol);
      if(index<0)
        {
         snapshot.symbol=symbol;
         snapshot.initialized=false;
         snapshot.directionReady=false;
         snapshot.trendAllowsBuy=false;
         snapshot.trendAllowsSell=false;
         snapshot.signalReady=false;
         snapshot.allowsBuy=false;
         snapshot.allowsSell=false;
         ZeroMemory(snapshot.score);
         snapshot.bid=0.0;
         snapshot.ask=0.0;
         snapshot.spreadPoints=0.0;
         snapshot.failureReason="SYMBOL_NOT_IN_CONFIGURED_PORTFOLIO";
         return(false);
        }
      return(GetSnapshotAt(index,snapshot));
     }

   // Return every currently eligible symbol in deterministic AI rank order.
   // This is ranking only; each candidate still needs independent risk and broker preflight.
   int GetRankedOpportunities(SAxAIOpportunity &opportunities[],
                              const int maximumSignalAgeSeconds=120) const
     {
      CMultiSymbolAIOpportunitySelector selector;
      selector.Reset();
      datetime now=TimeCurrent();
      for(int i=0;i<m_count;i++)
        {
         SAxPortfolioSymbolSnapshot snapshot;
         if(!GetSnapshotAt(i,snapshot))
            continue;
         selector.Consider(snapshot.symbol,snapshot.score,
                           snapshot.initialized,snapshot.directionReady,
                           snapshot.signalReady,snapshot.allowsBuy,
                           snapshot.allowsSell,snapshot.trendAllowsBuy,
                           snapshot.trendAllowsSell,snapshot.bid,
                           snapshot.ask,now,maximumSignalAgeSeconds);
        }

      int candidateCount=selector.Count();
      if(candidateCount<=0)
        {
         if(ArrayResize(opportunities,0)<0)
            Print("FLIPDEMON AI SELECTOR: could not clear an empty ranked opportunity result.");
         return(0);
        }
      if(ArrayResize(opportunities,candidateCount)!=candidateCount)
         return(0);
      for(int rank=0;rank<candidateCount;rank++)
         if(!selector.GetAt(rank,opportunities[rank]))
           {
            ArrayResize(opportunities,0);
            return(0);
           }
      return(candidateCount);
     }

   // Compatibility accessor for callers that only need the top-ranked signal.
   bool SelectBestOpportunity(SAxAIOpportunity &opportunity,
                              const int maximumSignalAgeSeconds=120) const
     {
      CMultiSymbolAIOpportunitySelector selector;
      selector.Reset();
      datetime now=TimeCurrent();
      for(int i=0;i<m_count;i++)
        {
         SAxPortfolioSymbolSnapshot snapshot;
         if(!GetSnapshotAt(i,snapshot))
            continue;
         selector.Consider(snapshot.symbol,snapshot.score,
                           snapshot.initialized,snapshot.directionReady,
                           snapshot.signalReady,snapshot.allowsBuy,
                           snapshot.allowsSell,snapshot.trendAllowsBuy,
                           snapshot.trendAllowsSell,snapshot.bid,
                           snapshot.ask,now,maximumSignalAgeSeconds);
        }
      return(selector.GetBest(opportunity));
     }

   // Keep sizing on the same symbol-owned market context used to create
   // the selected signal and protective-stop plan.
   bool CalculateLotSizeFromMoney(CMultiSymbolRiskRegistry &riskRegistry,
                                  const string symbol,const double entryPrice,
                                  const double stopPrice,const ENUM_AX_DIR direction,
                                  const double allowanceMoney,
                                  SAxRiskSizingDecision &decision,double &lotsOut) const
     {
      lotsOut=0.0;
      int index=FindSymbol(symbol);
      if(!m_initialized || index<0)
        {
         decision.rejectionReason="PORTFOLIO_SYMBOL_CONTEXT_NOT_READY";
         return(false);
        }
      return(m_contexts[index].CalculateLotSizeFromMoney(
                riskRegistry,entryPrice,stopPrice,direction,allowanceMoney,
                decision,lotsOut));
     }

   bool ContainsSymbol(const string symbol) const { return(FindSymbol(symbol)>=0); }
   int SymbolCount(void) const { return(m_count); }
   int ReadyCount(void) const { return(m_readyCount); }
   bool IsInitialized(void) const { return(m_initialized); }
   string LastError(void) const { return(m_lastError); }
  };

#endif // AX_MULTISYMBOL_PORTFOLIO_CONTEXT_MQH
