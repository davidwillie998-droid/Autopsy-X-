//+------------------------------------------------------------------+
//|                                                VolatilityEngine.mqh|
//|  Layer 2: Volatility Engine (institutional engine upgrade) -      |
//|  ENGINEERING DESIGN, not paper-sourced. The source paper (Malhotra|
//|  SSRN 3306817) discusses volatility as a risk indicator in         |
//|  general terms and specifically warns against confusing it with   |
//|  liquidity/risk (findings item xi) - it does not specify a         |
//|  classification implementation.                                    |
//|                                                                    |
//|  Distinct from CRegimeEngine: Regime.mqh classifies TREND/RANGE/   |
//|  BREAKOUT structure (using ATR-ratio as one input among several).  |
//|  This engine answers a narrower question - purely how much price   |
//|  is moving right now, ranked against its own recent history - and  |
//|  is meant to be read ALONGSIDE regime, not instead of it. Per the  |
//|  upgrade's own instruction: "Do not assume high volatility          |
//|  automatically means high risk or low volatility automatically      |
//|  means low risk. Volatility must interact with liquidity and        |
//|  execution conditions" - this engine deliberately does NOT decide   |
//|  risk by itself; it reports a classification for other layers to   |
//|  combine.                                                           |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_VOLATILITYENGINE_MQH
#define AX_VOLATILITYENGINE_MQH
#include "Defs.mqh"

#define AX_VOL_ATR_PERIOD_DEFAULT 14
#define AX_VOL_ACCEL_LOOKBACK     3   // bars back for the acceleration read
#define AX_VOL_MAX_CLUSTER_SAMPLES 512

