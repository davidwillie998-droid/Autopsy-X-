//+------------------------------------------------------------------+
//| MultiSymbolRiskRegistry.mqh                                      |
//| Owns independent risk-engine state for each portfolio symbol.    |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MULTISYMBOL_RISK_REGISTRY_MQH
#define AX_MULTISYMBOL_RISK_REGISTRY_MQH

#include "RiskEngine.mqh"

class CMultiSymbolRiskRegistry
  {
private:
   CRiskEngine m_engines[];
   string      m_symbols[];
   ulong       m_appliedCloseIdentifiers[];
   string      m_appliedCloseSymbols[];
   int         m_appliedCloseCount;
   ulong       m_appliedOpenIdentifiers[];
   string      m_appliedOpenSymbols[];
   int         m_appliedOpenCount;
   int         m_count;
   bool        m_ready;
   string      m_failureReason;

   int FindSymbol(const string symbol) const
     {
      for(int i=0;i<m_count;i++)
         if(m_symbols[i]==symbol) return(i);
      return(-1);
     }

public:
                     CMultiSymbolRiskRegistry(void)
     {
      m_count=0;
      m_appliedCloseCount=0;
      m_appliedOpenCount=0;
      m_ready=false;
      m_failureReason="NOT_INITIALIZED";
     }

   void Release(void)
     {
      ArrayResize(m_engines,0);
      ArrayResize(m_symbols,0);
      ArrayResize(m_appliedCloseIdentifiers,0);
      ArrayResize(m_appliedCloseSymbols,0);
      ArrayResize(m_appliedOpenIdentifiers,0);
      ArrayResize(m_appliedOpenSymbols,0);
      m_appliedCloseCount=0;
      m_appliedOpenCount=0;
      m_count=0;
      m_ready=false;
      m_failureReason="RELEASED";
     }

   bool Init(const string csvSymbols,
             const double dailyLossLimitPercent,
             const int maxConsecutiveLosses,const int maxFlipsPerDay,
             const int maxTradesPerRollingPeriod,const int rollingPeriodSec,
             const double maxSpreadPts,const double maxSlippagePts,
             const double minFreeMarginPercent,
             const double weeklyLossLimitPercent,const int maxExecutionFailures)
     {
      Release();
      if(StringLen(csvSymbols)==0)
        {
         m_failureReason="EMPTY_RISK_SYMBOL_UNIVERSE";
         return(false);
        }
      string tokens[];
      ushort separator=StringGetCharacter(",",0);
      int tokenCount=StringSplit(csvSymbols,separator,tokens);
      if(tokenCount<=0)
        {
         m_failureReason="INVALID_RISK_SYMBOL_UNIVERSE";
         return(false);
        }
      for(int token=0;token<tokenCount;token++)
        {
         string symbol=tokens[token];
         StringTrimLeft(symbol);
         StringTrimRight(symbol);
         if(StringLen(symbol)==0 || FindSymbol(symbol)>=0)
            continue;
         int next=m_count+1;
         if(ArrayResize(m_engines,next)!=next || ArrayResize(m_symbols,next)!=next)
           {
            m_failureReason="RISK_REGISTRY_ALLOCATION_FAILED";
            Release();
            m_failureReason="RISK_REGISTRY_ALLOCATION_FAILED";
            return(false);
           }
         m_symbols[m_count]=symbol;
         m_engines[m_count].Configure(dailyLossLimitPercent,
                                      maxConsecutiveLosses,maxFlipsPerDay,
                                      maxTradesPerRollingPeriod,rollingPeriodSec,
                                      maxSpreadPts,maxSlippagePts,minFreeMarginPercent,
                                      weeklyLossLimitPercent,maxExecutionFailures);
         m_engines[m_count].OnTickHousekeeping();
         m_count++;
        }
      if(m_count<=0)
        {
         m_failureReason="NO_SYMBOL_RISK_ENGINES";
         return(false);
        }
      m_ready=true;
      m_failureReason="";
      return(true);
     }

   void SetPeriodCashFlows(const datetime dayPeriodStart,const datetime dayCapturedAt,const double dayFlows,
                           const datetime weekPeriodStart,const datetime weekCapturedAt,const double weekFlows,const bool ready)
     {
      if(!m_ready) return;
      for(int i=0;i<m_count;i++) m_engines[i].SetPeriodCashFlows(dayPeriodStart,dayCapturedAt,dayFlows,
                                                                  weekPeriodStart,weekCapturedAt,weekFlows,ready);
     }

   void OnTickHousekeepingAll(void)
     {
      if(!m_ready) return;
      for(int i=0;i<m_count;i++)
         m_engines[i].OnTickHousekeeping();
     }

   bool CalculateLotSizeFromMoney(const string symbol,const CMarketData &market,
                                  const double entryPrice,const double stopPrice,
                                  const ENUM_AX_DIR direction,const double allowanceMoney,
                                  SAxRiskSizingDecision &decision,double &lotsOut) const
     {
      lotsOut=0.0;
      int index=FindSymbol(symbol);
      if(!m_ready || index<0 || market.Symbol()!=symbol)
        {
         decision.rejectionReason="SYMBOL_RISK_CONTEXT_MISMATCH_OR_NOT_READY";
         return(false);
        }
      lotsOut=m_engines[index].CalculateLotSizeFromMoney(market,entryPrice,stopPrice,
                                                          direction,allowanceMoney,decision);
      return(lotsOut>0.0);
     }

   // Symbol-owned overload for portfolio execution. The caller supplies only
   // the candidate symbol and prices; broker volume metadata is loaded for that
   // exact symbol instead of borrowing the chart EA's CMarketData instance.
   // The short-lived adapter is sufficient here because monetary sizing uses
   // live symbol properties, OrderCalcProfit and broker volume normalization.
   bool CalculateLotSizeFromMoney(const string symbol,const double entryPrice,
                                  const double stopPrice,const ENUM_AX_DIR direction,
                                  const double allowanceMoney,
                                  SAxRiskSizingDecision &decision,double &lotsOut) const
     {
      lotsOut=0.0;
      decision.equity=AccountInfoDouble(ACCOUNT_EQUITY);
      decision.baseRiskPercent=0.0;
      decision.riskBudgetMoney=allowanceMoney;
      decision.oneLotStopLossMoney=0.0;
      decision.rawLots=0.0;
      decision.normalizedLots=0.0;
      decision.projectedRiskMoney=0.0;
      decision.projectedRiskPercent=0.0;
      decision.rejectionReason="SYMBOL_MARKET_DATA_NOT_INITIALIZED";

      int index=FindSymbol(symbol);
      if(!m_ready || index<0 || StringLen(symbol)==0)
        {
         decision.rejectionReason="SYMBOL_RISK_CONTEXT_MISMATCH_OR_NOT_READY";
         return(false);
        }

      CMarketData symbolMarket;
      if(!symbolMarket.Init(symbol) || symbolMarket.Symbol()!=symbol)
        {
         decision.rejectionReason="SYMBOL_MARKET_DATA_NOT_INITIALIZED";
         return(false);
        }

      lotsOut=m_engines[index].CalculateLotSizeFromMoney(
         symbolMarket,entryPrice,stopPrice,direction,allowanceMoney,decision);
      return(lotsOut>0.0);
     }

   bool PreTradeAllowed(const string symbol,const double spreadPts,string &reason)
     {
      int index=FindSymbol(symbol);
      if(!m_ready || index<0)
        {
         reason="SYMBOL_RISK_CONTEXT_NOT_READY";
         return(false);
        }
      return(m_engines[index].PreTradeAllowed(spreadPts,reason));
     }

   void RegisterExecutionFailure(const string symbol)
     {
      int index=FindSymbol(symbol);
      if(m_ready && index>=0) m_engines[index].RegisterExecutionFailure();
     }

   void RegisterExecutionSuccess(const string symbol)
     {
      int index=FindSymbol(symbol);
      if(m_ready && index>=0) m_engines[index].RegisterExecutionSuccess();
     }

   void RegisterTradeClosed(const string symbol,const double netProfit)
     {
      int index=FindSymbol(symbol);
      if(m_ready && index>=0) m_engines[index].RegisterTradeClosed(netProfit);
     }

   // Count a broker-confirmed portfolio opening once per stable position
   // identity. Multiple DEAL_ADD callbacks and timer retries must not reset the
   // symbol's execution-failure streak more than once for the same position.
   bool RegisterExecutionSuccessOnce(const string symbol,const ulong positionIdentifier)
     {
      int index=FindSymbol(symbol);
      if(!m_ready || index<0 || positionIdentifier==0)
         return(false);
      for(int i=0;i<m_appliedOpenCount;i++)
         if(m_appliedOpenIdentifiers[i]==positionIdentifier &&
            m_appliedOpenSymbols[i]==symbol)
            return(true);
      int next=m_appliedOpenCount+1;
      if(ArrayResize(m_appliedOpenIdentifiers,next)!=next ||
         ArrayResize(m_appliedOpenSymbols,next)!=next)
         return(false);
      m_engines[index].RegisterExecutionSuccess();
      m_appliedOpenIdentifiers[m_appliedOpenCount]=positionIdentifier;
      m_appliedOpenSymbols[m_appliedOpenCount]=symbol;
      m_appliedOpenCount=next;
      return(true);
     }



   // Apply a broker-confirmed campaign result once per stable position identity.
   // The immutable full-close ledger is replayed after Init on every terminal
   // start, so this in-memory receipt prevents duplicate application during the
   // current process while the durable source remains the liquidation ledger.
   bool RegisterTradeClosedOnce(const string symbol,const ulong positionIdentifier,
                                const double netProfit)
     {
      int index=FindSymbol(symbol);
      if(!m_ready || index<0 || positionIdentifier==0 ||
         !MathIsValidNumber(netProfit))
         return(false);
      for(int i=0;i<m_appliedCloseCount;i++)
         if(m_appliedCloseIdentifiers[i]==positionIdentifier &&
            m_appliedCloseSymbols[i]==symbol)
            return(true);
      int next=m_appliedCloseCount+1;
      if(ArrayResize(m_appliedCloseIdentifiers,next)!=next ||
         ArrayResize(m_appliedCloseSymbols,next)!=next)
         return(false);
      m_engines[index].RegisterTradeClosed(netProfit);
      m_appliedCloseIdentifiers[m_appliedCloseCount]=positionIdentifier;
      m_appliedCloseSymbols[m_appliedCloseCount]=symbol;
      m_appliedCloseCount=next;
      return(true);
     }

   // Startup replay restores only the historical consecutive-loss state.
   // It must not stamp old closes with TimeCurrent() in the rolling trade window.
   bool RestoreTradeClosedOnce(const string symbol,const ulong positionIdentifier,
                               const double netProfit)
     {
      int index=FindSymbol(symbol);
      if(!m_ready || index<0 || positionIdentifier==0 ||
         !MathIsValidNumber(netProfit))
         return(false);
      for(int i=0;i<m_appliedCloseCount;i++)
         if(m_appliedCloseIdentifiers[i]==positionIdentifier &&
            m_appliedCloseSymbols[i]==symbol)
            return(true);
      int next=m_appliedCloseCount+1;
      if(ArrayResize(m_appliedCloseIdentifiers,next)!=next ||
         ArrayResize(m_appliedCloseSymbols,next)!=next)
         return(false);
      m_engines[index].RestoreTradeClosed(netProfit);
      m_appliedCloseIdentifiers[m_appliedCloseCount]=positionIdentifier;
      m_appliedCloseSymbols[m_appliedCloseCount]=symbol;
      m_appliedCloseCount=next;
      return(true);
     }

   void RegisterFlip(const string symbol)
     {
      int index=FindSymbol(symbol);
      if(m_ready && index>=0) m_engines[index].RegisterFlip();
     }

   bool IsKilled(const string symbol) const
     {
      int index=FindSymbol(symbol);
      return(m_ready && index>=0 && m_engines[index].IsKilled());
     }

   void ActivateKillSwitch(const string symbol,const string reason)
     {
      int index=FindSymbol(symbol);
      if(m_ready && index>=0) m_engines[index].ActivateKillSwitch(reason);
     }

   int SymbolCount(void) const { return(m_count); }
   bool IsReady(void) const { return(m_ready); }
   bool Contains(const string symbol) const { return(FindSymbol(symbol)>=0); }
   string FailureReason(void) const { return(m_failureReason); }
  };

#endif // AX_MULTISYMBOL_RISK_REGISTRY_MQH
