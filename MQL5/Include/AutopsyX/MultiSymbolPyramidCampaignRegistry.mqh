//+------------------------------------------------------------------+
//| MultiSymbolPyramidCampaignRegistry.mqh                           |
//| Portfolio owner for symbol-partitioned campaign recovery ledgers.|
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MULTISYMBOL_PYRAMID_CAMPAIGN_REGISTRY_MQH
#define AX_MULTISYMBOL_PYRAMID_CAMPAIGN_REGISTRY_MQH

#include "PyramidCampaignRegistry.mqh"

class CMultiSymbolPyramidCampaignRegistry
  {
private:
   CPyramidCampaignRegistry m_registries[];
   string                   m_symbols[];
   int                      m_count;
   ulong                    m_magic;
   bool                     m_ready;
   bool                     m_persisting;
   string                   m_failureReason;

   int FindSymbol(const string symbol) const
     {
      for(int i=0;i<m_count;i++)
         if(m_symbols[i]==symbol) return(i);
      return(-1);
     }

   int FindOwner(const ulong positionIdentifier) const
     {
      if(positionIdentifier==0) return(-1);
      int owner=-1;
      SAxPyramidCampaignRecord record;
      for(int i=0;i<m_count;i++)
        {
         if(!m_registries[i].Find(positionIdentifier,record))
            continue;
         if(owner>=0) return(-2);
         owner=i;
        }
      return(owner);
     }

public:
                              CMultiSymbolPyramidCampaignRegistry(void)
     {
      m_count=0;
      m_magic=0;
      m_ready=false;
      m_persisting=false;
      m_failureReason="NOT_INITIALIZED";
     }

   bool Init(const string eaName,const string csvSymbols,const ulong magic)
     {
      Deinit();
      m_magic=magic;
      m_failureReason="";
      if(StringLen(eaName)==0 || StringLen(csvSymbols)==0 || magic==0)
        {
         m_failureReason="INVALID_PORTFOLIO_PYRAMID_REGISTRY_IDENTITY";
         return(false);
        }
      string tokens[];
      ushort separator=StringGetCharacter(",",0);
      int tokenCount=StringSplit(csvSymbols,separator,tokens);
      if(tokenCount<=0)
        {
         m_failureReason="EMPTY_PORTFOLIO_PYRAMID_SYMBOLS";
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
         if(ArrayResize(m_registries,next)!=next ||
            ArrayResize(m_symbols,next)!=next)
           {
            m_failureReason="PORTFOLIO_PYRAMID_REGISTRY_ALLOCATION_FAILED";
            return(false);
           }
         m_symbols[m_count]=symbol;
         if(!m_registries[m_count].Init(eaName,symbol,magic) ||
            !m_registries[m_count].IsPersisting())
           {
            m_failureReason=StringFormat("PYRAMID_REGISTRY_INIT_FAILED symbol=%s",symbol);
            m_count++;
            return(false);
           }
         m_count++;
        }
      if(m_count<=0)
        {
         m_failureReason="NO_PORTFOLIO_PYRAMID_REGISTRIES";
         return(false);
        }
      m_ready=true;
      m_persisting=true;
      m_failureReason="";
      return(true);
     }

   bool ReconcileLivePosition(const ulong ticket,bool &recoveredOut)
     {
      recoveredOut=false;
      if(!m_ready || !m_persisting || ticket==0 ||
         !PositionSelectByTicket(ticket))
         return(false);
      string symbol=PositionGetString(POSITION_SYMBOL);
      if((ulong)PositionGetInteger(POSITION_MAGIC)!=m_magic)
         return(false);
      int index=FindSymbol(symbol);
      if(index<0)
        {
         m_failureReason="LIVE_POSITION_SYMBOL_OUTSIDE_CONFIGURED_PORTFOLIO";
         return(false);
        }
      bool ok=m_registries[index].ReconcileLivePosition(ticket,recoveredOut);
      if(!ok || !m_registries[index].IsPersisting())
        {
         m_persisting=false;
         m_failureReason=StringFormat("PYRAMID_POSITION_RECONCILIATION_FAILED symbol=%s",symbol);
         return(false);
        }
      return(true);
     }

   bool Find(const ulong positionIdentifier,SAxPyramidCampaignRecord &recordOut) const
     {
      if(!m_ready) return(false);
      int owner=FindOwner(positionIdentifier);
      return(owner>=0 && m_registries[owner].Find(positionIdentifier,recordOut));
     }

   bool Save(const SAxPyramidCampaignRecord &record)
     {
      if(!m_ready || !m_persisting) return(false);
      int index=FindSymbol(record.symbol);
      if(index<0)
        {
         m_failureReason="PYRAMID_SYMBOL_OUTSIDE_CONFIGURED_PORTFOLIO";
         return(false);
        }
      if(!m_registries[index].Save(record) || !m_registries[index].IsPersisting())
        {
         m_persisting=false;
         m_failureReason=StringFormat("PYRAMID_SAVE_FAILED symbol=%s",record.symbol);
         return(false);
        }
      return(true);
     }

   bool GetAt(const int portfolioIndex,SAxPyramidCampaignRecord &recordOut) const
     {
      if(!m_ready || portfolioIndex<0) return(false);
      int offset=0;
      for(int i=0;i<m_count;i++)
        {
         int localCount=m_registries[i].Count();
         if(portfolioIndex<offset+localCount)
            return(m_registries[i].GetAt(portfolioIndex-offset,recordOut));
         offset+=localCount;
        }
      return(false);
     }

   bool Remove(const ulong positionIdentifier)
     {
      if(!m_ready || !m_persisting) return(false);
      int owner=FindOwner(positionIdentifier);
      if(owner==-2)
        {
         m_failureReason="DUPLICATE_PYRAMID_IDENTIFIER_ACROSS_SYMBOLS";
         m_persisting=false;
         return(false);
        }
      if(owner<0) return(true);
      if(!m_registries[owner].Remove(positionIdentifier) ||
         !m_registries[owner].IsPersisting())
        {
         m_persisting=false;
         m_failureReason="PYRAMID_REMOVE_FAILED";
         return(false);
        }
      return(true);
     }

   void Deinit(void)
     {
      for(int i=0;i<m_count;i++)
         m_registries[i].Deinit();
      ArrayResize(m_registries,0);
      ArrayResize(m_symbols,0);
      m_count=0;
      m_ready=false;
      m_persisting=false;
     }

   int Count(void) const
     {
      int total=0;
      for(int i=0;i<m_count;i++) total+=m_registries[i].Count();
      return(total);
     }

   int SymbolCount(void) const { return(m_count); }
   bool IsPersisting(void) const
     {
      if(!m_ready || !m_persisting) return(false);
      for(int i=0;i<m_count;i++)
         if(!m_registries[i].IsPersisting()) return(false);
      return(true);
     }
   string FailureReason(void) const { return(m_failureReason); }
  };

#endif // AX_MULTISYMBOL_PYRAMID_CAMPAIGN_REGISTRY_MQH
