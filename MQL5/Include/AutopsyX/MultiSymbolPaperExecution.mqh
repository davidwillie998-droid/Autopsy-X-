//+------------------------------------------------------------------+
//| MultiSymbolPaperExecution.mqh                                    |
//| Durable virtual fills and full-campaign exits for PAPER mode.    |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MULTISYMBOL_PAPER_EXECUTION_MQH
#define AX_MULTISYMBOL_PAPER_EXECUTION_MQH

struct SAxPaperCampaign
  {
   string id;
   string symbol;
   int direction;
   datetime entryTime;
   double entryPrice;
   double stopLoss;
   double takeProfit;
   double lots;
   bool active;
   double netProfit;
   datetime exitTime;
   double exitPrice;
   string exitReason;
  };

class CMultiSymbolPaperExecution
  {
private:
   SAxPaperCampaign m_campaigns[];
   string m_symbols[];
   int m_symbolCount;
   ulong m_magic;
   uint m_sequence;
   int m_file;
   string m_fileName;
   bool m_ready;
   bool m_persisting;
   string m_failureReason;

   int FindSymbol(const string symbol) const
     {
      for(int i=0;i<m_symbolCount;i++)
         if(m_symbols[i]==symbol) return(i);
      return(-1);
     }

   int FindCampaign(const string id) const
     {
      for(int i=0;i<ArraySize(m_campaigns);i++)
         if(m_campaigns[i].id==id) return(i);
      return(-1);
     }

   bool ApplyEvent(const string event,const SAxPaperCampaign &record)
     {
      int index=FindCampaign(record.id);
      if(event=="OPEN")
        {
         if(index>=0) return(false);
         int next=ArraySize(m_campaigns)+1;
         if(ArrayResize(m_campaigns,next)!=next) return(false);
         m_campaigns[next-1]=record;
         m_campaigns[next-1].active=true;
         return(true);
        }
      if(event=="CLOSE")
        {
         if(index<0) return(false);
         if(!m_campaigns[index].active) return(true);
         m_campaigns[index].active=false;
         m_campaigns[index].exitTime=record.exitTime;
         m_campaigns[index].exitPrice=record.exitPrice;
         m_campaigns[index].netProfit=record.netProfit;
         m_campaigns[index].exitReason=record.exitReason;
         return(true);
        }
      return(false);
     }

   bool AppendEvent(const string event,const SAxPaperCampaign &record)
     {
      if(!m_persisting || m_file==INVALID_HANDLE) return(false);
      ulong before=FileSize(m_file);
      FileSeek(m_file,0,SEEK_END);
      uint written=FileWrite(m_file,event,record.id,record.symbol,
                             record.direction,(long)record.entryTime,
                             DoubleToString(record.entryPrice,16),
                             DoubleToString(record.stopLoss,16),
                             DoubleToString(record.takeProfit,16),
                             DoubleToString(record.lots,8),
                             (long)record.exitTime,
                             DoubleToString(record.exitPrice,16),
                             DoubleToString(record.netProfit,8),
                             record.exitReason);
      FileFlush(m_file);
      ulong after=FileSize(m_file);
      if(written==0 || after<=before)
        {
         m_persisting=false;
         m_failureReason="PAPER_JOURNAL_APPEND_NOT_VERIFIED";
         return(false);
        }
      return(true);
     }

   bool Recover(void)
     {
      // Open once for read/write. FILE_WRITE creates a missing journal while
      // preserving an existing one, avoiding a destructive create fallback.
      int handle=FileOpen(m_fileName,FILE_READ|FILE_WRITE|FILE_CSV|FILE_ANSI|FILE_SHARE_READ,',');
      if(handle==INVALID_HANDLE)
        {
         m_failureReason="PAPER_JOURNAL_OPEN_OR_CREATE_FAILED";
         return(false);
        }
      FileSeek(handle,0,SEEK_SET);
      while(!FileIsEnding(handle))
        {
         string event=FileReadString(handle);
         if(event=="" && FileIsEnding(handle)) break;
         SAxPaperCampaign record;
         record.id=FileReadString(handle);
         record.symbol=FileReadString(handle);
         record.direction=(int)StringToInteger(FileReadString(handle));
         record.entryTime=(datetime)StringToInteger(FileReadString(handle));
         record.entryPrice=StringToDouble(FileReadString(handle));
         record.stopLoss=StringToDouble(FileReadString(handle));
         record.takeProfit=StringToDouble(FileReadString(handle));
         record.lots=StringToDouble(FileReadString(handle));
         record.exitTime=(datetime)StringToInteger(FileReadString(handle));
         record.exitPrice=StringToDouble(FileReadString(handle));
         record.netProfit=StringToDouble(FileReadString(handle));
         record.exitReason=FileReadString(handle);
         bool validLevels=(record.direction>0)?
            (record.stopLoss>0.0 && record.stopLoss<record.entryPrice &&
             record.takeProfit>record.entryPrice):
            (record.stopLoss>record.entryPrice && record.takeProfit>0.0 &&
             record.takeProfit<record.entryPrice);
         bool validOpenEvent=(event=="OPEN" && record.exitTime==0 &&
                              record.exitPrice==0.0 && record.exitReason=="");
         bool validCloseEvent=(event=="CLOSE" && record.exitTime>0 &&
                               record.exitPrice>0.0 && record.exitReason!="" &&
                               MathIsValidNumber(record.netProfit));
         if(record.id=="" || record.symbol=="" ||
            (record.direction!=1 && record.direction!=-1) ||
            record.entryTime<=0 || record.entryPrice<=0.0 ||
            record.stopLoss<=0.0 || record.takeProfit<=0.0 ||
            record.lots<=0.0 || !MathIsValidNumber(record.entryPrice) ||
            !MathIsValidNumber(record.stopLoss) ||
            !MathIsValidNumber(record.takeProfit) ||
            !MathIsValidNumber(record.lots) || !validLevels ||
            (!validOpenEvent && !validCloseEvent) ||
            !ApplyEvent(event,record))
           {
            FileClose(handle);
            m_failureReason="PAPER_JOURNAL_CONTAINS_INVALID_OR_AMBIGUOUS_EVENT";
            return(false);
           }
        }
      // A portfolio list may change between restarts. Retain and manage every
      // still-open virtual campaign from the durable journal, even when its
      // symbol is no longer eligible for new entries in the current universe.
      for(int activeIndex=0;activeIndex<ArraySize(m_campaigns);activeIndex++)
         if(m_campaigns[activeIndex].active &&
            !SymbolSelect(m_campaigns[activeIndex].symbol,true))
           {
            FileClose(handle);
            m_failureReason="OPEN_PAPER_CAMPAIGN_SYMBOL_UNAVAILABLE_AFTER_RESTART";
            return(false);
           }
      FileSeek(handle,0,SEEK_END);
      m_file=handle;
      return(true);
     }

   bool CalculateStopRisk(const SAxPaperCampaign &record,double &risk) const
     {
      risk=0.0;
      if(record.stopLoss<=0.0 || record.entryPrice<=0.0 || record.lots<=0.0)
         return(false);
      double pnl=0.0;
      ENUM_ORDER_TYPE type=(record.direction>0)?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
      if(!OrderCalcProfit(type,record.symbol,record.lots,
                          record.entryPrice,record.stopLoss,pnl) ||
         !MathIsValidNumber(pnl))
         return(false);
      risk=MathAbs(pnl);
      return(risk>0.0 && MathIsValidNumber(risk));
     }

public:
   CMultiSymbolPaperExecution(void)
     {
      m_symbolCount=0;
      m_magic=0;
      m_sequence=0;
      m_file=INVALID_HANDLE;
      m_fileName="";
      m_ready=false;
      m_persisting=false;
      m_failureReason="NOT_INITIALIZED";
     }

   bool Init(const string csvSymbols,const ulong magic)
     {
      m_ready=false;
      m_persisting=false;
      m_symbolCount=0;
      m_magic=magic;
      m_sequence=0;
      m_failureReason="";
      ArrayResize(m_campaigns,0);
      ArrayResize(m_symbols,0);
      if(csvSymbols=="" || magic==0)
        {
         m_failureReason="INVALID_PAPER_PORTFOLIO_IDENTITY";
         return(false);
        }
      string tokens[];
      ushort separator=StringGetCharacter(",",0);
      int tokenCount=StringSplit(csvSymbols,separator,tokens);
      for(int i=0;i<tokenCount;i++)
        {
         string symbol=tokens[i];
         StringTrimLeft(symbol);
         StringTrimRight(symbol);
         if(symbol=="" || FindSymbol(symbol)>=0) continue;
         int next=m_symbolCount+1;
         if(ArrayResize(m_symbols,next)!=next)
           {
            m_failureReason="PAPER_SYMBOL_ALLOCATION_FAILED";
            return(false);
           }
         m_symbols[m_symbolCount++]=symbol;
        }
      if(m_symbolCount<=0)
        {
         m_failureReason="PAPER_ENGINE_REQUIRES_CONFIGURED_SYMBOL";
         return(false);
        }
      ulong accountLogin=(ulong)AccountInfoInteger(ACCOUNT_LOGIN);
      string accountServer=AccountInfoString(ACCOUNT_SERVER);
      uint serverHash=2166136261;
      for(int serverChar=0;serverChar<StringLen(accountServer);serverChar++)
         serverHash=(serverHash^(uint)StringGetCharacter(accountServer,serverChar))*16777619;
      // Stable across portfolio-list edits so prior open campaigns cannot be orphaned.
      m_fileName=StringFormat("AutopsyX_Paper_%I64u_%I64u_%u.csv",
                              accountLogin,m_magic,serverHash);
      if(!Recover()) return(false);
      if(m_file==INVALID_HANDLE)
        {
         m_failureReason="PAPER_JOURNAL_RECOVERY_HANDLE_MISSING";
         return(false);
        }
      m_persisting=true;
      m_ready=true;
      m_failureReason="";
      return(true);
     }

   bool Open(const string symbol,const int direction,const double plannedEntry,
             const double stopLoss,const double takeProfit,const double lots,
             const double availableRiskMoney,const double commissionPerLot,string &reason)
     {
      reason="";
      if(!m_ready || !m_persisting || FindSymbol(symbol)<0 ||
         (direction!=1 && direction!=-1) ||
         !MathIsValidNumber(plannedEntry) || plannedEntry<=0.0 ||
         !MathIsValidNumber(stopLoss) || stopLoss<=0.0 ||
         !MathIsValidNumber(takeProfit) || takeProfit<=0.0 ||
         !MathIsValidNumber(lots) || lots<=0.0 ||
         !MathIsValidNumber(availableRiskMoney) || availableRiskMoney<=0.0 ||
         !MathIsValidNumber(commissionPerLot) || commissionPerLot<0.0)
        {
         reason="PAPER_ENGINE_OR_ENTRY_INPUT_NOT_READY";
         return(false);
        }
      for(int i=0;i<ArraySize(m_campaigns);i++)
         if(m_campaigns[i].active && m_campaigns[i].symbol==symbol &&
            m_campaigns[i].direction!=direction)
           {
            reason="OPPOSITE_PAPER_CAMPAIGN_ALREADY_OPEN";
            return(false);
           }
      MqlTick tick;
      if(!SymbolInfoTick(symbol,tick) || tick.bid<=0.0 || tick.ask<tick.bid)
        {
         reason="PAPER_SYMBOL_QUOTE_UNAVAILABLE";
         return(false);
        }
      SAxPaperCampaign record;
      do
        {
         m_sequence++;
         record.id=StringFormat("%I64u-%u-%u",(ulong)TimeCurrent(),(uint)GetTickCount(),m_sequence);
        }
      while(FindCampaign(record.id)>=0);
      record.symbol=symbol;
      record.direction=direction;
      record.entryTime=TimeCurrent();
      record.entryPrice=(direction>0)?tick.ask:tick.bid;
      record.stopLoss=stopLoss;
      record.takeProfit=takeProfit;
      record.lots=lots;
      record.active=true;
      record.netProfit=0.0;
      record.exitTime=0;
      record.exitPrice=0.0;
      record.exitReason="";
      if((direction>0 && (stopLoss>=record.entryPrice || takeProfit<=record.entryPrice)) ||
         (direction<0 && (stopLoss<=record.entryPrice || takeProfit>=record.entryPrice)))
        {
         reason="PAPER_PROTECTIVE_LEVELS_INVALID_AT_SIMULATED_FILL";
         return(false);
        }
      double stopRisk=0.0;
      if(!CalculateStopRisk(record,stopRisk))
        {
         reason="PAPER_STOP_RISK_CALCULATION_FAILED";
         return(false);
        }
      double allInStopRisk=stopRisk+MathMax(0.0,commissionPerLot)*lots;
      if(allInStopRisk>availableRiskMoney+0.01)
        {
         reason="PAPER_CAMPAIGN_EXCEEDS_REMAINING_MONETARY_CAPACITY";
         return(false);
        }
      if(!AppendEvent("OPEN",record))
        {
         reason=m_failureReason==""?"PAPER_OPEN_PERSISTENCE_FAILED":m_failureReason;
         return(false);
        }
      if(!ApplyEvent("OPEN",record))
        {
         m_persisting=false;
         m_failureReason="PAPER_OPEN_COMMITTED_BUT_MEMORY_REGISTRY_UPDATE_FAILED";
         reason=m_failureReason;
         return(false);
        }
      return(true);
     }

   bool Close(const string id,const double exitPrice,const string reason,
              const double commissionPerLot)
     {
      int index=FindCampaign(id);
      if(index<0 || !m_campaigns[index].active || exitPrice<=0.0 ||
         !MathIsValidNumber(exitPrice))
         return(false);
      SAxPaperCampaign closed=m_campaigns[index];
      ENUM_ORDER_TYPE type=(closed.direction>0)?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
      double gross=0.0;
      if(!OrderCalcProfit(type,closed.symbol,closed.lots,
                          closed.entryPrice,exitPrice,gross) ||
         !MathIsValidNumber(gross))
        {
         m_persisting=false;
         m_failureReason="PAPER_CLOSE_PROFIT_CALCULATION_FAILED_RESTART_REQUIRED";
         return(false);
        }
      closed.exitTime=TimeCurrent();
      closed.exitPrice=exitPrice;
      closed.netProfit=gross-MathMax(0.0,commissionPerLot)*closed.lots;
      closed.exitReason=reason;
      if(!AppendEvent("CLOSE",closed)) return(false);
      if(!ApplyEvent("CLOSE",closed))
        {
         m_persisting=false;
         m_failureReason="PAPER_CLOSE_COMMITTED_BUT_MEMORY_REGISTRY_UPDATE_FAILED";
         return(false);
        }
      return(true);
     }

   bool Manage(const string &signalSymbols[],const int &signalDirections[],
               const int &trendDirections[],const double commissionPerLot)
     {
      if(!m_ready || !m_persisting) return(false);
      for(int i=ArraySize(m_campaigns)-1;i>=0;i--)
        {
         if(!m_campaigns[i].active) continue;
         MqlTick tick;
         if(!SymbolInfoTick(m_campaigns[i].symbol,tick) ||
            tick.bid<=0.0 || tick.ask<tick.bid)
           {
            m_persisting=false;
            m_failureReason="PAPER_MANAGEMENT_QUOTE_UNAVAILABLE_RESTART_REQUIRED";
            return(false);
           }
         bool reversed=false;
         bool trendInvalidated=false;
         for(int s=0;s<ArraySize(signalSymbols);s++)
           {
            if(signalSymbols[s]!=m_campaigns[i].symbol)
               continue;
            if(s<ArraySize(signalDirections) &&
               signalDirections[s]==-m_campaigns[i].direction)
               reversed=true;
            // A ready symbol context that no longer authorizes the campaign's
            // direction is a full-campaign exit, even when it has not reversed.
            if(s<ArraySize(trendDirections) &&
               trendDirections[s]!=m_campaigns[i].direction)
               trendInvalidated=true;
            break;
           }
         double exitPrice=(m_campaigns[i].direction>0)?tick.bid:tick.ask;
         string exitReason="";
         if(m_campaigns[i].direction>0 && tick.bid<=m_campaigns[i].stopLoss)
            exitReason="STOP_LOSS";
         else if(m_campaigns[i].direction>0 && tick.bid>=m_campaigns[i].takeProfit)
            exitReason="TAKE_PROFIT";
         else if(m_campaigns[i].direction<0 && tick.ask>=m_campaigns[i].stopLoss)
            exitReason="STOP_LOSS";
         else if(m_campaigns[i].direction<0 && tick.ask<=m_campaigns[i].takeProfit)
            exitReason="TAKE_PROFIT";
         else if(reversed)
            exitReason="CONFIRMED_SIGNAL_REVERSAL";
         else if(trendInvalidated)
            exitReason="HIGHER_TIMEFRAME_TREND_INVALIDATED";
         if(exitReason!="" && !Close(m_campaigns[i].id,exitPrice,exitReason,commissionPerLot))
            return(false);
        }
      return(true);
     }

   bool CalculateOpenStopRiskMoney(double &risk,const double commissionPerLot=0.0) const
     {
      risk=0.0;
      for(int i=0;i<ArraySize(m_campaigns);i++)
        {
         if(!m_campaigns[i].active) continue;
         double campaignRisk=0.0;
         if(!CalculateStopRisk(m_campaigns[i],campaignRisk))
            return(false);
         risk+=campaignRisk+MathMax(0.0,commissionPerLot)*m_campaigns[i].lots;
        }
      return(MathIsValidNumber(risk));
     }

   int ActiveCount(void) const
     {
      int count=0;
      for(int i=0;i<ArraySize(m_campaigns);i++)
         if(m_campaigns[i].active) count++;
      return(count);
     }

   bool IsReady(void) const { return(m_ready); }
   bool IsPersisting(void) const { return(m_ready && m_persisting && m_file!=INVALID_HANDLE); }
   string FailureReason(void) const { return(m_failureReason); }
   string FileName(void) const { return(m_fileName); }

   void Deinit(void)
     {
      if(m_file!=INVALID_HANDLE)
        {
         FileFlush(m_file);
         FileClose(m_file);
         m_file=INVALID_HANDLE;
        }
      m_ready=false;
      m_persisting=false;
     }
  };

#endif // AX_MULTISYMBOL_PAPER_EXECUTION_MQH
