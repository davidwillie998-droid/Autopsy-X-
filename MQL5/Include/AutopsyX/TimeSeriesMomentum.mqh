//+------------------------------------------------------------------+
//|                                             TimeSeriesMomentum.mqh |
//| Day 23: multi-horizon, volatility-normalized time-series momentum |
//| Completed-bar only. Each instance is bound to one broker symbol.  |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_TIME_SERIES_MOMENTUM_MQH
#define AX_TIME_SERIES_MOMENTUM_MQH
#include "Defs.mqh"

class CTimeSeriesMomentumEngine
  {
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_timeframe;
   datetime          m_lastClosedBar;
   bool              m_initialized;
   bool              m_available;
   double            m_minAbsZ;
   double            m_shortZ;
   double            m_mediumZ;
   double            m_longZ;
   double            m_momentumDecay;
   double            m_directionalConsistency;
   ENUM_AX_DIR       m_direction;
   int               m_sampleCount;
   string            m_reason;

   bool ValidPrice(const double value) const
     {
      return(MathIsValidNumber(value) && value>0.0);
     }

   double ReturnVolatility(const double &closes[],const int count) const
     {
      if(count<2) return(0.0);
      double mean=0.0;
      for(int i=0;i<count;i++)
        {
         if(!ValidPrice(closes[i]) || !ValidPrice(closes[i+1]))
            return(0.0);
         mean+=MathLog(closes[i]/closes[i+1]);
        }
      mean/=(double)count;
      double sumSquares=0.0;
      for(int i=0;i<count;i++)
        {
         double value=MathLog(closes[i]/closes[i+1])-mean;
         sumSquares+=value*value;
        }
      return(MathSqrt(sumSquares/(double)(count-1)));
     }

   double NormalizedReturn(const double &closes[],const int horizon,
                           const double sigma) const
     {
      if(horizon<=0 || sigma<=0.0 ||
         !ValidPrice(closes[0]) || !ValidPrice(closes[horizon]))
         return(0.0);
      double denominator=sigma*MathSqrt((double)horizon);
      if(denominator<=0.0 || !MathIsValidNumber(denominator))
         return(0.0);
      return(MathLog(closes[0]/closes[horizon])/denominator);
     }

   void ResetReadings(const string reason)
     {
      m_available=false;
      m_direction=AX_DIR_NONE;
      m_shortZ=0.0;
      m_mediumZ=0.0;
      m_longZ=0.0;
      m_momentumDecay=0.0;
      m_directionalConsistency=0.0;
      m_sampleCount=0;
      m_reason=reason;
     }

public:
   CTimeSeriesMomentumEngine(void)
     {
      m_symbol="";
      m_timeframe=PERIOD_CURRENT;
      m_lastClosedBar=0;
      m_initialized=false;
      m_minAbsZ=0.20;
      ResetReadings("NOT_INITIALIZED");
     }

   bool Init(const string symbol,const ENUM_TIMEFRAMES timeframe,
             const double minAbsZ=0.20)
     {
      Release();
      if(StringLen(symbol)==0 || timeframe==PERIOD_CURRENT ||
         !MathIsValidNumber(minAbsZ) || minAbsZ<0.0 ||
         !SymbolSelect(symbol,true))
        {
         ResetReadings("INVALID_CONFIGURATION_OR_SYMBOL");
         return(false);
        }
      m_symbol=symbol;
      m_timeframe=timeframe;
      m_minAbsZ=minAbsZ;
      m_initialized=true;
      ResetReadings("WAITING_FOR_COMPLETED_BAR_HISTORY");
      return(true);
     }

   void Release(void)
     {
      m_symbol="";
      m_timeframe=PERIOD_CURRENT;
      m_lastClosedBar=0;
      m_initialized=false;
      m_minAbsZ=0.20;
      ResetReadings("RELEASED");
     }

   bool Update(const bool force=false)
     {
      if(!m_initialized)
        {
         ResetReadings("NOT_INITIALIZED");
         return(false);
        }
      datetime closedBar=iTime(m_symbol,m_timeframe,1);
      if(closedBar<=0)
        {
         ResetReadings("CLOSED_BAR_TIME_UNAVAILABLE");
         return(false);
        }
      if(!force && closedBar==m_lastClosedBar)
         return(m_available);

      // Shift 1 excludes the forming bar. 61 closes provide 60 returns.
      double closes[];
      ArraySetAsSeries(closes,true);
      int copied=CopyClose(m_symbol,m_timeframe,1,61,closes);
      if(copied!=61)
        {
         ResetReadings("INSUFFICIENT_COMPLETED_CLOSE_HISTORY");
         return(false);
        }
      for(int i=0;i<61;i++)
        {
         if(!ValidPrice(closes[i]))
           {
            ResetReadings("INVALID_COMPLETED_CLOSE");
            return(false);
           }
        }

      double sigma=ReturnVolatility(closes,60);
      if(!MathIsValidNumber(sigma) || sigma<=0.0)
        {
         ResetReadings("ZERO_OR_INVALID_RETURN_VOLATILITY");
         return(false);
        }
      double shortZ=NormalizedReturn(closes,5,sigma);
      double mediumZ=NormalizedReturn(closes,20,sigma);
      double longZ=NormalizedReturn(closes,60,sigma);
      if(!MathIsValidNumber(shortZ) || !MathIsValidNumber(mediumZ) ||
         !MathIsValidNumber(longZ))
        {
         ResetReadings("INVALID_NORMALIZED_MOMENTUM");
         return(false);
        }

      int bullish=0;
      int bearish=0;
      if(shortZ>=m_minAbsZ) bullish++;
      else if(shortZ<=-m_minAbsZ) bearish++;
      if(mediumZ>=m_minAbsZ) bullish++;
      else if(mediumZ<=-m_minAbsZ) bearish++;
      if(longZ>=m_minAbsZ) bullish++;
      else if(longZ<=-m_minAbsZ) bearish++;

      m_shortZ=shortZ;
      m_mediumZ=mediumZ;
      m_longZ=longZ;
      m_momentumDecay=MathAbs(shortZ)-MathAbs(longZ);
      int dominantCount=bullish;
      if(bearish>dominantCount) dominantCount=bearish;
      m_directionalConsistency=(double)dominantCount/3.0;
      m_direction=AX_DIR_NONE;
      if(bullish>=2 && bullish>bearish)
         m_direction=AX_DIR_BUY;
      else if(bearish>=2 && bearish>bullish)
         m_direction=AX_DIR_SELL;

      m_sampleCount=copied;
      m_lastClosedBar=closedBar;
      m_available=true;
      m_reason=(m_direction==AX_DIR_NONE)
               ?"NO_TWO_HORIZON_DIRECTIONAL_CONSENSUS":"READY";
      return(true);
     }

   bool Available(void) const { return(m_available); }
   bool AllowsDirection(const ENUM_AX_DIR direction) const
     {
      return(m_available && m_direction!=AX_DIR_NONE && m_direction==direction);
     }
   ENUM_AX_DIR Direction(void) const { return(m_direction); }
   double ShortNormalizedMomentum(void) const { return(m_shortZ); }
   double MediumNormalizedMomentum(void) const { return(m_mediumZ); }
   double LongNormalizedMomentum(void) const { return(m_longZ); }
   double MomentumDecay(void) const { return(m_momentumDecay); }
   double DirectionalConsistency(void) const { return(m_directionalConsistency); }
   datetime SourceBarTime(void) const { return(m_lastClosedBar); }
   int SampleCount(void) const { return(m_sampleCount); }
   string Reason(void) const { return(m_reason); }
  };
#endif // AX_TIME_SERIES_MOMENTUM_MQH
