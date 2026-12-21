//+------------------------------------------------------------------+
//| OpenAIIntelligenceBridge.mqh                                     |
//| Asynchronous-by-job GPT advisory client for AUTOPSY X.           |
//| Advisory only. No execution, sizing, stop or exit authority.      |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_OPENAIINTELLIGENCEBRIDGE_MQH
#define AX_OPENAIINTELLIGENCEBRIDGE_MQH

#include "Defs.mqh"

struct SAxOpenAIAssessment
  {
   bool             available;
   string           requestId;
   string           symbol;
   string           timeframe;
   datetime         barTime;
   datetime         analysisTime;
   datetime         expiryTime;
   string           direction;
   string           regime;
   double           confidence;
   string           recommendation;
   string           evidenceSummary;
   string           reason;
  };

class COpenAIIntelligenceBridge
  {
private:
   string   m_baseUrl;
   string   m_bridgeKey;
   int      m_timeoutMs;
   bool     m_ready;
   bool     m_pending;
   string   m_pendingRequestId;
   string   m_pendingSymbol;
   string   m_pendingTimeframe;
   datetime m_pendingBarTime;
   string   m_lastReason;
   SAxOpenAIAssessment m_latest;

   string TrimJson(const string value) const
     {
      string result=value;
      StringTrimLeft(result);
      StringTrimRight(result);
      return(result);
     }

   bool ExtractObject(const string json,const string key,string &objectOut) const
     {
      objectOut="";
      string token="\"" + key + "\"";
      int keyAt=StringFind(json,token);
      if(keyAt<0) return(false);
      int colon=StringFind(json,":",keyAt+StringLen(token));
      if(colon<0) return(false);
      int start=colon+1;
      while(start<StringLen(json) &&
            (StringGetCharacter(json,start)==' ' ||
             StringGetCharacter(json,start)=='\r' ||
             StringGetCharacter(json,start)=='\n' ||
             StringGetCharacter(json,start)=='\t')) start++;
      if(start>=StringLen(json) || StringGetCharacter(json,start)!='{')
         return(false);
      int depth=0;
      bool quoted=false;
      bool escaped=false;
      for(int i=start;i<StringLen(json);i++)
        {
         ushort ch=StringGetCharacter(json,i);
         if(quoted)
           {
            if(escaped) escaped=false;
            else if(ch=='\\') escaped=true;
            else if(ch=='"') quoted=false;
            continue;
           }
         if(ch=='"') quoted=true;
         else if(ch=='{') depth++;
         else if(ch=='}')
           {
            depth--;
            if(depth==0)
              {
               objectOut=StringSubstr(json,start,i-start+1);
               return(true);
              }
           }
        }
      return(false);
     }

   bool ExtractScalar(const string json,const string key,string &valueOut) const
     {
      valueOut="";
      string token="\"" + key + "\"";
      int keyAt=StringFind(json,token);
      if(keyAt<0) return(false);
      int colon=StringFind(json,":",keyAt+StringLen(token));
      if(colon<0) return(false);
      int start=colon+1;
      while(start<StringLen(json) &&
            (StringGetCharacter(json,start)==' ' ||
             StringGetCharacter(json,start)=='\r' ||
             StringGetCharacter(json,start)=='\n' ||
             StringGetCharacter(json,start)=='\t')) start++;
      if(start>=StringLen(json)) return(false);
      int finish=start;
      if(StringGetCharacter(json,start)=='"')
        {
         finish=start+1;
         bool escaped=false;
         while(finish<StringLen(json))
           {
            ushort ch=StringGetCharacter(json,finish);
            if(escaped) escaped=false;
            else if(ch=='\\') escaped=true;
            else if(ch=='"') break;
            finish++;
           }
         if(finish>=StringLen(json)) return(false);
         valueOut=StringSubstr(json,start+1,finish-start-1);
         return(true);
        }
      while(finish<StringLen(json))
        {
         ushort ch=StringGetCharacter(json,finish);
         if(ch==',' || ch=='}' || ch==']' || ch=='\r' || ch=='\n') break;
         finish++;
        }
      valueOut=TrimJson(StringSubstr(json,start,finish-start));
      return(valueOut!="");
     }

   bool ReadNumber(const string json,const string key,double &valueOut) const
     {
      string raw="";
      if(!ExtractScalar(json,key,raw) || raw=="null" || raw=="true" || raw=="false")
         return(false);
      valueOut=StringToDouble(raw);
      return(MathIsValidNumber(valueOut));
     }

   bool ReadInteger(const string json,const string key,long &valueOut) const
     {
      double raw=0.0;
      if(!ReadNumber(json,key,raw) || raw!=(double)(long)raw)
         return(false);
      valueOut=(long)raw;
      return(true);
     }

   void ClearPending(const string reason)
     {
      m_pending=false;
      m_pendingRequestId="";
      m_pendingSymbol="";
      m_pendingTimeframe="";
      m_pendingBarTime=0;
      m_lastReason=reason;
     }

   bool ParseAssessment(const string json,const datetime now)
     {
      SAxOpenAIAssessment parsed;
      ZeroMemory(parsed);
      string requestId="",symbol="",timeframe="",direction="",regime="";
      string recommendation="",summary="",authority="";
      long barTimeMs=0,analysisAtMs=0,expiryAtMs=0;
      double confidence=0.0;
      if(!ExtractScalar(json,"requestId",requestId) ||
         !ExtractScalar(json,"symbol",symbol) ||
         !ExtractScalar(json,"timeframe",timeframe) ||
         !ReadInteger(json,"barTimeMs",barTimeMs) ||
         !ReadInteger(json,"analysisAtMs",analysisAtMs) ||
         !ReadInteger(json,"expiryAtMs",expiryAtMs) ||
         !ExtractScalar(json,"direction",direction) ||
         !ExtractScalar(json,"regime",regime) ||
         !ReadNumber(json,"confidence",confidence) ||
         !ExtractScalar(json,"recommendation",recommendation) ||
         !ExtractScalar(json,"evidenceSummary",summary) ||
         !ExtractScalar(json,"authority",authority))
        {
         ClearPending("OPENAI_ASSESSMENT_SCHEMA_INCOMPLETE");
         return(false);
        }
      if(requestId!=m_pendingRequestId || symbol!=m_pendingSymbol ||
         timeframe!=m_pendingTimeframe ||
         barTimeMs!=(long)m_pendingBarTime*1000 ||
         analysisAtMs<=0 || analysisAtMs>(long)now*1000+60000 ||
         expiryAtMs<=analysisAtMs || expiryAtMs<=(long)now*1000 ||
         expiryAtMs>(long)now*1000+180000 ||
         confidence<0.0 || confidence>100.0 ||
         (direction!="BUY" && direction!="SELL" && direction!="NEUTRAL") ||
         (regime!="TRENDING" && regime!="RANGING" &&
          regime!="HIGH_VOLATILITY" && regime!="TRANSITION" && regime!="UNKNOWN") ||
         (recommendation!="SUPPORT_SIGNAL" && recommendation!="CHALLENGE_SIGNAL" &&
          recommendation!="NO_OPINION") ||
         authority!="ADVISORY_ONLY")
        {
         ClearPending("OPENAI_ASSESSMENT_IDENTITY_OR_FRESHNESS_INVALID");
         return(false);
        }
      parsed.available=true;
      parsed.requestId=requestId;
      parsed.symbol=symbol;
      parsed.timeframe=timeframe;
      parsed.barTime=(datetime)(barTimeMs/1000);
      parsed.analysisTime=(datetime)(analysisAtMs/1000);
      parsed.expiryTime=(datetime)(expiryAtMs/1000);
      parsed.direction=direction;
      parsed.regime=regime;
      parsed.confidence=confidence;
      parsed.recommendation=recommendation;
      parsed.evidenceSummary=summary;
      parsed.reason="OPENAI_ADVISORY_COMPLETED";
      m_latest=parsed;
      m_lastReason=parsed.reason;
      ClearPending(parsed.reason);
      return(true);
     }

public:
                     COpenAIIntelligenceBridge(void)
     {
      m_baseUrl="";
      m_bridgeKey="";
      m_timeoutMs=1000;
      m_ready=false;
      m_pending=false;
      m_pendingRequestId="";
      m_pendingSymbol="";
      m_pendingTimeframe="";
      m_pendingBarTime=0;
      m_lastReason="NOT_CONFIGURED";
      ZeroMemory(m_latest);
     }

   bool Configure(const string baseUrl,const string bridgeKey,const int timeoutMs)
     {
      if(StringFind(baseUrl,"https://")!=0 || StringLen(bridgeKey)<16 ||
         timeoutMs<250 || timeoutMs>5000)
        {
         m_lastReason="INVALID_OPENAI_BRIDGE_CONFIGURATION";
         return(false);
        }
      m_baseUrl=baseUrl;
      while(StringLen(m_baseUrl)>0 &&
            StringSubstr(m_baseUrl,StringLen(m_baseUrl)-1,1)=="/")
         m_baseUrl=StringSubstr(m_baseUrl,0,StringLen(m_baseUrl)-1);
      m_bridgeKey=bridgeKey;
      m_timeoutMs=timeoutMs;
      m_ready=true;
      m_lastReason="CONFIGURED_ADVISORY_ONLY";
      return(true);
     }

   bool Submit(const string symbol,const ENUM_TIMEFRAMES timeframe,
               const datetime closedBarTime,const SAxScore &score,
               const MqlRates &closedBars[],const double bid,const double ask,const double spreadPoints,
               const bool signalReady,const bool trendReady,
               const bool allowsBuy,const bool allowsSell,
               const bool trendAllowsBuy,const bool trendAllowsSell)
     {
      if(!m_ready || m_pending || symbol=="" || closedBarTime<=0 ||
         bid<=0.0 || ask<bid || spreadPoints<0.0 ||
         !MathIsValidNumber(bid) || !MathIsValidNumber(ask) ||
         !MathIsValidNumber(spreadPoints) ||
         ArraySize(closedBars)<8 || ArraySize(closedBars)>32 ||
         !MathIsValidNumber(score.buyScore) || !MathIsValidNumber(score.sellScore) ||
         !MathIsValidNumber(score.confidence))
        {
         m_lastReason="OPENAI_SUBMIT_INPUT_INVALID_OR_BUSY";
         return(false);
        }
      int signalDirection=signalReady?(allowsBuy?1:(allowsSell?-1:0)):0;
      int trendDirection=trendReady?(trendAllowsBuy?1:(trendAllowsSell?-1:0)):0;
      string timeframeName=EnumToString(timeframe);
      long publishedAtMs=(long)TimeGMT()*1000;
      long barTimeMs=(long)closedBarTime*1000;
      long utcOffsetSeconds=(long)(TimeCurrent()-TimeGMT());
      string requestId=StringFormat("AX-%I64d-%I64u-%I64d",
                                    (long)TimeGMT(),(ulong)GetTickCount64(),
                                    (long)ChartID());
      string barsJson="[";
      int rateCount=ArraySize(closedBars);
      long previousBarTimeMs=0;
      for(int barIndex=0;barIndex<rateCount;barIndex++)
        {
         datetime utcBarTime=closedBars[barIndex].time-(datetime)utcOffsetSeconds;
         long utcBarTimeMs=(long)utcBarTime*1000;
         if(utcBarTime<=0 || utcBarTimeMs<=previousBarTimeMs ||
            closedBars[barIndex].open<=0.0 || closedBars[barIndex].high<=0.0 ||
            closedBars[barIndex].low<=0.0 || closedBars[barIndex].close<=0.0 ||
            closedBars[barIndex].high<MathMax(closedBars[barIndex].open,closedBars[barIndex].close) ||
            closedBars[barIndex].low>MathMin(closedBars[barIndex].open,closedBars[barIndex].close) ||
            closedBars[barIndex].high<closedBars[barIndex].low ||
            closedBars[barIndex].tick_volume<0)
           {
            m_lastReason="OPENAI_CLOSED_BAR_SERIES_INVALID";
            return(false);
           }
         if(barIndex>0) barsJson+=",";
         barsJson+=StringFormat(
            "{\\\"timeMs\\\":%I64d,\\\"open\\\":%.10f,\\\"high\\\":%.10f,"
            "\\\"low\\\":%.10f,\\\"close\\\":%.10f,\\\"tickVolume\\\":%I64d}",
            utcBarTimeMs,closedBars[barIndex].open,closedBars[barIndex].high,
            closedBars[barIndex].low,closedBars[barIndex].close,
            closedBars[barIndex].tick_volume);
         previousBarTimeMs=utcBarTimeMs;
        }
      if(previousBarTimeMs!=barTimeMs)
        {
         m_lastReason="OPENAI_LATEST_CLOSED_BAR_IDENTITY_MISMATCH";
         return(false);
        }
      barsJson+="]";
      string payload=StringFormat(
         "{\\\"schemaVersion\\\":1,\\\"requestId\\\":\\\"%s\\\",\\\"publishedAtMs\\\":%I64d,"
         "\\\"snapshot\\\":{\\\"symbol\\\":\\\"%s\\\",\\\"timeframe\\\":\\\"%s\\\","
         "\\\"barTimeMs\\\":%I64d,\\\"bid\\\":%.10f,\\\"ask\\\":%.10f,"
         "\\\"spreadPoints\\\":%.4f,\\\"signalReady\\\":%s,\\\"trendReady\\\":%s,"
         "\\\"signalDirection\\\":%d,\\\"trendDirection\\\":%d,"
         "\\\"buyScore\\\":%.4f,\\\"sellScore\\\":%.4f,\\\"confidence\\\":%.4f,"
         "\\\"regimeCode\\\":%d,\\\"recentBars\\\":%s}}",
         requestId,publishedAtMs,symbol,timeframeName,barTimeMs,bid,ask,spreadPoints,
         signalReady?"true":"false",trendReady?"true":"false",
         signalDirection,trendDirection,score.buyScore,score.sellScore,
         score.confidence,(int)score.regime,barsJson);
      char requestData[];
      char responseData[];
      string responseHeaders="";
      int copied=StringToCharArray(payload,requestData,0,WHOLE_ARRAY,CP_UTF8);
      if(copied<=1 || ArrayResize(requestData,copied-1)!=copied-1)
        {
         m_lastReason="OPENAI_REQUEST_ENCODING_FAILED";
         return(false);
        }
      string headers="Content-Type: application/json\r\n"+
                     "Accept: application/json\r\n"+
                     "x-bridge-key: "+m_bridgeKey+"\r\n";
      ResetLastError();
      int status=WebRequest("POST",m_baseUrl+"/ai/submit",headers,
                            m_timeoutMs,requestData,responseData,responseHeaders);
      if(status!=202)
        {
         m_lastReason=StringFormat("OPENAI_SUBMIT_HTTP_%d_ERROR_%d",
                                   status,GetLastError());
         return(false);
        }
      string response=CharArrayToString(responseData,0,-1,CP_UTF8);
      string acceptedId="";
      if(!ExtractScalar(response,"requestId",acceptedId) ||
         acceptedId!=requestId)
        {
         m_lastReason="OPENAI_SUBMIT_RECEIPT_ID_MISMATCH";
         return(false);
        }
      m_pending=true;
      m_pendingRequestId=requestId;
      m_pendingSymbol=symbol;
      m_pendingTimeframe=timeframeName;
      m_pendingBarTime=closedBarTime;
      m_lastReason="OPENAI_ADVISORY_QUEUED";
      return(true);
     }

   bool Poll(const datetime now)
     {
      if(!m_ready || !m_pending)
        {
         m_lastReason=(m_ready?"NO_OPENAI_REQUEST_PENDING":"OPENAI_BRIDGE_NOT_READY");
         return(false);
        }
      string url=m_baseUrl+"/ai/result/"+m_pendingRequestId;
      string headers="Accept: application/json\r\n"+
                     "x-bridge-key: "+m_bridgeKey+"\r\n";
      char requestData[];
      char responseData[];
      string responseHeaders="";
      ArrayResize(requestData,0);
      ResetLastError();
      int status=WebRequest("GET",url,headers,m_timeoutMs,
                            requestData,responseData,responseHeaders);
      if(status==400 || status==401 || status==403 || status==404 || status==410)
        {
         ClearPending(StringFormat("OPENAI_POLL_TERMINAL_HTTP_%d",status));
         return(false);
        }
      if(status!=200)
        {
         m_lastReason=StringFormat("OPENAI_POLL_HTTP_%d_ERROR_%d",
                                   status,GetLastError());
         return(false);
        }
      string response=CharArrayToString(responseData,0,-1,CP_UTF8);
      string state="";
      if(!ExtractScalar(response,"status",state))
        {
         m_lastReason="OPENAI_POLL_STATUS_MISSING";
         return(false);
        }
      if(state=="queued" || state=="processing")
        {
         m_lastReason="OPENAI_ADVISORY_"+state;
         return(false);
        }
      if(state=="failed")
        {
         string failure="";
         ExtractScalar(response,"error",failure);
         ClearPending("OPENAI_ADVISORY_FAILED: "+failure);
         return(false);
        }
      if(state!="completed")
        {
         m_lastReason="OPENAI_POLL_UNKNOWN_STATUS";
         return(false);
        }
      string assessment="";
      if(!ExtractObject(response,"assessment",assessment))
        {
         m_lastReason="OPENAI_ASSESSMENT_OBJECT_MISSING";
         return(false);
        }
      return(ParseAssessment(assessment,now));
     }

   bool HasPending(void) const { return(m_pending); }
   bool IsReady(void) const { return(m_ready); }
   bool GetLatest(SAxOpenAIAssessment &assessment,const datetime now) const
     {
      ZeroMemory(assessment);
      if(!m_latest.available || m_latest.expiryTime<=now)
         return(false);
      assessment=m_latest;
      return(true);
     }
   string LastReason(void) const { return(m_lastReason); }
   string PendingRequestId(void) const { return(m_pendingRequestId); }

   void Release(void)
     {
      m_ready=false;
      m_pending=false;
      m_pendingRequestId="";
      m_pendingSymbol="";
      m_pendingTimeframe="";
      m_pendingBarTime=0;
      m_baseUrl="";
      m_bridgeKey="";
      ZeroMemory(m_latest);
      m_lastReason="RELEASED";
     }
  };

#endif // AX_OPENAIINTELLIGENCEBRIDGE_MQH
