//+------------------------------------------------------------------+
//| CampaignDealFillJournal.mqh                                      |
//| Append-only broker-confirmed entry-deal ledger.                  |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_CAMPAIGNDEALFILLJOURNAL_MQH
#define AX_CAMPAIGNDEALFILLJOURNAL_MQH

struct SAxCampaignDealFill
  {
   ulong dealTicket;
   ulong orderTicket;
   ulong positionIdentifier;
   string symbol;
   string direction;
   double volume;
   double price;
   long timeMsc;
   string intentId;
   double benchmarkBid;
   double benchmarkAsk;
   double benchmarkPoint;
   long benchmarkTimeMsc;
   double benchmarkExecutablePrice;
   double adverseSlippagePoints;
   double favorableSlippagePoints;
  };

class CCampaignDealFillJournal
  {
private:
   string m_fileName;
   long m_login;
   ulong m_magic;
   uint m_serverHash;
   int m_handle;
   bool m_ready;
   long m_sequence;
   string m_symbols[];
   SAxCampaignDealFill m_fills[];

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
      return(value!="" && StringFind(value,"|")<0 &&
             StringFind(value,"\r")<0 && StringFind(value,"\n")<0);
     }

   bool AllowedSymbol(const string symbol) const
     {
      for(int i=0;i<ArraySize(m_symbols);i++)
         if(m_symbols[i]==symbol) return(true);
      return(false);
     }

   int FindDeal(const ulong dealTicket) const
     {
      for(int i=0;i<ArraySize(m_fills);i++)
         if(m_fills[i].dealTicket==dealTicket) return(i);
      return(-1);
     }

   string Header(void) const
     {
      return(StringFormat("AXDF|2|%I64d|%I64u|%u",m_login,m_magic,m_serverHash));
     }

   string LegacyHeader(void) const
     {
      return(StringFormat("AXDF|1|%I64d|%I64u|%u",m_login,m_magic,m_serverHash));
     }

   string Serialize(const SAxCampaignDealFill &fill,const long sequence) const
     {
      string payload=StringFormat("AXDF|2|%I64d|%I64u|%I64u|%I64u|%s|%s|%s|%s|%I64d|%s|%s|%s|%s|%I64d|%s|%s|%s",
         sequence,fill.dealTicket,fill.orderTicket,fill.positionIdentifier,
         fill.symbol,fill.direction,DoubleToString(fill.volume,12),
         DoubleToString(fill.price,12),fill.timeMsc,fill.intentId,
         DoubleToString(fill.benchmarkBid,12),DoubleToString(fill.benchmarkAsk,12),
         DoubleToString(fill.benchmarkPoint,12),fill.benchmarkTimeMsc,
         DoubleToString(fill.benchmarkExecutablePrice,12),
         DoubleToString(fill.adverseSlippagePoints,8),
         DoubleToString(fill.favorableSlippagePoints,8));
      return(payload+"|"+IntegerToString((long)HashText(payload)));
     }

   bool Parse(const string line,long &sequence,SAxCampaignDealFill &fill) const
     {
      string f[];
      int fieldCount=StringSplit(line,'|',f);
      if((fieldCount!=13 && fieldCount!=20) || f[0]!="AXDF" ||
         (f[1]!="1" && f[1]!="2") ||
         (f[1]=="1" && fieldCount!=13) || (f[1]=="2" && fieldCount!=20))
         return(false);
      int last=StringLen(line)-1;
      int delimiter=-1;
      for(int i=last;i>=0;i--)
         if(StringGetCharacter(line,i)=='|') { delimiter=i; break; }
      int checksumIndex=fieldCount-1;
      if(delimiter<0 ||
         (uint)StringToInteger(f[checksumIndex])!=HashText(StringSubstr(line,0,delimiter)))
         return(false);
      sequence=StringToInteger(f[2]);
      fill.dealTicket=(ulong)StringToInteger(f[3]);
      fill.orderTicket=(ulong)StringToInteger(f[4]);
      fill.positionIdentifier=(ulong)StringToInteger(f[5]);
      fill.symbol=f[6];
      fill.direction=f[7];
      fill.volume=StringToDouble(f[8]);
      fill.price=StringToDouble(f[9]);
      fill.timeMsc=StringToInteger(f[10]);
      fill.intentId=f[11];
      fill.benchmarkBid=(fieldCount==20)?StringToDouble(f[12]):0.0;
      fill.benchmarkAsk=(fieldCount==20)?StringToDouble(f[13]):0.0;
      fill.benchmarkPoint=(fieldCount==20)?StringToDouble(f[14]):0.0;
      fill.benchmarkTimeMsc=(fieldCount==20)?StringToInteger(f[15]):0;
      fill.benchmarkExecutablePrice=(fieldCount==20)?StringToDouble(f[16]):0.0;
      fill.adverseSlippagePoints=(fieldCount==20)?StringToDouble(f[17]):0.0;
      fill.favorableSlippagePoints=(fieldCount==20)?StringToDouble(f[18]):0.0;
      bool benchmarkAbsent=(fill.benchmarkTimeMsc==0 &&
         fill.benchmarkBid==0.0 && fill.benchmarkAsk==0.0 &&
         fill.benchmarkPoint==0.0 && fill.benchmarkExecutablePrice==0.0 &&
         fill.adverseSlippagePoints==0.0 && fill.favorableSlippagePoints==0.0);
      double expectedExecutable=(fill.direction=="BUY")?
         fill.benchmarkAsk:fill.benchmarkBid;
      double signedSlippage=0.0;
      if(fill.benchmarkPoint>0.0)
         signedSlippage=(fill.direction=="BUY")?
            (fill.price-fill.benchmarkAsk)/fill.benchmarkPoint:
            (fill.benchmarkBid-fill.price)/fill.benchmarkPoint;
      bool benchmarkValid=(fill.benchmarkTimeMsc>0 &&
         MathIsValidNumber(fill.benchmarkBid) && fill.benchmarkBid>0.0 &&
         MathIsValidNumber(fill.benchmarkAsk) && fill.benchmarkAsk>=fill.benchmarkBid &&
         MathIsValidNumber(fill.benchmarkPoint) && fill.benchmarkPoint>0.0 &&
         MathIsValidNumber(fill.benchmarkExecutablePrice) &&
         fill.benchmarkExecutablePrice>0.0 &&
         MathAbs(fill.benchmarkExecutablePrice-expectedExecutable)<=fill.benchmarkPoint*0.5 &&
         MathIsValidNumber(fill.adverseSlippagePoints) && fill.adverseSlippagePoints>=0.0 &&
         MathIsValidNumber(fill.favorableSlippagePoints) && fill.favorableSlippagePoints>=0.0 &&
         MathAbs(fill.adverseSlippagePoints-MathMax(0.0,signedSlippage))<=0.000001 &&
         MathAbs(fill.favorableSlippagePoints-MathMax(0.0,-signedSlippage))<=0.000001);
      return(sequence>0 && (benchmarkAbsent || benchmarkValid) &&
             fill.dealTicket>0 && fill.orderTicket>0 &&
             fill.positionIdentifier>0 && Safe(fill.symbol) &&
             (fill.direction=="BUY" || fill.direction=="SELL") &&
             MathIsValidNumber(fill.volume) && fill.volume>0.0 &&
             MathIsValidNumber(fill.price) && fill.price>0.0 &&
             fill.timeMsc>0 && Safe(fill.intentId));
     }

