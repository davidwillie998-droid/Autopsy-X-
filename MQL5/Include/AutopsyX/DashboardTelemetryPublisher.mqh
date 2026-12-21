//+------------------------------------------------------------------+
//| DashboardTelemetryPublisher.mqh                                  |
//| Authenticated, read-only MT5 portfolio snapshot publisher.       |
//| Never submits, modifies or closes broker orders.                 |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_DASHBOARD_TELEMETRY_PUBLISHER_MQH
#define AX_DASHBOARD_TELEMETRY_PUBLISHER_MQH

#include <AutopsyX/MultiSymbolPortfolioContext.mqh>
#include <AutopsyX/MultiSymbolPositionStateRegistry.mqh>
#include <AutopsyX/IQ200Telemetry.mqh>

class CDashboardTelemetryPublisher
  {
private:
   string m_baseUrl;
   string m_bridgeKey;
   int    m_timeoutMs;
   int    m_refreshSeconds;
   ulong  m_lastPublishMs;
   ulong  m_lastEventPublishMs;
   bool   m_ready;
   string m_lastError;

   bool IsAllowedTransportUrl(const string url) const
     {
      if(StringFind(url,"https://")==0) return(true);
      string prefix="http://127.0.0.1";
      if(StringFind(url,prefix)!=0) return(false);
      int prefixLength=StringLen(prefix);
      if(StringLen(url)==prefixLength) return(true);
      return(StringSubstr(url,prefixLength,1)==":");
     }

   string JsonEscape(const string value) const
     {
      string out="";
      for(int i=0;i<StringLen(value);i++)
        {
         ushort ch=StringGetCharacter(value,i);
         if(ch==34) out+="\\\"";
         else if(ch==92) out+="\\\\";
         else if(ch==10) out+="\\n";
         else if(ch==13) out+="\\r";
         else if(ch==9) out+="\\t";
         else out+=ShortToString(ch);
        }
      return(out);
     }

   string BoolJson(const bool value) const
     {
      return(value?"true":"false");
     }

   uint AccountServerHash(void) const
     {
      string accountServer=AccountInfoString(ACCOUNT_SERVER);
      uint hash=2166136261;
      for(int i=0;i<StringLen(accountServer);i++)
         hash=(hash ^ (uint)StringGetCharacter(accountServer,i))*16777619;
      return(hash);
     }

   bool AddSymbolRow(const string symbol,CMultiSymbolPortfolioContext &portfolio,
                     string &rows[],string &knownSymbols[]) const
     {
      if(symbol=="" || ArraySize(rows)>=100) return(false);
      string normalized=symbol;
      StringToUpper(normalized);
      for(int i=0;i<ArraySize(knownSymbols);i++)
         if(knownSymbols[i]==normalized) return(true);

      MqlTick tick;
      if(!SymbolInfoTick(symbol,tick) || tick.bid<=0.0 || tick.ask<tick.bid)
         return(false);

      SAxPortfolioSymbolSnapshot snapshot;
      bool haveSnapshot=portfolio.GetSnapshot(symbol,snapshot);
      int signalDirection=0;
      int trendDirection=0;
      bool initialized=false,directionReady=false,signalReady=false;
      double spreadPoints=0.0;
      if(haveSnapshot)
        {
         initialized=snapshot.initialized;
         directionReady=snapshot.directionReady;
         signalReady=snapshot.signalReady;
         if(snapshot.signalReady)
            signalDirection=snapshot.allowsBuy?1:(snapshot.allowsSell?-1:0);
         trendDirection=snapshot.trendAllowsBuy?1:
                        (snapshot.trendAllowsSell?-1:0);
         spreadPoints=snapshot.spreadPoints;
        }
      string row="{"+
         "\"symbol\":\""+JsonEscape(symbol)+"\","+
         "\"bid\":"+DoubleToString(tick.bid,10)+","+
         "\"ask\":"+DoubleToString(tick.ask,10)+","+
         "\"spreadPoints\":"+DoubleToString(spreadPoints,2)+","+
         "\"initialized\":"+BoolJson(initialized)+","+
         "\"directionReady\":"+BoolJson(directionReady)+","+
         "\"signalReady\":"+BoolJson(signalReady)+","+
         "\"signalDirection\":"+(string)signalDirection+","+
         "\"trendDirection\":"+(string)trendDirection+"}";
      int count=ArraySize(rows);
      if(ArrayResize(rows,count+1)!=count+1 ||
         ArrayResize(knownSymbols,count+1)!=count+1)
         return(false);
      rows[count]=row;
      knownSymbols[count]=normalized;
      return(true);
     }

   bool PostEvents(const string payload)
     {
      if(!m_ready) return(false);
      char requestData[];
      int byteCount=StringToCharArray(payload,requestData,0,WHOLE_ARRAY,CP_UTF8);
      if(byteCount<=1 || ArrayResize(requestData,byteCount-1)!=byteCount-1)
        {
         m_lastError="TRADE_EVENT_REQUEST_ENCODING_FAILED";
         return(false);
        }
      char responseData[];
      string responseHeaders="";
      string headers="Content-Type: application/json\r\n"+
                     "Accept: application/json\r\n"+
                     "x-bridge-key: "+m_bridgeKey+"\r\n";
      ResetLastError();
      int status=WebRequest("POST",m_baseUrl+"/ingest/events",headers,
                            m_timeoutMs,requestData,responseData,responseHeaders);
      if(status<200 || status>=300)
        {
         m_lastError=StringFormat("TRADE_EVENT_HTTP_%d_TERMINAL_ERROR_%d",
                                  status,GetLastError());
         return(false);
        }
      string response=CharArrayToString(responseData,0,WHOLE_ARRAY,CP_UTF8);
      if(StringFind(response,"\"ok\":true")<0)
        {
         m_lastError="TRADE_EVENT_BRIDGE_ACK_INVALID";
         return(false);
        }
      m_lastError="TRADE_EVENTS_ACKNOWLEDGED";
      return(true);
     }

   string TerminalIdentity(void) const
     {
      string terminalPath=TerminalInfoString(TERMINAL_DATA_PATH);
      uint terminalHash=2166136261;
      for(int pathIndex=0;pathIndex<StringLen(terminalPath);pathIndex++)
         terminalHash=(terminalHash ^ (uint)StringGetCharacter(terminalPath,pathIndex))*16777619;
      return(StringFormat("MT5-%08X-%I64d-%08X",terminalHash,
                          (long)AccountInfoInteger(ACCOUNT_LOGIN),AccountServerHash()));
     }

   string EventCursorKey(const string terminalId,const string journalName) const
     {
      string source=terminalId+"|"+journalName;
      uint hash=2166136261;
      for(int i=0;i<StringLen(source);i++)
         hash=(hash ^ (uint)StringGetCharacter(source,i))*16777619;
      return(StringFormat("AXIQ200_ACK_%08X",hash));
     }

   bool Post(const string payload)
     {
      if(!m_ready) return(false);
      char requestData[];
      int byteCount=StringToCharArray(payload,requestData,0,WHOLE_ARRAY,CP_UTF8);
      if(byteCount<=1 || ArrayResize(requestData,byteCount-1)!=byteCount-1)
        {
         m_lastError="TELEMETRY_REQUEST_ENCODING_FAILED";
         return(false);
        }
      char responseData[];
      string responseHeaders="";
      string headers="Content-Type: application/json\r\n"+
                     "Accept: application/json\r\n"+
                     "x-bridge-key: "+m_bridgeKey+"\r\n";
      ResetLastError();
      int status=WebRequest("POST",m_baseUrl+"/ingest/portfolio",headers,
                            m_timeoutMs,requestData,responseData,responseHeaders);
      if(status<200 || status>=300)
        {
         m_lastError=StringFormat("TELEMETRY_HTTP_%d_TERMINAL_ERROR_%d",
                                  status,GetLastError());
         return(false);
        }
      m_lastError="PUBLISHED";
      return(true);
     }

public:
   CDashboardTelemetryPublisher(void)
     {
      m_baseUrl="";
      m_bridgeKey="";
      m_timeoutMs=3000;
      m_refreshSeconds=5;
      m_lastPublishMs=0;
      m_lastEventPublishMs=0;
      m_ready=false;
      m_lastError="NOT_CONFIGURED";
     }

   bool Configure(const string baseUrl,const string bridgeKey,
                  const int timeoutMs,const int refreshSeconds)
     {
      m_ready=false;
      if(!IsAllowedTransportUrl(baseUrl) || StringLen(bridgeKey)<16 ||
         timeoutMs<500 || timeoutMs>30000 ||
         refreshSeconds<2 || refreshSeconds>300)
        {
         m_lastError="INVALID_DASHBOARD_TELEMETRY_CONFIGURATION";
         return(false);
        }
      m_baseUrl=baseUrl;
      while(StringLen(m_baseUrl)>0 &&
            StringSubstr(m_baseUrl,StringLen(m_baseUrl)-1,1)=="/")
         m_baseUrl=StringSubstr(m_baseUrl,0,StringLen(m_baseUrl)-1);
      m_bridgeKey=bridgeKey;
      m_timeoutMs=timeoutMs;
      m_refreshSeconds=refreshSeconds;
      m_lastPublishMs=0;
      m_lastEventPublishMs=0;
      m_ready=true;
      m_lastError="CONFIGURED";
      return(true);
     }

   void Release(void)
     {
      m_baseUrl="";
      m_bridgeKey="";
      m_ready=false;
      m_lastPublishMs=0;
      m_lastEventPublishMs=0;
      m_lastError="RELEASED";
     }

   bool Publish(CMultiSymbolPortfolioContext &portfolio,
                CMultiSymbolPositionStateRegistry &positionRegistry)
     {
      if(!m_ready) return(false);
      ulong nowTick=GetTickCount64();
      ulong interval=(ulong)m_refreshSeconds*1000;
      if(m_lastPublishMs>0 && nowTick>=m_lastPublishMs &&
         nowTick-m_lastPublishMs<interval)
         return(true);
      // Throttle failed attempts too. A bridge outage must not turn the one-second
      // timer into a synchronous request loop.
      m_lastPublishMs=nowTick;

      string symbolRows[];
      string knownSymbols[];
      ArrayResize(symbolRows,0);
      ArrayResize(knownSymbols,0);
      for(int i=0;i<portfolio.SymbolCount();i++)
        {
         SAxPortfolioSymbolSnapshot snapshot;
         if(!portfolio.GetSnapshotAt(i,snapshot) || snapshot.symbol=="")
            continue;
         AddSymbolRow(snapshot.symbol,portfolio,symbolRows,knownSymbols);
        }

      string positionRows[];
      ArrayResize(positionRows,0);
      datetime terminalNow=TimeCurrent();
      datetime utcNow=TimeGMT();
      long publishedAtMs=(long)utcNow*1000;
      for(int positionIndex=0;positionIndex<PositionsTotal();positionIndex++)
        {
         ulong ticket=PositionGetTicket(positionIndex);
         if(ticket==0) continue;
         string symbol=PositionGetString(POSITION_SYMBOL);
         if(symbol=="") continue;
         if(!AddSymbolRow(symbol,portfolio,symbolRows,knownSymbols))
           {
            m_lastError="TELEMETRY_POSITION_SYMBOL_QUOTE_UNAVAILABLE:"+symbol;
            return(false); // Never publish a snapshot that silently omits a live broker position.
           }
         long positionTime=(long)PositionGetInteger(POSITION_TIME);
         long openedAtMs=(long)(utcNow-(terminalNow-(datetime)positionTime))*1000;
         if(openedAtMs<=0 || openedAtMs>publishedAtMs)
           {
            m_lastError="TELEMETRY_POSITION_OPEN_TIME_INVALID:"+symbol;
            return(false); // Never silently omit a broker-selected open position.
           }
         long positionType=PositionGetInteger(POSITION_TYPE);
         int direction=(positionType==POSITION_TYPE_BUY)?1:0;
         ulong positionIdentifier=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
         ulong positionMagic=(ulong)PositionGetInteger(POSITION_MAGIC);
         SAxPositionLifecycleRecord lifecycle;
         bool lifecycleKnown=(positionIdentifier>0 &&
            positionRegistry.FindByIdentifier(positionIdentifier,lifecycle) &&
            lifecycle.positionIdentifier==positionIdentifier &&
            lifecycle.ticket==ticket && lifecycle.symbol==symbol &&
            lifecycle.magic==positionMagic && lifecycle.state.active &&
            lifecycle.state.campaignId!="" && lifecycle.state.setupId!="" &&
            ((lifecycle.state.dir==AX_DIR_BUY && positionType==POSITION_TYPE_BUY) ||
             (lifecycle.state.dir==AX_DIR_SELL && positionType==POSITION_TYPE_SELL)));
         string campaignId=lifecycleKnown?lifecycle.state.campaignId:"";
         string setupId=lifecycleKnown?lifecycle.state.setupId:"";
         string entryModel=lifecycleKnown?lifecycle.state.entryModel:"";
         string entryReason=lifecycleKnown?lifecycle.state.entryReason:"";
         double entryConfidence=lifecycleKnown?lifecycle.state.entryConfidence:0.0;
         double entryBuyScore=lifecycleKnown?lifecycle.state.entryBuyScore:0.0;
         double entrySellScore=lifecycleKnown?lifecycle.state.entrySellScore:0.0;
         double initialStop=lifecycleKnown?lifecycle.state.initialSlPrice:0.0;
         double initialTarget=lifecycleKnown?lifecycle.state.initialTpPrice:0.0;
         string row="{"+
            "\"ticket\":\""+(string)ticket+"\","+
            "\"positionIdentifier\":\""+(string)PositionGetInteger(POSITION_IDENTIFIER)+"\","+
            "\"magic\":\""+(string)positionMagic+"\","+
            "\"symbol\":\""+JsonEscape(symbol)+"\","+
            "\"direction\":"+(string)direction+","+
            "\"volume\":"+DoubleToString(PositionGetDouble(POSITION_VOLUME),8)+","+
            "\"openPrice\":"+DoubleToString(PositionGetDouble(POSITION_PRICE_OPEN),10)+","+
            "\"currentPrice\":"+DoubleToString(PositionGetDouble(POSITION_PRICE_CURRENT),10)+","+
            "\"profit\":"+DoubleToString(PositionGetDouble(POSITION_PROFIT),2)+","+
            "\"swap\":"+DoubleToString(PositionGetDouble(POSITION_SWAP),2)+","+
            "\"stopLoss\":"+DoubleToString(PositionGetDouble(POSITION_SL),10)+","+
            "\"takeProfit\":"+DoubleToString(PositionGetDouble(POSITION_TP),10)+","+
            "\"openedAtMs\":"+(string)openedAtMs+","+
            "\"lifecycleKnown\":"+BoolJson(lifecycleKnown)+","+ 
            "\"campaignId\":\""+JsonEscape(campaignId)+"\","+ 
            "\"setupId\":\""+JsonEscape(setupId)+"\","+ 
            "\"entryModel\":\""+JsonEscape(entryModel)+"\","+ 
            "\"entryReason\":\""+JsonEscape(entryReason)+"\","+ 
            "\"entryConfidence\":"+DoubleToString(entryConfidence,4)+","+ 
            "\"entryBuyScore\":"+DoubleToString(entryBuyScore,4)+","+ 
            "\"entrySellScore\":"+DoubleToString(entrySellScore,4)+","+ 
            "\"initialStop\":"+DoubleToString(initialStop,10)+","+ 
            "\"initialTarget\":"+DoubleToString(initialTarget,10)+"}";
         int positionCount=ArraySize(positionRows);
         if(ArrayResize(positionRows,positionCount+1)!=positionCount+1)
           {
            m_lastError="TELEMETRY_POSITION_BUFFER_ALLOCATION_FAILED";
            return(false);
           }
         positionRows[positionCount]=row;
        }

      if(ArraySize(symbolRows)<=0)
        {
         m_lastError="TELEMETRY_NO_VALID_SYMBOL_QUOTES";
         return(false);
        }

      string symbolsJson="[";
      for(int symbolIndex=0;symbolIndex<ArraySize(symbolRows);symbolIndex++)
        {
         if(symbolIndex>0) symbolsJson+=",";
         symbolsJson+=symbolRows[symbolIndex];
        }
      symbolsJson+="]";
      string positionsJson="[";
      for(int positionIndex=0;positionIndex<ArraySize(positionRows);positionIndex++)
        {
         if(positionIndex>0) positionsJson+=",";
         positionsJson+=positionRows[positionIndex];
        }
      positionsJson+="]";

      string accountJson="{"+
         "\"login\":\""+(string)AccountInfoInteger(ACCOUNT_LOGIN)+"\","+
         "\"server\":\""+JsonEscape(AccountInfoString(ACCOUNT_SERVER))+"\","+
         "\"balance\":"+DoubleToString(AccountInfoDouble(ACCOUNT_BALANCE),2)+","+
         "\"equity\":"+DoubleToString(AccountInfoDouble(ACCOUNT_EQUITY),2)+","+
         "\"margin\":"+DoubleToString(AccountInfoDouble(ACCOUNT_MARGIN),2)+","+
         "\"freeMargin\":"+DoubleToString(AccountInfoDouble(ACCOUNT_MARGIN_FREE),2)+","+
         "\"currency\":\""+JsonEscape(AccountInfoString(ACCOUNT_CURRENCY))+"\","+
         "\"leverage\":"+(string)AccountInfoInteger(ACCOUNT_LEVERAGE)+","+
         "\"type\":\""+(string)AccountInfoInteger(ACCOUNT_TRADE_MODE)+"\"}";
      string terminalPath=TerminalInfoString(TERMINAL_DATA_PATH);
      uint terminalHash=2166136261;
      for(int pathIndex=0;pathIndex<StringLen(terminalPath);pathIndex++)
         terminalHash=(terminalHash ^ (uint)StringGetCharacter(terminalPath,pathIndex))*16777619;
      string terminalId=StringFormat("MT5-%08X-%I64d-%08X",terminalHash,
                                     (long)AccountInfoInteger(ACCOUNT_LOGIN),AccountServerHash());
      string payload="{"+
         "\"schemaVersion\":1,"+
         "\"terminalId\":\""+terminalId+"\","+
         "\"publishedAtMs\":"+(string)publishedAtMs+","+
         "\"account\":"+accountJson+","+
         "\"symbols\":"+symbolsJson+","+
         "\"positions\":"+positionsJson+"}";
      if(!Post(payload)) return(false);
      m_lastPublishMs=nowTick;
      return(true);
     }

   // Publish only rows already flushed to the durable IQ200 CSV journal.
   // The terminal global-variable cursor advances after a positive bridge ACK.
   // A crash between server commit and cursor flush causes safe duplicate replay.
   bool PublishEvents(CAxIQ200Telemetry &journal)
     {
      if(!m_ready || !journal.IsHealthy()) return(false);
      ulong eventNow=GetTickCount64();
      if(m_lastEventPublishMs>0 && eventNow>=m_lastEventPublishMs && eventNow-m_lastEventPublishMs<1000)
         return(true);
      m_lastEventPublishMs=eventNow;
      string terminalId=TerminalIdentity();
      string cursorKey=EventCursorKey(terminalId,journal.FileName());
      ulong cursor=0;
      if(GlobalVariableCheck(cursorKey))
        {
         double stored=GlobalVariableGet(cursorKey);
         if(!MathIsValidNumber(stored) || stored<0.0 || stored>9007199254740991.0)
           {
            m_lastError="TRADE_EVENT_CURSOR_INVALID";
            return(false);
           }
         cursor=(ulong)stored;
        }
      string payload="";
      int rowsRead=0;
      ulong nextCursor=cursor;
      if(!journal.BuildDashboardBatch(terminalId,cursor,128,payload,rowsRead,nextCursor))
        {
         m_lastError="TRADE_EVENT_JOURNAL_READ_FAILED";
         return(false);
        }
      if(rowsRead<=0) return(true);
      if(!PostEvents(payload)) return(false);
      datetime cursorWrite=GlobalVariableSet(cursorKey,(double)nextCursor);
      if(cursorWrite==0)
        {
         m_lastError="TRADE_EVENT_CURSOR_PERSIST_FAILED";
         return(false);
        }
      GlobalVariablesFlush();
      if(!GlobalVariableCheck(cursorKey) ||
         (ulong)GlobalVariableGet(cursorKey)!=nextCursor)
        {
         m_lastError="TRADE_EVENT_CURSOR_VERIFY_FAILED";
         return(false);
        }
      m_lastError=StringFormat("TRADE_EVENTS_ACKNOWLEDGED:%d",rowsRead);
      return(true);
     }

   bool IsReady(void) const { return(m_ready); }
   string LastError(void) const { return(m_lastError); }
  };

#endif // AX_DASHBOARD_TELEMETRY_PUBLISHER_MQH
