//+------------------------------------------------------------------+
//| MultiSymbolRestartRecovery.mqh                                   |
//| Portfolio owner for symbol-partitioned open-setup recovery files. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MULTISYMBOL_RESTART_RECOVERY_MQH
#define AX_MULTISYMBOL_RESTART_RECOVERY_MQH

#include "RestartRecovery.mqh"

class CMultiSymbolRestartRecovery
  {
private:
   CRestartRecovery m_registries[];
   string           m_symbols[];
   int              m_count;
   ulong            m_magic;
   bool             m_ready;
   bool             m_persisting;
   string           m_failureReason;

   int FindSymbol(const string symbol) const
     {
      for(int i=0;i<m_count;i++)
         if(m_symbols[i]==symbol) return(i);
      return(-1);
     }

   int FindOwnerByTicket(const ulong ticket) const
     {
      if(ticket==0) return(-1);
      int owner=-1;
      for(int i=0;i<m_count;i++)
        {
         for(int row=0;row<m_registries[i].RegistryCount();row++)
           {
            SAxOpenSetupRecord record;
            if(!m_registries[i].GetRecord(row,record))
               return(-2);
            if(record.ticket!=ticket) continue;
            if(owner>=0) return(-2);
            owner=i;
           }
        }
      return(owner);
     }

   int FindOwnerByIdentifier(const ulong positionIdentifier) const
     {
      if(positionIdentifier==0) return(-1);
      int owner=-1;
      SAxOpenSetupRecord record;
      for(int i=0;i<m_count;i++)
        {
         if(!m_registries[i].FindByPositionIdentifier(positionIdentifier,record))
            continue;
         if(owner>=0) return(-2);
         owner=i;
        }
      return(owner);
     }

public:
                              CMultiSymbolRestartRecovery(void)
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
         m_failureReason="INVALID_PORTFOLIO_RESTART_RECOVERY_IDENTITY";
         return(false);
        }
      string tokens[];
      ushort separator=StringGetCharacter(",",0);
      int tokenCount=StringSplit(csvSymbols,separator,tokens);
      if(tokenCount<=0)
        {
         m_failureReason="EMPTY_PORTFOLIO_RESTART_RECOVERY_SYMBOLS";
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
         if(ArrayResize(m_registries,next)!=next || ArrayResize(m_symbols,next)!=next)
           {
            m_failureReason="PORTFOLIO_RESTART_RECOVERY_ALLOCATION_FAILED";
            return(false);
           }
         m_symbols[m_count]=symbol;
         if(!m_registries[m_count].Init(eaName,symbol,magic) ||
            !m_registries[m_count].IsPersisting())
           {
            m_failureReason=StringFormat("RESTART_RECOVERY_INIT_FAILED symbol=%s",symbol);
            m_count++;
            return(false);
           }
         m_count++;
        }
      if(m_count<=0)
        {
         m_failureReason="NO_PORTFOLIO_RESTART_RECOVERY_REGISTRIES";
         return(false);
        }
      m_ready=true;
      m_persisting=true;
      m_failureReason="";
      return(true);
     }

   bool RecordOpenSetup(const ulong ticket,const ulong positionIdentifier,
                        const string setupId,const string campaignId,const string symbol,
                        const ENUM_AX_DIR dir,const datetime entryTime,
                        const double vwapBull,const double vwapBear,
                        const double overnightBull,const double overnightBear,
                        const double twinBull,const double twinBear,const string entryModel)
     {
      if(!m_ready || !m_persisting) return(false);
      int index=FindSymbol(symbol);
      if(index<0)
        {
         m_failureReason="RESTART_SETUP_SYMBOL_OUTSIDE_CONFIGURED_PORTFOLIO";
         return(false);
        }
      if(!m_registries[index].RecordOpenSetup(ticket,positionIdentifier,setupId,campaignId,
             symbol,dir,entryTime,vwapBull,vwapBear,overnightBull,overnightBear,
             twinBull,twinBear,entryModel) || !m_registries[index].IsPersisting())
        {
         m_persisting=false;
         m_failureReason=StringFormat("RESTART_SETUP_PERSIST_FAILED symbol=%s",symbol);
         return(false);
        }
      return(true);
     }

   bool RemoveOpenSetup(const ulong ticket)
     {
      if(!m_ready || !m_persisting) return(false);
      int owner=FindOwnerByTicket(ticket);
      if(owner==-2)
        {
         m_failureReason="DUPLICATE_RESTART_TICKET_ACROSS_SYMBOLS";
         m_persisting=false;
         return(false);
        }
      if(owner<0) return(true);
      if(!m_registries[owner].RemoveOpenSetup(ticket) ||
         !m_registries[owner].IsPersisting())
        {
         m_persisting=false;
         m_failureReason="RESTART_SETUP_REMOVE_FAILED";
         return(false);
        }
      return(true);
     }

   bool FindByPositionIdentifier(const ulong positionIdentifier,
                                 SAxOpenSetupRecord &recordOut) const
     {
      if(!m_ready) return(false);
      int owner=FindOwnerByIdentifier(positionIdentifier);
      return(owner>=0 &&
             m_registries[owner].FindByPositionIdentifier(positionIdentifier,recordOut));
     }

   bool RemoveOpenSetupByPositionIdentifier(const ulong positionIdentifier)
     {
      if(!m_ready || !m_persisting) return(false);
      int owner=FindOwnerByIdentifier(positionIdentifier);
      if(owner==-2)
        {
         m_failureReason="DUPLICATE_RESTART_POSITION_IDENTIFIER_ACROSS_SYMBOLS";
         m_persisting=false;
         return(false);
        }
      if(owner<0) return(true);
      if(!m_registries[owner].RemoveOpenSetupByPositionIdentifier(positionIdentifier) ||
         !m_registries[owner].IsPersisting())
        {
         m_persisting=false;
         m_failureReason="RESTART_POSITION_IDENTIFIER_REMOVE_FAILED";
         return(false);
        }
      return(true);
     }

   bool ReconcileAll(const ulong magic,int &matchedOut,int &untrackedOut,
                     int &staleRemovedOut,const bool removeStaleRecords=true)
     {
      matchedOut=0;
      untrackedOut=0;
      staleRemovedOut=0;
      if(!m_ready || magic!=m_magic)
        {
         m_persisting=false;
         m_failureReason="RESTART_RECOVERY_PORTFOLIO_IDENTITY_MISMATCH";
         return(false);
        }
      for(int i=0;i<m_count;i++)
        {
         int matched=0,untracked=0,stale=0;
         m_registries[i].Reconcile(m_symbols[i],magic,matched,untracked,stale,
                                   removeStaleRecords);
         matchedOut+=matched;
         untrackedOut+=untracked;
         staleRemovedOut+=stale;
         if(!m_registries[i].IsPersisting())
           {
            m_persisting=false;
            m_failureReason=StringFormat("RESTART_RECOVERY_RECONCILIATION_FAILED symbol=%s",
                                         m_symbols[i]);
            return(false);
           }
        }
      return(true);
     }

   int RegistryCount(void) const
     {
      int total=0;
      for(int i=0;i<m_count;i++) total+=m_registries[i].RegistryCount();
      return(total);
     }

   bool GetRecord(const int portfolioIndex,SAxOpenSetupRecord &recordOut) const
     {
      if(!m_ready || portfolioIndex<0) return(false);
      int offset=0;
      for(int i=0;i<m_count;i++)
        {
         int localCount=m_registries[i].RegistryCount();
         if(portfolioIndex<offset+localCount)
            return(m_registries[i].GetRecord(portfolioIndex-offset,recordOut));
         offset+=localCount;
        }
      return(false);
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

   bool IsPersisting(void) const
     {
      if(!m_ready || !m_persisting) return(false);
      for(int i=0;i<m_count;i++)
         if(!m_registries[i].IsPersisting()) return(false);
      return(true);
     }
   int SymbolCount(void) const { return(m_count); }
   string FailureReason(void) const { return(m_failureReason); }
  };

#endif // AX_MULTISYMBOL_RESTART_RECOVERY_MQH
