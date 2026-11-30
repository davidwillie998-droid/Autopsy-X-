//+------------------------------------------------------------------+
//|                                             ReflexiveMetrics.mqh |
//|  Observational reflexive-state snapshot using existing AX engines|
//|  No order submission, permission override, or risk authority.     |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_REFLEXIVEMETRICS_MQH
#define AX_REFLEXIVEMETRICS_MQH

#include "MarketData.mqh"
#include "OrderFlow.mqh"
#include "Regime.mqh"

enum ENUM_AX_REFLEXIVE_STATE
  {
   AX_REFLEX_UNAVAILABLE=0,
   AX_REFLEX_EQUILIBRIUM,
   AX_REFLEX_RESTRICTED,
   AX_REFLEX_EXPANSION
  };

struct SAxReflexiveSnapshot
  {
   bool                       valid;
   bool                       regimeAllowed;
   bool                       directionalAlignment;
   int                        direction; // +1 bullish, -1 bearish, 0 neutral
   ENUM_AX_REFLEXIVE_STATE    state;
   double                     efficiency;
   double                     atrAcceleration;
   double                     tickVelocityAtrPerSecond;
   double                     spreadToAtr;
   double                     spreadAdjustedRangeExpansion;
   bool                       rangeExpansionAvailable;
   double                     flowPersistencePct;
   double                     flowImbalance;
   double                     directionalCoveragePct;
   double                     score; // diagnostic 0..100, never a trade probability
   long                       sampleAgeMsc;
   string                     reason;
  };

