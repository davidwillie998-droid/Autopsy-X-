//+------------------------------------------------------------------+
//|                              VWAPResidualSampler.mqh              |
//| Samples closed-bar close-minus-existing-VWAP residuals.           |
//| Observational only; no independent VWAP calculation or execution. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_VWAP_RESIDUAL_SAMPLER_MQH
#define AX_VWAP_RESIDUAL_SAMPLER_MQH

class CVWAPResidualSampler
  {
private:
   double   m_values[];
   datetime m_times[];
   int      m_capacity;
   int      m_count;
   datetime m_lastBarTime;
   int      m_expectedIntervalSeconds;
   int      m_actualIntervalSeconds;
   bool     m_ready;

   void ClearHistory(void)
     {
      ArrayResize(m_values,0);
      ArrayResize(m_times,0);
      m_count=0;
      m_lastBarTime=0;
      m_actualIntervalSeconds=0;
      m_ready=false;
     }

public:
   CVWAPResidualSampler(void)
     {
      m_capacity=128;
      m_count=0;
      m_lastBarTime=0;
      m_expectedIntervalSeconds=0;
      m_actualIntervalSeconds=0;
      m_ready=false;
     }

   bool Configure(const int capacity,const int expectedIntervalSeconds)
     {
      if(capacity<30 || capacity>2048 || expectedIntervalSeconds<=0)
         return(false);
      m_capacity=capacity;
      m_expectedIntervalSeconds=expectedIntervalSeconds;
      ClearHistory();
      return(true);
     }

   // Only completed-bar values are accepted. A gap or irregular interval
   // clears the fit window rather than pretending observations are equally spaced.
   bool Push(const datetime closedBarTime,const double closedBarClose,
             const double existingVwap)
     {
      if(closedBarTime<=0 || !MathIsValidNumber(closedBarClose) ||
         !MathIsValidNumber(existingVwap) || closedBarClose<=0.0 ||
         existingVwap<=0.0 || m_expectedIntervalSeconds<=0)
         return(false);

      if(m_lastBarTime>0)
        {
         if(closedBarTime<=m_lastBarTime)
            return(false);
         const int delta=(int)(closedBarTime-m_lastBarTime);
         if(delta!=m_expectedIntervalSeconds)
           {
            ClearHistory();
           }
         else
            m_actualIntervalSeconds=delta;
        }

      const double residual=closedBarClose-existingVwap;
      if(!MathIsValidNumber(residual))
         return(false);

      if(m_count>=m_capacity)
        {
         for(int i=1;i<m_count;i++)
           {
            m_values[i-1]=m_values[i];
            m_times[i-1]=m_times[i];
           }
         m_count--;
        }

      if(ArrayResize(m_values,m_count+1)!=m_count+1 ||
         ArrayResize(m_times,m_count+1)!=m_count+1)
         return(false);
      m_values[m_count]=residual;
      m_times[m_count]=closedBarTime;
      m_count++;
      m_lastBarTime=closedBarTime;
      m_actualIntervalSeconds=m_expectedIntervalSeconds;
      m_ready=true;
      return(true);
     }

   int Count(void) const { return(m_count); }
   bool Ready(void) const { return(m_ready && m_count>=30); }
   int IntervalSeconds(void) const { return(m_actualIntervalSeconds); }
   datetime LatestBarTime(void) const { return(m_lastBarTime); }

   int CopyObservations(double &out[]) const
     {
      if(m_count<=0)
        {
         ArrayResize(out,0);
         return(0);
        }
      if(ArrayResize(out,m_count)!=m_count)
         return(0);
      for(int i=0;i<m_count;i++)
         out[i]=m_values[i];
      return(m_count);
     }
  };

#endif // AX_VWAP_RESIDUAL_SAMPLER_MQH
