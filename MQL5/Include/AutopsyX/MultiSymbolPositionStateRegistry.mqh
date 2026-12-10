//+------------------------------------------------------------------+
//| MultiSymbolPositionStateRegistry.mqh                             |
//| Owns one identity-scoped durable position ledger per portfolio   |
//| symbol. Existing per-symbol files remain the migration boundary. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MULTISYMBOL_POSITION_STATE_REGISTRY_MQH
#define AX_MULTISYMBOL_POSITION_STATE_REGISTRY_MQH

#include "PositionStateRegistry.mqh"

class CMultiSymbolPositionStateRegistry
  {
private:
   CPositionStateRegistry m_registries[];
   string                 m_symbols[];
   int                    m_count;
   ulong                  m_magic;
   bool                   m_ready;
   bool                   m_persisting;
   string                 m_failureReason;

   int FindSymbol(const string symbol) const
     {
      for(int i=0;i<m_count;i++)
         if(m_symbols[i]==symbol) return(i);
      return(-1);
     }

public:
                              CMultiSymbolPositionStateRegistry(void)
     {
      m_count=0;
      m_magic=0;
      m_ready=false;
      m_persisting=false;
      m_failureReason="NOT_INITIALIZED";
     }

   bool Init(const string eaName,const string csvSymbols,const ulong magic)
     {
      m_count=0;
      m_magic=0;
      m_ready=false;
      m_persisting=false;
      m_failureReason="";
      ArrayResize(m_registries,0);
      ArrayResize(m_symbols,0);
      if(StringLen(eaName)==0 || StringLen(csvSymbols)==0 || magic==0)
        {
         m_failureReason="INVALID_PORTFOLIO_REGISTRY_IDENTITY";
         return(false);
        }

      string tokens[];
      ushort separator=StringGetCharacter(",",0);
      int tokenCount=StringSplit(csvSymbols,separator,tokens);
      if(tokenCount<=0)
        {
         m_failureReason="EMPTY_PORTFOLIO_REGISTRY_SYMBOLS";
         return(false);
        }

      m_magic=magic;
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
            m_failureReason="PORTFOLIO_POSITION_REGISTRY_ALLOCATION_FAILED";
            m_persisting=false;
            return(false);
           }
         m_symbols[m_count]=symbol;
         if(!m_registries[m_count].Init(eaName,symbol,magic) ||
            !m_registries[m_count].IsPersisting())
           {
            m_failureReason=StringFormat("POSITION_REGISTRY_INIT_FAILED symbol=%s reason=%s",
                                         symbol,m_registries[m_count].FailureReason());
            m_count++;
            m_persisting=false;
            return(false);
           }
         m_count++;
        }

      if(m_count<=0)
        {
         m_failureReason="NO_PORTFOLIO_POSITION_REGISTRIES";
         return(false);
        }
      m_ready=true;
      m_persisting=true;
      m_failureReason="";
      return(true);
     }

   bool Upsert(const ulong id,const ulong ticket,const string symbol,
               const ulong magic,const SAxPositionState &state)
     {
      if(!m_ready || !m_persisting || magic!=m_magic)
        {
         m_failureReason="PORTFOLIO_POSITION_REGISTRY_NOT_READY_OR_MAGIC_MISMATCH";
         return(false);
        }
      int index=FindSymbol(symbol);
      if(index<0)
        {
         m_failureReason="POSITION_SYMBOL_OUTSIDE_CONFIGURED_PORTFOLIO";
         return(false);
        }
      bool saved=m_registries[index].Upsert(id,ticket,symbol,magic,state);
      if(!saved || !m_registries[index].IsPersisting())
        {
         m_persisting=false;
         m_failureReason=StringFormat("POSITION_REGISTRY_WRITE_FAILED symbol=%s reason=%s",
                                      symbol,m_registries[index].FailureReason());
         return(false);
        }
      return(true);
     }

   bool FindByIdentifier(const ulong id,SAxPositionLifecycleRecord &out) const
     {
      if(!m_ready || id==0) return(false);
      bool found=false;
      SAxPositionLifecycleRecord candidate;
      for(int i=0;i<m_count;i++)
        {
         if(!m_registries[i].FindByIdentifier(id,candidate))
            continue;
         if(found)
            return(false); // Duplicate stable identifiers across symbol files are ambiguous.
         out=candidate;
         found=true;
        }
      return(found);
     }

   bool Remove(const ulong id)
     {
      if(!m_ready || !m_persisting || id==0) return(false);
      int owner=-1;
      SAxPositionLifecycleRecord record;
      for(int i=0;i<m_count;i++)
        {
         if(!m_registries[i].FindByIdentifier(id,record))
            continue;
         if(owner>=0)
           {
            m_failureReason="DUPLICATE_POSITION_IDENTIFIER_ACROSS_SYMBOL_REGISTRIES";
            m_persisting=false;
            return(false);
           }
         owner=i;
        }
      if(owner<0) return(true);
      if(!m_registries[owner].Remove(id) || !m_registries[owner].IsPersisting())
        {
         m_persisting=false;
         m_failureReason="POSITION_REGISTRY_REMOVE_FAILED";
         return(false);
        }
      return(true);
     }

   bool GetAt(const int portfolioIndex,SAxPositionLifecycleRecord &out) const
     {
      if(!m_ready || portfolioIndex<0) return(false);
      int offset=0;
      for(int i=0;i<m_count;i++)
        {
         int localCount=m_registries[i].Count();
         if(portfolioIndex<offset+localCount)
            return(m_registries[i].GetAt(portfolioIndex-offset,out));
         offset+=localCount;
        }
      return(false);
     }

   int Count(void) const
     {
      int total=0;
      for(int i=0;i<m_count;i++)
         total+=m_registries[i].Count();
      return(total);
     }

   int SymbolCount(void) const { return(m_count); }
   bool IsReady(void) const { return(m_ready); }

   bool IsPersisting(void) const
     {
      if(!m_ready || !m_persisting) return(false);
      for(int i=0;i<m_count;i++)
         if(!m_registries[i].IsPersisting()) return(false);
      return(true);
     }

   string FailureReason(void) const { return(m_failureReason); }
  };

#endif // AX_MULTISYMBOL_POSITION_STATE_REGISTRY_MQH
