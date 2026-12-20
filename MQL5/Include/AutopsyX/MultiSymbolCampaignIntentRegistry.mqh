//+------------------------------------------------------------------+
//| MultiSymbolCampaignIntentRegistry.mqh                            |
//| Symbol-partitioned durable pre-order intent journals.             |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MULTISYMBOL_CAMPAIGN_INTENT_REGISTRY_MQH
#define AX_MULTISYMBOL_CAMPAIGN_INTENT_REGISTRY_MQH

#include "CampaignIntentJournal.mqh"

class CMultiSymbolCampaignIntentRegistry
  {
private:
   CCampaignIntentJournal m_journals[];
   string                  m_symbols[];
   int                     m_count;
   ulong                   m_magic;
   bool                    m_ready;
   string                  m_failureReason;

   int FindSymbol(const string symbol) const
     {
      for(int i=0;i<m_count;i++)
         if(m_symbols[i]==symbol) return(i);
      return(-1);
     }

public:
                              CMultiSymbolCampaignIntentRegistry(void)
     {
      m_count=0;
      m_magic=0;
      m_ready=false;
      m_failureReason="NOT_INITIALIZED";
     }

   bool Init(const string csvSymbols,const ulong magic)
     {
      Deinit();
      m_failureReason="";
      if(StringLen(csvSymbols)==0 || magic==0)
        {
         m_failureReason="INVALID_PORTFOLIO_INTENT_IDENTITY";
         return(false);
        }

      string tokens[];
      ushort separator=StringGetCharacter(",",0);
      int tokenCount=StringSplit(csvSymbols,separator,tokens);
      if(tokenCount<=0)
        {
         m_failureReason="EMPTY_PORTFOLIO_INTENT_SYMBOLS";
         return(false);
        }

      m_magic=magic;
      for(int token=0;token<tokenCount;token++)
        {
         string symbol=tokens[token];
         StringTrimLeft(symbol);
         StringTrimRight(symbol);
         if(symbol=="" || FindSymbol(symbol)>=0)
            continue;

         int next=m_count+1;
         if(ArrayResize(m_journals,next)!=next ||
            ArrayResize(m_symbols,next)!=next)
           {
            m_failureReason="PORTFOLIO_INTENT_REGISTRY_ALLOCATION_FAILED";
            Deinit();
            return(false);
           }
         m_symbols[m_count]=symbol;
         if(!m_journals[m_count].Init(magic,symbol) ||
            !m_journals[m_count].IsReady())
           {
            m_failureReason=StringFormat("SYMBOL_INTENT_JOURNAL_INIT_FAILED:%s",symbol);
            m_count++;
            Deinit();
            m_failureReason=StringFormat("SYMBOL_INTENT_JOURNAL_INIT_FAILED:%s",symbol);
            return(false);
           }
         m_count++;
        }

      if(m_count<=0)
        {
         m_failureReason="NO_PORTFOLIO_INTENT_JOURNALS";
         return(false);
        }
      m_ready=true;
      m_failureReason="";
      return(true);
     }

   bool CreateIntent(const SAxCampaignIntent &intent)
     {
      if(!IsReady() || intent.symbol=="")
         return(false);
      int index=FindSymbol(intent.symbol);
      if(index<0)
        {
         m_failureReason="INTENT_SYMBOL_OUTSIDE_CONFIGURED_PORTFOLIO";
         return(false);
        }
      if(!m_journals[index].CreateIntent(intent))
        {
         m_failureReason=StringFormat("SYMBOL_INTENT_PREPARE_FAILED:%s",intent.symbol);
         return(false);
        }
      return(true);
     }

   string BuildBrokerComment(const string symbol,const string intentId,
                              const bool fullMargin=false) const
     {
      int index=FindSymbol(symbol);
      if(!IsReady() || index<0)
         return("");
      return(m_journals[index].BuildBrokerComment(intentId,fullMargin));
     }

   bool AttachReservation(const string symbol,const string intentId,
                          const string reservationId)
     {
      int index=FindSymbol(symbol);
      if(!IsReady() || index<0 || reservationId=="")
         return(false);
      if(!m_journals[index].AttachReservation(intentId,reservationId))
        {
         m_failureReason=StringFormat("SYMBOL_INTENT_RESERVATION_LINK_FAILED:%s",symbol);
         return(false);
        }
      return(true);
     }

   bool AttachExecutionBenchmark(const string symbol,const string intentId,
                                  const double bid,const double ask,const double point,
                                  const long timeMsc,const double executablePrice)
     {
      int index=FindSymbol(symbol);
      if(!IsReady() || index<0)
         return(false);
      if(!m_journals[index].AttachExecutionBenchmark(
            intentId,bid,ask,point,timeMsc,executablePrice))
        {
         m_failureReason=StringFormat("SYMBOL_INTENT_EXECUTION_BENCHMARK_FAILED:%s",symbol);
         return(false);
        }
      return(true);
     }

   bool AttachRequestId(const string symbol,const string intentId,const uint requestId)
     {
      int index=FindSymbol(symbol);
      if(!IsReady() || index<0 || requestId==0)
         return(false);
      if(!m_journals[index].AttachRequestId(intentId,requestId))
        {
         m_failureReason=StringFormat("SYMBOL_INTENT_REQUEST_BIND_FAILED:%s",symbol);
         return(false);
        }
      return(true);
     }

   bool AttachRequestResponse(const string symbol,const string intentId,
                               const uint retcode,const ulong orderTicket)
     {
      int index=FindSymbol(symbol);
      if(!IsReady() || index<0)
         return(false);
      if(!m_journals[index].AttachRequestResponse(intentId,retcode,orderTicket))
        {
         m_failureReason=StringFormat("SYMBOL_INTENT_REQUEST_RESPONSE_FAILED:%s",symbol);
         return(false);
        }
      return(true);
     }

   bool FindByRequestId(const uint requestId,SAxCampaignIntent &out) const
     {
      if(!IsReady() || requestId==0)
         return(false);
      bool found=false;
      SAxCampaignIntent candidate;
      for(int i=0;i<m_count;i++)
        {
         if(!m_journals[i].FindByRequestId(requestId,candidate))
            continue;
         if(found)
            return(false);
         out=candidate;
         found=true;
        }
      return(found);
     }

   bool BindOrder(const string symbol,const string intentId,const ulong orderTicket)
     {
      int index=FindSymbol(symbol);
      if(!IsReady() || index<0)
         return(false);
      if(!m_journals[index].BindOrder(intentId,orderTicket))
        {
         m_failureReason=StringFormat("SYMBOL_INTENT_BIND_FAILED:%s",symbol);
         return(false);
        }
      return(true);
     }

   bool RejectIntent(const string symbol,const string intentId)
     {
      int index=FindSymbol(symbol);
      if(!IsReady() || index<0)
         return(false);
      if(!m_journals[index].RejectIntent(intentId))
        {
         m_failureReason=StringFormat("SYMBOL_INTENT_REJECT_FAILED:%s",symbol);
         return(false);
        }
      return(true);
     }

   bool FindByIntentId(const string symbol,const string intentId,
                        SAxCampaignIntent &out) const
     {
      int index=FindSymbol(symbol);
      if(!IsReady() || index<0 || intentId=="")
         return(false);
      return(m_journals[index].FindByIntentId(intentId,out));
     }

   // Intent IDs are expected to be globally unique for this EA instance.
   // Reject collisions across symbol journals rather than selecting one owner.
   bool FindByIntentIdAny(const string intentId,SAxCampaignIntent &out) const
     {
      if(!IsReady() || intentId=="")
         return(false);
      bool found=false;
      SAxCampaignIntent candidate;
      for(int i=0;i<m_count;i++)
        {
         if(!m_journals[i].FindByIntentId(intentId,candidate))
            continue;
         if(found)
            return(false);
         out=candidate;
         found=true;
        }
      return(found);
     }

   bool FindByOrderTicket(const ulong orderTicket,SAxCampaignIntent &out) const
     {
      if(!IsReady() || orderTicket==0)
         return(false);
      bool found=false;
      SAxCampaignIntent candidate;
      for(int i=0;i<m_count;i++)
        {
         if(!m_journals[i].FindByOrderTicket(orderTicket,candidate))
            continue;
         if(found)
            return(false);
         out=candidate;
         found=true;
        }
      return(found);
     }

   bool FindByBrokerComment(const string symbol,const string brokerComment,
                             SAxCampaignIntent &out) const
     {
      int index=FindSymbol(symbol);
      if(!IsReady() || index<0 || brokerComment=="")
         return(false);
      if(!m_journals[index].FindByBrokerComment(brokerComment,out))
         return(false);
      return(out.symbol==symbol &&
             (out.status=="PREPARED" || out.status=="BOUND"));
     }

   bool ReconcilePreparedOrders(const int maxAgeSeconds,int &boundCount,
                                int &rejectedCount,int &ambiguousCount)
     {
      boundCount=0;
      rejectedCount=0;
      ambiguousCount=0;
      if(!IsReady())
         return(false);
      for(int i=0;i<m_count;i++)
        {
         int bound=0,rejected=0,ambiguous=0;
         if(!m_journals[i].ReconcilePreparedOrders(maxAgeSeconds,bound,rejected,ambiguous))
           {
            m_failureReason=StringFormat("SYMBOL_INTENT_RECONCILIATION_FAILED:%s",m_symbols[i]);
            return(false);
           }
         boundCount+=bound;
         rejectedCount+=rejected;
         ambiguousCount+=ambiguous;
        }
      return(true);
     }

   bool HasUnresolvedIntent(void) const
     {
      if(!IsReady()) return(true);
      for(int i=0;i<m_count;i++)
         if(m_journals[i].HasUnresolvedIntent()) return(true);
      return(false);
     }

   int PreparedIntentCount(void) const
     {
      int total=0;
      for(int i=0;i<m_count;i++)
         total+=m_journals[i].PreparedIntentCount();
      return(total);
     }

   bool IsReady(void) const
     {
      if(!m_ready || m_count<=0) return(false);
      for(int i=0;i<m_count;i++)
         if(!m_journals[i].IsReady()) return(false);
      return(true);
     }

   int SymbolCount(void) const { return(m_count); }
   string FailureReason(void) const { return(m_failureReason); }

   void Deinit(void)
     {
      for(int i=0;i<m_count;i++)
         m_journals[i].Deinit();
      ArrayResize(m_journals,0);
      ArrayResize(m_symbols,0);
      m_count=0;
      m_magic=0;
      m_ready=false;
     }
  };

#endif // AX_MULTISYMBOL_CAMPAIGN_INTENT_REGISTRY_MQH
