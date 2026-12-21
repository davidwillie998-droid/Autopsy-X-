//+------------------------------------------------------------------+
//| MacroSwingBridgeAdapter.mqh                                      |
//| Authenticated, point-in-time macro evidence reader.              |
//| Advisory only. Never submits orders or changes exit authority.   |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MACROSWINGBRIDGEADAPTER_MQH
#define AX_MACROSWINGBRIDGEADAPTER_MQH

#include <AutopsyX/MacroSwingHoldingIntelligence.mqh>

class CMacroSwingBridgeAdapter
  {
private:
   string m_baseUrl;
   string m_bridgeKey;
   int    m_timeoutMs;
   int    m_maxAgeSeconds;
   int    m_minSamples;
   double m_minConfidence;
   datetime m_lastFetch;
   string m_lastReason;
   SAxMacroSwingObservation m_observations[4];
   CMacroSwingHoldingIntelligence m_assessor;

   bool IsAllowedTransportUrl(const string url) const
     {
      if(StringFind(url,"https://")==0) return(true);
      string prefix="http://127.0.0.1";
      if(StringFind(url,prefix)!=0) return(false);
      int prefixLength=StringLen(prefix);
      if(StringLen(url)==prefixLength) return(true);
      return(StringSubstr(url,prefixLength,1)==":");
     }

   void ResetObservation(SAxMacroSwingObservation &item) const
     {
      item.source="";
      item.available=false;
      item.direction=AX_MACRO_SWING_DIR_NEUTRAL;
      item.confidence=0.0;
      item.observationTime=0;
      item.publicationTime=0;
      item.receivedTime=0;
      item.periodEndTime=0;
      item.sampleCount=0;
     }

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

   bool ParseObservation(const string json,const string expectedType,
                         const datetime now,SAxMacroSwingObservation &item) const
     {
      ResetObservation(item);
      string type="",source="";
      double direction=0.0,confidence=0.0;
      long observationMs=0,publicationMs=0,receivedMs=0;
      if(!ExtractScalar(json,"type",type) || type!=expectedType ||
         !ExtractScalar(json,"source",source) || source=="" ||
         !ReadNumber(json,"direction",direction) ||
         direction!=(double)(int)direction ||
         !ReadNumber(json,"confidence",confidence) ||
         !ReadInteger(json,"observationAtMs",observationMs) ||
         !ReadInteger(json,"publicationAtMs",publicationMs) ||
         !ReadInteger(json,"receivedAtMs",receivedMs))
         return(false);
      if(direction<-1.0 || direction>1.0 || confidence<m_minConfidence ||
         confidence>100.0 || observationMs<=0 || publicationMs<=0 ||
         receivedMs<=0 || observationMs>publicationMs ||
         publicationMs>receivedMs || receivedMs>(long)now*1000 ||
         (long)now-publicationMs/1000>m_maxAgeSeconds)
         return(false);

      item.source=source;
      item.available=true;
      item.direction=(int)direction;
      item.confidence=confidence;
      item.observationTime=(datetime)(observationMs/1000);
      item.publicationTime=(datetime)(publicationMs/1000);
      item.receivedTime=(datetime)(receivedMs/1000);

      if(expectedType=="quarterly_shift" || expectedType=="seasonality")
        {
         long periodEndMs=0,sampleCount=0;
         if(!ReadInteger(json,"periodEndAtMs",periodEndMs) ||
            !ReadInteger(json,"sampleCount",sampleCount) ||
            periodEndMs<=0 || periodEndMs>observationMs ||
            periodEndMs>publicationMs || sampleCount<m_minSamples)
           {
            ResetObservation(item);
            return(false);
           }
         item.periodEndTime=(datetime)(periodEndMs/1000);
         item.sampleCount=(int)sampleCount;
        }
      return(true);
     }

public:
   CMacroSwingBridgeAdapter(void)
     {
      m_baseUrl="";
      m_bridgeKey="";
      m_timeoutMs=5000;
      m_maxAgeSeconds=1209600;
      m_minSamples=8;
      m_minConfidence=50.0;
      m_lastFetch=0;
      m_lastReason="NOT_CONFIGURED";
      for(int i=0;i<4;i++) ResetObservation(m_observations[i]);
     }

   bool Configure(const string baseUrl,const string bridgeKey,
                  const int timeoutMs,const int maxAgeSeconds,
                  const int minSamples,const double minConfidence)
     {
      if(!IsAllowedTransportUrl(baseUrl) ||
         StringLen(bridgeKey)<16 || timeoutMs<500 || timeoutMs>30000 ||
         maxAgeSeconds<=0 || minSamples<2 || minSamples>1000 ||
         !MathIsValidNumber(minConfidence) || minConfidence<0.0 || minConfidence>100.0)
        {
         m_lastReason="INVALID_MACRO_BRIDGE_CONFIGURATION";
         return(false);
        }
      m_baseUrl=baseUrl;
      while(StringLen(m_baseUrl)>0 &&
            StringSubstr(m_baseUrl,StringLen(m_baseUrl)-1,1)=="/")
         m_baseUrl=StringSubstr(m_baseUrl,0,StringLen(m_baseUrl)-1);
      m_bridgeKey=bridgeKey;
      m_timeoutMs=timeoutMs;
      m_maxAgeSeconds=maxAgeSeconds;
      m_minSamples=minSamples;
      m_minConfidence=minConfidence;
      if(!m_assessor.Configure(minSamples,minConfidence,maxAgeSeconds))
        {
         m_lastReason="MACRO_ASSESSOR_CONFIGURATION_FAILED";
         return(false);
        }
      m_lastReason="CONFIGURED";
      return(true);
     }

   bool Refresh(const string symbol,const datetime now)
     {
      m_lastFetch=now;
      for(int i=0;i<4;i++) ResetObservation(m_observations[i]);
      if(m_baseUrl=="" || m_bridgeKey=="" || symbol=="")
        {
         m_lastReason="MACRO_BRIDGE_NOT_CONFIGURED";
         return(false);
        }
      string url=m_baseUrl+"/macro/"+symbol;
      string headers="x-bridge-key: "+m_bridgeKey+"\r\nAccept: application/json\r\n";
      char requestData[];
      char response[];
      string responseHeaders="";
      ArrayResize(requestData,0);
      ResetLastError();
      int status=WebRequest("GET",url,headers,m_timeoutMs,requestData,response,responseHeaders);
      if(status!=200)
        {
         m_lastReason=StringFormat("MACRO_BRIDGE_HTTP_%d_ERROR_%d",status,GetLastError());
         return(false);
        }
      string payload=CharArrayToString(response,0,-1,CP_UTF8);
      string normalizedSymbol=symbol;
      StringToUpper(normalizedSymbol);
      string responseSymbol="";
      long recordReceivedMs=0;
      if(!ExtractScalar(payload,"symbol",responseSymbol) ||
         responseSymbol!=normalizedSymbol ||
         !ReadInteger(payload,"receivedAtMs",recordReceivedMs) ||
         recordReceivedMs<=0 || recordReceivedMs>(long)now*1000 ||
         (long)now-recordReceivedMs/1000>m_maxAgeSeconds)
        {
         m_lastReason="MACRO_BRIDGE_SYMBOL_OR_RECEIPT_INVALID";
         return(false);
        }
      string observations="";
      if(!ExtractObject(payload,"observations",observations))
        {
         m_lastReason="MACRO_OBSERVATIONS_OBJECT_MISSING";
         return(false);
        }
      string categories[4]={"interest_differential","commercial_cot",
                            "quarterly_shift","seasonality"};
      int accepted=0;
      for(int i=0;i<4;i++)
        {
         string object="";
         if(ExtractObject(observations,categories[i],object) &&
            ParseObservation(object,categories[i],now,m_observations[i]))
           {
            if((long)m_observations[i].receivedTime*1000>recordReceivedMs)
               ResetObservation(m_observations[i]);
            else
               accepted++;
           }
        }
      m_lastReason=StringFormat("MACRO_EVIDENCE_REFRESHED_%d_OF_4",accepted);
      return(accepted>0);
     }

   bool Evaluate(const int swingDirection,const datetime asOf,
                 SAxMacroSwingAssessment &assessment) const
     {
      return(m_assessor.Evaluate(swingDirection,asOf,
         m_observations[0],m_observations[1],
         m_observations[2],m_observations[3],assessment));
     }

   datetime LastFetch(void) const { return(m_lastFetch); }
   string Reason(void) const { return(m_lastReason); }
  };

#endif // AX_MACROSWINGBRIDGEADAPTER_MQH
