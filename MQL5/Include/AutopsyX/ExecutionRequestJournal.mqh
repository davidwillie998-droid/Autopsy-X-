//+------------------------------------------------------------------+
//|                                      ExecutionRequestJournal.mqh |
//| Durable request-state registry for future asynchronous execution |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_EXECUTIONREQUESTJOURNAL_MQH
#define AX_EXECUTIONREQUESTJOURNAL_MQH
#include "Defs.mqh"

#define AX_EXECUTION_REQUEST_CAPACITY 2048
#define AX_EXECUTION_REQUEST_FIELD_COUNT 12

enum ENUM_AX_EXEC_REQUEST_ACTION
  {
   AX_EXEC_ACTION_MARKET_ENTRY=1,
   AX_EXEC_ACTION_PARTIAL_CLOSE=2,
   AX_EXEC_ACTION_FULL_CLOSE=3,
   AX_EXEC_ACTION_CANCEL_ORDER=4,
   AX_EXEC_ACTION_PROTECTION_MODIFY=5
  };

enum ENUM_AX_EXEC_REQUEST_STATE
  {
   AX_EXEC_STATE_SUBMITTED=1,
   AX_EXEC_STATE_ACKNOWLEDGED=2,
   AX_EXEC_STATE_PARTIALLY_FILLED=3,
   AX_EXEC_STATE_FILLED=4,
   AX_EXEC_STATE_REJECTED=5,
   AX_EXEC_STATE_CANCELLED=6,
   AX_EXEC_STATE_UNCERTAIN=7
  };

struct SAxExecutionRequestRecord
  {
   ulong requestId;
   uint terminalRequestId; // MT5-generated MqlTradeResult.request_id for transaction correlation
   ulong decisionId;
   ENUM_AX_EXEC_REQUEST_ACTION action;
   ENUM_AX_EXEC_REQUEST_STATE state;
   ulong orderTicket;
   ulong dealTicket;
   ulong positionIdentifier;
   double requestedVolume;
   double confirmedVolume;
   uint retcode;
   datetime updatedAt;
  };

