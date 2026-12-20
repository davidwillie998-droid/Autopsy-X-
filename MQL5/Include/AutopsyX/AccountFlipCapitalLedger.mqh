//+------------------------------------------------------------------+
//| AccountFlipCapitalLedger.mqh                                     |
//| Cash-flow-separated, broker-confirmed realised capital journal.  |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_ACCOUNTFLIPCAPITALLEDGER_MQH
#define AX_ACCOUNTFLIPCAPITALLEDGER_MQH

enum ENUM_AX_CAPITAL_EVENT
  {
   AX_CAPITAL_TRADE=1,
   AX_CAPITAL_EXTERNAL_FLOW=2
  };

struct SAxCapitalLedgerRecord
  {
   ulong dealTicket;
   long timeMsc;
   ulong magic;
   string symbol;
   ENUM_AX_CAPITAL_EVENT eventType;
   long dealType;
   double profit;
   double swap;
   double commission;
   double fee;
   double externalFlow;
  };

class CAccountFlipCapitalLedger
  {
private:
   string m_fileName;
   long m_login;
   ulong m_magic;
   uint m_serverHash;
   int m_handle;
   bool m_ready;
   long m_sequence;
   double m_realizedNet;
   double m_externalFlows;
   SAxCapitalLedgerRecord m_records[];
   ulong m_ticketKeys[];
   int m_ticketValues[];
   int m_ticketCapacity;
   int m_ticketCount;

   uint HashText(const string value) const
     {
      uint hash=2166136261;
      for(int i=0;i<StringLen(value);i++)
        {
         hash^=(uint)StringGetCharacter(value,i);
         hash*=16777619;
        }
      return(hash);
     }

   bool InsertTicketSlot(ulong &keys[],int &values[],const int capacity,
                        const ulong ticket,const int recordIndex) const
     {
      if(capacity<=0 || ticket==0 || recordIndex<0) return(false);
      int slot=(int)(ticket%(ulong)capacity);
      for(int probe=0;probe<capacity;probe++)
        {
         if(keys[slot]==0)
           {
            keys[slot]=ticket;
            values[slot]=recordIndex+1;
            return(true);
           }
         if(keys[slot]==ticket) return(false);
         slot++;
         if(slot>=capacity) slot=0;
        }
      return(false);
     }

   bool EnsureTicketIndexCapacity(const int required)
     {
      if(required<0) return(false);
      if(m_ticketCapacity>0 && required<=m_ticketCapacity-(m_ticketCapacity/3))
         return(true);
      int newCapacity=(m_ticketCapacity>0 ? m_ticketCapacity : 64);
      while(required>newCapacity-(newCapacity/3))
        {
         if(newCapacity>1073741823) return(false);
         newCapacity*=2;
        }
      ulong newKeys[];
      int newValues[];
      if(ArrayResize(newKeys,newCapacity)!=newCapacity ||
         ArrayResize(newValues,newCapacity)!=newCapacity)
         return(false);
      ArrayInitialize(newKeys,0);
      ArrayInitialize(newValues,0);
      for(int i=0;i<m_ticketCapacity;i++)
        {
         if(m_ticketKeys[i]!=0)
           {
            int recordIndex=m_ticketValues[i]-1;
            if(!InsertTicketSlot(newKeys,newValues,newCapacity,
                                 m_ticketKeys[i],recordIndex))
               return(false);
           }
        }
      if(ArrayResize(m_ticketKeys,newCapacity)!=newCapacity ||
         ArrayResize(m_ticketValues,newCapacity)!=newCapacity)
         return(false);
      if(ArrayCopy(m_ticketKeys,newKeys)!=newCapacity ||
         ArrayCopy(m_ticketValues,newValues)!=newCapacity)
         return(false);
      m_ticketCapacity=newCapacity;
      return(true);
     }

   bool AddTicketIndex(const ulong ticket,const int recordIndex)
     {
      if(ticket==0 || recordIndex<0 || !EnsureTicketIndexCapacity(m_ticketCount+1))
         return(false);
      if(!InsertTicketSlot(m_ticketKeys,m_ticketValues,m_ticketCapacity,
                           ticket,recordIndex))
         return(false);
      m_ticketCount++;
      return(true);
     }

   int FindDeal(const ulong ticket) const
     {
      if(ticket==0 || m_ticketCapacity<=0) return(-1);
      int slot=(int)(ticket%(ulong)m_ticketCapacity);
      for(int probe=0;probe<m_ticketCapacity;probe++)
        {
         if(m_ticketKeys[slot]==0) return(-1);
         if(m_ticketKeys[slot]==ticket) return(m_ticketValues[slot]-1);
         slot++;
         if(slot>=m_ticketCapacity) slot=0;
        }
      return(-1);
     }

   bool ContainsSortedTicket(const ulong &tickets[],const ulong ticket) const
     {
      int low=0;
      int high=ArraySize(tickets)-1;
      while(low<=high)
        {
         int middle=low+(high-low)/2;
         if(tickets[middle]==ticket) return(true);
         if(tickets[middle]<ticket)
            low=middle+1;
         else
            high=middle-1;
        }
      return(false);
     }

   string Header(void) const
     {
      return(StringFormat("AXCL|1|%I64d|%I64u|%u",m_login,m_magic,m_serverHash));
     }

   string Serialize(const SAxCapitalLedgerRecord &r,const long sequence) const
     {
      string payload=StringFormat("AXCL|1|%I64d|%I64u|%I64d|%I64u|%s|%d|%d|%s|%s|%s|%s|%s",
         sequence,r.dealTicket,r.timeMsc,r.magic,r.symbol,(int)r.eventType,
         (int)r.dealType,StringFormat("%.17g",r.profit),
         StringFormat("%.17g",r.swap),StringFormat("%.17g",r.commission),
         StringFormat("%.17g",r.fee),StringFormat("%.17g",r.externalFlow));
      return(payload+"|"+IntegerToString((long)HashText(payload)));
     }

   bool Parse(const string line,long &sequence,SAxCapitalLedgerRecord &r) const
     {
      string f[];
      if(StringSplit(line,'|',f)!=15 || f[0]!="AXCL" || f[1]!="1")
         return(false);
      int delimiter=StringLen(line)-1;
      while(delimiter>=0 && StringGetCharacter(line,delimiter)!='|') delimiter--;
      if(delimiter<0 ||
         (uint)StringToInteger(f[14])!=HashText(StringSubstr(line,0,delimiter)))
         return(false);
      sequence=StringToInteger(f[2]);
      r.dealTicket=(ulong)StringToInteger(f[3]);
      r.timeMsc=StringToInteger(f[4]);
      r.magic=(ulong)StringToInteger(f[5]);
      r.symbol=f[6];
      r.eventType=(ENUM_AX_CAPITAL_EVENT)StringToInteger(f[7]);
      r.dealType=StringToInteger(f[8]);
      r.profit=StringToDouble(f[9]);
      r.swap=StringToDouble(f[10]);
      r.commission=StringToDouble(f[11]);
      r.fee=StringToDouble(f[12]);
      r.externalFlow=StringToDouble(f[13]);
      bool valuesValid=MathIsValidNumber(r.profit) && MathIsValidNumber(r.swap) &&
         MathIsValidNumber(r.commission) && MathIsValidNumber(r.fee) &&
         MathIsValidNumber(r.externalFlow);
      // Keep strategy performance and account cash movements mutually exclusive.
      // A checksum-valid record must not carry values from both accounting domains.
      bool accountingFieldsValid=
         ((r.eventType==AX_CAPITAL_TRADE && r.symbol!="" && r.externalFlow==0.0) ||
          (r.eventType==AX_CAPITAL_EXTERNAL_FLOW && r.profit==0.0 &&
           r.swap==0.0 && r.commission==0.0 && r.fee==0.0));
      bool eventValid=((r.eventType==AX_CAPITAL_TRADE && r.magic==m_magic &&
                         IsTradeExecutionDeal(r.dealType)) ||
                        (r.eventType==AX_CAPITAL_EXTERNAL_FLOW &&
                         IsExternalAdjustment(r.dealType)));
      eventValid=(eventValid && accountingFieldsValid);
      if(sequence<=0 || r.dealTicket==0 || r.timeMsc<=0 || !valuesValid ||
         !eventValid || StringFind(r.symbol,"|")>=0)
         return(false);

      // Require one canonical representation for every persisted field.
      // StringToInteger/StringToDouble can otherwise accept malformed prefixes
      // and silently normalize them into apparently valid numeric values.
      return(Serialize(r,sequence)==line);
     }

   bool CalculateNextTotals(const SAxCapitalLedgerRecord &r,
                            double &nextRealized,double &nextExternal) const
     {
      nextRealized=m_realizedNet;
      nextExternal=m_externalFlows;
      if(r.eventType==AX_CAPITAL_TRADE)
         nextRealized+=r.profit+r.swap+r.commission+r.fee;
      else if(r.eventType==AX_CAPITAL_EXTERNAL_FLOW)
         nextExternal+=r.externalFlow;
      else
         return(false);
      return(MathIsValidNumber(nextRealized) && MathIsValidNumber(nextExternal));
     }

   string MigrationLockFileName(void) const
     {
      return(StringFormat("FlipDemon_CapitalV2_Migration_%I64d_%I64u_%u.lock",
                          m_login,m_magic,m_serverHash));
     }

   bool AppendWhileMigrationGuardHeld(const SAxCapitalLedgerRecord &r)
     {
      if(!m_ready || m_handle==INVALID_HANDLE || r.dealTicket==0 || r.timeMsc<=0)
         return(false);
      bool valuesValid=MathIsValidNumber(r.profit) && MathIsValidNumber(r.swap) &&
         MathIsValidNumber(r.commission) && MathIsValidNumber(r.fee) &&
         MathIsValidNumber(r.externalFlow);
      // Enforce the same accounting-domain separation before a durable write.
      bool accountingFieldsValid=
         ((r.eventType==AX_CAPITAL_TRADE && r.symbol!="" && r.externalFlow==0.0) ||
          (r.eventType==AX_CAPITAL_EXTERNAL_FLOW && r.profit==0.0 &&
           r.swap==0.0 && r.commission==0.0 && r.fee==0.0));
      bool typeValid=((r.eventType==AX_CAPITAL_TRADE && r.magic==m_magic &&
                       IsTradeExecutionDeal(r.dealType)) ||
                      (r.eventType==AX_CAPITAL_EXTERNAL_FLOW &&
                       IsExternalAdjustment(r.dealType)));
      typeValid=(typeValid && accountingFieldsValid);
      if(!valuesValid || !typeValid || StringFind(r.symbol,"|")>=0)
        {
         m_ready=false;
         return(false);
        }
      // Reject an existing ticket before reserving memory or touching disk.
      int existing=FindDeal(r.dealTicket);
      if(existing>=0)
        {
         SAxCapitalLedgerRecord old=m_records[existing];
         bool identical=(old.magic==r.magic && old.symbol==r.symbol &&
            old.eventType==r.eventType && old.dealType==r.dealType &&
            old.profit==r.profit && old.swap==r.swap &&
            old.commission==r.commission && old.fee==r.fee &&
            old.externalFlow==r.externalFlow && old.timeMsc==r.timeMsc);
         if(!identical) m_ready=false;
         return(identical);
        }
      if(m_sequence<0 || m_ticketCount==2147483647)
        {
         m_ready=false;
         return(false);
        }
      double nextRealized=0.0,nextExternal=0.0;
      if(!CalculateNextTotals(r,nextRealized,nextExternal))
        {
         m_ready=false;
         return(false);
        }

      // Reserve all memory before making the journal record durable. This
      // prevents an allocation failure from occurring after a successful write.
      int n=ArraySize(m_records);
      if(n==2147483647 || ArrayResize(m_records,n+1)!=n+1 ||
         !EnsureTicketIndexCapacity(m_ticketCount+1))
        {
         m_ready=false;
         return(false);
        }
      if(!FileSeek(m_handle,0,SEEK_END))
        {
         m_ready=false;
         return(false);
        }
      string line=Serialize(r,m_sequence+1)+"\r\n";
      uint expected=(uint)StringLen(line);
      uint written=FileWriteString(m_handle,line);
      FileFlush(m_handle);
      if(written!=expected)
        {
         m_ready=false;
         return(false);
        }

      // Capacity and record storage are already reserved. The following
      // in-memory commit must not allocate; any invariant failure quarantines
      // the ledger and startup replay will validate the durable journal.
      m_records[n]=r;
      if(!InsertTicketSlot(m_ticketKeys,m_ticketValues,m_ticketCapacity,
                           r.dealTicket,n))
        {
         m_ready=false;
         return(false);
        }
      m_ticketCount++;
      m_sequence++;
      m_realizedNet=nextRealized;
      m_externalFlows=nextExternal;
      return(true);
     }

   // Serialize V1 appends against V2 migration reads. The lock file is
   // persistent; exclusive handle ownership is the mutex state.
   bool Append(const SAxCapitalLedgerRecord &r)
     {
      if(!m_ready)
         return(false);
      string lockFile=MigrationLockFileName();
      if(lockFile=="")
         return(false);
      int guard=FileOpen(lockFile,FILE_READ|FILE_WRITE|FILE_BIN);
      if(guard==INVALID_HANDLE)
        {
         m_ready=false;
         return(false);
        }
      if(FileSize(guard)!=0)
        {
         FileClose(guard);
         m_ready=false;
         return(false);
        }
      bool appended=AppendWhileMigrationGuardHeld(r);
      FileClose(guard);
      return(appended);
     }

   bool IsExternalAdjustment(const long type) const
     {
      return(type==DEAL_TYPE_BALANCE || type==DEAL_TYPE_CREDIT ||
             type==DEAL_TYPE_CHARGE || type==DEAL_TYPE_BONUS ||
             type==DEAL_TYPE_CORRECTION || type==DEAL_TYPE_INTEREST ||
             type==DEAL_TYPE_TAX);
     }

   bool IsTradeExecutionDeal(const long type) const
     {
      return(type==DEAL_TYPE_BUY || type==DEAL_TYPE_SELL);
     }

public:
                     CAccountFlipCapitalLedger(void)
     {
      m_fileName="";
      m_login=0;
      m_magic=0;
      m_serverHash=0;
      m_handle=INVALID_HANDLE;
      m_ready=false;
      m_sequence=0;
      m_realizedNet=0.0;
      m_externalFlows=0.0;
      ArrayResize(m_records,0);
      ArrayResize(m_ticketKeys,0);
      ArrayResize(m_ticketValues,0);
      m_ticketCapacity=0;
      m_ticketCount=0;
     }

   bool Init(const ulong magic)
     {
      Deinit();
      if(magic==0) return(false);
      m_login=AccountInfoInteger(ACCOUNT_LOGIN);
      string server=AccountInfoString(ACCOUNT_SERVER);
      if(m_login<=0 || server=="") return(false);
      m_magic=magic;
      m_serverHash=HashText(server);
      m_fileName=StringFormat("FlipDemon_Capital_%I64d_%I64u_%u.log",
                              m_login,m_magic,m_serverHash);
      if(!FileIsExist(m_fileName))
        {
         int create=FileOpen(m_fileName,FILE_WRITE|FILE_TXT|FILE_ANSI);
         if(create==INVALID_HANDLE) return(false);
         string header=Header()+"\r\n";
         uint expected=(uint)StringLen(header);
         uint written=FileWriteString(create,header);
         FileFlush(create);
         FileClose(create);
         if(written!=expected) return(false);
        }
      m_handle=FileOpen(m_fileName,FILE_READ|FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(m_handle==INVALID_HANDLE) return(false);
      if(FileIsEnding(m_handle)) { Deinit(); return(false); }
      string journalHeader=FileReadString(m_handle);
      if(journalHeader!=Header() || !FileIsLineEnding(m_handle))
        { Deinit(); return(false); }
      long previous=0;
      while(!FileIsEnding(m_handle))
        {
         string line=FileReadString(m_handle);
         // A valid final payload without its CRLF terminator is not a
         // complete journal record. Do not accept it as an append boundary.
         if(line=="" || !FileIsLineEnding(m_handle))
           {
            Deinit();
            return(false);
           }
         long sequence=0;
         SAxCapitalLedgerRecord record;
         if(!Parse(line,sequence,record) || sequence!=previous+1 ||
            FindDeal(record.dealTicket)>=0)
           { Deinit(); return(false); }
         int n=ArraySize(m_records);
         if(ArrayResize(m_records,n+1)!=n+1) { Deinit(); return(false); }
         m_records[n]=record;
         if(!AddTicketIndex(record.dealTicket,n)) { Deinit(); return(false); }
         double nextRealized=0.0,nextExternal=0.0;
         if(!CalculateNextTotals(record,nextRealized,nextExternal))
           {
            Deinit();
            return(false);
           }
         m_realizedNet=nextRealized;
         m_externalFlows=nextExternal;
         previous=sequence;
        }
      m_sequence=previous;
      m_ready=true;
      return(true);
     }

   string JournalFileName(void) const { return(m_fileName); }

   bool IsReady(void) const { return(m_ready && m_handle!=INVALID_HANDLE); }

   // Records only deals belonging to this EA. BUY/SELL deal profit and all
   // attached costs are realised P/L; floating position P/L is never read.
   bool RecordTradeDeal(const ulong ticket)
     {
      if(!IsReady() || ticket==0 || !HistoryDealSelect(ticket)) return(false);
      ulong dealMagic=(ulong)HistoryDealGetInteger(ticket,DEAL_MAGIC);
      long dealType=HistoryDealGetInteger(ticket,DEAL_TYPE);
      if(dealMagic!=m_magic || !IsTradeExecutionDeal(dealType))
         return(false);
      SAxCapitalLedgerRecord r;
      r.dealTicket=ticket;
      r.timeMsc=HistoryDealGetInteger(ticket,DEAL_TIME_MSC);
      r.magic=dealMagic;
      r.symbol=HistoryDealGetString(ticket,DEAL_SYMBOL);
      r.eventType=AX_CAPITAL_TRADE;
      r.dealType=dealType;
      r.profit=HistoryDealGetDouble(ticket,DEAL_PROFIT);
      r.swap=HistoryDealGetDouble(ticket,DEAL_SWAP);
      r.commission=HistoryDealGetDouble(ticket,DEAL_COMMISSION);
      r.fee=HistoryDealGetDouble(ticket,DEAL_FEE);
      r.externalFlow=0.0;
      return(Append(r));
     }

   // Cash deposits, withdrawals and broker balance adjustments are kept
   // separate from strategy performance, irrespective of their magic tag.
   bool RecordExternalFlow(const ulong ticket)
     {
      if(!IsReady() || ticket==0 || !HistoryDealSelect(ticket)) return(false);
      long type=HistoryDealGetInteger(ticket,DEAL_TYPE);
      if(!IsExternalAdjustment(type)) return(false);
      SAxCapitalLedgerRecord r;
      r.dealTicket=ticket;
      r.timeMsc=HistoryDealGetInteger(ticket,DEAL_TIME_MSC);
      r.magic=(ulong)HistoryDealGetInteger(ticket,DEAL_MAGIC);
      r.symbol=HistoryDealGetString(ticket,DEAL_SYMBOL);
      r.eventType=AX_CAPITAL_EXTERNAL_FLOW;
      r.dealType=type;
      r.profit=0.0;
      r.swap=0.0;
      r.commission=0.0;
      r.fee=0.0;
      r.externalFlow=HistoryDealGetDouble(ticket,DEAL_PROFIT);
      return(Append(r));
     }

   // Unified transaction observer. Unrelated deals are ignored, while
   // every account-level balance adjustment is kept outside EA trade P/L.
   bool ObserveBrokerDeal(const ulong ticket)
     {
      if(!IsReady() || ticket==0 || !HistoryDealSelect(ticket)) return(false);
      long type=HistoryDealGetInteger(ticket,DEAL_TYPE);
      if(IsExternalAdjustment(type)) return(RecordExternalFlow(ticket));
      // Commission-only, interest-like and other non-execution deal types
      // cannot be attributed safely to this strategy by magic alone.
      if(!IsTradeExecutionDeal(type)) return(true);
      ulong dealMagic=(ulong)HistoryDealGetInteger(ticket,DEAL_MAGIC);
      if(dealMagic!=m_magic) return(true);
      return(RecordTradeDeal(ticket));
     }

   // Full broker-history replay is idempotent by immutable deal ticket.
   // Failure leaves the ledger unavailable so growth authority must fail closed.
   bool ReconcileHistory(const datetime fromTime)
     {
      if(!IsReady() || fromTime<0) return(false);
      datetime toTime=TimeCurrent();
      if(toTime<=fromTime || !HistorySelect(fromTime,toTime))
        {
         m_ready=false;
         return(false);
        }
      // Snapshot ticket IDs before selecting individual deals. HistoryDealSelect
      // changes the active selection, so do not mutate it during indexed replay.
      int total=HistoryDealsTotal();
      ulong tickets[];
      if(ArrayResize(tickets,total)!=total) { m_ready=false; return(false); }
      for(int i=0;i<total;i++)
        {
         tickets[i]=HistoryDealGetTicket(i);
         if(tickets[i]==0) { m_ready=false; return(false); }
        }
      // Sort only the disposable history-ticket snapshot. The durable
      // journal remains in append/sequence order for replay and accounting.
      // Binary lookup reduces the completeness audit from O(records*history)
      // to O(history log history + records log history).
      if(!ArraySort(tickets))
        {
         m_ready=false;
         return(false);
        }
      for(int ticketIndex=1;ticketIndex<total;ticketIndex++)
        {
         if(tickets[ticketIndex]==tickets[ticketIndex-1])
           {
            m_ready=false;
            return(false);
           }
        }
      // Every previously journaled deal must still exist in the selected
      // broker history window. A missing ticket means history completeness
      // cannot be established, so growth authority remains quarantined.
      for(int recordIndex=0;recordIndex<ArraySize(m_records);recordIndex++)
        {
         if(!ContainsSortedTicket(tickets,m_records[recordIndex].dealTicket))
           {
            m_ready=false;
            return(false);
           }
        }
      for(int i=0;i<total;i++)
        {
         ulong ticket=tickets[i];
         if(!HistoryDealSelect(ticket))
           {
            m_ready=false;
            return(false);
           }
         long type=HistoryDealGetInteger(ticket,DEAL_TYPE);
         ulong dealMagic=(ulong)HistoryDealGetInteger(ticket,DEAL_MAGIC);
         if(dealMagic==m_magic && IsTradeExecutionDeal(type))
           {
            if(!RecordTradeDeal(ticket))
              {
               m_ready=false;
               return(false);
              }
           }
         else if(IsExternalAdjustment(type))
           {
            if(!RecordExternalFlow(ticket))
              {
               m_ready=false;
               return(false);
              }
           }
        }
      return(IsReady());
     }

   double RealizedNet(void) const { return(IsReady()?m_realizedNet:0.0); }
   double ExternalFlows(void) const { return(IsReady()?m_externalFlows:0.0); }

   // Only signed BALANCE deals are treated as deposits or withdrawals for
   // period-performance normalization. Credits, bonuses, corrections, charges,
   // interest and tax remain visible as account adjustments, but are not silently
   // neutralized as external cash deposits.
   bool NetBalanceCashFlowsSince(const datetime periodStart,double &netFlows) const
     {
      netFlows=0.0;
      if(!IsReady() || periodStart<=0)
         return(false);
      long startMsc=(long)periodStart*1000;
      for(int i=0;i<ArraySize(m_records);i++)
        {
         if(m_records[i].eventType!=AX_CAPITAL_EXTERNAL_FLOW ||
            m_records[i].dealType!=DEAL_TYPE_BALANCE ||
            m_records[i].timeMsc<startMsc)
            continue;
         if(!MathIsValidNumber(m_records[i].externalFlow))
           {
            netFlows=0.0;
            return(false);
           }
         netFlows+=m_records[i].externalFlow;
         if(!MathIsValidNumber(netFlows))
           {
            netFlows=0.0;
            return(false);
           }
        }
      return(true);
     }

   int RecordCount(void) const { return(ArraySize(m_records)); }

   void Deinit(void)
     {
      if(m_handle!=INVALID_HANDLE) FileClose(m_handle);
      m_handle=INVALID_HANDLE;
      m_ready=false;
      m_sequence=0;
      m_realizedNet=0.0;
      m_externalFlows=0.0;
      ArrayResize(m_records,0);
      ArrayResize(m_ticketKeys,0);
      ArrayResize(m_ticketValues,0);
      m_ticketCapacity=0;
      m_ticketCount=0;
     }
  };
#endif // AX_ACCOUNTFLIPCAPITALLEDGER_MQH
