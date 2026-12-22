//+------------------------------------------------------------------+
//|                                         CampaignIntentJournal.mqh |
//| Durable pre-order campaign intent ledger.                        |
//| This component never sends orders or changes risk limits.         |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_CAMPAIGNINTENTJOURNAL_MQH
#define AX_CAMPAIGNINTENTJOURNAL_MQH

#define AX_CAMPAIGN_INTENT_SCHEMA 6

struct SAxCampaignIntent
  {
   string   intentId;
   string   campaignId;
   string   signalKey;
   string   symbol;
   string   direction;
   double   requestedVolume;
   double   intendedStop;
   double   riskBudgetMoney;
   datetime createdAt;
   ulong    orderTicket;
   string   reservationId;
   uint     requestId;
   uint     requestRetcode;
   ulong    requestOrderTicket;
   bool     requestResponseRecorded;
   string   status; // PREPARED, BOUND, REJECTED
   string   intentKind; // FRESH_ENTRY or PYRAMID_ADD
   string   parentCampaignId;
   ulong    parentPositionIdentifier;
   double   benchmarkBid;
   double   benchmarkAsk;
   double   benchmarkPoint;
   long     benchmarkTimeMsc;
   double   benchmarkExecutablePrice;
  };

class CCampaignIntentJournal
  {
private:
   string             m_fileName;
   long               m_login;
   ulong              m_magic;
   uint               m_serverHash;
   string             m_symbol;
   int                m_handle;
   long               m_sequence;
   bool               m_ready;
   SAxCampaignIntent  m_items[];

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

   bool Safe(const string value) const
     {
      return(StringLen(value)>0 && StringFind(value,"|")<0 &&
             StringFind(value,"\r")<0 && StringFind(value,"\n")<0);
     }

   string Header(const int schema) const
     {
      return(StringFormat("AXCI|%d|%I64d|%I64u|%u|%s",
                          schema,m_login,m_magic,m_serverHash,m_symbol));
     }

   int Find(const string intentId) const
     {
      for(int i=0;i<ArraySize(m_items);i++)
         if(m_items[i].intentId==intentId) return(i);
      return(-1);
     }

   string BrokerToken(const string intentId) const
     {
      return("AXI"+StringFormat("%u",HashText(intentId)));
     }

   bool CommentContainsToken(const string comment,const string token) const
     {
      int offset=StringFind(comment,token);
      if(offset<0) return(false);
      // A duplicated token inside one broker comment is ambiguous, even if the
      // surrounding order metadata happens to match.
      if(StringFind(comment,token,offset+StringLen(token))>=0)
         return(false);
      bool leftBoundary=(offset==0 ||
                         StringGetCharacter(comment,offset-1)=='|');
      int tokenEnd=offset+StringLen(token);
      bool rightBoundary=(tokenEnd>=StringLen(comment) ||
                          StringGetCharacter(comment,tokenEnd)=='|');
      return(leftBoundary && rightBoundary);
     }

   int CountTokenOwners(const string token) const
     {
      int count=0;
      for(int i=0;i<ArraySize(m_items);i++)
         if(BrokerToken(m_items[i].intentId)==token) count++;
      return(count);
     }

   string Serialize(const SAxCampaignIntent &item,const string eventType,const long sequence) const
     {
       string payload=StringFormat("AXCI|%d|%I64d|%I64d|%I64d|%u|%s|%s|%s|%s|%s|%s|%s|%s|%s|%I64d|%I64u|%s|%u|%u|%I64u|%s|%s|%s|%I64u|%s|%s|%s|%I64d|%s|%d",
         AX_CAMPAIGN_INTENT_SCHEMA,sequence,m_login,m_magic,m_serverHash,eventType,
         item.intentId,item.campaignId,item.signalKey,item.symbol,item.direction,
         DoubleToString(item.requestedVolume,12),DoubleToString(item.intendedStop,12),
         DoubleToString(item.riskBudgetMoney,8),(long)item.createdAt,item.orderTicket,
         item.reservationId,(eventType=="PREPARE"?0:item.requestId),
         (eventType=="PREPARE"?0:item.requestRetcode),
         (eventType=="PREPARE"?0:item.requestOrderTicket),item.status,item.intentKind,
         item.parentCampaignId,item.parentPositionIdentifier,
         DoubleToString(item.benchmarkBid,12),DoubleToString(item.benchmarkAsk,12),
         DoubleToString(item.benchmarkPoint,12),item.benchmarkTimeMsc,
         DoubleToString(item.benchmarkExecutablePrice,12),
         (item.requestResponseRecorded?1:0));
      return(payload+"|"+IntegerToString((long)HashText(payload)));
     }

   bool Parse(const string line,long &sequence,string &eventType,SAxCampaignIntent &item) const
     {
      string f[];
      int fieldCount=StringSplit(line,'|',f);
      if(fieldCount!=19 && fieldCount!=20 && fieldCount!=21 && fieldCount!=23 && fieldCount!=26 && fieldCount!=31 && fieldCount!=32) return(false);
      int recordSchema=(int)StringToInteger(f[1]);
      if(f[0]!="AXCI" || recordSchema<1 || recordSchema>AX_CAMPAIGN_INTENT_SCHEMA) return(false);
      if((recordSchema==1 && fieldCount!=19 && fieldCount!=20) ||
         (recordSchema==2 && fieldCount!=21) ||
         (recordSchema==3 && fieldCount!=23) ||
         (recordSchema==4 && fieldCount!=26) ||
         (recordSchema==5 && fieldCount!=31) ||
          (recordSchema==6 && fieldCount!=32)) return(false);
      if(StringToInteger(f[3])!=m_login || (ulong)StringToInteger(f[4])!=m_magic ||
         (uint)StringToInteger(f[5])!=m_serverHash) return(false);
      int last=StringLen(line)-1,delimiter=-1;
      for(int i=last;i>=0;i--)
         if(StringGetCharacter(line,i)=='|') { delimiter=i; break; }
      int checksumIndex=fieldCount-1;
      if(delimiter<=0 || (uint)StringToInteger(f[checksumIndex])!=HashText(StringSubstr(line,0,delimiter)))
         return(false);
      sequence=StringToInteger(f[2]);
      eventType=f[6];
      item.intentId=f[7];
      item.campaignId=f[8];
      item.signalKey=f[9];
      item.symbol=f[10];
      item.direction=f[11];
      item.requestedVolume=StringToDouble(f[12]);
      item.intendedStop=StringToDouble(f[13]);
      item.riskBudgetMoney=StringToDouble(f[14]);
      item.createdAt=(datetime)StringToInteger(f[15]);
      item.orderTicket=(ulong)StringToInteger(f[16]);
      item.reservationId=(fieldCount>=20)?f[17]:"";
      item.requestId=(recordSchema>=2)?(uint)StringToInteger(f[18]):0;
      item.requestRetcode=(recordSchema>=3)?(uint)StringToInteger(f[19]):0;
      item.requestOrderTicket=(recordSchema>=3)?(ulong)StringToInteger(f[20]):0;
      item.status=(recordSchema>=3)?f[21]:(recordSchema==2?f[19]:((fieldCount==20)?f[18]:f[17]));
      item.intentKind=(recordSchema>=4)?f[22]:"LEGACY_UNCLASSIFIED";
      item.parentCampaignId=(recordSchema>=4)?f[23]:"";
      item.parentPositionIdentifier=(recordSchema>=4)?(ulong)StringToInteger(f[24]):0;
      item.benchmarkBid=(recordSchema>=5)?StringToDouble(f[25]):0.0;
      item.benchmarkAsk=(recordSchema>=5)?StringToDouble(f[26]):0.0;
      item.benchmarkPoint=(recordSchema>=5)?StringToDouble(f[27]):0.0;
      item.benchmarkTimeMsc=(recordSchema>=5)?StringToInteger(f[28]):0;
      item.benchmarkExecutablePrice=(recordSchema>=5)?StringToDouble(f[29]):0.0;
       item.requestResponseRecorded=(recordSchema>=6)?(StringToInteger(f[30])!=0):
                                    (eventType=="ACK" || (recordSchema>=3 && item.requestRetcode!=0));
      if(sequence<=0 || !Safe(item.intentId) || !Safe(item.campaignId) ||
         !Safe(item.signalKey) || item.symbol!=m_symbol ||
         (item.direction!="BUY" && item.direction!="SELL") ||
         item.requestedVolume<=0.0 || !MathIsValidNumber(item.requestedVolume) ||
         item.intendedStop<=0.0 || !MathIsValidNumber(item.intendedStop) ||
         item.riskBudgetMoney<=0.0 || !MathIsValidNumber(item.riskBudgetMoney) ||
         item.createdAt<=0 ||
         (item.intentKind!="FRESH_ENTRY" && item.intentKind!="PYRAMID_ADD" &&
          item.intentKind!="LEGACY_UNCLASSIFIED") ||
         (item.intentKind=="FRESH_ENTRY" &&
          (item.parentCampaignId!="" || item.parentPositionIdentifier!=0)) ||
         (item.intentKind=="PYRAMID_ADD" &&
          (!Safe(item.parentCampaignId) || item.parentCampaignId!=item.campaignId ||
           item.parentPositionIdentifier==0)) ||
         (item.intentKind=="LEGACY_UNCLASSIFIED" &&
          (item.parentCampaignId!="" || item.parentPositionIdentifier!=0)) ||
         (item.status!="PREPARED" && item.status!="BOUND" && item.status!="REJECTED") ||
         (item.benchmarkTimeMsc>0 &&
          (item.benchmarkBid<=0.0 || item.benchmarkAsk<item.benchmarkBid ||
           item.benchmarkPoint<=0.0 || item.benchmarkExecutablePrice<=0.0 ||
           !MathIsValidNumber(item.benchmarkBid) || !MathIsValidNumber(item.benchmarkAsk) ||
           !MathIsValidNumber(item.benchmarkPoint) ||
           !MathIsValidNumber(item.benchmarkExecutablePrice) ||
           MathAbs(item.benchmarkExecutablePrice-
              ((item.direction=="BUY")?item.benchmarkAsk:item.benchmarkBid))>
              item.benchmarkPoint*0.5)) ||
         (item.benchmarkTimeMsc==0 &&
          (item.benchmarkBid!=0.0 || item.benchmarkAsk!=0.0 ||
           item.benchmarkPoint!=0.0 || item.benchmarkExecutablePrice!=0.0)))
         return(false);
      if(item.reservationId!="" && !Safe(item.reservationId)) return(false);
      return(eventType=="PREPARE" || eventType=="RESERVE" ||
             eventType=="REQUEST" || eventType=="ACK" ||
             eventType=="BIND" || eventType=="REJECT" ||
             eventType=="BENCHMARK");
     }

   bool WriteEvent(const SAxCampaignIntent &item,const string eventType)
     {
      if(!m_ready || m_handle==INVALID_HANDLE) return(false);
      long next=m_sequence+1;
      string line=Serialize(item,eventType,next)+"\r\n";
      FileSeek(m_handle,0,SEEK_END);
      uint expected=(uint)StringLen(line);
      uint written=FileWriteString(m_handle,line);
      FileFlush(m_handle);
      if(written!=expected)
        {
         m_ready=false;
         Print("FLIPDEMON INTENT JOURNAL: short write; new entries blocked.");
         return(false);
        }
      m_sequence=next;
      return(true);
     }

   bool CreateNew(void)
     {
      int h=FileOpen(m_fileName,FILE_WRITE|FILE_TXT|FILE_ANSI);
      if(h==INVALID_HANDLE) return(false);
      string line=Header(AX_CAMPAIGN_INTENT_SCHEMA)+"\r\n";
      uint expected=(uint)StringLen(line),written=FileWriteString(h,line);
      FileFlush(h);
      FileClose(h);
      return(written==expected);
     }

public:
                     CCampaignIntentJournal(void)
     {
      m_fileName="";
      m_login=0;
      m_magic=0;
      m_serverHash=0;
      m_symbol="";
      m_handle=INVALID_HANDLE;
      m_sequence=0;
      m_ready=false;
      ArrayResize(m_items,0);
     }

   bool Init(const ulong magic,const string symbol)
     {
      Deinit();
      ArrayResize(m_items,0);
      m_sequence=0;
      m_login=AccountInfoInteger(ACCOUNT_LOGIN);
      string server=AccountInfoString(ACCOUNT_SERVER);
      if(m_login<=0 || magic==0 || server=="" || symbol=="") return(false);
      m_magic=magic;
      m_symbol=symbol;
      m_serverHash=HashText(server);
      m_fileName=StringFormat("FlipDemon_CampaignIntents_%I64d_%I64u_%u_%s.log",
                              m_login,m_magic,m_serverHash,m_symbol);
      if(!FileIsExist(m_fileName) && !CreateNew()) return(false);
      m_handle=FileOpen(m_fileName,FILE_READ|FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(m_handle==INVALID_HANDLE) return(false);
      if(FileIsEnding(m_handle)) { Deinit(); return(false); }
      string fileHeader=FileReadString(m_handle);
      if(fileHeader!=Header(1) && fileHeader!=Header(2) &&
         fileHeader!=Header(3) && fileHeader!=Header(4) &&
         fileHeader!=Header(AX_CAMPAIGN_INTENT_SCHEMA))
        { Deinit(); return(false); }

      long previous=0;
      while(!FileIsEnding(m_handle))
        {
         string line=FileReadString(m_handle);
         if(line=="") continue;
         long sequence=0;
         string eventType="";
         SAxCampaignIntent item;
         if(!Parse(line,sequence,eventType,item) || sequence!=previous+1)
           { Deinit(); return(false); }
         int index=Find(item.intentId);
         if(eventType=="PREPARE")
           {
            if(index>=0 || item.status!="PREPARED" || item.orderTicket!=0)
              { Deinit(); return(false); }
            int n=ArraySize(m_items);
            if(ArrayResize(m_items,n+1)!=n+1) { Deinit(); return(false); }
            m_items[n]=item;
           }
         else
           {
            if(index<0) { Deinit(); return(false); }
            SAxCampaignIntent old=m_items[index];
            if(old.campaignId!=item.campaignId || old.signalKey!=item.signalKey ||
               old.symbol!=item.symbol || old.direction!=item.direction ||
               old.requestedVolume!=item.requestedVolume ||
               old.intendedStop!=item.intendedStop ||
               old.riskBudgetMoney!=item.riskBudgetMoney || old.createdAt!=item.createdAt ||
               old.intentKind!=item.intentKind ||
               old.parentCampaignId!=item.parentCampaignId ||
               old.parentPositionIdentifier!=item.parentPositionIdentifier)
              { Deinit(); return(false); }
            if(eventType=="BENCHMARK")
              {
               if(item.status!="PREPARED" || item.orderTicket!=old.orderTicket ||
                  item.reservationId!=old.reservationId || old.benchmarkTimeMsc!=0 ||
                  item.benchmarkTimeMsc<=0 || item.requestId!=old.requestId ||
                  item.requestRetcode!=old.requestRetcode ||
                  item.requestOrderTicket!=old.requestOrderTicket ||
                  item.requestResponseRecorded!=old.requestResponseRecorded)
                 { Deinit(); return(false); }
               m_items[index]=item;
              }
            else if(item.benchmarkBid!=old.benchmarkBid ||
                    item.benchmarkAsk!=old.benchmarkAsk ||
                    item.benchmarkPoint!=old.benchmarkPoint ||
                    item.benchmarkTimeMsc!=old.benchmarkTimeMsc ||
                    item.benchmarkExecutablePrice!=old.benchmarkExecutablePrice ||
                    (eventType!="REQUEST" && item.requestId!=old.requestId) ||
                    (eventType!="ACK" &&
                     (item.requestRetcode!=old.requestRetcode ||
                      item.requestOrderTicket!=old.requestOrderTicket ||
                      item.requestResponseRecorded!=old.requestResponseRecorded)))
              { Deinit(); return(false); }
            else if(eventType=="RESERVE")
              {
               if(item.status!="PREPARED" || item.orderTicket!=0 ||
                  item.reservationId=="" ||
                  (old.reservationId!="" && old.reservationId!=item.reservationId))
                 { Deinit(); return(false); }
               m_items[index]=item;
              }
            else if(eventType=="REQUEST")
              {
               if(item.status!="PREPARED" || item.orderTicket!=old.orderTicket ||
                  item.reservationId!=old.reservationId || item.requestId==0 ||
                  item.requestResponseRecorded!=old.requestResponseRecorded ||
                  (old.requestId!=0 && old.requestId!=item.requestId))
                 { Deinit(); return(false); }
               m_items[index]=item;
              }
            else if(eventType=="ACK")
              {
               if(item.status!="PREPARED" || item.orderTicket!=old.orderTicket ||
                  item.reservationId!=old.reservationId || item.requestId==0 ||
                  item.requestId!=old.requestId || !item.requestResponseRecorded ||
                  (old.requestResponseRecorded &&
                   (item.requestRetcode!=old.requestRetcode ||
                    item.requestOrderTicket!=old.requestOrderTicket)))
                 { Deinit(); return(false); }
               m_items[index]=item;
              }
            else if(eventType=="BIND")
              {
               if(item.status!="BOUND" || item.orderTicket==0 ||
                  item.reservationId!=old.reservationId ||
                  item.requestResponseRecorded!=old.requestResponseRecorded ||
                  (old.requestOrderTicket>0 &&
                   old.requestOrderTicket!=item.orderTicket) ||
                  (old.status=="BOUND" && old.orderTicket!=item.orderTicket))
                 { Deinit(); return(false); }
               m_items[index]=item;
              }
            else if(eventType=="REJECT")
              {
               if(item.status!="REJECTED" || item.orderTicket!=0 ||
                  item.reservationId!=old.reservationId ||
                  item.requestResponseRecorded!=old.requestResponseRecorded ||
                  old.status=="BOUND")
                 { Deinit(); return(false); }
               m_items[index]=item;
              }
           }
         previous=sequence;
        }
      m_sequence=previous;
      m_ready=true;
      return(true);
     }

   bool IsReady(void) const { return(m_ready && m_handle!=INVALID_HANDLE); }

   string BuildBrokerComment(const string intentId,const bool fullMargin) const
     {
      if(Find(intentId)<0) return("");
      string token=BrokerToken(intentId);
      // Keep the established AXFDX prefix for existing transaction observers.
      string comment=(fullMargin ? "AXFDX|"+token+"|FM" : "AXFDX|"+token);
      // MT5 broker comments are limited; never submit a token that could be truncated.
      if(StringLen(comment)>31)
         return("");
      return(comment);
     }

   // Recover the crash window between broker acceptance and durable order-ticket binding.
   // The comment token is only a lookup key. Broker magic, symbol, side, requested volume,
   // stop price, setup time and unique candidate count must all agree before binding.
   bool ReconcilePreparedOrders(const int maxAgeSeconds,int &boundCount,int &rejectedCount,
                                int &ambiguousCount)
     {
      boundCount=0;
      rejectedCount=0;
      ambiguousCount=0;
      if(!IsReady()) return(false);
      if(PreparedIntentCount()==0) return(true);

      for(int i=0;i<ArraySize(m_items);i++)
        {
         if(m_items[i].status!="PREPARED") continue;
         SAxCampaignIntent intent=m_items[i];
         // Legacy schema rows did not identify fresh entries versus pyramid adds.
         // Never infer the parent lifecycle from incomplete historical metadata.
         if(intent.intentKind=="LEGACY_UNCLASSIFIED")
           {
            ambiguousCount++;
            continue;
           }
         string token=BrokerToken(intent.intentId);
         if(CountTokenOwners(token)!=1)
           {
            ambiguousCount++;
            continue;
           }

         datetime fromTime=intent.createdAt-10;
         datetime toTime=TimeCurrent()+60;
         if(maxAgeSeconds>0 && toTime-fromTime>maxAgeSeconds)
            fromTime=toTime-maxAgeSeconds;
         if(!HistorySelect(fromTime,toTime))
            continue;

         int tokenMatches=0;
         ulong matchedTicket=0;
         ENUM_ORDER_STATE matchedState=ORDER_STATE_STARTED;
         bool metadataMismatch=false;
         double volumeStep=SymbolInfoDouble(intent.symbol,SYMBOL_VOLUME_STEP);
         double tickSize=SymbolInfoDouble(intent.symbol,SYMBOL_TRADE_TICK_SIZE);
         if(volumeStep<=0.0) volumeStep=SymbolInfoDouble(intent.symbol,SYMBOL_VOLUME_MIN);
         if(tickSize<=0.0) tickSize=SymbolInfoDouble(intent.symbol,SYMBOL_POINT);
         if(volumeStep<=0.0 || tickSize<=0.0)
           {
            ambiguousCount++;
            continue;
           }

         for(int n=0;n<HistoryOrdersTotal();n++)
           {
            ulong orderTicket=HistoryOrderGetTicket(n);
            if(orderTicket==0) continue;
            string brokerComment=HistoryOrderGetString(orderTicket,ORDER_COMMENT);
            if(!CommentContainsToken(brokerComment,token))
               continue;
            tokenMatches++;
            long magic=HistoryOrderGetInteger(orderTicket,ORDER_MAGIC);
            string symbol=HistoryOrderGetString(orderTicket,ORDER_SYMBOL);
            ENUM_ORDER_TYPE orderType=(ENUM_ORDER_TYPE)HistoryOrderGetInteger(orderTicket,ORDER_TYPE);
            ENUM_ORDER_STATE state=(ENUM_ORDER_STATE)HistoryOrderGetInteger(orderTicket,ORDER_STATE);
            datetime setupTime=(datetime)HistoryOrderGetInteger(orderTicket,ORDER_TIME_SETUP);
            double volume=HistoryOrderGetDouble(orderTicket,ORDER_VOLUME_INITIAL);
            double stop=HistoryOrderGetDouble(orderTicket,ORDER_SL);
            bool sideMatches=(intent.direction=="BUY" && orderType==ORDER_TYPE_BUY) ||
                             (intent.direction=="SELL" && orderType==ORDER_TYPE_SELL);
            bool metadataMatches=(magic==(long)m_magic && symbol==intent.symbol && sideMatches &&
                                  MathAbs(volume-intent.requestedVolume)<=volumeStep*0.51 &&
                                  MathAbs(stop-intent.intendedStop)<=tickSize*0.51 &&
                                  setupTime>=intent.createdAt-10 &&
                                  setupTime<=intent.createdAt+300);
            if(metadataMatches)
              {
               matchedTicket=orderTicket;
               matchedState=state;
              }
            else
               metadataMismatch=true;
           }

         // Active orders are not returned by HistorySelect. Include them in the
         // candidate count so an old terminal order cannot be bound while a
         // duplicate request carrying the same intent token is still working.
         // A sole active match remains unresolved below because OrderSelect()
         // confirms that its residual broker order is still live.
         for(int n=0;n<OrdersTotal();n++)
           {
            ulong orderTicket=OrderGetTicket(n);
            if(orderTicket==0) continue;
            string brokerComment=OrderGetString(ORDER_COMMENT);
            if(!CommentContainsToken(brokerComment,token))
               continue;
            tokenMatches++;
            long magic=OrderGetInteger(ORDER_MAGIC);
            string symbol=OrderGetString(ORDER_SYMBOL);
            ENUM_ORDER_TYPE orderType=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
            ENUM_ORDER_STATE state=(ENUM_ORDER_STATE)OrderGetInteger(ORDER_STATE);
            datetime setupTime=(datetime)OrderGetInteger(ORDER_TIME_SETUP);
            double volume=OrderGetDouble(ORDER_VOLUME_INITIAL);
            double stop=OrderGetDouble(ORDER_SL);
            bool sideMatches=(intent.direction=="BUY" && orderType==ORDER_TYPE_BUY) ||
                             (intent.direction=="SELL" && orderType==ORDER_TYPE_SELL);
            bool metadataMatches=(magic==(long)m_magic && symbol==intent.symbol && sideMatches &&
                                  MathAbs(volume-intent.requestedVolume)<=volumeStep*0.51 &&
                                  MathAbs(stop-intent.intendedStop)<=tickSize*0.51 &&
                                  setupTime>=intent.createdAt-10 &&
                                  setupTime<=intent.createdAt+300);
            if(metadataMatches)
              {
               matchedTicket=orderTicket;
               matchedState=state;
              }
            else
               metadataMismatch=true;
           }

         if(intent.requestOrderTicket>0 && matchedTicket!=intent.requestOrderTicket)
            metadataMismatch=true;
         if(tokenMatches!=1 || matchedTicket==0 || metadataMismatch)
           {
            if(tokenMatches>0) ambiguousCount++;
            continue;
           }

         // An order state is not sufficient proof that a position exists.
         // Require at least one exact opening deal for this order before binding
         // the intent. This keeps the crash-recovery latch active while MT5 is
         // still publishing the deal/position side of an accepted request.
         double matchingDealVolume=0.0;
         ulong matchingPositionId=0;
         bool dealMetadataMismatch=false;
         double dealTolerance=MathMax(volumeStep*0.51,0.00000001);
         for(int d=0;d<HistoryDealsTotal();d++)
           {
            ulong dealTicket=HistoryDealGetTicket(d);
            if(dealTicket==0 ||
               (ulong)HistoryDealGetInteger(dealTicket,DEAL_ORDER)!=matchedTicket)
               continue;
            long dealMagic=HistoryDealGetInteger(dealTicket,DEAL_MAGIC);
            string dealSymbol=HistoryDealGetString(dealTicket,DEAL_SYMBOL);
            long dealEntry=HistoryDealGetInteger(dealTicket,DEAL_ENTRY);
            long dealType=HistoryDealGetInteger(dealTicket,DEAL_TYPE);
            bool expectedDealType=(intent.direction=="BUY" && dealType==DEAL_TYPE_BUY) ||
                                  (intent.direction=="SELL" && dealType==DEAL_TYPE_SELL);
            ulong dealPositionId=(ulong)HistoryDealGetInteger(dealTicket,DEAL_POSITION_ID);
            if(dealMagic!=(long)m_magic || dealSymbol!=intent.symbol ||
               dealEntry!=DEAL_ENTRY_IN || !expectedDealType || dealPositionId==0 ||
               (matchingPositionId>0 && matchingPositionId!=dealPositionId))
              {
               dealMetadataMismatch=true;
               continue;
              }
            matchingPositionId=dealPositionId;
            double dealVolume=HistoryDealGetDouble(dealTicket,DEAL_VOLUME);
            if(dealVolume<=0.0 || !MathIsValidNumber(dealVolume))
              {
               dealMetadataMismatch=true;
               continue;
              }
            matchingDealVolume+=dealVolume;
           }

         // A partial fill is not a completed submission while the broker still
         // has the residual order active. Keep the intent PREPARED and its risk
         // reservation unresolved until the residual is terminally filled,
         // canceled, rejected or expired. This prevents late residual deals from
         // arriving after campaign handover and escaping its lifecycle.
         bool brokerOrderStillActive=OrderSelect(matchedTicket);
         bool brokerOrderTerminal=(matchedState==ORDER_STATE_FILLED ||
                                   matchedState==ORDER_STATE_CANCELED ||
                                   matchedState==ORDER_STATE_REJECTED ||
                                   matchedState==ORDER_STATE_EXPIRED);
         if(brokerOrderStillActive || !brokerOrderTerminal)
           {
            ambiguousCount++;
            continue;
           }

         // All partial entry deals for one submitted order must resolve to the
         // same stable broker position identifier. Never merge fills from
         // separate netting/hedging lifecycles into one campaign intent.
         bool exactOpeningFill=(matchingPositionId>0 && matchingDealVolume>0.0 &&
                                matchingDealVolume<=intent.requestedVolume+dealTolerance &&
                                !dealMetadataMismatch);
         if(exactOpeningFill)
           {
            if(BindOrder(intent.intentId,matchedTicket))
               boundCount++;
            else
               ambiguousCount++;
           }
         else if(dealMetadataMismatch ||
                 matchingDealVolume>intent.requestedVolume+dealTolerance)
            ambiguousCount++;
         else if(matchedState==ORDER_STATE_REJECTED ||
                 matchedState==ORDER_STATE_CANCELED ||
                 matchedState==ORDER_STATE_EXPIRED)
           {
            if(RejectIntent(intent.intentId))
               rejectedCount++;
            else
               ambiguousCount++;
           }
         else
            ambiguousCount++;
        }
      return(true);
     }

   bool CreateIntent(const SAxCampaignIntent &item)
     {
      if(!IsReady() || !Safe(item.intentId) || !Safe(item.campaignId) ||
         !Safe(item.signalKey) || item.symbol!=m_symbol ||
         (item.direction!="BUY" && item.direction!="SELL") ||
         item.requestedVolume<=0.0 || item.intendedStop<=0.0 ||
         item.riskBudgetMoney<=0.0 || item.createdAt<=0 ||
         item.orderTicket!=0 || item.status!="PREPARED" ||
         (item.intentKind!="FRESH_ENTRY" && item.intentKind!="PYRAMID_ADD") ||
         (item.intentKind=="FRESH_ENTRY" &&
          (item.parentCampaignId!="" || item.parentPositionIdentifier!=0)) ||
         (item.intentKind=="PYRAMID_ADD" &&
          (!Safe(item.parentCampaignId) || item.parentCampaignId!=item.campaignId ||
           item.parentPositionIdentifier==0)) ||
         Find(item.intentId)>=0)
         return(false);
      SAxCampaignIntent prepared=item;
      prepared.benchmarkBid=0.0;
      prepared.benchmarkAsk=0.0;
      prepared.benchmarkPoint=0.0;
      prepared.benchmarkTimeMsc=0;
      prepared.benchmarkExecutablePrice=0.0;
      prepared.requestId=0;
      prepared.requestRetcode=0;
      prepared.requestOrderTicket=0;
       prepared.requestResponseRecorded=false;
      if(!WriteEvent(prepared,"PREPARE")) return(false);
      int n=ArraySize(m_items);
      if(ArrayResize(m_items,n+1)!=n+1) { m_ready=false; return(false); }
      m_items[n]=prepared;
      return(true);
     }

   bool AttachReservation(const string intentId,const string reservationId)
     {
      int i=Find(intentId);
      if(!IsReady() || i<0 || !Safe(reservationId)) return(false);
      SAxCampaignIntent item=m_items[i];
      if(item.status!="PREPARED") return(false);
      if(item.reservationId!="") return(item.reservationId==reservationId);
      item.reservationId=reservationId;
      if(!WriteEvent(item,"RESERVE")) return(false);
      m_items[i]=item;
      return(true);
     }

   bool AttachExecutionBenchmark(const string intentId,const double bid,
                                 const double ask,const double point,
                                 const long timeMsc,const double executablePrice)
     {
      int i=Find(intentId);
      if(!IsReady() || i<0 || bid<=0.0 || ask<bid || point<=0.0 ||
         timeMsc<=0 || executablePrice<=0.0 ||
         !MathIsValidNumber(bid) || !MathIsValidNumber(ask) ||
         !MathIsValidNumber(point) || !MathIsValidNumber(executablePrice))
         return(false);
      SAxCampaignIntent item=m_items[i];
      if(item.status!="PREPARED") return(false);
      double expectedExecutable=(item.direction=="BUY")?ask:bid;
      if(MathAbs(executablePrice-expectedExecutable)>point*0.5)
         return(false);
      if(item.benchmarkTimeMsc>0)
         return(item.benchmarkBid==bid && item.benchmarkAsk==ask &&
                item.benchmarkPoint==point && item.benchmarkTimeMsc==timeMsc &&
                item.benchmarkExecutablePrice==executablePrice);
      item.benchmarkBid=bid;
      item.benchmarkAsk=ask;
      item.benchmarkPoint=point;
      item.benchmarkTimeMsc=timeMsc;
      item.benchmarkExecutablePrice=executablePrice;
      if(!WriteEvent(item,"BENCHMARK")) return(false);
      m_items[i]=item;
      return(true);
     }

   bool AttachRequestId(const string intentId,const uint requestId)
     {
      int i=Find(intentId);
      if(!IsReady() || i<0 || requestId==0) return(false);
      SAxCampaignIntent item=m_items[i];
      if(item.status!="PREPARED") return(false);
      if(item.requestId!=0) return(item.requestId==requestId);
      // MT5 request IDs are the callback correlation key. Never allow one
      // request ID to be owned by two durable campaign intents.
      for(int n=0;n<ArraySize(m_items);n++)
         if(n!=i && m_items[n].requestId==requestId)
            return(false);
      item.requestId=requestId;
      if(!WriteEvent(item,"REQUEST")) return(false);
      m_items[i]=item;
      return(true);
     }

   bool AttachRequestResponse(const string intentId,const uint retcode,
                               const ulong orderTicket)
     {
      int i=Find(intentId);
      if(!IsReady() || i<0) return(false);
      SAxCampaignIntent item=m_items[i];
      if(item.status!="PREPARED" || item.requestId==0) return(false);
      if(item.requestResponseRecorded)
         return(item.requestRetcode==retcode &&
                item.requestOrderTicket==orderTicket);
      item.requestRetcode=retcode;
      item.requestOrderTicket=orderTicket;
      item.requestResponseRecorded=true;
      if(!WriteEvent(item,"ACK")) return(false);
      m_items[i]=item;
      return(true);
     }

   bool FindByRequestId(const uint requestId,SAxCampaignIntent &item) const
     {
      if(requestId==0) return(false);
      int owner=-1;
      for(int i=0;i<ArraySize(m_items);i++)
         if(m_items[i].requestId==requestId)
           {
            if(owner>=0) return(false);
            owner=i;
           }
      if(owner<0) return(false);
      item=m_items[owner];
      return(item.status=="PREPARED" || item.status=="BOUND" || item.status=="REJECTED");
     }

   bool BindOrder(const string intentId,const ulong orderTicket)
     {
      int i=Find(intentId);
      if(!IsReady() || i<0 || orderTicket==0) return(false);
      SAxCampaignIntent item=m_items[i];
      if(item.status=="BOUND") return(item.orderTicket==orderTicket);
      if(item.status!="PREPARED" ||
         (item.requestOrderTicket>0 && item.requestOrderTicket!=orderTicket))
         return(false);
      item.orderTicket=orderTicket;
      item.status="BOUND";
      if(!WriteEvent(item,"BIND")) return(false);
      m_items[i]=item;
      return(true);
     }

   bool RejectIntent(const string intentId)
     {
      int i=Find(intentId);
      if(!IsReady() || i<0) return(false);
      SAxCampaignIntent item=m_items[i];
      if(item.status=="REJECTED") return(true);
      if(item.status!="PREPARED") return(false);
      item.status="REJECTED";
      if(!WriteEvent(item,"REJECT")) return(false);
      m_items[i]=item;
      return(true);
     }

   bool FindByIntentId(const string intentId,SAxCampaignIntent &item) const
     {
      int index=Find(intentId);
      if(index<0) return(false);
      item=m_items[index];
      return(true);
     }

   bool FindByOrderTicket(const ulong orderTicket,SAxCampaignIntent &item) const
     {
      if(orderTicket==0) return(false);
      for(int i=0;i<ArraySize(m_items);i++)
         if(m_items[i].orderTicket==orderTicket && m_items[i].status=="BOUND")
           { item=m_items[i]; return(true); }
      return(false);
     }

   bool FindByBrokerComment(const string brokerComment,SAxCampaignIntent &item) const
     {
      if(!IsReady() || brokerComment=="")
         return(false);
      int owner=-1;
      for(int i=0;i<ArraySize(m_items);i++)
        {
         string token=BrokerToken(m_items[i].intentId);
         if(!CommentContainsToken(brokerComment,token))
            continue;
         if(CountTokenOwners(token)!=1 || owner>=0)
            return(false);
         if(m_items[i].status!="PREPARED" && m_items[i].status!="BOUND")
            return(false);
         owner=i;
        }
      if(owner<0)
         return(false);
      item=m_items[owner];
      return(true);
     }

   bool HasUnresolvedIntent(void) const
     {
      for(int i=0;i<ArraySize(m_items);i++)
         if(m_items[i].status=="PREPARED") return(true);
      return(false);
     }

   int PreparedIntentCount(void) const
     {
      int count=0;
      for(int i=0;i<ArraySize(m_items);i++)
         if(m_items[i].status=="PREPARED") count++;
      return(count);
     }

   bool FindOnlyPreparedIntent(SAxCampaignIntent &item) const
     {
      int found=-1;
      for(int i=0;i<ArraySize(m_items);i++)
         if(m_items[i].status=="PREPARED")
           {
            if(found>=0) return(false);
            found=i;
           }
      if(found<0) return(false);
      item=m_items[found];
      return(true);
     }

   void Deinit(void)
     {
      if(m_handle!=INVALID_HANDLE) FileClose(m_handle);
      m_handle=INVALID_HANDLE;
      m_ready=false;
     }
  };
#endif // AX_CAMPAIGNINTENTJOURNAL_MQH