class CReflexiveMetrics
  {
private:
   int      m_velocityWindowMs;
   double   m_minEfficiency;
   double   m_equilibriumEfficiency;
   double   m_minAtrAcceleration;
   double   m_minVelocityAtrPerSecond;
   double   m_minFlowPersistencePct;
   double   m_minAbsImbalance;
   double   m_minDirectionalCoveragePct;
   double   m_maxSpreadToAtr;
   double   m_minRangeExpansion;
   int      m_rangeLookback;

   double Clamp01(const double value) const
     {
      return(MathMax(0.0,MathMin(1.0,value)));
     }

   void ResetSnapshot(SAxReflexiveSnapshot &out) const
     {
      out.valid=false;
      out.regimeAllowed=false;
      out.directionalAlignment=false;
      out.direction=0;
      out.state=AX_REFLEX_UNAVAILABLE;
      out.efficiency=0.0;
      out.atrAcceleration=0.0;
      out.tickVelocityAtrPerSecond=0.0;
      out.spreadToAtr=0.0;
      out.spreadAdjustedRangeExpansion=0.0;
      out.rangeExpansionAvailable=false;
      out.flowPersistencePct=0.0;
      out.flowImbalance=0.0;
      out.directionalCoveragePct=0.0;
      out.score=0.0;
      out.sampleAgeMsc=0;
      out.reason="UNINITIALIZED";
     }

   bool ReadTickVelocity(const CMarketData &md,const double atr,
                         double &velocityOut,long &ageMscOut) const
     {
      velocityOut=0.0;
      ageMscOut=0;
      if(atr<=0.0 || m_velocityWindowMs<=0 || md.Count()<6)
         return(false);

      SAxTick newest;
      if(!md.GetSample(0,newest) || newest.timeMsc<=0 ||
         !MathIsValidNumber(newest.mid) || newest.mid<=0.0)
         return(false);

      SAxTick reference;
      bool found=false;
      for(int back=1;back<md.Count();back++)
        {
         SAxTick candidate;
         if(!md.GetSample(back,candidate)) return(false);
         if(candidate.timeMsc<=0 || candidate.timeMsc>=newest.timeMsc)
            continue;
         if(newest.timeMsc-candidate.timeMsc>=m_velocityWindowMs)
           {
            reference=candidate;
            found=true;
            break;
           }
        }

      if(!found || reference.mid<=0.0)
         return(false);

      long elapsedMsc=newest.timeMsc-reference.timeMsc;
      if(elapsedMsc<=0) return(false);

      double elapsedSeconds=(double)elapsedMsc/1000.0;
      velocityOut=((newest.mid-reference.mid)/atr)/elapsedSeconds;
      ageMscOut=elapsedMsc;
      return(MathIsValidNumber(velocityOut));
     }

public:
                     CReflexiveMetrics(void)
     {
      m_velocityWindowMs=5000;
      m_minEfficiency=0.35;
      m_equilibriumEfficiency=0.20;
      m_minAtrAcceleration=1.20;
      m_minVelocityAtrPerSecond=0.01;
      m_minFlowPersistencePct=70.0;
      m_minAbsImbalance=0.20;
      m_minDirectionalCoveragePct=50.0;
      m_maxSpreadToAtr=0.15;
      m_minRangeExpansion=1.35;
      m_rangeLookback=10;
     }

   bool Configure(const int velocityWindowMs,
                  const double minEfficiency,
                  const double equilibriumEfficiency,
                  const double minAtrAcceleration,
                  const double minVelocityAtrPerSecond,
                  const double minFlowPersistencePct,
                  const double minAbsImbalance,
                  const double minDirectionalCoveragePct,
                  const double maxSpreadToAtr,
                  const double minRangeExpansion,
                  const int rangeLookback)
     {
      if(velocityWindowMs<1000 || velocityWindowMs>60000 ||
         !MathIsValidNumber(minEfficiency) ||
         !MathIsValidNumber(equilibriumEfficiency) ||
         !MathIsValidNumber(minAtrAcceleration) ||
         !MathIsValidNumber(minVelocityAtrPerSecond) ||
         !MathIsValidNumber(minFlowPersistencePct) ||
         !MathIsValidNumber(minAbsImbalance) ||
         !MathIsValidNumber(minDirectionalCoveragePct) ||
         !MathIsValidNumber(maxSpreadToAtr) ||
         !MathIsValidNumber(minRangeExpansion) ||
         minEfficiency<=0.0 || minEfficiency>1.0 ||
         equilibriumEfficiency<0.0 ||
         equilibriumEfficiency>=minEfficiency ||
         minAtrAcceleration<=0.0 ||
         minVelocityAtrPerSecond<0.0 ||
         minFlowPersistencePct<0.0 || minFlowPersistencePct>100.0 ||
         minAbsImbalance<0.0 || minAbsImbalance>1.0 ||
         minDirectionalCoveragePct<0.0 || minDirectionalCoveragePct>100.0 ||
         maxSpreadToAtr<=0.0 || maxSpreadToAtr>1.0 ||
         minRangeExpansion<=0.0 || minRangeExpansion>5.0 ||
         rangeLookback<5 || rangeLookback>30)
         return(false);

      m_velocityWindowMs=velocityWindowMs;
      m_minEfficiency=minEfficiency;
      m_equilibriumEfficiency=equilibriumEfficiency;
      m_minAtrAcceleration=minAtrAcceleration;
      m_minVelocityAtrPerSecond=minVelocityAtrPerSecond;
      m_minFlowPersistencePct=minFlowPersistencePct;
      m_minAbsImbalance=minAbsImbalance;
      m_minDirectionalCoveragePct=minDirectionalCoveragePct;
      m_maxSpreadToAtr=maxSpreadToAtr;
      m_minRangeExpansion=minRangeExpansion;
      m_rangeLookback=rangeLookback;
      return(true);
     }

   // Deterministic evidence classifier. Exposed for native harness fixtures;
   // it has no execution or permission authority.
   bool ClassifyEvidence(SAxReflexiveSnapshot &out) const
     {
      out.valid=false;
      out.direction=0;
      out.directionalAlignment=false;
      out.score=0.0;

      if(!MathIsValidNumber(out.efficiency) ||
         !MathIsValidNumber(out.atrAcceleration) ||
         !MathIsValidNumber(out.tickVelocityAtrPerSecond) ||
         !MathIsValidNumber(out.spreadToAtr) ||
         !MathIsValidNumber(out.flowPersistencePct) ||
         !MathIsValidNumber(out.flowImbalance) ||
         !MathIsValidNumber(out.directionalCoveragePct) ||
         (out.rangeExpansionAvailable &&
          !MathIsValidNumber(out.spreadAdjustedRangeExpansion)) ||
         out.efficiency<0.0 || out.efficiency>1.0 ||
         out.atrAcceleration<=0.0 ||
         out.spreadToAtr<0.0 ||
         out.flowPersistencePct<0.0 || out.flowPersistencePct>100.0 ||
         MathAbs(out.flowImbalance)>1.000001 ||
         out.directionalCoveragePct<0.0 ||
         out.directionalCoveragePct>100.0 ||
         (out.rangeExpansionAvailable &&
          out.spreadAdjustedRangeExpansion<=0.0))
        {
         out.state=AX_REFLEX_UNAVAILABLE;
         out.reason="INVALID_ENGINE_SNAPSHOT";
         return(false);
        }

      int velocityDirection=(out.tickVelocityAtrPerSecond>0.0 ? 1 :
                             (out.tickVelocityAtrPerSecond<0.0 ? -1 : 0));
      int flowDirection=(out.flowImbalance>0.0 ? 1 :
                         (out.flowImbalance<0.0 ? -1 : 0));
      out.direction=(velocityDirection==flowDirection ? velocityDirection : 0);
      out.directionalAlignment=(out.direction!=0);

      double efficiencyScore=Clamp01(out.efficiency/0.60);
      double expansionScore=Clamp01((out.atrAcceleration-1.0)/0.80);
      double velocityScore=Clamp01(MathAbs(out.tickVelocityAtrPerSecond)/0.04);
      double persistenceScore=Clamp01(out.flowPersistencePct/100.0);
      double imbalanceScore=Clamp01(MathAbs(out.flowImbalance)/0.50);
      double rangeScore=(out.rangeExpansionAvailable ?
                         Clamp01((out.spreadAdjustedRangeExpansion-1.0)/1.0) : 0.0);
      out.score=100.0*(0.17*efficiencyScore+
                       0.17*expansionScore+
                       0.17*velocityScore+
                       0.22*persistenceScore+
                       0.12*imbalanceScore+
                       0.15*rangeScore);

      out.valid=true;
      if(out.efficiency<=m_equilibriumEfficiency &&
         out.atrAcceleration<1.05 &&
         MathAbs(out.flowImbalance)<m_minAbsImbalance)
        {
         out.state=AX_REFLEX_EQUILIBRIUM;
         out.reason="LOW_EFFICIENCY_EQUILIBRIUM";
         return(true);
        }

      bool confirmed=(out.regimeAllowed &&
                      out.efficiency>=m_minEfficiency &&
                      out.atrAcceleration>=m_minAtrAcceleration &&
                      out.rangeExpansionAvailable &&
                      out.spreadAdjustedRangeExpansion>=m_minRangeExpansion &&
                      MathAbs(out.tickVelocityAtrPerSecond)>=m_minVelocityAtrPerSecond &&
                      out.flowPersistencePct>=m_minFlowPersistencePct &&
                      MathAbs(out.flowImbalance)>=m_minAbsImbalance &&
                      out.directionalCoveragePct>=m_minDirectionalCoveragePct &&
                      out.spreadToAtr<=m_maxSpreadToAtr &&
                      out.directionalAlignment);
      if(confirmed)
        {
         out.state=AX_REFLEX_EXPANSION;
         out.reason="REFLEXIVE_EXPANSION_CONFIRMED";
        }
      else
        {
         out.state=AX_REFLEX_RESTRICTED;
         out.reason=(out.spreadToAtr>m_maxSpreadToAtr ?
                     "SPREAD_COST_RESTRICTED" : "CONFIRMATION_INCOMPLETE");
        }
      return(true);
     }

   // rates[] must be a series array: index 0 is forming, index 1 is the
   // latest completed bar. Baseline is the median of prior completed bars.
   bool MeasureClosedBarRangeExpansion(const MqlRates &rates[],
                                       const int count,
                                       const int lookback,
                                       const double point,
                                       double &ratioOut) const
     {
      ratioOut=0.0;
      // Need one prior close for the current bar and one for each baseline bar.
      if(!ArrayGetAsSeries(rates) || count>ArraySize(rates) ||
         lookback<5 || lookback>30 || count<lookback+3 ||
         point<=0.0 || !MathIsValidNumber(point))
         return(false);

      double baseline[];
      if(ArrayResize(baseline,lookback)!=lookback)
         return(false);

      // True range includes gaps from the preceding close. Spread is then
      // deducted in price units so quote cost does not masquerade as expansion.
      double currentHigh=rates[1].high;
      double currentLow=rates[1].low;
      double priorClose=rates[2].close;
      double currentSpread=(double)rates[1].spread*point;
      if(!MathIsValidNumber(currentHigh) || !MathIsValidNumber(currentLow) ||
         !MathIsValidNumber(priorClose) || !MathIsValidNumber(currentSpread) ||
         currentHigh<=0.0 || currentLow<=0.0 || priorClose<=0.0 ||
         currentHigh<currentLow || rates[1].spread<0)
         return(false);

      double currentTrueRange=MathMax(currentHigh-currentLow,
                              MathMax(MathAbs(currentHigh-priorClose),
                                      MathAbs(currentLow-priorClose)));
      double currentRange=currentTrueRange-currentSpread;
      if(!MathIsValidNumber(currentRange) || currentRange<=0.0)
         return(false);

      for(int i=0;i<lookback;i++)
        {
         int index=i+2;
         double high=rates[index].high;
         double low=rates[index].low;
         double previousClose=rates[index+1].close;
         double spread=(double)rates[index].spread*point;
         if(!MathIsValidNumber(high) || !MathIsValidNumber(low) ||
            !MathIsValidNumber(previousClose) || !MathIsValidNumber(spread) ||
            high<=0.0 || low<=0.0 || previousClose<=0.0 ||
            high<low || rates[index].spread<0)
            return(false);

         double trueRange=MathMax(high-low,
                          MathMax(MathAbs(high-previousClose),
                                  MathAbs(low-previousClose)));
         double adjusted=trueRange-spread;
         if(!MathIsValidNumber(adjusted) || adjusted<=0.0)
            return(false);
         baseline[i]=adjusted;
        }

      // Insertion sort, bounded by a maximum of 30 observations.
      for(int i=1;i<lookback;i++)
        {
         double key=baseline[i];
         int j=i-1;
         while(j>=0 && baseline[j]>key)
           {
            baseline[j+1]=baseline[j];
            j--;
           }
         baseline[j+1]=key;
        }

      double median=0.0;
      if((lookback%2)==1)
         median=baseline[lookback/2];
      else
         median=(baseline[lookback/2-1]+baseline[lookback/2])*0.5;

      if(median<=0.0)
         return(false);

      ratioOut=currentRange/median;
      return(MathIsValidNumber(ratioOut) && ratioOut>0.0);
     }

   // Call after MarketData and OrderFlow have consumed the same accepted tick.
   // Regime values and rates[] must come from completed bars.
   bool Evaluate(const CMarketData &md,const COrderFlowEngine &flow,
                 const CRegimeEngine &regime,const MqlRates &rates[],
                 const int ratesCount,SAxReflexiveSnapshot &out) const
     {
      ResetSnapshot(out);

      double point=md.Point();
      double atr=regime.CurrentAtr();
      double averageAtr=regime.AverageAtr();
      double spreadPts=md.CurrentSpreadPts();
      if(point<=0.0 || atr<=0.0 || averageAtr<=0.0 ||
         !MathIsValidNumber(spreadPts) || spreadPts<0.0)
        {
         out.reason="INVALID_OR_UNAVAILABLE_MARKET_INPUT";
         return(false);
        }

      double velocity=0.0;
      long sampleAge=0;
      if(!ReadTickVelocity(md,atr,velocity,sampleAge))
        {
         out.reason="INSUFFICIENT_OR_STALE_TICK_WINDOW";
         return(false);
        }

      double rangeExpansion=0.0;
      bool rangeReady=MeasureClosedBarRangeExpansion(
         rates,ratesCount,m_rangeLookback,point,rangeExpansion);
      out.efficiency=flow.PricePathEfficiency();
      out.atrAcceleration=atr/averageAtr;
      out.tickVelocityAtrPerSecond=velocity;
      out.spreadToAtr=(spreadPts*point)/atr;
      out.rangeExpansionAvailable=rangeReady;
      out.spreadAdjustedRangeExpansion=(rangeReady ? rangeExpansion : 0.0);
      out.flowPersistencePct=flow.FlowPersistence();
      out.flowImbalance=flow.ImbalanceRatio();
      out.directionalCoveragePct=flow.DirectionalCoveragePct();
      out.regimeAllowed=regime.TradingAllowed();
      out.sampleAgeMsc=sampleAge;

      if(!ClassifyEvidence(out))
         return(false);
      return(true);
     }
  };

#endif // AX_REFLEXIVEMETRICS_MQH
