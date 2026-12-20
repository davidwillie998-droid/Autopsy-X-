//+------------------------------------------------------------------+
//| MultiSymbolHedgingPartialCloseLedger.mqh                         |
//| Portfolio owner for symbol-partitioned partial-close audit rows. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MULTISYMBOL_HEDGING_PARTIAL_CLOSE_LEDGER_MQH
#define AX_MULTISYMBOL_HEDGING_PARTIAL_CLOSE_LEDGER_MQH

#include "HedgingPartialCloseLedger.mqh"

class CMultiSymbolHedgingPartialCloseLedger
  {
private:
   CHedgingPartialCloseLedger m_ledgers[];
   string                     m_symbols[];
   int                        m_count;
   ulong                      m_magic;
   bool                       m_ready;
   bool                       m_persisting;
   string                     m_failureReason;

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
      for(int i=0;i<m_count;i++)
        {
         for(int row=0;row<m_ledgers[i].Count();row++)
           {
            SAxPartialCloseLedgerRecord record;
            if(!m_ledgers[i].GetAt(row,record))
               return(-2);
            if(record.positionIdentifier!=positionIdentifier)
               continue;
            if(owner>=0 && owner!=i)
               return(-2);
            owner=i;
           }
        }
      return(owner);
     }

public:
                              CMultiSymbolHedgingPartialCloseLedger(void)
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
      m_magic=magic;
      m_ready=false;
      m_persisting=false;
      m_failureReason="";
      ArrayResize(m_ledgers,0);
      ArrayResize(m_symbols,0);
      if(StringLen(eaName)==0 || StringLen(csvSymbols)==0 || magic==0)
        {
         m_failureReason="INVALID_PORTFOLIO_PARTIAL_CLOSE_IDENTITY";
         return(false);
        }
      string tokens[];
      ushort separator=StringGetCharacter(",",0);
      int tokenCount=StringSplit(csvSymbols,separator,tokens);
      if(tokenCount<=0)
        {
         m_failureReason="EMPTY_PORTFOLIO_PARTIAL_CLOSE_SYMBOLS";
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
         if(ArrayResize(m_ledgers,next)!=next || ArrayResize(m_symbols,next)!=next)
           {
            m_failureReason="PORTFOLIO_PARTIAL_CLOSE_ALLOCATION_FAILED";
            return(false);
           }
         m_symbols[m_count]=symbol;
         if(!m_ledgers[m_count].Init(eaName,symbol,magic) ||
            !m_ledgers[m_count].IsPersisting())
           {
            m_failureReason=StringFormat("PARTIAL_CLOSE_LEDGER_INIT_FAILED symbol=%s",symbol);
            m_count++;
            return(false);
           }
         m_count++;
        }
      if(m_count<=0)
        {
         m_failureReason="NO_PORTFOLIO_PARTIAL_CLOSE_LEDGERS";
         return(false);
        }
      m_ready=true;
      m_persisting=true;
      m_failureReason="";
      return(true);
     }

   bool Record(const SAxPartialCloseLedgerRecord &record)
     {
      if(!m_ready || !m_persisting || record.magic!=m_magic)
         return(false);
      int index=FindSymbol(record.symbol);
      if(index<0)
        {
         m_failureReason="PARTIAL_CLOSE_SYMBOL_OUTSIDE_CONFIGURED_PORTFOLIO";
         return(false);
        }
      if(!m_ledgers[index].Record(record) || !m_ledgers[index].IsPersisting())
        {
         m_persisting=false;
         m_failureReason=StringFormat("PARTIAL_CLOSE_RECORD_FAILED symbol=%s",record.symbol);
         return(false);
        }
      return(true);
     }

   bool Find(const ulong positionIdentifier,const ulong dealTicket,
             SAxPartialCloseLedgerRecord &recordOut) const
     {
      if(!m_ready) return(false);
      bool found=false;
      SAxPartialCloseLedgerRecord candidate;
      for(int i=0;i<m_count;i++)
        {
         if(!m_ledgers[i].Find(positionIdentifier,dealTicket,candidate))
            continue;
         if(found) return(false);
         recordOut=candidate;
         found=true;
        }
      return(found);
     }

   ulong LastDealTicket(const ulong positionIdentifier) const
     {
      int owner=FindOwner(positionIdentifier);
      if(owner<0) return(0);
      return(m_ledgers[owner].LastDealTicket(positionIdentifier));
     }

   bool GetAt(const int portfolioIndex,SAxPartialCloseLedgerRecord &recordOut) const
     {
      if(!m_ready || portfolioIndex<0) return(false);
      int offset=0;
      for(int i=0;i<m_count;i++)
        {
         int localCount=m_ledgers[i].Count();
         if(portfolioIndex<offset+localCount)
            return(m_ledgers[i].GetAt(portfolioIndex-offset,recordOut));
         offset+=localCount;
        }
      return(false);
     }

   int Count(void) const
     {
      int total=0;
      for(int i=0;i<m_count;i++) total+=m_ledgers[i].Count();
      return(total);
     }

   int SymbolCount(void) const { return(m_count); }
   bool IsPersisting(void) const
     {
      if(!m_ready || !m_persisting) return(false);
      for(int i=0;i<m_count;i++)
         if(!m_ledgers[i].IsPersisting()) return(false);
      return(true);
     }
   string FailureReason(void) const { return(m_failureReason); }
  };

#endif // AX_MULTISYMBOL_HEDGING_PARTIAL_CLOSE_LEDGER_MQH