class CVolatilityEngine
  {
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_tf;
   int               m_atrHandle;
   int               m_percentileLookback;

   double            m_lowPercentile;     // e.g. 20 - below this percentile rank = LOW
   double            m_highPercentile;    // e.g. 80 - at/above this = HIGH
   double            m_extremePercentile; // e.g. 95 - at/above this = EXTREME
   double            m_shockAccelPct;     // ATR rising more than this % over AX_VOL_ACCEL_LOOKBACK
                                           // bars = SHOCK, regardless of percentile rank

   double            m_currentAtr;
   double            m_percentileRank;    // 0..100
   double            m_accelerationPct;   // % change in ATR over the accel lookback window
   ENUM_AX_VOLATILITY_STATE m_state;

   bool   m_clusterValid;
   int    m_clusterState; // 0=LOW, 1=MEDIUM, 2=HIGH; observational only
   double m_clusterLow;
   double m_clusterMedium;
   double m_clusterHigh;
   double m_adaptiveMultiplier;
   double m_lowMultiplier;
   double m_mediumMultiplier;
   double m_highMultiplier;

   // Closed-bar adaptive SuperTrend observation. This does not authorize orders.
   bool              m_superTrendAvailable;
   bool              m_superTrendAdaptive;
   int               m_superTrendDirection; // +1 bullish, -1 bearish, 0 unavailable
   double            m_superTrendValue;
   double            m_superTrendUpper;
   double            m_superTrendLower;
   double            m_superTrendMultiplier;
   datetime          m_superTrendBarTime;

   void ResetSuperTrend(void)
     {
      m_superTrendAvailable=false;
      m_superTrendAdaptive=false;
      m_superTrendDirection=0;
      m_superTrendValue=0.0;
      m_superTrendUpper=0.0;
      m_superTrendLower=0.0;
      m_superTrendMultiplier=0.0;
      m_superTrendBarTime=0;
     }

   void CalculateAdaptiveSuperTrend(void)
     {
      ResetSuperTrend();
      if(m_atrHandle==INVALID_HANDLE || m_currentAtr<=0.0)
         return;

      const int lookback=(int)MathMax(50,m_percentileLookback);
      MqlRates rates[];
      double atr[];
      ArraySetAsSeries(rates,true);
      ArraySetAsSeries(atr,true);
      if(CopyRates(m_symbol,m_tf,1,lookback,rates)!=lookback ||
         CopyBuffer(m_atrHandle,0,1,lookback,atr)!=lookback)
         return;

      double multiplier=m_clusterValid?m_adaptiveMultiplier:m_mediumMultiplier;
      if(!MathIsValidNumber(multiplier) || multiplier<=0.0)
         return;

      double finalUpper=0.0;
      double finalLower=0.0;
      int trend=1;
      bool seeded=false;
      for(int i=lookback-1;i>=0;i--)
        {
         if(!MathIsValidNumber(atr[i]) || atr[i]<=0.0 ||
            !MathIsValidNumber(rates[i].high) ||
            !MathIsValidNumber(rates[i].low) ||
            !MathIsValidNumber(rates[i].close) ||
            rates[i].high<rates[i].low || rates[i].close<=0.0)
            return;

         double midpoint=(rates[i].high+rates[i].low)*0.5;
         double basicUpper=midpoint+(multiplier*atr[i]);
         double basicLower=midpoint-(multiplier*atr[i]);
         if(!seeded)
           {
            finalUpper=basicUpper;
            finalLower=basicLower;
            trend=(rates[i].close>=midpoint)?1:-1;
            seeded=true;
            continue;
           }

         double previousClose=rates[i+1].close;
         double previousUpper=finalUpper;
         double previousLower=finalLower;
         finalUpper=(basicUpper<previousUpper || previousClose>previousUpper)?
                    basicUpper:previousUpper;
         finalLower=(basicLower>previousLower || previousClose<previousLower)?
                    basicLower:previousLower;

         if(trend>0)
            trend=(rates[i].close<finalLower)?-1:1;
         else
            trend=(rates[i].close>finalUpper)?1:-1;
        }

      if(!seeded || !MathIsValidNumber(finalUpper) ||
         !MathIsValidNumber(finalLower) || finalUpper<=finalLower)
         return;

      m_superTrendDirection=trend;
      m_superTrendUpper=finalUpper;
      m_superTrendLower=finalLower;
      m_superTrendValue=(trend>0)?finalLower:finalUpper;
      m_superTrendMultiplier=multiplier;
      m_superTrendAdaptive=m_clusterValid;
      m_superTrendBarTime=rates[0].time;
      m_superTrendAvailable=(m_superTrendBarTime>0 &&
                             MathIsValidNumber(m_superTrendValue) &&
                             m_superTrendValue>0.0);
      if(!m_superTrendAvailable)
         ResetSuperTrend();
     }

   void ResetAdaptiveCluster(void)
     {
      m_clusterValid=false;
      m_clusterState=-1;
      m_clusterLow=0.0;
      m_clusterMedium=0.0;
      m_clusterHigh=0.0;
      m_adaptiveMultiplier=0.0;
     }

   // Deterministic one-dimensional K-means over CLOSED-bar ATR samples.
   // Quantile seeds avoid random initialization and make replay reproducible.
   void ClassifyAdaptiveCluster(const double &atrBuf[])
     {
      ResetAdaptiveCluster();
      const int sampleCount=m_percentileLookback;
      if(sampleCount<20 || sampleCount>AX_VOL_MAX_CLUSTER_SAMPLES ||
         ArraySize(atrBuf)<sampleCount)
         return;

      double sorted[];
      if(ArrayResize(sorted,sampleCount)!=sampleCount)
         return;
      for(int i=0;i<sampleCount;i++)
        {
         double value=atrBuf[i];
         if(!MathIsValidNumber(value) || value<=0.0)
            return;
         sorted[i]=value;
        }
      if(!ArraySort(sorted))
         return;

      double centroids[3];
      centroids[0]=sorted[0];
      centroids[1]=sorted[sampleCount/2];
      centroids[2]=sorted[sampleCount-1];
      if(!(centroids[0]<centroids[1] && centroids[1]<centroids[2]))
         return; // insufficient distinct volatility levels; do not invent clusters

      for(int iteration=0;iteration<12;iteration++)
        {
         double sums[3];
         int counts[3];
         for(int k=0;k<3;k++) { sums[k]=0.0; counts[k]=0; }

         for(int i=0;i<sampleCount;i++)
           {
            int nearest=0;
            double nearestDistance=MathAbs(sorted[i]-centroids[0]);
            for(int k=1;k<3;k++)
              {
               double distance=MathAbs(sorted[i]-centroids[k]);
               if(distance<nearestDistance)
                 {
                  nearest=k;
                  nearestDistance=distance;
                 }
              }
            sums[nearest]+=sorted[i];
            counts[nearest]++;
           }

         for(int k=0;k<3;k++)
           {
            if(counts[k]<=0)
               return;
            centroids[k]=sums[k]/(double)counts[k];
           }
        }

      if(!(centroids[0]<centroids[1] && centroids[1]<centroids[2]))
         return;

      int nearestCurrent=0;
      double currentDistance=MathAbs(m_currentAtr-centroids[0]);
      for(int k=1;k<3;k++)
        {
         double distance=MathAbs(m_currentAtr-centroids[k]);
         if(distance<currentDistance)
           {
            nearestCurrent=k;
            currentDistance=distance;
           }
        }

      m_clusterLow=centroids[0];
      m_clusterMedium=centroids[1];
      m_clusterHigh=centroids[2];
      m_clusterState=nearestCurrent;
      m_adaptiveMultiplier=(nearestCurrent==0)?m_lowMultiplier:
                           (nearestCurrent==1)?m_mediumMultiplier:m_highMultiplier;
      m_clusterValid=MathIsValidNumber(m_adaptiveMultiplier) && m_adaptiveMultiplier>0.0;
      if(!m_clusterValid)
         ResetAdaptiveCluster();
     }

public:
                     CVolatilityEngine(void)
     {
      m_atrHandle=INVALID_HANDLE; m_percentileLookback=100;
      m_lowPercentile=20.0; m_highPercentile=80.0; m_extremePercentile=95.0; m_shockAccelPct=60.0;
      m_currentAtr=0; m_percentileRank=0; m_accelerationPct=0; m_state=AX_VOL_NORMAL;
      m_lowMultiplier=2.5; m_mediumMultiplier=3.0; m_highMultiplier=3.5;
      ResetAdaptiveCluster();
      ResetSuperTrend();
     }

   bool              Init(const string symbol,const ENUM_TIMEFRAMES tf,
                           const int atrPeriod=AX_VOL_ATR_PERIOD_DEFAULT,const int percentileLookback=100)
     {
      // Reinitialisation must release the previous indicator handle before replacement.
      if(m_atrHandle!=INVALID_HANDLE)
        {
         IndicatorRelease(m_atrHandle);
         m_atrHandle=INVALID_HANDLE;
        }
      ResetAdaptiveCluster();
      ResetSuperTrend();
      m_currentAtr=0.0;
      m_percentileRank=0.0;
      m_accelerationPct=0.0;
      m_state=AX_VOL_NORMAL;

      if(StringLen(symbol)<=0 || atrPeriod<1)
         return(false);

      m_symbol=symbol;
      m_tf=tf;
      m_percentileLookback=(int)MathMin(AX_VOL_MAX_CLUSTER_SAMPLES,
                                       MathMax(20,percentileLookback));
      m_atrHandle=iATR(m_symbol,m_tf,atrPeriod);
      if(m_atrHandle==INVALID_HANDLE)
        {
         ResetAdaptiveCluster();
         ResetSuperTrend();
         return(false);
        }
      return(true);
     }

   void              Deinit(void)
     {
      if(m_atrHandle!=INVALID_HANDLE) IndicatorRelease(m_atrHandle);
      m_atrHandle=INVALID_HANDLE;
      ResetSuperTrend();
      ResetAdaptiveCluster();
     }

   void              Configure(const double lowPercentile,const double highPercentile,
                                const double extremePercentile,const double shockAccelPct)
     {
      m_lowPercentile     = AxClampD(lowPercentile,0.0,100.0);
      m_highPercentile    = AxClampD(highPercentile,0.0,100.0);
      m_extremePercentile = AxClampD(extremePercentile,0.0,100.0);
      m_shockAccelPct     = MathMax(0.0,shockAccelPct);
     }

   //--- call once per new bar (cheap) ---
   void              Update(void)
     {
      if(m_atrHandle==INVALID_HANDLE) { m_state=AX_VOL_NORMAL; m_currentAtr=0; ResetAdaptiveCluster(); ResetSuperTrend(); return; }

      int need = m_percentileLookback+AX_VOL_ACCEL_LOOKBACK+2;
      double atrBuf[];
      ArraySetAsSeries(atrBuf,true);
      int copied = CopyBuffer(m_atrHandle,0,1,need,atrBuf);
      if(copied<m_percentileLookback+AX_VOL_ACCEL_LOOKBACK)
        {
         // not enough history yet to rank/accelerate meaningfully - report NORMAL rather than
         // fabricate a percentile/state from a partial window
         m_state=AX_VOL_NORMAL; m_currentAtr=(copied>0)?atrBuf[0]:0; m_percentileRank=0; m_accelerationPct=0;
         ResetAdaptiveCluster();
         ResetSuperTrend();
         return;
        }

      m_currentAtr = atrBuf[0];
      if(!MathIsValidNumber(m_currentAtr) || m_currentAtr<=0.0)
        {
         m_currentAtr=0.0; m_percentileRank=0.0; m_accelerationPct=0.0; m_state=AX_VOL_NORMAL;
         ResetAdaptiveCluster();
         ResetSuperTrend();
         return;
        }

      //--- percentile rank: mid-rank convention (a tie counts as HALF a "below", not a full one) -    ---
      //--- a strict <= comparison would pin the rank to 100 (EXTREME) whenever the whole lookback       ---
      //--- window is flat (a quiet/holiday session, or a feed reporting a fixed ATR), which is the      ---
      //--- opposite of what "how much price is moving" should report for a market not moving at all     ---
      //--- (code-review finding). ---
      double belowWeight=0.0;
      for(int i=1;i<=m_percentileLookback;i++)
        {
         if(atrBuf[i]<m_currentAtr)       belowWeight += 1.0;
         else if(atrBuf[i]==m_currentAtr) belowWeight += 0.5;
        }
      m_percentileRank = 100.0*belowWeight/(double)m_percentileLookback;

      //--- acceleration: % change in ATR over a short recent window - a genuine SPIKE looks very    ---
      //--- different from a high reading that's been sustained for a while, even at the same         ---
      //--- percentile rank ---
      double atrThen = atrBuf[AX_VOL_ACCEL_LOOKBACK];
      m_accelerationPct = (atrThen>0) ? ((m_currentAtr-atrThen)/atrThen)*100.0 : 0.0;

      Classify();
      ClassifyAdaptiveCluster(atrBuf);
      CalculateAdaptiveSuperTrend();
     }

   // Configure the three volatility-conditioned SuperTrend multipliers.
   // These are research outputs only and do not alter risk or execution.
   void ConfigureAdaptiveMultipliers(const double lowVolatility,
                                     const double mediumVolatility,
                                     const double highVolatility)
     {
      if(!MathIsValidNumber(lowVolatility) || !MathIsValidNumber(mediumVolatility) ||
         !MathIsValidNumber(highVolatility) || lowVolatility<=0.0 ||
         mediumVolatility<=0.0 || highVolatility<=0.0 ||
         lowVolatility>mediumVolatility || mediumVolatility>highVolatility)
        {
         ResetAdaptiveCluster();
         ResetSuperTrend();
         return;
        }
      m_lowMultiplier=lowVolatility;
      m_mediumMultiplier=mediumVolatility;
      m_highMultiplier=highVolatility;
     }

   void              Classify(void)
     {
      //--- SHOCK takes precedence over everything else - a sharp acceleration is the specific        ---
      //--- condition this state exists to flag, regardless of where the percentile rank happens to   ---
      //--- land (a shock starting from a quiet base is still a shock) ---
      if(m_accelerationPct>=m_shockAccelPct) { m_state=AX_VOL_SHOCK; return; }

      if(m_percentileRank>=m_extremePercentile) { m_state=AX_VOL_EXTREME; return; }
      if(m_percentileRank>=m_highPercentile)     { m_state=AX_VOL_HIGH; return; }
      if(m_percentileRank<=m_lowPercentile)      { m_state=AX_VOL_LOW; return; }
      m_state=AX_VOL_NORMAL;
     }

   ENUM_AX_VOLATILITY_STATE State(void)           const { return(m_state); }
   double                   CurrentAtr(void)      const { return(m_currentAtr); }
   double                   PercentileRank(void)  const { return(m_percentileRank); }
   double                   AccelerationPct(void) const { return(m_accelerationPct); }
   bool                     ClusterAvailable(void) const { return(m_clusterValid); }
   int                      ClusterState(void) const { return(m_clusterValid?m_clusterState:-1); }
   double                   AdaptiveMultiplier(void) const { return(m_clusterValid?m_adaptiveMultiplier:0.0); }
   double                   LowClusterCentroid(void) const { return(m_clusterLow); }
   double                   MediumClusterCentroid(void) const { return(m_clusterMedium); }
   double                   HighClusterCentroid(void) const { return(m_clusterHigh); }
   bool                     SuperTrendAvailable(void) const { return(m_superTrendAvailable); }
   bool                     SuperTrendUsesAdaptiveMultiplier(void) const { return(m_superTrendAvailable && m_superTrendAdaptive); }
   int                      SuperTrendDirection(void) const { return(m_superTrendAvailable?m_superTrendDirection:0); }
   double                   SuperTrendValue(void) const { return(m_superTrendAvailable?m_superTrendValue:0.0); }
   double                   SuperTrendUpper(void) const { return(m_superTrendAvailable?m_superTrendUpper:0.0); }
   double                   SuperTrendLower(void) const { return(m_superTrendAvailable?m_superTrendLower:0.0); }
   double                   SuperTrendMultiplier(void) const { return(m_superTrendAvailable?m_superTrendMultiplier:0.0); }
   datetime                 SuperTrendBarTime(void) const { return(m_superTrendAvailable?m_superTrendBarTime:0); }
  };
//+------------------------------------------------------------------+
#endif // AX_VOLATILITYENGINE_MQH
