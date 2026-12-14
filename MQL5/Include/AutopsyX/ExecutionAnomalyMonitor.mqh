//+------------------------------------------------------------------+
//|                                      ExecutionAnomalyMonitor.mqh |
//| Bounded broker-response anomaly surveillance. Observational only.|
//+------------------------------------------------------------------+
#property strict
#ifndef AX_EXECUTION_ANOMALY_MONITOR_MQH
#define AX_EXECUTION_ANOMALY_MONITOR_MQH

#define AX_EXEC_ANOMALY_CAPACITY 64
#define AX_EXEC_ANOMALY_WINDOW_SECONDS 60
#define AX_EXEC_ANOMALY_QUARANTINE_THRESHOLD 3

class CExecutionAnomalyMonitor
  {
private:
   datetime m_criticalTimes[AX_EXEC_ANOMALY_CAPACITY];
   int      m_criticalHead;
   int      m_criticalCount;
   ulong    m_totalRequests;
   ulong    m_successfulRequests;
   ulong    m_rejectedRequests;
   ulong    m_criticalRequests;
   uint     m_lastRetcode;
   ulong    m_lastOrder;
   datetime m_lastEventTime;
   bool     m_quarantineActive;
   bool     m_enabled;
   int      m_windowSeconds;
   int      m_quarantineThreshold;

   bool IsSuccess(const uint retcode) const
     {
      return(retcode==TRADE_RETCODE_DONE ||
             retcode==TRADE_RETCODE_DONE_PARTIAL ||
             retcode==TRADE_RETCODE_PLACED);
     }

   bool IsCriticalTransportFailure(const uint retcode) const
     {
      return(retcode==0 ||
             retcode==TRADE_RETCODE_TIMEOUT ||
             retcode==TRADE_RETCODE_CONNECTION ||
             retcode==TRADE_RETCODE_TOO_MANY_REQUESTS ||
             retcode==TRADE_RETCODE_LOCKED);
     }

   int CriticalEventsInWindow(const datetime now) const
     {
      if(now<=0) return(0);
      int count=0;
      for(int i=0;i<m_criticalCount;i++)
        {
         int slot=(m_criticalHead-i-1+AX_EXEC_ANOMALY_CAPACITY)%AX_EXEC_ANOMALY_CAPACITY;
         datetime eventTime=m_criticalTimes[slot];
         if(eventTime>0 && now>=eventTime && now-eventTime<=m_windowSeconds)
            count++;
        }
      return(count);
     }

public:
                     CExecutionAnomalyMonitor(void)
     {
      m_criticalHead=0;
      m_criticalCount=0;
      m_totalRequests=0;
      m_successfulRequests=0;
      m_rejectedRequests=0;
      m_criticalRequests=0;
      m_lastRetcode=0;
      m_lastOrder=0;
      m_lastEventTime=0;
      m_quarantineActive=false;
      m_enabled=true;
      m_windowSeconds=AX_EXEC_ANOMALY_WINDOW_SECONDS;
      m_quarantineThreshold=AX_EXEC_ANOMALY_QUARANTINE_THRESHOLD;
      for(int i=0;i<AX_EXEC_ANOMALY_CAPACITY;i++) m_criticalTimes[i]=0;
     }

   bool Configure(const bool enabled,const int threshold,const int windowSeconds)
     {
      if(threshold<1 || threshold>AX_EXEC_ANOMALY_CAPACITY ||
         windowSeconds<1 || windowSeconds>3600)
         return(false);
      m_enabled=enabled;
      m_quarantineThreshold=threshold;
      m_windowSeconds=windowSeconds;
      m_quarantineActive=false;
      m_criticalHead=0;
      m_criticalCount=0;
      for(int i=0;i<AX_EXEC_ANOMALY_CAPACITY;i++) m_criticalTimes[i]=0;
      return(true);
     }

   // Entry-only circuit breaker. Existing positions and protective exits are
   // deliberately not blocked while broker transport is degraded.
   bool CanSubmitNewEntry(const datetime now,string &reason) const
     {
      reason="";
      if(!m_enabled) return(true);
      if(now<=0)
        {
         reason="EXECUTION_GUARD_CLOCK_UNAVAILABLE";
         return(false);
        }
      if(IsQuarantineActive(now))
        {
         reason=StringFormat("EXECUTION_TRANSPORT_QUARANTINE_%d_FAILURES_WITHIN_%d_SECONDS",
                             m_quarantineThreshold,m_windowSeconds);
         return(false);
        }
      return(true);
     }

   bool Enabled(void) const { return(m_enabled); }
   int WindowSeconds(void) const { return(m_windowSeconds); }
   int QuarantineThreshold(void) const { return(m_quarantineThreshold); }

   // Observe only completed request callbacks. This class never submits, modifies,
   // retries or closes orders. The rolling quarantine is diagnostic evidence for
   // later entry permission checks; it never submits or retries a request.
   bool ObserveRequest(const uint retcode,const ulong orderTicket,const datetime eventTime)
     {
      datetime observedAt=eventTime;
      if(observedAt<=0) observedAt=TimeCurrent();
      m_totalRequests++;
      m_lastRetcode=retcode;
      m_lastOrder=orderTicket;
      m_lastEventTime=observedAt;

      if(IsSuccess(retcode))
         m_successfulRequests++;
      else
         m_rejectedRequests++;

      if(IsCriticalTransportFailure(retcode))
        {
         m_criticalRequests++;
         m_criticalTimes[m_criticalHead]=observedAt;
         m_criticalHead=(m_criticalHead+1)%AX_EXEC_ANOMALY_CAPACITY;
         if(m_criticalCount<AX_EXEC_ANOMALY_CAPACITY) m_criticalCount++;
        }

      bool shouldQuarantine=(m_enabled && CriticalEventsInWindow(observedAt)>=m_quarantineThreshold);
      bool newlyQuarantined=(shouldQuarantine && !m_quarantineActive);
      m_quarantineActive=shouldQuarantine;
      return(newlyQuarantined);
     }

   bool IsQuarantineActive(const datetime now) const
     {
      return(m_enabled && CriticalEventsInWindow(now)>=m_quarantineThreshold);
     }

   ulong TotalRequests(void) const { return(m_totalRequests); }
   ulong SuccessfulRequests(void) const { return(m_successfulRequests); }
   ulong RejectedRequests(void) const { return(m_rejectedRequests); }
   ulong CriticalRequests(void) const { return(m_criticalRequests); }
   uint LastRetcode(void) const { return(m_lastRetcode); }
   ulong LastOrderTicket(void) const { return(m_lastOrder); }
   datetime LastEventTime(void) const { return(m_lastEventTime); }

   void Report(void) const
     {
      PrintFormat("AX HFT EXECUTION GUARD | enabled=%s threshold=%d window_seconds=%d requests=%I64u successful=%I64u rejected=%I64u critical_transport=%I64u last_retcode=%u last_order=%I64u last_event=%s rolling_quarantine=%s",

                  m_enabled?"YES":"NO",m_quarantineThreshold,m_windowSeconds,
                  m_totalRequests,m_successfulRequests,m_rejectedRequests,
                  m_criticalRequests,m_lastRetcode,m_lastOrder,
                  m_lastEventTime>0?TimeToString(m_lastEventTime,TIME_DATE|TIME_SECONDS):"NONE",
                  IsQuarantineActive(TimeCurrent())?"ACTIVE":"CLEAR");
     }
  };

#endif // AX_EXECUTION_ANOMALY_MONITOR_MQH
