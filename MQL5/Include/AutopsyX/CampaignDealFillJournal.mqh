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
             StringFind(value,"\\r")<0 && StringFind(value,"\\n")<0);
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
      return(StringFormat("AXDF|1|%I64d|%I64u|%u",m_login,m_magic,m_serverHash));
     }

   string Serialize(const SAxCampaignDealFill &fill,const long sequence) const
     {
      string payload=StringFormat("AXDF|1|%I64d|%I64u|%I64u|%I64u|%I64u|%s|%s|%s|%s|%I64d|%s",
         sequence,fill.dealTicket,fill.orderTicket,fill.positionIdentifier,
         fill.symbol,fill.direction,DoubleToString(fill.volume,12),
         DoubleToString(fill.price,12),fill.timeMsc,fill.intentId);
      return(payload+"|"+IntegerToString((long)HashText(payload)));
     }

   bool Parse(const string line,long &sequence,SAxCampaignDealFill &fill) const
     {
      string f[];
      if(StringSplit(line,'|',f)!=13 || f[0]!="AXDF" || f[1]!="1")
         return(false);
      int delimiter=StringFind(line,"|",StringLen(line)-1);
      if(delimiter<0) return(false);
      int last=StringLen(line)-1;
      delimiter=-1;
      for(int i=last;i>=0;i--)
         if(StringGetCharacter(line,i)=='|') { delimiter=i; break; }
      if(delimiter<0 ||
         (uint)StringToInteger(f[12])!=HashText(StringSubstr(line,0,delimiter)))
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
      return(sequence>0 && fill.dealTicket>0 && fill.orderTicket>0 &&
             fill.positionIdentifier>0 && AllowedSymbol(fill.symbol) &&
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
         string header=Header()+"\\r\\n";
         uint expected=(uint)StringLen(header);
         uint written=FileWriteString(create,header);
         FileFlush(create);
         FileClose(create);
         if(written!=expected) { Deinit(); return(false); }
        }
      m_handle=FileOpen(m_fileName,FILE_READ|FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(m_handle==INVALID_HANDLE) { Deinit(); return(false); }
      if(FileIsEnding(m_handle) || FileReadString(m_handle)!=Header())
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
         return(old.orderTicket==fill.orderTicket &&
                old.positionIdentifier==fill.positionIdentifier &&
                old.symbol==fill.symbol && old.direction==fill.direction &&
                old.volume==fill.volume && old.price==fill.price &&
                old.timeMsc==fill.timeMsc && old.intentId==fill.intentId);
        }
      string line=Serialize(fill,m_sequence+1)+"\\r\\n";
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
