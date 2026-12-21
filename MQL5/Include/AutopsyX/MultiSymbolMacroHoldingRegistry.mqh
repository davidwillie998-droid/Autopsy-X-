//+------------------------------------------------------------------+
//| MultiSymbolMacroHoldingRegistry.mqh                              |
//| Independent, symbol-keyed macro evidence adapters.               |
//| Advisory only. Structural exit authority remains unchanged.      |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MULTISYMBOL_MACRO_HOLDING_REGISTRY_MQH
#define AX_MULTISYMBOL_MACRO_HOLDING_REGISTRY_MQH

#include <AutopsyX/MacroSwingBridgeAdapter.mqh>

class CMultiSymbolMacroHoldingRegistry
  {
private:
   CMacroSwingBridgeAdapter m_adapters[];
   string                   m_symbols[];
   int                      m_count;
   int                      m_nextRefreshIndex;
   bool                     m_configured;
   string                   m_lastError;

   int FindSymbol(const string symbol) const
     {
      for(int i=0;i<m_count;i++)
         if(m_symbols[i]==symbol) return(i);
      return(-1);
     }

public:
   CMultiSymbolMacroHoldingRegistry(void)
     {
      m_count=0;
      m_nextRefreshIndex=0;
      m_configured=false;
      m_lastError="NOT_CONFIGURED";
     }

   void Release(void)
     {
      ArrayResize(m_adapters,0);
      ArrayResize(m_symbols,0);
      m_count=0;
      m_nextRefreshIndex=0;
      m_configured=false;
      m_lastError="RELEASED";
     }

   bool Configure(const string csvSymbols,const string baseUrl,
                  const string bridgeKey,const int timeoutMs,
                  const int maxAgeSeconds,const int minSamples,
                  const double minConfidence)
     {
      Release();
      if(baseUrl=="" && bridgeKey=="")
        {
         m_lastError="MACRO_BRIDGE_CREDENTIALS_NOT_CONFIGURED";
         return(true);
        }
      if(baseUrl=="" || bridgeKey=="")
        {
         m_lastError="INCOMPLETE_MACRO_BRIDGE_CREDENTIALS";
         return(false);
        }
      string tokens[];
      ushort separator=StringGetCharacter(",",0);
      int tokenCount=StringSplit(csvSymbols,separator,tokens);
      if(tokenCount<=0)
        {
         m_lastError="EMPTY_MACRO_SYMBOL_UNIVERSE";
         return(false);
        }
      for(int token=0;token<tokenCount;token++)
        {
         string symbol=tokens[token];
         StringTrimLeft(symbol);
         StringTrimRight(symbol);
         if(symbol=="" || FindSymbol(symbol)>=0)
            continue;
         int next=m_count+1;
         if(ArrayResize(m_adapters,next)!=next ||
            ArrayResize(m_symbols,next)!=next)
           {
            Release();
            m_lastError="MACRO_SYMBOL_REGISTRY_ALLOCATION_FAILED";
            return(false);
           }
         if(!m_adapters[m_count].Configure(baseUrl,bridgeKey,timeoutMs,
                                           maxAgeSeconds,minSamples,
                                           minConfidence))
           {
            m_lastError="MACRO_ADAPTER_CONFIGURATION_FAILED:"+symbol+":"+
                        m_adapters[m_count].Reason();
            Release();
            return(false);
           }
         m_symbols[m_count]=symbol;
         m_count++;
        }
      if(m_count<=0)
        {
         m_lastError="NO_MACRO_SYMBOL_ADAPTERS_CONFIGURED";
         return(false);
        }
      m_configured=true;
      m_lastError="CONFIGURED";
      return(true);
     }

   int RefreshDue(const datetime now,const int refreshSeconds)
     {
      if(!m_configured || now<=0 || refreshSeconds<=0 || m_count<=0)
         return(0);

      // WebRequest is synchronous in MQL5. Refresh at most one symbol per
      // timer invocation so a large watchlist cannot serialize N network
      // timeouts into one long terminal event. The cursor prevents starvation.
      int start=(m_nextRefreshIndex%m_count);
      for(int offset=0;offset<m_count;offset++)
        {
         int index=(start+offset)%m_count;
         datetime lastFetch=m_adapters[index].LastFetch();
         if(lastFetch>0 && now>=lastFetch &&
            now-lastFetch<refreshSeconds)
            continue;

         m_nextRefreshIndex=(index+1)%m_count;
         if(m_adapters[index].Refresh(m_symbols[index],now))
            return(1);

         PrintFormat("AUTOPSY X MACRO HOLDING: symbol=%s refresh unavailable (%s). Missing or stale evidence stays neutral.",
                     m_symbols[index],m_adapters[index].Reason());
         return(0);
        }
      return(0);
     }

   bool Evaluate(const string symbol,const int swingDirection,
                 const datetime asOf,
                 SAxMacroSwingAssessment &assessment) const
     {
      int index=FindSymbol(symbol);
      if(!m_configured || index<0)
         return(false);
      return(m_adapters[index].Evaluate(swingDirection,asOf,assessment));
     }

   bool ContainsSymbol(const string symbol) const
     {
      return(FindSymbol(symbol)>=0);
     }

   int SymbolCount(void) const { return(m_count); }
   bool IsConfigured(void) const { return(m_configured); }
   string LastError(void) const { return(m_lastError); }
  };

#endif // AX_MULTISYMBOL_MACRO_HOLDING_REGISTRY_MQH
