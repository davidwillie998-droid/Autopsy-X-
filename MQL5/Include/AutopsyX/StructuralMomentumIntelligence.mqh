//+------------------------------------------------------------------+
//|                                  StructuralMomentumIntelligence.mqh |
//| Filtered price trendlines, volume-confirmed breaks and RSI signals |
//| Signal-only. Closed bars only. No execution or risk authority.     |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_STRUCTURAL_MOMENTUM_INTELLIGENCE_MQH
#define AX_STRUCTURAL_MOMENTUM_INTELLIGENCE_MQH
#include "Defs.mqh"

class CStructuralMomentumIntelligence
  {
private:
   string          m_symbol;
   ENUM_TIMEFRAMES m_timeframe;
   int             m_lookback;
   int             m_wing;
   int             m_volumeLookback;
   double          m_touchAtr;
   double          m_breakAtr;
   double          m_minVolumeRatio;
   int             m_rsiHandle;
   int             m_atrHandle;
   datetime        m_lastBarTime;
   datetime        m_signalBarTime;
   bool            m_ready;
   ENUM_AX_DIR     m_breakoutDirection;
   ENUM_AX_DIR     m_rsiTrendlineDirection;
   ENUM_AX_DIR     m_divergenceDirection;
   double          m_volumeRatio;
   double          m_atr;
   int             m_resistanceTouches;
   int             m_supportTouches;
   string          m_status;

   bool IsPivotHigh(const MqlRates &rates[],const int index,const int count) const
     {
      if(index<m_wing || index+m_wing>=count) return(false);
      for(int j=1;j<=m_wing;j++)
         if(rates[index].high<=rates[index-j].high ||
            rates[index].high<rates[index+j].high) return(false);
      return(true);
     }

   bool IsPivotLow(const MqlRates &rates[],const int index,const int count) const
     {
      if(index<m_wing || index+m_wing>=count) return(false);
      for(int j=1;j<=m_wing;j++)
         if(rates[index].low>=rates[index-j].low ||
            rates[index].low>rates[index+j].low) return(false);
      return(true);
     }

   double ProjectLine(const int olderIndex,const double olderPrice,
                      const int newerIndex,const double newerPrice,
                      const int targetIndex) const
     {
      if(olderIndex<=newerIndex) return(0.0);
      double slope=(newerPrice-olderPrice)/(double)(newerIndex-olderIndex);
      return(olderPrice+slope*(double)(targetIndex-olderIndex));
     }

   int CountTouches(const MqlRates &rates[],const int count,
                    const int olderIndex,const double olderPrice,
                    const int newerIndex,const double newerPrice,
                    const bool resistance,const double tolerance) const
     {
      int touches=0;
      for(int i=newerIndex;i<=olderIndex && i<count;i++)
        {
         double line=ProjectLine(olderIndex,olderPrice,newerIndex,newerPrice,i);
         if(line<=0.0) continue;
         double observed=resistance?rates[i].high:rates[i].low;
         if(MathAbs(observed-line)<=tolerance) touches++;
        }
      return(touches);
     }

public:
                     CStructuralMomentumIntelligence(void)
     {
      m_symbol="";
      m_timeframe=PERIOD_CURRENT;
      m_lookback=160;
      m_wing=2;
      m_volumeLookback=20;
      m_touchAtr=0.15;
      m_breakAtr=0.10;
      m_minVolumeRatio=1.20;
      m_rsiHandle=INVALID_HANDLE;
      m_atrHandle=INVALID_HANDLE;
      m_lastBarTime=0;
      m_signalBarTime=0;
      m_ready=false;
      m_breakoutDirection=AX_DIR_NONE;
      m_rsiTrendlineDirection=AX_DIR_NONE;
      m_divergenceDirection=AX_DIR_NONE;
      m_volumeRatio=0.0;
      m_atr=0.0;
      m_resistanceTouches=0;
      m_supportTouches=0;
      m_status="NOT_INITIALIZED";
     }

   bool Init(const string symbol,const ENUM_TIMEFRAMES timeframe,
             const int lookback,const int wing,const int atrPeriod,
             const int volumeLookback,const double touchAtr,
             const double breakAtr,const double minVolumeRatio)
     {
      Release();
      if(symbol=="" || lookback<60 || wing<2 || atrPeriod<2 ||
         volumeLookback<5 || touchAtr<=0.0 || breakAtr<0.0 ||
         minVolumeRatio<=0.0)
        {
         m_status="INVALID_CONFIGURATION";
         return(false);
        }
      m_symbol=symbol;
      m_timeframe=timeframe;
      m_lookback=lookback;
      m_wing=wing;
      m_volumeLookback=volumeLookback;
      m_touchAtr=touchAtr;
      m_breakAtr=breakAtr;
      m_minVolumeRatio=minVolumeRatio;
      m_rsiHandle=iRSI(m_symbol,m_timeframe,14,PRICE_CLOSE);
      m_atrHandle=iATR(m_symbol,m_timeframe,atrPeriod);
      if(m_rsiHandle==INVALID_HANDLE || m_atrHandle==INVALID_HANDLE)
        {
         Release();
         m_status="INDICATOR_HANDLE_UNAVAILABLE";
         return(false);
        }
      m_status="WARMING_UP";
      return(true);
     }

   void Release(void)
     {
      if(m_rsiHandle!=INVALID_HANDLE) IndicatorRelease(m_rsiHandle);
      if(m_atrHandle!=INVALID_HANDLE) IndicatorRelease(m_atrHandle);
      m_rsiHandle=INVALID_HANDLE;
      m_atrHandle=INVALID_HANDLE;
      m_ready=false;
     }

   bool Update(void)
     {
      if(m_rsiHandle==INVALID_HANDLE || m_atrHandle==INVALID_HANDLE)
        {
         m_ready=false;
         m_status="INDICATOR_HANDLES_INVALID";
         return(false);
        }
      datetime closedBar=iTime(m_symbol,m_timeframe,1);
      if(closedBar<=0)
        {
         m_ready=false;
         m_status="CLOSED_BAR_TIME_UNAVAILABLE";
         return(false);
        }
      if(closedBar==m_lastBarTime) return(m_ready);
      m_ready=false;
      m_breakoutDirection=AX_DIR_NONE;
      m_rsiTrendlineDirection=AX_DIR_NONE;
      m_divergenceDirection=AX_DIR_NONE;
      m_volumeRatio=0.0;
      m_atr=0.0;
      m_resistanceTouches=0;
      m_supportTouches=0;

      int needed=MathMax(m_lookback,m_volumeLookback+5);
      MqlRates rates[];
      double rsi[];
      double atr[];
      ArraySetAsSeries(rates,true);
      ArraySetAsSeries(rsi,true);
      ArraySetAsSeries(atr,true);
      int copiedRates=CopyRates(m_symbol,m_timeframe,1,needed,rates);
      int copiedRsi=CopyBuffer(m_rsiHandle,0,1,needed,rsi);
      int copiedAtr=CopyBuffer(m_atrHandle,0,1,2,atr);
      if(copiedRates<needed || copiedRsi<needed || copiedAtr<2)
        {
         m_status="INSUFFICIENT_SYNCHRONIZED_HISTORY";
         return(false);
        }
      m_lastBarTime=closedBar;
      m_atr=atr[0];
      if(m_atr<=0.0 || rates[0].close<=0.0)
        {
         m_status="INVALID_ATR_OR_CLOSE";
         return(false);
        }

      double averageVolume=0.0;
      for(int v=1;v<=m_volumeLookback;v++)
         averageVolume+=(double)rates[v].tick_volume;
      averageVolume/=(double)m_volumeLookback;
      if(averageVolume>0.0)
         m_volumeRatio=(double)rates[0].tick_volume/averageVolume;

      int highRecent=-1,highOlder=-1,lowRecent=-1,lowOlder=-1;
      for(int i=m_wing+1;i<needed-m_wing;i++)
        {
         if(IsPivotHigh(rates,i,needed))
           {
            if(highRecent<0) highRecent=i;
            else if(highOlder<0) { highOlder=i; break; }
           }
        }
      for(int i=m_wing+1;i<needed-m_wing;i++)
        {
         if(IsPivotLow(rates,i,needed))
           {
            if(lowRecent<0) lowRecent=i;
            else if(lowOlder<0) { lowOlder=i; break; }
           }
        }

      double tolerance=m_atr*m_touchAtr;
      if(highRecent>=0 && highOlder>highRecent && (highOlder-highRecent)>=5)
        {
         m_resistanceTouches=CountTouches(rates,needed,highOlder,rates[highOlder].high,
                                          highRecent,rates[highRecent].high,true,tolerance);
         double lineNow=ProjectLine(highOlder,rates[highOlder].high,highRecent,
                                    rates[highRecent].high,0);
         double linePrev=ProjectLine(highOlder,rates[highOlder].high,highRecent,
                                     rates[highRecent].high,1);
         bool descending=(rates[highRecent].high<rates[highOlder].high);
         if(descending && m_resistanceTouches>=3 &&
            rates[0].close>lineNow+m_atr*m_breakAtr &&
            rates[1].close<=linePrev+m_atr*m_breakAtr &&
            m_volumeRatio>=m_minVolumeRatio)
            m_breakoutDirection=AX_DIR_BUY;

         double rsiLineNow=ProjectLine(highOlder,rsi[highOlder],highRecent,rsi[highRecent],0);
         double rsiLinePrev=ProjectLine(highOlder,rsi[highOlder],highRecent,rsi[highRecent],1);
         if(descending && rsi[0]>rsiLineNow+1.0 && rsi[1]<=rsiLinePrev+1.0)
            m_rsiTrendlineDirection=AX_DIR_BUY;
         if(rates[highRecent].high>rates[highOlder].high &&
            rsi[highRecent]<rsi[highOlder]-2.0)
            m_divergenceDirection=AX_DIR_SELL;
        }

      if(lowRecent>=0 && lowOlder>lowRecent && (lowOlder-lowRecent)>=5)
        {
         m_supportTouches=CountTouches(rates,needed,lowOlder,rates[lowOlder].low,
                                       lowRecent,rates[lowRecent].low,false,tolerance);
         double lineNow=ProjectLine(lowOlder,rates[lowOlder].low,lowRecent,
                                    rates[lowRecent].low,0);
         double linePrev=ProjectLine(lowOlder,rates[lowOlder].low,lowRecent,
                                     rates[lowRecent].low,1);
         bool ascending=(rates[lowRecent].low>rates[lowOlder].low);
         if(ascending && m_supportTouches>=3 &&
            rates[0].close<lineNow-m_atr*m_breakAtr &&
            rates[1].close>=linePrev-m_atr*m_breakAtr &&
            m_volumeRatio>=m_minVolumeRatio)
            m_breakoutDirection=AX_DIR_SELL;

         double rsiLineNow=ProjectLine(lowOlder,rsi[lowOlder],lowRecent,rsi[lowRecent],0);
         double rsiLinePrev=ProjectLine(lowOlder,rsi[lowOlder],lowRecent,rsi[lowRecent],1);
         if(ascending && rsi[0]<rsiLineNow-1.0 && rsi[1]>=rsiLinePrev-1.0)
            m_rsiTrendlineDirection=AX_DIR_SELL;
         if(rates[lowRecent].low<rates[lowOlder].low &&
            rsi[lowRecent]>rsi[lowOlder]+2.0)
            m_divergenceDirection=AX_DIR_BUY;
        }

      m_signalBarTime=closedBar;
      m_ready=true;
      m_status="VALID_CLOSED_BAR_SNAPSHOT";
      return(true);
     }

   bool Ready(void) const { return(m_ready); }
   datetime BarTime(void) const { return(m_signalBarTime); }
   ENUM_AX_DIR BreakoutDirection(void) const { return(m_breakoutDirection); }
   ENUM_AX_DIR RsiTrendlineDirection(void) const { return(m_rsiTrendlineDirection); }
   ENUM_AX_DIR DivergenceDirection(void) const { return(m_divergenceDirection); }
   double VolumeRatio(void) const { return(m_volumeRatio); }
   double Atr(void) const { return(m_atr); }
   int ResistanceTouches(void) const { return(m_resistanceTouches); }
   int SupportTouches(void) const { return(m_supportTouches); }
   string Status(void) const { return(m_status); }
   string Summary(void) const
     {
      return(StringFormat("ready=%s bar=%s breakout=%d RSI-line=%d divergence=%d volumeRatio=%.2f resistanceTouches=%d supportTouches=%d status=%s",
                          m_ready?"yes":"no",TimeToString(m_signalBarTime,TIME_DATE|TIME_MINUTES),
                          (int)m_breakoutDirection,(int)m_rsiTrendlineDirection,
                          (int)m_divergenceDirection,m_volumeRatio,
                          m_resistanceTouches,m_supportTouches,m_status));
     }
  };
#endif