class CExecutionRequestJournal
  {
private:
   string m_fileName;
   string m_symbol;
   ulong m_magic;
   SAxExecutionRequestRecord m_records[AX_EXECUTION_REQUEST_CAPACITY];
   int m_count;
   ulong m_nextRequestId;
   bool m_persistOk;

   bool ValidAction(const int action) const
     {
      return(action>=AX_EXEC_ACTION_MARKET_ENTRY &&
             action<=AX_EXEC_ACTION_PROTECTION_MODIFY);
     }

   bool ValidState(const int state) const
     {
      return(state>=AX_EXEC_STATE_SUBMITTED &&
             state<=AX_EXEC_STATE_UNCERTAIN);
     }

   bool ValidRecord(const SAxExecutionRequestRecord &record) const
     {
      return(record.requestId>0 && record.decisionId>0 &&
             ValidAction((int)record.action) && ValidState((int)record.state) &&
             MathIsValidNumber(record.requestedVolume) &&
             MathIsValidNumber(record.confirmedVolume) &&
             record.requestedVolume>=0.0 && record.confirmedVolume>=0.0 &&
             record.confirmedVolume<=record.requestedVolume+0.0000001 &&
             record.updatedAt>0);
     }

   int FindIndex(const ulong requestId) const
     {
      if(requestId==0) return(-1);
      for(int i=0;i<m_count;i++)
         if(m_records[i].requestId==requestId) return(i);
      return(-1);
     }

   int FindTerminalRequestIndex(const uint terminalRequestId) const
     {
      if(terminalRequestId==0) return(-1);
      for(int i=0;i<m_count;i++)
         if(m_records[i].terminalRequestId==terminalRequestId) return(i);
      return(-1);
     }

   bool IsTerminal(const ENUM_AX_EXEC_REQUEST_STATE state) const
     {
      return(state==AX_EXEC_STATE_FILLED ||
             state==AX_EXEC_STATE_REJECTED ||
             state==AX_EXEC_STATE_CANCELLED);
     }

   bool AllowedTransition(const ENUM_AX_EXEC_REQUEST_STATE from,
                          const ENUM_AX_EXEC_REQUEST_STATE to) const
     {
      if(from==to) return(true);
      if(IsTerminal(from)) return(false);
      if(to==AX_EXEC_STATE_SUBMITTED) return(false);
      if(from==AX_EXEC_STATE_SUBMITTED)
         return(to==AX_EXEC_STATE_ACKNOWLEDGED ||
                to==AX_EXEC_STATE_PARTIALLY_FILLED ||
                to==AX_EXEC_STATE_FILLED ||
                to==AX_EXEC_STATE_REJECTED ||
                to==AX_EXEC_STATE_CANCELLED ||
                to==AX_EXEC_STATE_UNCERTAIN);
      if(from==AX_EXEC_STATE_ACKNOWLEDGED)
         return(to==AX_EXEC_STATE_PARTIALLY_FILLED ||
                to==AX_EXEC_STATE_FILLED ||
                to==AX_EXEC_STATE_REJECTED ||
                to==AX_EXEC_STATE_CANCELLED ||
                to==AX_EXEC_STATE_UNCERTAIN);
      if(from==AX_EXEC_STATE_PARTIALLY_FILLED)
         return(to==AX_EXEC_STATE_FILLED ||
                to==AX_EXEC_STATE_CANCELLED ||
                to==AX_EXEC_STATE_UNCERTAIN);
      // An uncertain outcome can only be resolved by later broker evidence.
      if(from==AX_EXEC_STATE_UNCERTAIN)
         return(to==AX_EXEC_STATE_ACKNOWLEDGED ||
                to==AX_EXEC_STATE_PARTIALLY_FILLED ||
                to==AX_EXEC_STATE_FILLED ||
                to==AX_EXEC_STATE_REJECTED ||
                to==AX_EXEC_STATE_CANCELLED);
      return(false);
     }

   string Serialize(const SAxExecutionRequestRecord &record) const
     {
      return(StringFormat("%I64u|%u|%I64u|%d|%d|%I64u|%I64u|%I64u|%.8f|%.8f|%u|%I64d",
             record.requestId,record.terminalRequestId,record.decisionId,
             (int)record.action,(int)record.state,record.orderTicket,
             record.dealTicket,record.positionIdentifier,record.requestedVolume,
             record.confirmedVolume,record.retcode,(long)record.updatedAt));
     }

   bool Parse(const string line,SAxExecutionRequestRecord &record) const
     {
      string fields[];
      if(StringSplit(line,'|',fields)!=AX_EXECUTION_REQUEST_FIELD_COUNT)
         return(false);
      long requestId=StringToInteger(fields[0]);
      long terminalRequestId=StringToInteger(fields[1]);
      long decisionId=StringToInteger(fields[2]);
      long action=StringToInteger(fields[3]);
      long state=StringToInteger(fields[4]);
      long orderTicket=StringToInteger(fields[5]);
      long dealTicket=StringToInteger(fields[6]);
      long positionId=StringToInteger(fields[7]);
      long retcode=StringToInteger(fields[10]);
      long updatedAt=StringToInteger(fields[11]);
      if(requestId<=0 || terminalRequestId<0 || terminalRequestId>4294967295 ||
         decisionId<=0 || orderTicket<0 || dealTicket<0 ||
         positionId<0 || retcode<0 || updatedAt<=0 ||
         !ValidAction((int)action) || !ValidState((int)state))
         return(false);
      ZeroMemory(record);
      record.requestId=(ulong)requestId;
      record.terminalRequestId=(uint)terminalRequestId;
      record.decisionId=(ulong)decisionId;
      record.action=(ENUM_AX_EXEC_REQUEST_ACTION)action;
      record.state=(ENUM_AX_EXEC_REQUEST_STATE)state;
      record.orderTicket=(ulong)orderTicket;
      record.dealTicket=(ulong)dealTicket;
      record.positionIdentifier=(ulong)positionId;
      record.requestedVolume=StringToDouble(fields[8]);
      record.confirmedVolume=StringToDouble(fields[9]);
      record.retcode=(uint)retcode;
      record.updatedAt=(datetime)updatedAt;
      return(ValidRecord(record));
     }

   bool RewriteFile(void)
     {
      string tempName=m_fileName+".tmp";
      int handle=FileOpen(tempName,FILE_WRITE|FILE_TXT|FILE_ANSI);
      if(handle==INVALID_HANDLE)
        {
         m_persistOk=false;
         PrintFormat("FLIPDEMON REQUEST JOURNAL: temporary file open failed (%s, error=%d).",
                     tempName,GetLastError());
         return(false);
        }
      bool ok=true;
      ulong expectedBytes=0;
      for(int i=0;i<m_count;i++)
        {
         string payload=Serialize(m_records[i])+"\r\n";
         uint expected=(uint)StringLen(payload);
         uint written=FileWriteString(handle,payload);
         if(written!=expected)
           {
            ok=false;
            PrintFormat("FLIPDEMON REQUEST JOURNAL: short write at row %d (expected=%u actual=%u).",
                        i,expected,written);
            break;
           }
         expectedBytes+=(ulong)written;
        }
      FileFlush(handle);
      ulong actualBytes=FileSize(handle);
      FileClose(handle);
      if(!ok || actualBytes!=expectedBytes)
        {
         m_persistOk=false;
         Print("FLIPDEMON REQUEST JOURNAL: snapshot write verification failed; previous file retained.");
         return(false);
        }
      ResetLastError();
      if(!FileMove(tempName,0,m_fileName,FILE_REWRITE))
        {
         m_persistOk=false;
         PrintFormat("FLIPDEMON REQUEST JOURNAL: snapshot replacement failed (error=%d).",
                     GetLastError());
         return(false);
        }
      m_persistOk=true;
      return(true);
     }

public:
                     CExecutionRequestJournal(void)
     {
      m_count=0;
      m_nextRequestId=1;
      m_persistOk=false;
      m_magic=0;
     }

   bool              Init(const string eaName,const string symbol,const ulong magic)
     {
      if(StringLen(eaName)==0 || StringLen(symbol)==0 || magic==0)
         return(false);
      m_symbol=symbol;
      m_magic=magic;
      m_fileName=StringFormat("%s_%s_%I64u_ExecutionRequests_v1.csv",
                              eaName,symbol,magic);
      m_count=0;
      m_nextRequestId=1;
      int handle=FileOpen(m_fileName,FILE_READ|FILE_TXT|FILE_ANSI);
      if(handle==INVALID_HANDLE)
        {
         if(FileIsExist(m_fileName))
           {
            m_persistOk=false;
            PrintFormat("FLIPDEMON REQUEST JOURNAL: existing file unreadable (%s, error=%d); execution requests remain blocked.",
                        m_fileName,GetLastError());
            return(false);
           }
         return(RewriteFile());
        }

      bool valid=true;
      while(!FileIsEnding(handle))
        {
         string line=FileReadString(handle);
         if(StringLen(line)==0) continue;
         SAxExecutionRequestRecord record;
         if(m_count>=AX_EXECUTION_REQUEST_CAPACITY || !Parse(line,record))
           {
            valid=false;
            break;
           }
         if(FindIndex(record.requestId)>=0 ||
            FindTerminalRequestIndex(record.terminalRequestId)>=0)
           {
            valid=false;
            break;
           }
         m_records[m_count++]=record;
         if(record.requestId>=m_nextRequestId)
            m_nextRequestId=record.requestId+1;
         if(m_nextRequestId==0) valid=false;
         if(!valid) break;
        }
      FileClose(handle);
      if(!valid)
        {
         m_count=0;
         m_persistOk=false;
         PrintFormat("FLIPDEMON REQUEST JOURNAL: malformed, duplicate or over-capacity state in %s; fail-closed.",
                     m_fileName);
         return(false);
        }
      return(RewriteFile());
     }

   bool              BeginRequest(const ulong decisionId,
                                  const ENUM_AX_EXEC_REQUEST_ACTION action,
                                  const double requestedVolume,
                                  ulong &requestIdOut)
     {
      requestIdOut=0;
      if(!m_persistOk || decisionId==0 || !ValidAction((int)action) ||
         !MathIsValidNumber(requestedVolume) || requestedVolume<0.0 ||
         m_count>=AX_EXECUTION_REQUEST_CAPACITY || m_nextRequestId==0)
         return(false);
      SAxExecutionRequestRecord record;
      ZeroMemory(record);
      record.requestId=m_nextRequestId;
      record.decisionId=decisionId;
      record.action=action;
      record.state=AX_EXEC_STATE_SUBMITTED;
      record.requestedVolume=requestedVolume;
      record.updatedAt=TimeTradeServer();
      if(record.updatedAt<=0) record.updatedAt=TimeCurrent();
      if(!ValidRecord(record)) return(false);
      m_records[m_count]=record;
      m_count++;
      m_nextRequestId++;
      if(!RewriteFile())
         return(false);
      requestIdOut=record.requestId;
      return(true);
     }

   bool              UpdateRequest(const ulong requestId,
                                   const uint terminalRequestId,
                                   const ENUM_AX_EXEC_REQUEST_STATE nextState,
                                   const ulong orderTicket,
                                   const ulong dealTicket,
                                   const ulong positionIdentifier,
                                   const double confirmedVolume,
                                   const uint retcode)
     {
      int index=FindIndex(requestId);
      if(!m_persistOk || index<0 || !ValidState((int)nextState) ||
         !MathIsValidNumber(confirmedVolume) || confirmedVolume<0.0)
         return(false);
      SAxExecutionRequestRecord previous=m_records[index];
      if(!AllowedTransition(previous.state,nextState))
         return(false);
      if(terminalRequestId>0 && previous.terminalRequestId>0 &&
         terminalRequestId!=previous.terminalRequestId)
         return(false);
      int terminalOwner=FindTerminalRequestIndex(terminalRequestId);
      if(terminalOwner>=0 && terminalOwner!=index)
         return(false);
      if(orderTicket>0 && previous.orderTicket>0 && orderTicket!=previous.orderTicket)
         return(false);
      if(dealTicket>0 && previous.dealTicket>0 && dealTicket!=previous.dealTicket)
         return(false);
      if(positionIdentifier>0 && previous.positionIdentifier>0 &&
         positionIdentifier!=previous.positionIdentifier)
         return(false);
      if(confirmedVolume+0.0000001<previous.confirmedVolume ||
         confirmedVolume>previous.requestedVolume+0.0000001)
         return(false);
      m_records[index].state=nextState;
      if(terminalRequestId>0) m_records[index].terminalRequestId=terminalRequestId;
      if(orderTicket>0) m_records[index].orderTicket=orderTicket;
      if(dealTicket>0) m_records[index].dealTicket=dealTicket;
      if(positionIdentifier>0) m_records[index].positionIdentifier=positionIdentifier;
      m_records[index].confirmedVolume=confirmedVolume;
      m_records[index].retcode=retcode;
      m_records[index].updatedAt=TimeTradeServer();
      if(m_records[index].updatedAt<=0) m_records[index].updatedAt=TimeCurrent();
      if(!ValidRecord(m_records[index]) || !RewriteFile())
        {
         m_persistOk=false;
         return(false);
        }
      return(true);
     }

   bool              Find(const ulong requestId,SAxExecutionRequestRecord &recordOut) const
     {
      int index=FindIndex(requestId);
      if(index<0) return(false);
      recordOut=m_records[index];
      return(true);
     }

   bool              GetAt(const int index,SAxExecutionRequestRecord &recordOut) const
     {
      if(index<0 || index>=m_count) return(false);
      recordOut=m_records[index];
      return(true);
     }

   int               Count(void) const { return(m_count); }
   bool              IsPersisting(void) const { return(m_persistOk); }
   bool              CanSubmit(void) const { return(m_persistOk && m_count<AX_EXECUTION_REQUEST_CAPACITY); }
  };
//+------------------------------------------------------------------+
#endif // AX_EXECUTIONREQUESTJOURNAL_MQH
