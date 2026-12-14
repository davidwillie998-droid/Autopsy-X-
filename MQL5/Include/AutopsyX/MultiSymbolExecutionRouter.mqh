//+------------------------------------------------------------------+
//| MultiSymbolExecutionRouter.mqh                                   |
//| Owns one broker execution adapter per configured portfolio symbol.|
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MULTISYMBOL_EXECUTION_ROUTER_MQH
#define AX_MULTISYMBOL_EXECUTION_ROUTER_MQH

#include "ExecutionEngine.mqh"

// This class isolates CTrade configuration and broker filling policy per
// symbol. It is an execution primitive, not a substitute for the EA's
// per-symbol decision, risk, campaign and recovery contexts.
class CMultiSymbolExecutionRouter
  {
private:
   CExecutionEngine m_engines[];
   string           m_symbols[];
   int              m_count;
   ulong            m_magic;
   bool             m_ready;
   string           m_failureReason;

   int FindSymbol(const string symbol) const
     {
      for(int i=0;i<m_count;i++)
         if(m_symbols[i]==symbol) return(i);
      return(-1);
     }

public:
                     CMultiSymbolExecutionRouter(void)
     {
      m_count=0;
      m_magic=0;
      m_ready=false;
      m_failureReason="NOT_INITIALIZED";
     }

   void Release(void)
     {
      ArrayResize(m_engines,0);
      ArrayResize(m_symbols,0);
      m_count=0;
      m_magic=0;
      m_ready=false;
      m_failureReason="RELEASED";
     }

   bool Init(const string csvSymbols,const ulong magic,
             const int deviationPoints,const int legacyRetries=0)
     {
      Release();
      if(StringLen(csvSymbols)==0 || magic==0 || deviationPoints<0 ||
         legacyRetries<0)
        {
         m_failureReason="INVALID_EXECUTION_ROUTER_CONFIGURATION";
         return(false);
        }

      string tokens[];
      ushort separator=StringGetCharacter(",",0);
      int tokenCount=StringSplit(csvSymbols,separator,tokens);
      if(tokenCount<=0)
        {
         m_failureReason="EMPTY_EXECUTION_ROUTER_SYMBOLS";
         return(false);
        }

      for(int token=0;token<tokenCount;token++)
        {
         string symbol=tokens[token];
         StringTrimLeft(symbol);
         StringTrimRight(symbol);
         if(StringLen(symbol)==0 || FindSymbol(symbol)>=0)
            continue;
         if(!SymbolSelect(symbol,true))
           {
            m_failureReason=StringFormat("EXECUTION_ROUTER_SYMBOL_SELECT_FAILED:%s",symbol);
            Release();
            m_failureReason=StringFormat("EXECUTION_ROUTER_SYMBOL_SELECT_FAILED:%s",symbol);
            return(false);
           }

         int next=m_count+1;
         if(ArrayResize(m_engines,next)!=next ||
            ArrayResize(m_symbols,next)!=next)
           {
            m_failureReason="EXECUTION_ROUTER_ALLOCATION_FAILED";
            Release();
            m_failureReason="EXECUTION_ROUTER_ALLOCATION_FAILED";
            return(false);
           }
         m_symbols[m_count]=symbol;
         if(!m_engines[m_count].Init(symbol,magic,deviationPoints,legacyRetries))
           {
            m_failureReason=StringFormat("EXECUTION_ROUTER_ADAPTER_INIT_FAILED:%s",symbol);
            m_count++;
            Release();
            m_failureReason=StringFormat("EXECUTION_ROUTER_ADAPTER_INIT_FAILED:%s",symbol);
            return(false);
           }
         m_count++;
        }

      if(m_count<=0)
        {
         m_failureReason="NO_EXECUTION_ROUTER_SYMBOLS";
         return(false);
        }
      m_magic=magic;
      m_ready=true;
      m_failureReason="";
      return(true);
     }

   void SetDeviationPoints(const string symbol,const int deviationPoints)
     {
      int index=FindSymbol(symbol);
      if(m_ready && index>=0 && deviationPoints>=0)
         m_engines[index].SetDeviationPoints(deviationPoints);
     }

   bool OpenMarket(const string symbol,const ENUM_AX_DIR direction,const double lots,
                   const double stopLoss,const double takeProfit,const string comment,
                   ulong &ticket,double &fillPrice,string &errorReason,
                   int &latencyMs,double &actualLots,bool &outcomeUncertain,
                   CAxIQ200Telemetry &telemetry,const string decisionId)
     {
      int index=FindSymbol(symbol);
      if(!m_ready || index<0)
        {
         errorReason="SYMBOL_EXECUTION_ADAPTER_NOT_READY";
         outcomeUncertain=false;
         ticket=0;
         fillPrice=0.0;
         latencyMs=0;
         actualLots=0.0;
         return(false);
        }
      return(m_engines[index].OpenMarket(symbol,direction,lots,stopLoss,takeProfit,
                                         comment,ticket,fillPrice,errorReason,
                                         latencyMs,actualLots,outcomeUncertain,
                                         telemetry,decisionId));
     }

   // Reconcile exact broker-retained SL/TP for an asynchronously filled portfolio
   // position. If repair cannot be confirmed, the symbol engine emergency-closes
   // only the exact ticket and reports the result as uncertain for timer recovery.
   bool EnsurePostFillProtection(const string symbol,const ENUM_AX_DIR direction,
                                 const ulong positionTicket,const double expectedSl,
                                 const double expectedTp,bool &outcomeUncertain,
                                 string &errorReason)
     {
      int index=FindSymbol(symbol);
      if(!m_ready || index<0)
        {
         outcomeUncertain=true;
         errorReason="SYMBOL_EXECUTION_ADAPTER_NOT_READY_FOR_POST_FILL_PROTECTION";
         return(false);
        }
      return(m_engines[index].EnsurePostFillProtection(
         symbol,direction,positionTicket,expectedSl,expectedTp,
         outcomeUncertain,errorReason));
     }

   // Async submission returns after the terminal queues the request. It does
   // not return a position ticket and must never be treated as a confirmed fill.
   bool SubmitMarketAsync(const string symbol,const ENUM_AX_DIR direction,
                          const double lots,const double stopLoss,const double takeProfit,
                          const string comment,const string intentId,
                          CMultiSymbolCampaignIntentRegistry &intentRegistry,
                          uint &requestId,bool &outcomeUncertain,string &errorReason)
     {
      int index=FindSymbol(symbol);
      requestId=0;
      outcomeUncertain=false;
      if(!m_ready || index<0)
        {
         errorReason="SYMBOL_EXECUTION_ADAPTER_NOT_READY";
         return(false);
        }
      if(m_magic==0)
        {
         errorReason="EXECUTION_ROUTER_MAGIC_NOT_INITIALIZED";
         return(false);
        }
      return(m_engines[index].SubmitMarketAsync(
         symbol,direction,lots,stopLoss,takeProfit,comment,intentId,
         intentRegistry,requestId,outcomeUncertain,errorReason));
     }

   // Portfolio entry path returns both the live position ticket and the exact
   // broker order ticket needed to bind the durable pre-order intent.
   bool OpenMarketWithOrderTicket(const string symbol,const ENUM_AX_DIR direction,
                   const double lots,const double stopLoss,const double takeProfit,
                   const string comment,ulong &orderTicket,ulong &positionTicket,
                   double &fillPrice,string &errorReason,int &latencyMs,
                   double &actualLots,bool &outcomeUncertain,
                   CAxIQ200Telemetry &telemetry,const string decisionId)
     {
      int index=FindSymbol(symbol);
      if(!m_ready || index<0)
        {
         errorReason="SYMBOL_EXECUTION_ADAPTER_NOT_READY";
         outcomeUncertain=false;
         orderTicket=0;
         positionTicket=0;
         fillPrice=0.0;
         latencyMs=0;
         actualLots=0.0;
         return(false);
        }
      return(m_engines[index].OpenMarketWithOrderTicket(
                symbol,direction,lots,stopLoss,takeProfit,comment,
                orderTicket,positionTicket,fillPrice,errorReason,latencyMs,
                actualLots,outcomeUncertain,telemetry,decisionId));
     }

   // Netting pyramids modify an existing aggregate broker position. Keep
   // that request on the adapter that owns the campaign symbol, never the
   // chart's legacy CExecutionEngine instance.
   bool AddToNettingPosition(const string symbol,const ENUM_AX_DIR direction,
                             const ulong expectedTicket,const ulong expectedPositionId,
                             const double requestedLots,const ulong expectedMagic,
                             const string comment,ulong &positionTicket,
                             ulong &positionId,ulong &orderTicket,
                             double &actualAddLots,double &fillPrice,
                             bool &outcomeUncertain,string &errorReason)
     {
      int index=FindSymbol(symbol);
      if(!m_ready || index<0)
        {
         positionTicket=0;
         positionId=0;
         orderTicket=0;
         actualAddLots=0.0;
         fillPrice=0.0;
         outcomeUncertain=false;
         errorReason="SYMBOL_EXECUTION_ADAPTER_NOT_READY";
         return(false);
        }
      if(expectedMagic!=m_magic)
        {
         positionTicket=0;
         positionId=0;
         orderTicket=0;
         actualAddLots=0.0;
         fillPrice=0.0;
         outcomeUncertain=false;
         errorReason="EXECUTION_ROUTER_MAGIC_MISMATCH";
         return(false);
        }
      return(m_engines[index].AddToNettingPosition(
                symbol,direction,expectedTicket,expectedPositionId,
                requestedLots,expectedMagic,comment,positionTicket,
                positionId,orderTicket,actualAddLots,fillPrice,
                outcomeUncertain,errorReason));
     }

   bool ClosePosition(const string symbol,const ulong ticket,
                      const ulong positionIdentifier,const ulong expectedMagic,
                      string &errorReason,bool &outcomeUncertain)
     {
      int index=FindSymbol(symbol);
      if(!m_ready || index<0)
        {
         errorReason="SYMBOL_EXECUTION_ADAPTER_NOT_READY";
         outcomeUncertain=false;
         return(false);
        }
      return(m_engines[index].ClosePosition(symbol,ticket,positionIdentifier,
                                             expectedMagic,errorReason,outcomeUncertain));
     }

   bool ModifyStopsByTicket(const string symbol,const ulong ticket,
                            const ulong positionIdentifier,const ulong expectedMagic,
                            const double stopLoss,const double takeProfit,
                            string &errorReason)
     {
      int index=FindSymbol(symbol);
      if(!m_ready || index<0)
        {
         errorReason="SYMBOL_EXECUTION_ADAPTER_NOT_READY";
         return(false);
        }
      return(m_engines[index].ModifyStopsByTicket(symbol,ticket,positionIdentifier,
                                                   expectedMagic,stopLoss,takeProfit,
                                                   errorReason));
     }

   int SymbolCount(void) const { return(m_count); }
   bool IsReady(void) const { return(m_ready); }
   bool Contains(const string symbol) const { return(FindSymbol(symbol)>=0); }
   string FailureReason(void) const { return(m_failureReason); }
  };

#endif // AX_MULTISYMBOL_EXECUTION_ROUTER_MQH
