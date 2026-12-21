//+------------------------------------------------------------------+
//| DistributedRiskCoordinator.mqh                                    |
//| Authenticated HTTPS adapter for the persistent account risk API. |
//| Live execution fails closed when the coordinator is unavailable. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_DISTRIBUTED_RISK_COORDINATOR_MQH
#define AX_DISTRIBUTED_RISK_COORDINATOR_MQH

class CDistributedRiskCoordinator
  {
private:
   string m_baseUrl;
   string m_key;
   string m_instanceId;
   int    m_timeoutMs;
   long   m_lastRequestMs;
   ulong  m_requestCounter;
   bool   m_ready;
   string m_journalFile;
   int    m_journalSlot;
   long   m_journalGeneration;
   string m_pendingKey;
   string m_pendingInstance;
   string m_pendingReservationId;
   string m_pendingIntentId;
   string m_pendingSymbol;
   double m_pendingRiskMoney;
   double m_pendingBaselineRisk;
   bool   m_journalPending;
   bool   m_pendingExecutionUncertain;
   int    m_journalLockHandle;

   uint JournalChecksum(const string value) const
     {
      uint hash=2166136261;
      for(int i=0;i<StringLen(value);i++)
         hash=(hash ^ (uint)StringGetCharacter(value,i))*16777619;
      return(hash);
     }

   // Read and verify one committed slot. Temporary files are never recovery
   // candidates. A torn or malformed slot is ignored when its peer is valid.
   bool ReadJournalSlot(const string fileName,long &generation,string &payload,
                        bool &exists) const
     {
      generation=0;
      payload="";
      exists=FileIsExist(fileName);
      if(!exists) return(false);
      ResetLastError();
      int handle=FileOpen(fileName,FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(handle==INVALID_HANDLE) return(false);
      string line=FileReadString(handle);
      bool extraData=false;
      while(!FileIsEnding(handle))
        {
         string extraLine=FileReadString(handle);
         if(StringLen(extraLine)>0) { extraData=true; break; }
        }
      FileClose(handle);
      if(extraData || StringLen(line)<20) return(false);

      int first=StringFind(line,"|");
      int second=(first>=0)?StringFind(line,"|",first+1):-1;
      int third=(second>=0)?StringFind(line,"|",second+1):-1;
      string format=StringSubstr(line,0,first);
      if(first!=5 || second<0 || third<0 ||
         (format!="AXRJ2" && format!="AXRJ3"))
         return(false);
      string generationText=StringSubstr(line,first+1,second-first-1);
      long parsedGeneration=StringToInteger(generationText);
      string checksumText=StringSubstr(line,second+1,third-second-1);
      payload=StringSubstr(line,third+1);
      if(parsedGeneration<=0 || StringLen(checksumText)!=8 || StringLen(payload)==0)
         return(false);
      // AXRJ2 remains readable for existing terminals. AXRJ3 binds the
      // generation and payload together so slot-generation corruption cannot
      // promote an older record or hide the newest committed state.
      string checksumInput=(format=="AXRJ3")?(generationText+"|"+payload):payload;
      if(checksumText!=StringFormat("%08X",JournalChecksum(checksumInput)))
         return(false);
      generation=parsedGeneration;
      return(true);
     }

   bool CommitJournalPayload(const string payload)
     {
      if(StringLen(payload)==0) return(false);
      int targetSlot=(m_journalSlot==0)?1:0;
      long nextGeneration=m_journalGeneration+1;
      if(nextGeneration<=0) return(false);
      string targetName=m_journalFile+StringFormat(".slot%d",targetSlot);
      string tempName=targetName+".tmp";
      string generationText=(string)nextGeneration;
      string checksumInput=generationText+"|"+payload;
      string line="AXRJ3|"+generationText+"|"+
                  StringFormat("%08X",JournalChecksum(checksumInput))+"|"+payload+"\r\n";

      ResetLastError();
      int handle=FileOpen(tempName,FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(handle==INVALID_HANDLE)
        {
         PrintFormat("FLIPDEMON DISTRIBUTED RISK: cannot open reservation journal staging file %s (error=%d).",
                     tempName,GetLastError());
         return(false);
        }
      uint expected=(uint)StringLen(line);
      uint written=FileWriteString(handle,line);
      FileFlush(handle);
      FileClose(handle);
      if(written!=expected)
        {
         PrintFormat("FLIPDEMON DISTRIBUTED RISK: short reservation journal write (%s expected=%u written=%u); prior committed slot retained.",
                     tempName,expected,written);
         return(false);
        }

      // Reopen the closed staging file and validate its complete envelope before
      // replacing the inactive slot. The other slot remains the rollback point.
      long verifiedGeneration=0;
      string verifiedPayload="";
      bool tempExists=false;
      if(!ReadJournalSlot(tempName,verifiedGeneration,verifiedPayload,tempExists) ||
         verifiedGeneration!=nextGeneration || verifiedPayload!=payload)
        {
         PrintFormat("FLIPDEMON DISTRIBUTED RISK: staged reservation journal failed read-back validation (%s); prior committed slot retained.",
                     tempName);
         return(false);
        }

      ResetLastError();
      if(!FileMove(tempName,0,targetName,FILE_REWRITE))
        {
         PrintFormat("FLIPDEMON DISTRIBUTED RISK: reservation journal slot replacement failed (%s, error=%d); previous committed slot retained.",
                     targetName,GetLastError());
         return(false);
        }
      m_journalSlot=targetSlot;
      m_journalGeneration=nextGeneration;
      return(true);
     }

   bool SavePendingJournal(void)
     {
      if(!m_journalPending) return(true);
      string payload="P|"+(string)AccountInfoInteger(ACCOUNT_LOGIN)+"|"+
                     AccountInfoString(ACCOUNT_SERVER)+"|"+
                     m_pendingInstance+"|"+m_pendingKey+"|"+
                     DoubleToString(m_pendingRiskMoney,8)+"|"+
                     DoubleToString(m_pendingBaselineRisk,8)+"|"+
                     m_pendingReservationId+"|"+
                     (m_pendingExecutionUncertain?"1":"0")+"|"+
                     m_pendingIntentId+"|"+m_pendingSymbol;
      return(CommitJournalPayload(payload));
     }

   bool LoadPendingPayload(const string payload,string &error)
     {
      if(payload=="R")
        {
         m_pendingKey="";
         m_pendingInstance="";
         m_pendingReservationId="";
         m_pendingIntentId="";
         m_pendingRiskMoney=0.0;
         m_pendingBaselineRisk=0.0;
         m_pendingExecutionUncertain=false;
         m_journalPending=false;
         return(true);
        }
      string fields[];
      int count=StringSplit(payload,'|',fields);
      if((count!=10 && count!=11) || fields[0]!="P" ||
         fields[1]!=(string)AccountInfoInteger(ACCOUNT_LOGIN) ||
         fields[2]!=AccountInfoString(ACCOUNT_SERVER) ||
         StringLen(fields[3])==0 || StringLen(fields[3])>128 ||
         StringLen(fields[4])<8 || StringLen(fields[4])>128 ||
         StringLen(fields[9])>128 ||
         (count==11 && (StringLen(fields[10])==0 || StringLen(fields[10])>64)) ||
         StringFind(fields[9],"|")>=0 || StringFind(fields[9],"\\r")>=0 ||
         StringFind(fields[9],"\\n")>=0)
        {
         error="DISTRIBUTED_RISK_JOURNAL_INVALID_OR_WRONG_ACCOUNT";
         return(false);
        }
      double pendingRisk=StringToDouble(fields[5]);
      double baselineRisk=StringToDouble(fields[6]);
      if(!MathIsValidNumber(pendingRisk) || pendingRisk<=0.0 ||
         !MathIsValidNumber(baselineRisk) || baselineRisk<0.0 ||
         (fields[8]!="0" && fields[8]!="1"))
        {
         error="DISTRIBUTED_RISK_JOURNAL_INVALID_OR_WRONG_ACCOUNT";
         return(false);
        }
      m_pendingInstance=fields[3];
      m_pendingKey=fields[4];
      m_pendingRiskMoney=pendingRisk;
      m_pendingBaselineRisk=baselineRisk;
      m_pendingReservationId=fields[7];
      m_pendingExecutionUncertain=(fields[8]=="1");
      m_pendingIntentId=fields[9];
      m_pendingSymbol=(count==11)?fields[10]:"";
      m_journalPending=true;
      return(true);
     }

   bool LoadLegacyPendingJournal(string &error)
     {
      ResetLastError();
      int handle=FileOpen(m_journalFile,FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(handle==INVALID_HANDLE)
        {
         error="DISTRIBUTED_RISK_JOURNAL_EXISTS_BUT_CANNOT_BE_READ";
         return(false);
        }
      string line=FileReadString(handle);
      FileClose(handle);
      string fields[];
      int count=StringSplit(line,'|',fields);
      double pendingRisk=(count>=5)?StringToDouble(fields[4]):0.0;
      double baselineRisk=(count>=6)?StringToDouble(fields[5]):-1.0;
      bool executionMarkerValid=(count==7 ||
                                ((count==8 || count==9) &&
                                 (fields[7]=="0" || fields[7]=="1")));
      bool intentIdentityValid=(count<9 ||
                                (StringLen(fields[8])<=128 &&
                                 StringFind(fields[8],"|")<0 &&
                                 StringFind(fields[8],"\\r")<0 &&
                                 StringFind(fields[8],"\\n")<0));
      if((count!=7 && count!=8 && count!=9) ||
         fields[0]!=(string)AccountInfoInteger(ACCOUNT_LOGIN) ||
         fields[1]!=AccountInfoString(ACCOUNT_SERVER) ||
         StringLen(fields[2])==0 || StringLen(fields[2])>128 ||
         StringLen(fields[3])<8 || StringLen(fields[3])>128 ||
         !MathIsValidNumber(pendingRisk) || pendingRisk<=0.0 ||
         !MathIsValidNumber(baselineRisk) || baselineRisk<0.0 ||
         !executionMarkerValid || !intentIdentityValid)
        {
         error="DISTRIBUTED_RISK_JOURNAL_INVALID_OR_WRONG_ACCOUNT";
         return(false);
        }
      m_pendingInstance=fields[2];
      m_pendingKey=fields[3];
      m_pendingRiskMoney=pendingRisk;
      m_pendingBaselineRisk=baselineRisk;
      m_pendingReservationId=fields[6];
      m_pendingIntentId=(count==9)?fields[8]:"";
      m_pendingSymbol="";
      m_pendingExecutionUncertain=(count==7 || fields[7]=="1");
      m_journalPending=true;
      return(true);
     }

   bool LoadPendingJournal(string &error)
     {
      m_journalPending=false;
      m_journalSlot=-1;
      m_journalGeneration=0;
      string payload0="",payload1="";
      long generation0=0,generation1=0;
      bool exists0=false,exists1=false;
      bool valid0=ReadJournalSlot(m_journalFile+".slot0",generation0,payload0,exists0);
      bool valid1=ReadJournalSlot(m_journalFile+".slot1",generation1,payload1,exists1);
      if(valid0 || valid1)
        {
         if(valid0 && valid1 && generation0==generation1 && payload0!=payload1)
           {
            error="DISTRIBUTED_RISK_JOURNAL_CONFLICTING_COMMITTED_SLOTS";
            return(false);
           }
         if(valid1 && (!valid0 || generation1>generation0))
           {
            m_journalSlot=1;
            m_journalGeneration=generation1;
            return(LoadPendingPayload(payload1,error));
           }
         m_journalSlot=0;
         m_journalGeneration=generation0;
         return(LoadPendingPayload(payload0,error));
        }
      // A present but invalid slot is corruption, not an empty journal.
      if(exists0 || exists1)
        {
         error="DISTRIBUTED_RISK_JOURNAL_NO_VALID_COMMITTED_SLOT";
         return(false);
        }
      if(!FileIsExist(m_journalFile)) return(true);
      // One-time compatibility with the previous single-file format.
      return(LoadLegacyPendingJournal(error));
     }

   bool ClearPendingJournal(void)
     {
      // A tombstone is a committed state transition. Never delete both copies:
      // a crash during deletion could resurrect an old pending reservation.
      if(!CommitJournalPayload("R"))
        {
         Print("FLIPDEMON DISTRIBUTED RISK: could not commit resolved-journal tombstone; pending state retained.");
         return(false);
        }
      m_pendingKey="";
      m_pendingInstance="";
      m_pendingReservationId="";
      m_pendingIntentId="";
      m_pendingSymbol="";
      m_pendingRiskMoney=0.0;
      m_pendingBaselineRisk=0.0;
      m_pendingExecutionUncertain=false;
      m_journalPending=false;
      return(true);
     }

   string BuildInstanceId(void) const
     {
      // Chart IDs are only unique inside one terminal. Mix in the terminal data
      // directory so two terminals on the same machine cannot impersonate owners.
      string path=TerminalInfoString(TERMINAL_DATA_PATH);
      uint hash=2166136261;
      for(int i=0;i<StringLen(path);i++)
         hash=(hash ^ (uint)StringGetCharacter(path,i))*16777619;
      return(StringFormat("MT5-%08X-%I64d",hash,ChartID()));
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

   bool Post(const string path,const string body,string &response,string &error) const
     {
      response="";
      error="";
      if(!m_ready)
        {
         error="DISTRIBUTED_RISK_COORDINATOR_NOT_CONFIGURED";
         return(false);
        }

      char requestData[];
      int byteCount=StringToCharArray(body,requestData,0,WHOLE_ARRAY,CP_UTF8);
      if(byteCount<=1)
        {
         error="DISTRIBUTED_RISK_REQUEST_ENCODING_FAILED";
         return(false);
        }
      if(ArrayResize(requestData,byteCount-1)!=byteCount-1)
        {
         error="DISTRIBUTED_RISK_REQUEST_BUFFER_ALLOCATION_FAILED";
         return(false);
        }

      char responseData[];
      string responseHeaders;
      string headers="Content-Type: application/json\r\n"+
                     "x-risk-coordinator-key: "+m_key+"\r\n";
      ResetLastError();
      int status=WebRequest("POST",m_baseUrl+path,headers,m_timeoutMs,
                            requestData,responseData,responseHeaders);
      if(status==-1)
        {
         error=StringFormat("DISTRIBUTED_RISK_WEBREQUEST_FAILED terminal_error=%d; check HTTPS URL allowlist and connectivity",
                            GetLastError());
         return(false);
        }
      response=CharArrayToString(responseData,0,WHOLE_ARRAY,CP_UTF8);
      if(status<200 || status>=300)
        {
         error=StringFormat("DISTRIBUTED_RISK_HTTP_%d response=%s",status,response);
         return(false);
        }
      return(true);
     }

   bool JsonTrue(const string json,const string field) const
     {
      return(StringFind(json,"\""+field+"\":true")>=0 ||
             StringFind(json,"\""+field+"\": true")>=0);
     }

   bool JsonNumber(const string json,const string field,double &value) const
     {
      value=0.0;
      string token="\""+field+"\":";
      int start=StringFind(json,token);
      if(start<0) return(false);
      start+=StringLen(token);
      while(start<StringLen(json) &&
            (StringGetCharacter(json,start)==32 ||
             StringGetCharacter(json,start)==9)) start++;
      int finish=start;
      while(finish<StringLen(json))
        {
         ushort ch=StringGetCharacter(json,finish);
         if((ch>=48 && ch<=57) || ch==45 || ch==43 || ch==46 ||
            ch==69 || ch==101) finish++;
         else break;
        }
      if(finish<=start) return(false);
      string raw=StringSubstr(json,start,finish-start);
      value=StringToDouble(raw);
      return(MathIsValidNumber(value));
     }

   bool JsonString(const string json,const string field,string &value) const
     {
      value="";
      string token="\""+field+"\":\"";
      int start=StringFind(json,token);
      if(start<0) return(false);
      start+=StringLen(token);
      int finish=StringFind(json,"\"",start);
      if(finish<=start) return(false);
      value=StringSubstr(json,start,finish-start);
      return(StringLen(value)>0);
     }

   long NextRequestTimeMs(void)
     {
      long candidate=(long)TimeGMT()*1000+(long)(GetTickCount64()%1000);
      if(candidate<=m_lastRequestMs) candidate=m_lastRequestMs+1;
      m_lastRequestMs=candidate;
      return(candidate);
     }

   bool ValidateSnapshotCapture(const SAxAccountRiskSnapshot &snapshot,string &error) const
     {
      long nowMs=(long)TimeGMT()*1000+(long)(GetTickCount64()%1000);
      if(snapshot.capturedAtMs<=0 || snapshot.capturedAtMs>nowMs+5000 ||
         nowMs-snapshot.capturedAtMs>15000)
        {
         error="DISTRIBUTED_RISK_SNAPSHOT_CAPTURE_TIME_INVALID_OR_STALE";
         return(false);
        }
      return(true);
     }

   string AccountFields(void) const
     {
      return("\"login\":\""+(string)AccountInfoInteger(ACCOUNT_LOGIN)+"\","+
             "\"server\":\""+JsonEscape(AccountInfoString(ACCOUNT_SERVER))+"\"");
     }

   bool SnapshotBody(const SAxAccountRiskSnapshot &snapshot,string &body,string &error)
     {
      body="";
      if(!snapshot.exposureKnown || snapshot.equity<=0.0 ||
         !MathIsValidNumber(snapshot.equity) ||
         snapshot.existingRiskMoney<0.0 ||
         !MathIsValidNumber(snapshot.existingRiskMoney) ||
         !MathIsValidNumber(snapshot.hardRiskBudgetMoney) ||
         snapshot.hardRiskBudgetMoney<0.0)
        {
         error="DISTRIBUTED_RISK_SNAPSHOT_UNKNOWN_OR_INVALID";
         return(false);
        }
      if(!ValidateSnapshotCapture(snapshot,error)) return(false);
      long snapshotAtMs=snapshot.capturedAtMs;
      string snapshotId=StringFormat("AX-%I64d-%I64d",ChartID(),snapshotAtMs);
      body="{"+AccountFields()+","+
           "\"equity\":"+DoubleToString(snapshot.equity,8)+","+
           "\"existingRiskMoney\":"+DoubleToString(snapshot.existingRiskMoney,8)+","+
           "\"survivalBudgetMoney\":"+DoubleToString(snapshot.hardRiskBudgetMoney,8)+","+
           "\"snapshotAtMs\":"+(string)snapshotAtMs+","+
           "\"snapshotId\":\""+snapshotId+"\"}";
      return(true);
     }

public:
   CDistributedRiskCoordinator(void)
     {
      m_baseUrl="";
      m_key="";
      m_instanceId="";
      m_timeoutMs=3000;
      m_lastRequestMs=0;
      m_requestCounter=0;
      m_ready=false;
      m_journalFile="";
      m_journalSlot=-1;
      m_journalGeneration=0;
      m_pendingKey="";
      m_pendingInstance="";
      m_pendingReservationId="";
      m_pendingIntentId="";
      m_pendingSymbol="";
      m_pendingRiskMoney=0.0;
      m_pendingBaselineRisk=0.0;
      m_journalPending=false;
      m_pendingExecutionUncertain=false;
      m_journalLockHandle=INVALID_HANDLE;
     }

   bool Init(const string baseUrl,const string key,const int timeoutMs,
             const string symbol,const ulong magic,string &error)
     {
      m_ready=false;
      m_baseUrl=baseUrl;
      m_key=key;
      m_instanceId=BuildInstanceId();
      m_timeoutMs=timeoutMs;
      // Use stable EA identity, not ChartID, for the journal filename.
      // Chart IDs can change when a terminal/chart is recreated after a restart.
      m_journalFile=StringFormat("AX_DistributedRisk_%I64d_%s_%I64u.dat",
                                 (long)AccountInfoInteger(ACCOUNT_LOGIN),symbol,magic);
      // One chart instance owns this account/symbol/magic journal for its lifetime.
      // FileOpen without shared-access flags is an exclusive terminal-local lock.
      // Other terminals are coordinated by the server-side SQLite reservation ledger.
      ResetLastError();
      m_journalLockHandle=FileOpen(m_journalFile+".lock",FILE_READ|FILE_WRITE|FILE_BIN);
      if(m_journalLockHandle==INVALID_HANDLE)
        {
         error=StringFormat("DISTRIBUTED_RISK_JOURNAL_OWNED_BY_ANOTHER_TERMINAL_INSTANCE error=%d",GetLastError());
         return(false);
        }
      if(StringFind(m_baseUrl,"https://")!=0 || StringLen(m_baseUrl)<12 ||
         StringLen(m_key)<32 || m_timeoutMs<500 || m_timeoutMs>10000)
        {
         error="DISTRIBUTED_RISK_REQUIRES_HTTPS_URL_KEY_32_CHARS_AND_TIMEOUT_500_TO_10000MS";
         Shutdown();
         return(false);
        }
      while(StringLen(m_baseUrl)>0 &&
            StringGetCharacter(m_baseUrl,StringLen(m_baseUrl)-1)==47)
         m_baseUrl=StringSubstr(m_baseUrl,0,StringLen(m_baseUrl)-1);
      m_ready=true;
      error="";
      if(!LoadPendingJournal(error))
        {
         m_ready=false;
         Shutdown();
         return(false);
        }
      return(true);
     }

   // Release the exclusive local journal owner during EA deinitialization.
   void Shutdown(void)
     {
      if(m_journalLockHandle!=INVALID_HANDLE)
        {
         FileClose(m_journalLockHandle);
         m_journalLockHandle=INVALID_HANDLE;
        }
     }

   bool IsReady(void) const { return(m_ready); }
   bool HasPendingJournal(void) const { return(m_journalPending); }

   // Resolve a reservation left by a terminal restart before allowing any new
   // order. The broker snapshot is reconciled first. The exact original key and
   // amount are then replayed, so the server returns the same reservation rather
   // than creating a second claim. A terminal idempotency conflict means the
   // original reservation has already reached a terminal state through expiry
   // reconciliation, so the fresh broker snapshot is authoritative.
   bool RecoverPending(const SAxAccountRiskSnapshot &snapshot,string &error)
     {
      if(!m_journalPending) return(true);
      if(!snapshot.exposureKnown || snapshot.equity<=0.0 ||
         !MathIsValidNumber(snapshot.existingRiskMoney) ||
         !ValidateSnapshotCapture(snapshot,error))
        {
         if(error=="") error="DISTRIBUTED_RISK_RECOVERY_SNAPSHOT_UNKNOWN";
         return(false);
        }

      // The caller supplies a broker scan captured after terminal restart.
      // Replay the original reservation identity first. Do not reconcile this
      // same snapshot and then reuse it for release, because the server must see
      // one post-reservation capture, not a newly minted timestamp for old data.
      string attributionFields="";
      if(m_pendingSymbol!="" && m_pendingIntentId!="")
         attributionFields="\"symbol\":\""+JsonEscape(m_pendingSymbol)+"\",\"intentId\":\""+JsonEscape(m_pendingIntentId)+"\",";
      string body="{"+AccountFields()+","+
                  "\"instanceId\":\""+JsonEscape(m_pendingInstance)+"\","+
                  "\"idempotencyKey\":\""+JsonEscape(m_pendingKey)+"\","+attributionFields+
                  "\"riskMoney\":"+DoubleToString(m_pendingRiskMoney,8)+"}";
      string response,reservationId;
      if(!Post("/risk/reserve",body,response,error))
        {
         if(StringFind(error,"IDEMPOTENCY_KEY_ALREADY_USED")>=0)
           {
            // A persisted reservation ID binds this journal to the exact claim.
            // Retry release only for a definitive non-send/rejection whose broker
            // exposure still matches the saved baseline. An uncertain submission
            // may already have been settled, so it must remain locked for exact
            // order/deal attribution. Without the saved ID, do not guess.
            if(StringLen(m_pendingReservationId)>0 &&
               !m_pendingExecutionUncertain &&
               snapshot.existingRiskMoney<=m_pendingBaselineRisk+0.01)
              {
               return(Release(m_pendingReservationId,m_pendingInstance,snapshot,error));
              }
            error="DISTRIBUTED_RISK_RECOVERY_TERMINAL_KEY_WITHOUT_VERIFIABLE_RELEASE_IDENTITY_LOCK_RETAINED";
           }
         return(false);
        }
      if(!JsonTrue(response,"ok") || !JsonString(response,"reservationId",reservationId))
        {
         error="DISTRIBUTED_RISK_RECOVERY_RESERVATION_REJECTED "+response;
         return(false);
        }
      m_pendingReservationId=reservationId;
      if(!SavePendingJournal())
        {
         error="DISTRIBUTED_RISK_RECOVERY_JOURNAL_WRITE_FAILED";
         return(false);
        }

      if(m_pendingExecutionUncertain)
        {
         // Aggregate account-risk growth is not proof that this exact request
         // filled. Another symbol, chart, or manual trade may have caused it.
         // Keep the exact reservation until order/deal history proves the
         // submitted request's outcome and its actual exposure is attributed.
         error="DISTRIBUTED_RISK_EXECUTION_OUTCOME_UNCONFIRMED_RESERVATION_RETAINED";
         return(false);
        }

      // Only a journal that was never marked as an uncertain broker submission
      // may be released from the baseline snapshot path. Never infer an exact
      // fill from an account-wide risk delta.
      if(snapshot.existingRiskMoney>m_pendingBaselineRisk+0.01)
        {
         error="DISTRIBUTED_RISK_RECOVERY_EXPOSURE_CHANGED_REQUIRES_ATTRIBUTION";
         return(false);
        }

      if(!Release(reservationId,m_pendingInstance,snapshot,error)) return(false);
      return(true);
     }

   // Bind the pending distributed reservation to the durable local broker intent.
   // This identity is written before any broker send can be marked uncertain.
   bool AttachIntentIdentity(const string intentId,string &error)
     {
      if(!m_journalPending || StringLen(intentId)==0 || StringLen(intentId)>128 ||
         StringFind(intentId,"|")>=0 || StringFind(intentId,"\r")>=0 ||
         StringFind(intentId,"\n")>=0)
        {
         error="DISTRIBUTED_RISK_INTENT_IDENTITY_INVALID_OR_NO_PENDING_RESERVATION";
         return(false);
        }
      if(m_pendingIntentId!="" && m_pendingIntentId!=intentId)
        {
         error="DISTRIBUTED_RISK_PENDING_INTENT_IDENTITY_CONFLICT";
         return(false);
        }
      m_pendingIntentId=intentId;
      if(!SavePendingJournal())
        {
         error="DISTRIBUTED_RISK_INTENT_IDENTITY_JOURNAL_WRITE_FAILED";
         return(false);
        }
      error="";
      return(true);
     }

   bool MarkExecutionUncertain(string &error)
     {
      if(!m_journalPending || StringLen(m_pendingReservationId)==0)
        {
         error="DISTRIBUTED_RISK_UNCERTAIN_EXECUTION_WITHOUT_ACTIVE_JOURNAL";
         return(false);
        }
      m_pendingExecutionUncertain=true;
      if(!SavePendingJournal())
        {
         error="DISTRIBUTED_RISK_UNCERTAIN_EXECUTION_JOURNAL_WRITE_FAILED";
         return(false);
        }
      error="";
      return(true);
     }

      // A broker-declared rejection is definitive only after the execution engine
   // classifies the retcode as non-ambiguous. Persist that fact before attempting
   // release, so a lost release response can be safely retried after restart.
   bool MarkExecutionRejected(string &error)
     {
      if(!m_journalPending || StringLen(m_pendingReservationId)==0)
        {
         error="DISTRIBUTED_RISK_REJECTED_EXECUTION_WITHOUT_ACTIVE_JOURNAL";
         return(false);
        }
      m_pendingExecutionUncertain=false;
      if(!SavePendingJournal())
        {
         error="DISTRIBUTED_RISK_REJECTED_EXECUTION_JOURNAL_WRITE_FAILED";
         return(false);
        }
      error="";
      return(true);
     }

   // A delayed request callback can prove rejection after the original OrderSend
   // returned an ambiguous result. Release only when a fresh account-wide snapshot
   // shows no additional stop-risk versus the reservation baseline. If exposure has
   // changed, retain the reservation for broker-history reconciliation.
   bool ResolveDefinitiveRejection(const SAxAccountRiskSnapshot &snapshot,string &error)
     {
      // A repeated definitive-rejection callback can arrive after the prior
      // callback already released the reservation and cleared its journal.
      // With no pending journal there is nothing left to release; treat it as
      // an idempotent no-op instead of re-locking account recovery.
      if(!m_journalPending)
        {
         error="";
         return(true);
        }
      if(StringLen(m_pendingReservationId)==0)
        {
         error="DISTRIBUTED_RISK_REJECTION_CALLBACK_WITHOUT_RESERVATION_ID";
         return(false);
        }
      if(!snapshot.exposureKnown || snapshot.equity<=0.0 ||
         !MathIsValidNumber(snapshot.existingRiskMoney))
        {
         error="DISTRIBUTED_RISK_REJECTION_CALLBACK_SNAPSHOT_UNKNOWN";
         return(false);
        }
      if(snapshot.existingRiskMoney>m_pendingBaselineRisk+0.01)
        {
         error="DISTRIBUTED_RISK_REJECTION_CALLBACK_EXPOSURE_CHANGED_RESERVATION_RETAINED";
         return(false);
        }
      if(!MarkExecutionRejected(error)) return(false);
      return(Release(m_pendingReservationId,m_pendingInstance,snapshot,error));
     }

   // Resolve a reservation when the terminal can prove no broker request was
   // submitted. An uncertain send must retain its reservation instead.
   bool ResolveNoSend(const SAxAccountRiskSnapshot &snapshot,string &error)
     {
      if(!m_journalPending || StringLen(m_pendingReservationId)==0)
        {
         error="DISTRIBUTED_RISK_NO_SEND_WITHOUT_ACTIVE_RESERVATION";
         return(false);
        }
      if(!snapshot.exposureKnown || snapshot.equity<=0.0 ||
         !MathIsValidNumber(snapshot.existingRiskMoney))
        {
         error="DISTRIBUTED_RISK_NO_SEND_SNAPSHOT_UNKNOWN";
         return(false);
        }
      if(!MarkExecutionRejected(error)) return(false);
      return(Release(m_pendingReservationId,m_pendingInstance,snapshot,error));
     }

   string InstanceId(void) const { return(m_instanceId); }

   // Read the server's account-wide reservation aggregate after a fresh
   // broker reconciliation. Expired unresolved claims remain included.
   bool ReservationSnapshot(double &reservedRiskMoney,
                            double &remainingRiskMoney,
                            int &activeReservationCount,
                            string &error)
     {
      reservedRiskMoney=0.0;
      remainingRiskMoney=0.0;
      activeReservationCount=0;
      string body="{"+AccountFields()+"}",response;
      if(!Post("/risk/snapshot",body,response,error)) return(false);
      double reserved=0.0,remaining=0.0,count=0.0;
      if(!JsonTrue(response,"ok") || !JsonTrue(response,"fresh") ||
         !JsonNumber(response,"totalReservedRiskMoney",reserved) ||
         !JsonNumber(response,"remainingRiskMoney",remaining) ||
         !JsonNumber(response,"activeReservationCount",count) ||
         reserved<0.0 || remaining<0.0 || count<0.0 ||
         count>2147483647.0 || MathFloor(count)!=count)
        {
         error="DISTRIBUTED_RISK_RESERVATION_SNAPSHOT_INVALID "+response;
         return(false);
        }
      reservedRiskMoney=reserved;
      remainingRiskMoney=remaining;
      activeReservationCount=(int)count;
      error="";
      return(true);
     }

   // Read exact reservation attribution from the authenticated detail endpoint.
   // This is diagnostic/reconciliation evidence, not proof of broker execution.
   bool ReservationAttributionSnapshot(double &reservedRiskMoney,
                                       int &activeReservationCount,
                                       int &unattributedReservationCount,
                                       bool &allReservationsAttributed,
                                       string &error)
     {
      reservedRiskMoney=0.0;
      activeReservationCount=0;
      unattributedReservationCount=0;
      allReservationsAttributed=false;
      string body="{"+AccountFields()+"}",response;
      if(!Post("/risk/reservations",body,response,error)) return(false);
      double reserved=0.0,count=0.0,unattributed=0.0;
      if(!JsonTrue(response,"ok") || !JsonTrue(response,"fresh") ||
         !JsonNumber(response,"totalReservedRiskMoney",reserved) ||
         !JsonNumber(response,"activeReservationCount",count) ||
         !JsonNumber(response,"unattributedReservationCount",unattributed) ||
         reserved<0.0 || count<0.0 || unattributed<0.0 ||
         count>2147483647.0 || unattributed>count ||
         MathFloor(count)!=count || MathFloor(unattributed)!=unattributed)
        {
         error="DISTRIBUTED_RISK_RESERVATION_ATTRIBUTION_SNAPSHOT_INVALID "+response;
         return(false);
        }
      reservedRiskMoney=reserved;
      activeReservationCount=(int)count;
      unattributedReservationCount=(int)unattributed;
      allReservationsAttributed=JsonTrue(response,"allReservationsAttributed") &&
                               unattributedReservationCount==0;
      error="";
      return(true);
     }

   bool Reconcile(const SAxAccountRiskSnapshot &snapshot,bool &withinCap,string &error)
     {
      withinCap=false;
      string body,response;
      if(!SnapshotBody(snapshot,body,error)) return(false);
      if(!Post("/risk/reconcile",body,response,error)) return(false);
      if(!JsonTrue(response,"ok"))
        {
         error="DISTRIBUTED_RISK_RECONCILE_REJECTED "+response;
         return(false);
        }
      withinCap=JsonTrue(response,"withinCap");
      return(true);
     }

   bool Reserve(const SAxAccountRiskDecision &decision,
                const SAxAccountRiskSnapshot &snapshot,
                const string symbol,const string intentId,
                const string instanceId,string &reservationId,string &error)
     {
      reservationId="";
      if(StringLen(symbol)==0 || StringLen(symbol)>64 ||
         StringFind(symbol,"|")>=0 || StringFind(symbol,"\r")>=0 ||
         StringFind(symbol,"\n")>=0 ||
         StringLen(intentId)==0 || StringLen(intentId)>128 ||
         StringFind(intentId,"|")>=0 || StringFind(intentId,"\r")>=0 ||
         StringFind(intentId,"\n")>=0 ||
         StringLen(instanceId)==0 || StringLen(instanceId)>128 ||
         !MathIsValidNumber(decision.proposedRiskMoney) ||
         decision.proposedRiskMoney<=0.0)
        {
         error="DISTRIBUTED_RISK_RESERVATION_IDENTITY_OR_AMOUNT_INVALID";
         return(false);
        }
      if(m_journalPending)
        {
         error="DISTRIBUTED_RISK_PENDING_JOURNAL_MUST_BE_RECOVERED_BEFORE_NEW_RESERVATION";
         return(false);
        }
      string snapshotBody,response;
      if(!SnapshotBody(snapshot,snapshotBody,error)) return(false);
      if(!Post("/risk/reconcile",snapshotBody,response,error)) return(false);
      if(!JsonTrue(response,"ok") || !JsonTrue(response,"withinCap"))
        {
         error="DISTRIBUTED_RISK_PRE_RESERVATION_RECONCILE_REJECTED "+response;
         return(false);
        }

      m_requestCounter++;
      // Millisecond identity prevents a terminal restart within the same second
      // from recreating the previous request key after the counter resets.
      long requestTimeMs=NextRequestTimeMs();
      string idempotencyKey=StringFormat("%s-%I64d-%I64d",m_instanceId,
                                         requestTimeMs,(long)m_requestCounter);
      string body="{"+AccountFields()+","+
                  "\"instanceId\":\""+JsonEscape(instanceId)+"\","+
                  "\"idempotencyKey\":\""+idempotencyKey+"\","+
                  "\"symbol\":\""+JsonEscape(symbol)+"\","+
                  "\"intentId\":\""+JsonEscape(intentId)+"\","+
                  "\"riskMoney\":"+DoubleToString(decision.proposedRiskMoney,8)+"}";
      m_pendingInstance=instanceId;
      m_pendingKey=idempotencyKey;
      m_pendingRiskMoney=decision.proposedRiskMoney;
      m_pendingBaselineRisk=snapshot.existingRiskMoney;
      m_pendingReservationId="";
      m_pendingIntentId=intentId;
      m_pendingSymbol=symbol;
      m_journalPending=true;
      if(!SavePendingJournal())
        {
         m_journalPending=false;
         error="DISTRIBUTED_RISK_RESERVATION_JOURNAL_WRITE_FAILED";
         return(false);
        }
      // A transport timeout is ambiguous: the server may have committed the
      // reservation before the terminal lost its response. Retry the exact same
      // payload and idempotency key once. The ledger then returns the original
      // reservation instead of creating a second risk claim.
      if(!Post("/risk/reserve",body,response,error))
        {
         if(StringFind(error,"DISTRIBUTED_RISK_WEBREQUEST_FAILED")!=0)
           {
            // A definitive client rejection did not create this reservation.
            // Keep only the expired-reservation case, which may refer to an
            // earlier committed request and must be resolved by startup recovery.
            if(StringFind(error,"DISTRIBUTED_RISK_HTTP_4")==0 &&
               StringFind(error,"EXPIRED_RESERVATION_REQUIRES_RECONCILIATION")<0 &&
               !ClearPendingJournal())
               error+="; DISTRIBUTED_RISK_JOURNAL_CLEANUP_FAILED_PENDING_STATE_RETAINED";
            return(false);
           }

         string firstAttemptError=error;
         response="";
         error="";
         if(!Post("/risk/reserve",body,response,error))
           {
            string retryError=error;
            if(StringFind(retryError,"DISTRIBUTED_RISK_HTTP_4")==0 &&
               StringFind(retryError,"EXPIRED_RESERVATION_REQUIRES_RECONCILIATION")<0 &&
               !ClearPendingJournal())
               retryError+="; DISTRIBUTED_RISK_JOURNAL_CLEANUP_FAILED_PENDING_STATE_RETAINED";
            error="DISTRIBUTED_RISK_RESERVATION_OUTCOME_UNCONFIRMED first_attempt="+
                  firstAttemptError+" retry="+retryError;
            return(false);
           }
        }
      if(!JsonTrue(response,"ok") || !JsonString(response,"reservationId",reservationId))
        {
         error="DISTRIBUTED_RISK_RESERVATION_REJECTED "+response;
         reservationId="";
         return(false);
        }
      m_pendingReservationId=reservationId;
      if(!SavePendingJournal())
        {
         error="DISTRIBUTED_RISK_RESERVATION_ID_JOURNAL_WRITE_FAILED";
         reservationId="";
         return(false);
        }
      return(true);
     }

   bool Release(const string reservationId,const string instanceId,
                const SAxAccountRiskSnapshot &snapshot,string &error)
     {
      string snapshotBody,response;
      if(!SnapshotBody(snapshot,snapshotBody,error)) return(false);
      // The ledger requires a fresh broker snapshot newer than the reservation.
      string body=StringSubstr(snapshotBody,0,StringLen(snapshotBody)-1)+","+
                  "\"reservationId\":\""+JsonEscape(reservationId)+"\","+
                  "\"instanceId\":\""+JsonEscape(instanceId)+"\"}";
      if(!Post("/risk/release",body,response,error)) return(false);
      // The server commits the release before the terminal receives its
      // response. After a crash, the same release request is intentionally
      // replayed. Require a successful API response, then accept either a new
      // release or the exact already-released terminal state.
      if(!JsonTrue(response,"ok"))
        {
         error="DISTRIBUTED_RISK_RELEASE_REJECTED "+response;
         return(false);
        }
      if(!JsonTrue(response,"released"))
        {
         string releaseStatus="";
         if(!JsonString(response,"status",releaseStatus) || releaseStatus!="released")
           {
            error="DISTRIBUTED_RISK_RELEASE_REJECTED "+response;
            return(false);
           }
        }
      if(m_journalPending && m_pendingReservationId==reservationId &&
         !ClearPendingJournal())
        {
         error="DISTRIBUTED_RISK_RELEASED_BUT_LOCAL_JOURNAL_CLEAR_FAILED";
         return(false);
        }
      return(true);
     }

   bool Settle(const string reservationId,const string instanceId,
               const SAxAccountRiskSnapshot &snapshot,bool &withinCap,string &error)
     {
      withinCap=false;
      string snapshotBody,response;
      if(!SnapshotBody(snapshot,snapshotBody,error)) return(false);
      string body=StringSubstr(snapshotBody,0,StringLen(snapshotBody)-1)+","+
                  "\"reservationId\":\""+JsonEscape(reservationId)+"\","+
                  "\"instanceId\":\""+JsonEscape(instanceId)+"\"}";
      if(!Post("/risk/settle",body,response,error)) return(false);
      if(!JsonTrue(response,"ok") || !JsonTrue(response,"settled"))
        {
         error="DISTRIBUTED_RISK_SETTLEMENT_REJECTED "+response;
         return(false);
        }
      withinCap=JsonTrue(response,"withinCap");
      if(m_journalPending && m_pendingReservationId==reservationId &&
         !ClearPendingJournal())
        {
         error="DISTRIBUTED_RISK_SETTLED_BUT_LOCAL_JOURNAL_CLEAR_FAILED";
         return(false);
        }
      return(true);
     }

   string PendingIntentId(void) const { return(m_pendingIntentId); }
   string PendingReservationId(void) const { return(m_pendingReservationId); }
   bool PendingExecutionUncertain(void) const { return(m_pendingExecutionUncertain); }

   bool ResolveExactIntentRejection(const string intentId,
                                    const SAxAccountRiskSnapshot &snapshot,
                                    string &error)
     {
      if(!m_journalPending || intentId=="" || intentId!=m_pendingIntentId ||
         StringLen(m_pendingReservationId)==0 || !snapshot.exposureKnown ||
         snapshot.equity<=0.0 || !MathIsValidNumber(snapshot.existingRiskMoney))
        {
         error="DISTRIBUTED_RISK_EXACT_INTENT_REJECTION_EVIDENCE_INVALID";
         return(false);
        }
      if(!MarkExecutionRejected(error))
         return(false);
      return(Release(m_pendingReservationId,m_pendingInstance,snapshot,error));
     }

   // Resolve only after the caller has reconciled one durable intent, its exact
   // broker order, and every opening deal to terminal broker history.
   bool ResolveExactIntentOutcome(const string intentId,const ulong orderTicket,
                                  const double filledVolume,const double requestedVolume,
                                  const bool orderTerminal,const bool zeroFillTerminal,
                                  const SAxAccountRiskSnapshot &snapshot,
                                  bool &withinCap,string &error)
     {
      withinCap=false;
      if(!m_journalPending || !m_pendingExecutionUncertain ||
         StringLen(m_pendingReservationId)==0 ||
         intentId=="" || intentId!=m_pendingIntentId || orderTicket==0 ||
         !orderTerminal || !snapshot.exposureKnown || snapshot.equity<=0.0 ||
         !MathIsValidNumber(snapshot.existingRiskMoney) ||
         !MathIsValidNumber(filledVolume) || !MathIsValidNumber(requestedVolume) ||
         requestedVolume<=0.0 || filledVolume<0.0)
        {
         error="DISTRIBUTED_RISK_EXACT_INTENT_EVIDENCE_INVALID_OR_MISMATCHED";
         return(false);
        }
      double tolerance=MathMax(0.00000001,requestedVolume*0.0000005);
      if(filledVolume>requestedVolume+tolerance)
        {
         error="DISTRIBUTED_RISK_EXACT_INTENT_FILL_EXCEEDS_REQUEST";
         return(false);
        }
      if(filledVolume<=tolerance)
        {
         if(!zeroFillTerminal)
           {
            error="DISTRIBUTED_RISK_ZERO_FILL_WITHOUT_REJECTED_CANCELED_OR_EXPIRED_ORDER";
            return(false);
           }
         return(Release(m_pendingReservationId,m_pendingInstance,snapshot,error));
        }
      return(Settle(m_pendingReservationId,m_pendingInstance,snapshot,withinCap,error));
     }

  };

#endif
