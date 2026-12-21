//+------------------------------------------------------------------+
//| UltraFastCognitiveEngine.mqh                                     |
//| Incremental, deterministic market-state features for AUTOPSY X. |
//| Observational only. Never grants execution or sizing authority.  |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_ULTRAFASTCOGNITIVEENGINE_MQH
#define AX_ULTRAFASTCOGNITIVEENGINE_MQH

enum ENUM_AX_FAST_EVENT
  {
   AX_FAST_EVENT_NONE=0,
   AX_FAST_EVENT_PRICE_ACCELERATION=1,
   AX_FAST_EVENT_SPREAD_SHOCK=2,
   AX_FAST_EVENT_TICK_BURST=4,
   AX_FAST_EVENT_DIRECTION_REVERSAL=8
  };

struct SAxFastCognitiveState
  {
   bool     available;
   double   midPrice;
   double   spreadPoints;
   double   velocityPointsPerSecond;
   double   accelerationPointsPerSecond2;
   double   directionalImbalance;
   double   tickRatePerSecond;
   double   spreadBaselinePoints;
   int      eventFlags;
   ulong    acceptedTicks;
   ulong    lastTickTimeMsc;
  };

class CUltraFastCognitiveEngine
  {
private:
   bool     m_ready;
   double   m_lastMid;
   double   m_lastSpreadPoints;
   double   m_lastVelocity;
   double   m_velocityEma;
   double   m_accelerationEma;
   double   m_directionEma;
   double   m_spreadEma;
   double   m_tickRateEma;
   ulong    m_lastTimeMsc;
   ulong    m_lastObservedUs;
   ulong    m_tickCount;
   int      m_spreadSamples;
   int      m_lastDirection;
   int      m_eventFlags;

public:
                     CUltraFastCognitiveEngine(void)
     {
      Reset();
     }

   void Reset(void)
     {
      m_ready=false;
      m_lastMid=0.0;
      m_lastSpreadPoints=0.0;
      m_lastVelocity=0.0;
      m_velocityEma=0.0;
      m_accelerationEma=0.0;
      m_directionEma=0.0;
      m_spreadEma=0.0;
      m_tickRateEma=0.0;
      m_lastTimeMsc=0;
      m_lastObservedUs=0;
      m_tickCount=0;
      m_spreadSamples=0;
      m_lastDirection=0;
      m_eventFlags=AX_FAST_EVENT_NONE;
     }

   // O(1) update. No history copies, indicator handles, allocations or I/O.
   // The caller supplies an already accepted terminal tick and symbol point.
   bool Observe(const MqlTick &tick,const double point)
     {
      m_eventFlags=AX_FAST_EVENT_NONE;
      if(point<=0.0 || !MathIsValidNumber(point) ||
         tick.bid<=0.0 || tick.ask<tick.bid ||
         !MathIsValidNumber(tick.bid) || !MathIsValidNumber(tick.ask))
         return(false);

      double mid=(tick.bid+tick.ask)*0.5;
      double spread=(tick.ask-tick.bid)/point;
      if(!MathIsValidNumber(mid) || !MathIsValidNumber(spread) || spread<0.0)
         return(false);

      ulong timeMsc=tick.time_msc;
      if(timeMsc==0)
         return(false);

      if(!m_ready)
        {
         m_ready=true;
         m_lastMid=mid;
         m_lastSpreadPoints=spread;
         m_lastTimeMsc=timeMsc;
         m_lastObservedUs=GetMicrosecondCount();
         m_spreadEma=spread;
         m_spreadSamples=1;
         m_tickCount=1;
         return(true);
        }

      ulong observedUs=GetMicrosecondCount();
      double elapsedSeconds=0.0;
      if(timeMsc>m_lastTimeMsc)
        {
         ulong elapsedMsc=timeMsc-m_lastTimeMsc;
         elapsedSeconds=(double)elapsedMsc/1000.0;
        }
      else if(timeMsc==m_lastTimeMsc && observedUs>m_lastObservedUs)
        {
         // Multiple distinct quote updates can share the broker millisecond.
         ulong elapsedUs=observedUs-m_lastObservedUs;
         elapsedSeconds=(double)elapsedUs/1000000.0;
        }
      if(elapsedSeconds<=0.0 || !MathIsValidNumber(elapsedSeconds))
         return(false);
      double velocity=((mid-m_lastMid)/point)/elapsedSeconds;
      double alpha=0.25;
      double acceleration=(velocity-m_lastVelocity)/elapsedSeconds;
      if(!MathIsValidNumber(velocity) || !MathIsValidNumber(acceleration))
         return(false);

      m_velocityEma+=(velocity-m_velocityEma)*alpha;
      m_accelerationEma+=(acceleration-m_accelerationEma)*alpha;
      double direction=(mid>m_lastMid)?1.0:((mid<m_lastMid)?-1.0:0.0);
      m_directionEma+=(direction-m_directionEma)*0.20;
      double instantaneousRate=1.0/elapsedSeconds;
      m_tickRateEma+=(instantaneousRate-m_tickRateEma)*0.20;

      double priorSpreadBaseline=m_spreadEma;
      m_spreadEma+=(spread-m_spreadEma)*0.05;
      if(m_spreadSamples<1000000) m_spreadSamples++;

      if(m_spreadSamples>=20 && priorSpreadBaseline>0.0 &&
         spread>priorSpreadBaseline*2.5)
         m_eventFlags|=AX_FAST_EVENT_SPREAD_SHOCK;
      if(MathAbs(m_accelerationEma)>=MathMax(1.0,MathAbs(m_velocityEma)*0.75))
         m_eventFlags|=AX_FAST_EVENT_PRICE_ACCELERATION;
      if(m_tickRateEma>0.0 && instantaneousRate>m_tickRateEma*2.0)
         m_eventFlags|=AX_FAST_EVENT_TICK_BURST;
      int currentDirection=(direction>0.0)?1:((direction<0.0)?-1:0);
      if(currentDirection!=0 && m_lastDirection!=0 &&
         currentDirection!=m_lastDirection)
         m_eventFlags|=AX_FAST_EVENT_DIRECTION_REVERSAL;
      if(currentDirection!=0) m_lastDirection=currentDirection;

      m_lastMid=mid;
      m_lastSpreadPoints=spread;
      m_lastVelocity=velocity;
      m_lastTimeMsc=timeMsc;
      m_lastObservedUs=observedUs;
      m_tickCount++;
      return(true);
     }

   bool GetState(SAxFastCognitiveState &state) const
     {
      ZeroMemory(state);
      if(!m_ready) return(false);
      state.available=true;
      state.midPrice=m_lastMid;
      state.spreadPoints=m_lastSpreadPoints;
      state.velocityPointsPerSecond=m_velocityEma;
      state.accelerationPointsPerSecond2=m_accelerationEma;
      state.directionalImbalance=m_directionEma;
      state.tickRatePerSecond=m_tickRateEma;
      state.spreadBaselinePoints=m_spreadEma;
      state.eventFlags=m_eventFlags;
      state.acceptedTicks=m_tickCount;
      state.lastTickTimeMsc=m_lastTimeMsc;
      return(true);
     }

   int EventFlags(void) const { return(m_eventFlags); }
   ulong AcceptedTicks(void) const { return(m_tickCount); }
   double VelocityPointsPerSecond(void) const { return(m_velocityEma); }
   double AccelerationPointsPerSecond2(void) const { return(m_accelerationEma); }
   double DirectionalImbalance(void) const { return(m_directionEma); }
   double TickRatePerSecond(void) const { return(m_tickRateEma); }
   double SpreadBaselinePoints(void) const { return(m_spreadEma); }
   bool IsReady(void) const { return(m_ready); }
  };

#endif // AX_ULTRAFASTCOGNITIVEENGINE_MQH
