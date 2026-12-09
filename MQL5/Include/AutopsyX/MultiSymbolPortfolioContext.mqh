//+------------------------------------------------------------------+
//| MultiSymbolPortfolioContext.mqh                                  |
//| Owns independent trend contexts for a configured symbol universe.|
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MULTISYMBOL_PORTFOLIO_CONTEXT_MQH
#define AX_MULTISYMBOL_PORTFOLIO_CONTEXT_MQH

#include "MultiSymbolTrendContext.mqh"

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
             const double precisionMinBodyRatio,
             const double precisionMinRangeAtr,
             const double precisionCloseLocation)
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
                                              precisionMinBodyRatio,
                                              precisionMinRangeAtr,
                                              precisionCloseLocation);
         if(!ready)
            PrintFormat("FLIPDEMON MULTI-SYMBOL CONTEXT UNAVAILABLE symbol=%s reason=%s",
                        symbol,m_contexts[m_count].FailureReason());
         m_count++;
        }

      if(m_count<=0)
        {
         m_lastError="NO_VALID_SYMBOLS_IN_UNIVERSE";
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

   int SymbolCount(void) const { return(m_count); }
   int ReadyCount(void) const { return(m_readyCount); }
   bool IsInitialized(void) const { return(m_initialized); }
   string LastError(void) const { return(m_lastError); }
  };

#endif // AX_MULTISYMBOL_PORTFOLIO_CONTEXT_MQH