public:
                     CCampaignDealFillJournal(void)
     {
      m_fileName="";
      m_login=0;
      m_magic=0;
      m_serverHash=0;
      m_handle=INVALID_HANDLE;
      m_ready=false;
      m_sequence=0;
      ArrayResize(m_symbols,0);
      ArrayResize(m_fills,0);
     }

   bool Init(const ulong magic,const string csvSymbols)
     {
      Deinit();
      if(magic==0 || csvSymbols=="") return(false);
      m_login=AccountInfoInteger(ACCOUNT_LOGIN);
      string server=AccountInfoString(ACCOUNT_SERVER);
      if(m_login<=0 || server=="") return(false);
      m_magic=magic;
      m_serverHash=HashText(server);
      string tokens[];
      int count=StringSplit(csvSymbols,StringGetCharacter(",",0),tokens);
      for(int i=0;i<count;i++)
        {
         StringTrimLeft(tokens[i]);
         StringTrimRight(tokens[i]);
         if(tokens[i]=="") continue;
         bool duplicate=false;
         for(int n=0;n<ArraySize(m_symbols);n++)
            if(m_symbols[n]==tokens[i]) duplicate=true;
         if(duplicate) continue;
         int size=ArraySize(m_symbols);
         if(ArrayResize(m_symbols,size+1)!=size+1) { Deinit(); return(false); }
         m_symbols[size]=tokens[i];
        }
      if(ArraySize(m_symbols)==0) { Deinit(); return(false); }
      m_fileName=StringFormat("FlipDemon_DealFills_%I64d_%I64u_%u.log",
                              m_login,m_magic,m_serverHash);
      if(!FileIsExist(m_fileName))
        {
         int create=FileOpen(m_fileName,FILE_WRITE|FILE_TXT|FILE_ANSI);
         if(create==INVALID_HANDLE) { Deinit(); return(false); }
         string header=Header()+"\r\n";
         uint expected=(uint)StringLen(header);
         uint written=FileWriteString(create,header);
         FileFlush(create);
         FileClose(create);
         if(written!=expected) { Deinit(); return(false); }
        }
      m_handle=FileOpen(m_fileName,FILE_READ|FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(m_handle==INVALID_HANDLE) { Deinit(); return(false); }
      if(FileIsEnding(m_handle))
         { Deinit(); return(false); }
      string fileHeader=FileReadString(m_handle);
      if(fileHeader!=Header() && fileHeader!=LegacyHeader())
         { Deinit(); return(false); }
      long previous=0;
      while(!FileIsEnding(m_handle))
        {
         string line=FileReadString(m_handle);
         if(line=="") continue;
         long sequence=0;
         SAxCampaignDealFill fill;
         if(!Parse(line,sequence,fill) || sequence!=previous+1 ||
            FindDeal(fill.dealTicket)>=0)
            { Deinit(); return(false); }
         int size=ArraySize(m_fills);
         if(ArrayResize(m_fills,size+1)!=size+1) { Deinit(); return(false); }
         m_fills[size]=fill;
         previous=sequence;
        }
      m_sequence=previous;
      m_ready=true;
      return(true);
     }

   bool IsReady(void) const { return(m_ready && m_handle!=INVALID_HANDLE); }

   bool Record(const SAxCampaignDealFill &fill)
     {
      if(!IsReady() || fill.dealTicket==0 || fill.orderTicket==0 ||
         fill.positionIdentifier==0 || !AllowedSymbol(fill.symbol) ||
         !Safe(fill.intentId) ||
         (fill.direction!="BUY" && fill.direction!="SELL") ||
         !MathIsValidNumber(fill.volume) || fill.volume<=0.0 ||
         !MathIsValidNumber(fill.price) || fill.price<=0.0 || fill.timeMsc<=0)
         return(false);
      int existing=FindDeal(fill.dealTicket);
      if(existing>=0)
        {
         SAxCampaignDealFill old=m_fills[existing];
         bool sameDeal=(old.orderTicket==fill.orderTicket &&
                old.positionIdentifier==fill.positionIdentifier &&
                old.symbol==fill.symbol && old.direction==fill.direction &&
                old.volume==fill.volume && old.price==fill.price &&
                old.timeMsc==fill.timeMsc && old.intentId==fill.intentId);
         if(!sameDeal) return(false);
         // A schema-1 fill has no dispatch-time benchmark. Preserve it as
         // historical execution data, but never manufacture benchmark evidence
         // during restart replay.
         if(old.benchmarkTimeMsc==0) return(true);
         return(old.benchmarkBid==fill.benchmarkBid && old.benchmarkAsk==fill.benchmarkAsk &&
                old.benchmarkPoint==fill.benchmarkPoint &&
                old.benchmarkTimeMsc==fill.benchmarkTimeMsc &&
                old.benchmarkExecutablePrice==fill.benchmarkExecutablePrice &&
                old.adverseSlippagePoints==fill.adverseSlippagePoints &&
                old.favorableSlippagePoints==fill.favorableSlippagePoints);
        }
      bool benchmarkAbsent=(fill.benchmarkTimeMsc==0 &&
         fill.benchmarkBid==0.0 && fill.benchmarkAsk==0.0 &&
         fill.benchmarkPoint==0.0 && fill.benchmarkExecutablePrice==0.0 &&
         fill.adverseSlippagePoints==0.0 && fill.favorableSlippagePoints==0.0);
      if(!benchmarkAbsent)
        {
         double expectedExecutable=(fill.direction=="BUY")?
            fill.benchmarkAsk:fill.benchmarkBid;
         if(fill.benchmarkTimeMsc<=0 || fill.benchmarkBid<=0.0 ||
            fill.benchmarkAsk<fill.benchmarkBid || fill.benchmarkPoint<=0.0 ||
            fill.benchmarkExecutablePrice<=0.0 ||
            MathAbs(fill.benchmarkExecutablePrice-expectedExecutable)>fill.benchmarkPoint*0.5 ||
            !MathIsValidNumber(fill.benchmarkBid) ||
            !MathIsValidNumber(fill.benchmarkAsk) ||
            !MathIsValidNumber(fill.benchmarkPoint) ||
            !MathIsValidNumber(fill.benchmarkExecutablePrice) ||
            !MathIsValidNumber(fill.adverseSlippagePoints) ||
            !MathIsValidNumber(fill.favorableSlippagePoints) ||
            fill.adverseSlippagePoints<0.0 || fill.favorableSlippagePoints<0.0)
            return(false);
         double signedSlippage=(fill.direction=="BUY")?
            (fill.price-fill.benchmarkAsk)/fill.benchmarkPoint:
            (fill.benchmarkBid-fill.price)/fill.benchmarkPoint;
         if(MathAbs(fill.adverseSlippagePoints-MathMax(0.0,signedSlippage))>0.000001 ||
            MathAbs(fill.favorableSlippagePoints-MathMax(0.0,-signedSlippage))>0.000001)
            return(false);
        }
      string line=Serialize(fill,m_sequence+1)+"\r\n";
      FileSeek(m_handle,0,SEEK_END);
      uint expected=(uint)StringLen(line);
      uint written=FileWriteString(m_handle,line);
      FileFlush(m_handle);
      if(written!=expected) { m_ready=false; return(false); }
      int size=ArraySize(m_fills);
      if(ArrayResize(m_fills,size+1)!=size+1) { m_ready=false; return(false); }
      m_fills[size]=fill;
      m_sequence++;
      return(true);
     }

   bool AggregateOrder(const ulong orderTicket,const string intentId,
                       double &volume,int &dealCount) const
     {
      volume=0.0;
      dealCount=0;
      if(!IsReady() || orderTicket==0 || intentId=="") return(false);
      for(int i=0;i<ArraySize(m_fills);i++)
         if(m_fills[i].orderTicket==orderTicket && m_fills[i].intentId==intentId)
           {
            volume+=m_fills[i].volume;
            dealCount++;
           }
      return(dealCount>0 && MathIsValidNumber(volume) && volume>0.0);
     }

   // Resolve execution evidence by the broker's immutable deal ticket.
   // Never substitute a callback-time quote when the original dispatch benchmark
   // is unavailable or belongs to another symbol.
   bool FindByDealTicket(const ulong dealTicket,SAxCampaignDealFill &fillOut) const
     {
      if(!IsReady() || dealTicket==0) return(false);
      for(int i=0;i<ArraySize(m_fills);i++)
         if(m_fills[i].dealTicket==dealTicket)
           {
            fillOut=m_fills[i];
            return(true);
           }
      return(false);
     }

   int DealCount(void) const { return(ArraySize(m_fills)); }

   void Deinit(void)
     {
      if(m_handle!=INVALID_HANDLE) FileClose(m_handle);
      m_handle=INVALID_HANDLE;
      m_ready=false;
      m_sequence=0;
      ArrayResize(m_symbols,0);
      ArrayResize(m_fills,0);
     }
  };
#endif // AX_CAMPAIGNDEALFILLJOURNAL_MQH
