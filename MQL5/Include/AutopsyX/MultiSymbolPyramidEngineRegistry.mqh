//+------------------------------------------------------------------+
//| MultiSymbolPyramidEngineRegistry.mqh                             |
//| Owns independent completed-bar trend and ATR engines per symbol. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MULTISYMBOL_PYRAMID_ENGINE_REGISTRY_MQH
#define AX_MULTISYMBOL_PYRAMID_ENGINE_REGISTRY_MQH

#include "PyramidEngine.mqh"

class CMultiSymbolPyramidEngineRegistry
  {
private:
   CPyramidEngine m_engines[];
   string         m_symbols[];
   int            m_count;
   bool           m_ready;
   string         m_failureReason;

   int FindSymbol(const string symbol) const
     {
      for(int i=0;i<m_count;i++)
         if(m_symbols[i]==symbol) return(i);
      return(-1);
     }

public:
                     CMultiSymbolPyramidEngineRegistry(void)
     {
      m_count=0;
      m_ready=false;
      m_failureReason="NOT_INITIALIZED";
     }

   void Release(void)
     {
      for(int i=0;i<m_count;i++)
         m_engines[i].Release();
      ArrayResize(m_engines,0);
      ArrayResize(m_symbols,0);
      m_count=0;
      m_ready=false;
      m_failureReason="RELEASED";
     }

   bool Init(const string csvSymbols,const ENUM_TIMEFRAMES timeframe,
             const ENUM_MA_METHOD method,const int period)
     {
      Release();
      if(StringLen(csvSymbols)==0 || period<2)
        {
         m_failureReason="INVALID_MULTISYMBOL_PYRAMID_ENGINE_CONFIGURATION";
         return(false);
        }

      string tokens[];
      ushort separator=StringGetCharacter(",",0);
      int tokenCount=StringSplit(csvSymbols,separator,tokens);
      if(tokenCount<=0)
        {
         m_failureReason="EMPTY_MULTISYMBOL_PYRAMID_ENGINE_UNIVERSE";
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
            m_failureReason=StringFormat("PYRAMID_ENGINE_SYMBOL_SELECT_FAILED:%s",symbol);
            Release();
            m_failureReason=StringFormat("PYRAMID_ENGINE_SYMBOL_SELECT_FAILED:%s",symbol);
            return(false);
           }

         int next=m_count+1;
         if(ArrayResize(m_engines,next)!=next ||
            ArrayResize(m_symbols,next)!=next)
           {
            m_failureReason="MULTISYMBOL_PYRAMID_ENGINE_ALLOCATION_FAILED";
            Release();
            m_failureReason="MULTISYMBOL_PYRAMID_ENGINE_ALLOCATION_FAILED";
            return(false);
           }
         m_symbols[m_count]=symbol;
         if(!m_engines[m_count].Init(symbol,timeframe,method,period))
           {
            m_failureReason=StringFormat("PYRAMID_ENGINE_INIT_FAILED:%s",symbol);
            m_count++;
            Release();
            m_failureReason=StringFormat("PYRAMID_ENGINE_INIT_FAILED:%s",symbol);
            return(false);
           }
         m_count++;
        }

      if(m_count<=0)
        {
         m_failureReason="NO_MULTISYMBOL_PYRAMID_ENGINES";
         return(false);
        }
      m_ready=true;
      m_failureReason="";
      return(true);
     }

   bool ReadClosedTrend(const string symbol,ENUM_AX_DIR &direction,
                        bool &crossed) const
     {
      direction=AX_DIR_NONE;
      crossed=false;
      int index=FindSymbol(symbol);
      if(!m_ready || index<0) return(false);
      return(m_engines[index].ReadClosedTrend(symbol,direction,crossed));
     }

   bool ReadClosedAtr(const string symbol,double &atrOut) const
     {
      atrOut=0.0;
      int index=FindSymbol(symbol);
      if(!m_ready || index<0) return(false);
      return(m_engines[index].ReadClosedAtr(atrOut));
     }

   bool TierTriggerReached(const string symbol,const ENUM_AX_DIR direction,
                           const ENUM_AX_PYRAMID_TRIGGER trigger,
                           const double lastTierEntry,const double currentBid,
                           const double currentAsk,const double requiredGap,
                           const double lastClosedBarClose) const
     {
      int index=FindSymbol(symbol);
      if(!m_ready || index<0) return(false);
      return(m_engines[index].TierTriggerReached(
                direction,trigger,lastTierEntry,currentBid,currentAsk,
                requiredGap,lastClosedBarClose));
     }

   double CalculateTierVolume(const string symbol,const double firstTierLots,
                              const int tier,const ENUM_AX_PYRAMID_LOT_MODE mode,
                              const double multiplier,const double incrementLots,
                              const string customMultipliers) const
     {
      int index=FindSymbol(symbol);
      if(!m_ready || index<0) return(0.0);
      return(m_engines[index].CalculateTierVolume(
                firstTierLots,tier,mode,multiplier,incrementLots,
                customMultipliers));
     }

   bool Contains(const string symbol) const { return(FindSymbol(symbol)>=0); }
   int SymbolCount(void) const { return(m_count); }
   bool IsReady(void) const { return(m_ready); }
   string FailureReason(void) const { return(m_failureReason); }
  };

#endif // AX_MULTISYMBOL_PYRAMID_ENGINE_REGISTRY_MQH
