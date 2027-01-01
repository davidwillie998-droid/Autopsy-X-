//+------------------------------------------------------------------+
//| StructuralMomentumIntelligence.mqh                               |
//| Closed-bar reconstruction of three public TradingView concepts. |
//| Signal evidence only. No order, risk, or position-management API. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_STRUCTURAL_MOMENTUM_INTELLIGENCE_MQH
#define AX_STRUCTURAL_MOMENTUM_INTELLIGENCE_MQH

#include "Defs.mqh"

#define AX_SMI_DEFAULT_LOOKBACK       300
#define AX_SMI_DEFAULT_RSI_PERIOD     14
#define AX_SMI_DEFAULT_ATR_PERIOD     14
#define AX_SMI_DEFAULT_PIVOT_LEFT     2
#define AX_SMI_DEFAULT_PIVOT_RIGHT    2
#define AX_SMI_DEFAULT_MIN_TOUCHES    3
#define AX_SMI_DEFAULT_MAX_LINE_AGE   150
#define AX_SMI_DEFAULT_MIN_LINE_BARS  10
#define AX_SMI_DEFAULT_MIN_DIV_BARS   8
#define AX_SMI_DEFAULT_MIN_DIV_ATR    0.25
#define AX_SMI_DEFAULT_MIN_DIV_RSI    3.0
#define AX_SMI_DEFAULT_REG_WINDOW     20
#define AX_SMI_MAX_PIVOTS             64

struct SAxStructuralMomentumSnapshot
  {
   bool     available;
   datetime barTime;
   double   rsi;
   double   atr;
   double   volumeRatio;
   bool     supportValid;
   bool     resistanceValid;
   double   supportLine;
   double   resistanceLine;
   double   dynamicSupportLine;
   double   dynamicResistanceLine;
   int      supportTouches;
   int      resistanceTouches;
   bool     filteredBullBreak;
   bool     filteredBearBreak;
   bool     dynamicBullBreak;
   bool     dynamicBearBreak;
   bool     rsiBullBreak;
   bool     rsiBearBreak;
   bool     pivotBullDivergence;
   bool     pivotBearDivergence;
   bool     regressionBullDivergence;
   bool     regressionBearDivergence;
   string   status;
  };

class CStructuralMomentumIntelligence
  {
private:
   string          m_symbol;
   ENUM_TIMEFRAMES m_timeframe;
   int             m_rsiHandle;
   int             m_atrHandle;
   datetime        m_lastBarTime;
   bool            m_alertsEnabled;
   datetime        m_lastAlertBar;
   SAxStructuralMomentumSnapshot m_snapshot;

   bool Valid(const double value) const
     {
      return(MathIsValidNumber(value));
     }

   bool PivotHigh(const double &values[],const int index,const int count,
                  const int leftBars,const int rightBars) const
     {
      if(index<rightBars || index+leftBars>=count) return(false);
      double value=values[index];
      if(!Valid(value)) return(false);
      for(int wing=1;wing<=rightBars;wing++)
         if(value<=values[index-wing]) return(false);
      for(int wing=1;wing<=leftBars;wing++)
         if(value<values[index+wing]) return(false);
      return(true);
     }

   bool PivotLow(const double &values[],const int index,const int count,
                 const int leftBars,const int rightBars) const
     {
      if(index<rightBars || index+leftBars>=count) return(false);
      double value=values[index];
      if(!Valid(value)) return(false);
      for(int wing=1;wing<=rightBars;wing++)
         if(value>=values[index-wing]) return(false);
      for(int wing=1;wing<=leftBars;wing++)
         if(value>values[index+wing]) return(false);
      return(true);
     }

   void CollectPivots(const double &values[],const int count,
                      const bool wantHigh,const int leftBars,const int rightBars,
                      int &indices[]) const
     {
      ArrayResize(indices,0);
      for(int index=rightBars;index+leftBars<count;index++)
        {
         bool pivot=wantHigh ? PivotHigh(values,index,count,leftBars,rightBars)
                             : PivotLow(values,index,count,leftBars,rightBars);
         if(!pivot) continue;
         int size=ArraySize(indices);
         if(size>=AX_SMI_MAX_PIVOTS) break;
         if(ArrayResize(indices,size+1)!=size+1) break;
         indices[size]=index; // series order: newest confirmed pivot first
        }
     }

   double ProjectLine(const int newerIndex,const double newerPrice,
                      const int olderIndex,const double olderPrice,
                      const int targetIndex) const
     {
      if(olderIndex<=newerIndex) return(0.0);
      double slope=(olderPrice-newerPrice)/(double)(olderIndex-newerIndex);
      return(newerPrice+slope*(double)(targetIndex-newerIndex));
     }

   bool BuildDynamicLine(const MqlRates &rates[],const int count,
                         const int &pivots[],const bool support,const double atr,
                         double &lineOut) const
     {
      lineOut=0.0;
      if(count<20 || ArraySize(pivots)<2 || !Valid(atr) || atr<=0.0)
         return(false);
      int newer=pivots[0];
      int older=pivots[1];
      if(newer<0 || newer>AX_SMI_DEFAULT_MAX_LINE_AGE ||
         older<=newer || older>=count ||
         older-newer<AX_SMI_DEFAULT_MIN_LINE_BARS)
         return(false);
      double newerPrice=support?rates[newer].low:rates[newer].high;
      double olderPrice=support?rates[older].low:rates[older].high;
      if(!Valid(newerPrice) || !Valid(olderPrice) ||
         newerPrice<=0.0 || olderPrice<=0.0)
         return(false);

      // A projected line is only valid if intervening completed candles
      // respected it. Bar zero is deliberately excluded so a fresh breakout
      // remains observable instead of invalidating its own reference line.
      const double violationBand=0.5*atr;
      for(int bar=1;bar<=older;bar++)
        {
         double projected=ProjectLine(newer,newerPrice,older,olderPrice,bar);
         if(!Valid(projected) || projected<=0.0) return(false);
         if(support && rates[bar].close<projected-violationBand)
            return(false);
         if(!support && rates[bar].close>projected+violationBand)
            return(false);
        }
      lineOut=ProjectLine(newer,newerPrice,older,olderPrice,0);
      return(Valid(lineOut) && lineOut>0.0);
     }

   bool FindFilteredLine(const MqlRates &rates[],const int count,
                         const int &pivots[],const bool support,const double atr,
                         double &lineOut,int &touchesOut) const
     {
      lineOut=0.0;
      touchesOut=0;
      if(count<20 || atr<=0.0) return(false);
      int pivotCount=ArraySize(pivots);
      if(pivotCount<2) return(false);

      const double touchBand=0.5*atr;
      const double violationBand=0.5*atr;
      int bestTouches=0;
      int bestNewestAge=2147483647;
      double bestLine=0.0;

      for(int a=0;a<pivotCount-1;a++)
        {
         int newer=pivots[a];
         if(newer>AX_SMI_DEFAULT_MAX_LINE_AGE) continue;
         for(int b=a+1;b<pivotCount;b++)
           {
            int older=pivots[b];
            int span=older-newer;
            if(span<AX_SMI_DEFAULT_MIN_LINE_BARS) continue;
            double newerPrice=support?rates[newer].low:rates[newer].high;
            double olderPrice=support?rates[older].low:rates[older].high;
            if(!Valid(newerPrice) || !Valid(olderPrice) || newerPrice<=0.0 || olderPrice<=0.0)
               continue;

            bool valid=true;
            int touches=0;
            for(int bar=newer;bar<=older;bar++)
              {
               double projected=ProjectLine(newer,newerPrice,older,olderPrice,bar);
               if(!Valid(projected) || projected<=0.0)
                 {
                  valid=false;
                  break;
                 }
               if(support)
                 {
                  if(rates[bar].close<projected-violationBand)
                    {
                     valid=false;
                     break;
                    }
                  if(MathAbs(rates[bar].low-projected)<=touchBand)
                     touches++;
                 }
               else
                 {
                  if(rates[bar].close>projected+violationBand)
                    {
                     valid=false;
                     break;
                    }
                  if(MathAbs(rates[bar].high-projected)<=touchBand)
                     touches++;
                 }
              }
            if(!valid || touches<AX_SMI_DEFAULT_MIN_TOUCHES) continue;
            if(touches>bestTouches || (touches==bestTouches && newer<bestNewestAge))
              {
               bestTouches=touches;
               bestNewestAge=newer;
               bestLine=ProjectLine(newer,newerPrice,older,olderPrice,0);
              }
           }
        }
      if(bestTouches<AX_SMI_DEFAULT_MIN_TOUCHES || !Valid(bestLine) || bestLine<=0.0)
         return(false);
      lineOut=bestLine;
      touchesOut=bestTouches;
      return(true);
     }

   bool RegressionSlope(const double &values[],const int count,const int window,
                        double &slopeOut) const
     {
      slopeOut=0.0;
      if(count<window || window<5) return(false);
      double sumX=0.0,sumY=0.0,sumXY=0.0,sumXX=0.0;
      for(int i=0;i<window;i++)
        {
         double x=(double)i;
         double y=values[i];
         if(!Valid(y)) return(false);
         sumX+=x;
         sumY+=y;
         sumXY+=x*y;
         sumXX+=x*x;
        }
      double denominator=(double)window*sumXX-sumX*sumX;
      if(MathAbs(denominator)<1e-12) return(false);
      double backwardSlope=((double)window*sumXY-sumX*sumY)/denominator;
      slopeOut=-backwardSlope; // forward-time slope, because arrays are series indexed
      return(Valid(slopeOut));
     }

   void ResetSnapshot(const string status)
     {
      // Failed history/buffer reads must be retried on the next update,
      // even when the latest completed bar has not changed.
      m_lastBarTime=0;
      m_snapshot.available=false;
      m_snapshot.barTime=0;
      m_snapshot.rsi=0.0;
      m_snapshot.atr=0.0;
      m_snapshot.volumeRatio=0.0;
      m_snapshot.supportValid=false;
      m_snapshot.resistanceValid=false;
      m_snapshot.supportLine=0.0;
      m_snapshot.resistanceLine=0.0;
      m_snapshot.dynamicSupportLine=0.0;
      m_snapshot.dynamicResistanceLine=0.0;
      m_snapshot.supportTouches=0;
      m_snapshot.resistanceTouches=0;
      m_snapshot.filteredBullBreak=false;
      m_snapshot.filteredBearBreak=false;
      m_snapshot.dynamicBullBreak=false;
      m_snapshot.dynamicBearBreak=false;
      m_snapshot.rsiBullBreak=false;
      m_snapshot.rsiBearBreak=false;
      m_snapshot.pivotBullDivergence=false;
      m_snapshot.pivotBearDivergence=false;
      m_snapshot.regressionBullDivergence=false;
      m_snapshot.regressionBearDivergence=false;
      m_snapshot.status=status;
     }

   void EmitAlerts(void)
     {
      if(!m_alertsEnabled || m_snapshot.barTime<=0 ||
         m_snapshot.barTime==m_lastAlertBar || MQLInfoInteger(MQL_TESTER)!=0)
         return;
      string events="";
      if(m_snapshot.filteredBullBreak || m_snapshot.dynamicBullBreak) events+="BULLISH PRICE BREAK; ";
      if(m_snapshot.filteredBearBreak || m_snapshot.dynamicBearBreak) events+="BEARISH PRICE BREAK; ";
      if(m_snapshot.rsiBullBreak) events+="RSI RESISTANCE BREAK; ";
      if(m_snapshot.rsiBearBreak) events+="RSI SUPPORT BREAK; ";
      if(m_snapshot.pivotBullDivergence) events+="BULLISH PIVOT DIVERGENCE; ";
      if(m_snapshot.pivotBearDivergence) events+="BEARISH PIVOT DIVERGENCE; ";
      if(m_snapshot.regressionBullDivergence) events+="BULLISH REGRESSION DIVERGENCE; ";
      if(m_snapshot.regressionBearDivergence) events+="BEARISH REGRESSION DIVERGENCE; ";
      if(events!="")
        {
         Alert("AUTOPSY X ",m_symbol," ",EnumToString(m_timeframe)," ",events);
         m_lastAlertBar=m_snapshot.barTime;
        }
     }

public:
                     CStructuralMomentumIntelligence(void)
     {
      m_symbol="";
      m_timeframe=PERIOD_CURRENT;
      m_rsiHandle=INVALID_HANDLE;
      m_atrHandle=INVALID_HANDLE;
      m_lastBarTime=0;
      m_alertsEnabled=false;
      m_lastAlertBar=0;
      ResetSnapshot("NOT_INITIALIZED");
     }

   bool Init(const string symbol,const ENUM_TIMEFRAMES timeframe,
             const bool alertsEnabled=false)
     {
      Release();
      if(StringLen(symbol)==0 || !SymbolSelect(symbol,true))
        {
         ResetSnapshot("SYMBOL_SELECTION_FAILED");
         return(false);
        }
      m_symbol=symbol;
      m_timeframe=timeframe;
      m_alertsEnabled=alertsEnabled;
      m_rsiHandle=iRSI(m_symbol,m_timeframe,AX_SMI_DEFAULT_RSI_PERIOD,PRICE_CLOSE);
      m_atrHandle=iATR(m_symbol,m_timeframe,AX_SMI_DEFAULT_ATR_PERIOD);
      if(m_rsiHandle==INVALID_HANDLE || m_atrHandle==INVALID_HANDLE)
        {
         Release();
         ResetSnapshot("INDICATOR_HANDLE_CREATION_FAILED");
         return(false);
        }
      ResetSnapshot("HISTORY_PENDING");
      return(true);
     }

   void Release(void)
     {
      if(m_rsiHandle!=INVALID_HANDLE)
        {
         IndicatorRelease(m_rsiHandle);
         m_rsiHandle=INVALID_HANDLE;
        }
      if(m_atrHandle!=INVALID_HANDLE)
        {
         IndicatorRelease(m_atrHandle);
         m_atrHandle=INVALID_HANDLE;
        }
      m_lastBarTime=0;
      m_lastAlertBar=0;
      m_symbol="";
      ResetSnapshot("RELEASED");
     }

   bool Update(const bool force=false)
     {
      if(m_rsiHandle==INVALID_HANDLE || m_atrHandle==INVALID_HANDLE)
        {
         ResetSnapshot("INDICATOR_NOT_INITIALIZED");
         return(false);
        }

      datetime latestClosedBar=iTime(m_symbol,m_timeframe,1);
      if(latestClosedBar<=0)
        {
         ResetSnapshot("CLOSED_BAR_TIME_UNAVAILABLE");
         return(false);
        }
      if(!force && latestClosedBar==m_lastBarTime)
         return(m_snapshot.available);

      MqlRates rates[];
      double rsi[];
      double atrBuffer[];
      ArraySetAsSeries(rates,true);
      ArraySetAsSeries(rsi,true);
      ArraySetAsSeries(atrBuffer,true);
      int copied=CopyRates(m_symbol,m_timeframe,1,AX_SMI_DEFAULT_LOOKBACK,rates);
      if(copied<80)
        {
         ResetSnapshot("INSUFFICIENT_OHLC_HISTORY");
         return(false);
        }
      int rsiCopied=CopyBuffer(m_rsiHandle,0,1,copied,rsi);
      int atrCopied=CopyBuffer(m_atrHandle,0,1,copied,atrBuffer);
      if(rsiCopied<copied || atrCopied<copied)
        {
         ResetSnapshot("INDICATOR_HISTORY_UNAVAILABLE");
         return(false);
        }
      if(rates[0].time!=latestClosedBar)
        {
         ResetSnapshot("OHLC_BAR_TIME_MISMATCH");
         return(false);
        }
      for(int i=0;i<copied;i++)
        {
         if(rates[i].time<=0 || !Valid(rates[i].high) || !Valid(rates[i].low) ||
            !Valid(rates[i].close) || rates[i].low<=0.0 ||
            rates[i].high<rates[i].low || rates[i].close<rates[i].low ||
            rates[i].close>rates[i].high || !Valid(rsi[i]) ||
            rsi[i]<0.0 || rsi[i]>100.0)
           {
            ResetSnapshot("INVALID_OHLC_OR_RSI_HISTORY");
            return(false);
           }
        }

      double currentAtr=atrBuffer[0];
      double currentRsi=rsi[0];
      if(!Valid(currentAtr) || currentAtr<=0.0 ||
         !Valid(currentRsi) || currentRsi<0.0 || currentRsi>100.0)
        {
         ResetSnapshot("INVALID_ATR_OR_RSI");
         return(false);
        }

      int highPivots[],lowPivots[],rsiHighPivots[],rsiLowPivots[];
      CollectPivots(rates,copied,true,AX_SMI_DEFAULT_PIVOT_LEFT,
                    AX_SMI_DEFAULT_PIVOT_RIGHT,highPivots);
      CollectPivots(rates,copied,false,AX_SMI_DEFAULT_PIVOT_LEFT,
                    AX_SMI_DEFAULT_PIVOT_RIGHT,lowPivots);
      CollectPivots(rsi,copied,true,AX_SMI_DEFAULT_PIVOT_LEFT,
                    AX_SMI_DEFAULT_PIVOT_RIGHT,rsiHighPivots);
      CollectPivots(rsi,copied,false,AX_SMI_DEFAULT_PIVOT_LEFT,
                    AX_SMI_DEFAULT_PIVOT_RIGHT,rsiLowPivots);

      ResetSnapshot("READY");
      m_snapshot.available=true;
      m_snapshot.barTime=rates[0].time;
      m_snapshot.rsi=currentRsi;
      m_snapshot.atr=currentAtr;

      m_snapshot.supportValid=FindFilteredLine(rates,copied,lowPivots,true,currentAtr,
                                                m_snapshot.supportLine,m_snapshot.supportTouches);
      m_snapshot.resistanceValid=FindFilteredLine(rates,copied,highPivots,false,currentAtr,
                                                   m_snapshot.resistanceLine,m_snapshot.resistanceTouches);

      const double breakBuffer=0.5*currentAtr;
      m_snapshot.filteredBullBreak=(m_snapshot.resistanceValid &&
                                    rates[0].close>m_snapshot.resistanceLine+breakBuffer);
      m_snapshot.filteredBearBreak=(m_snapshot.supportValid &&
                                    rates[0].close<m_snapshot.supportLine-breakBuffer);

      // Dynamic Trendlines & Breakouts: a confirmed close through structure plus
      // tick-volume greater than the preceding 20 completed bars' average.
      double priorVolume=0.0;
      int volumeSamples=(int)MathMin(20,copied-1);
      for(int i=1;i<=volumeSamples;i++)
         priorVolume+=(double)rates[i].tick_volume;
      double averageVolume=(volumeSamples>0)?priorVolume/(double)volumeSamples:0.0;
      m_snapshot.volumeRatio=(averageVolume>0.0)?
                             (double)rates[0].tick_volume/averageVolume:0.0;
      bool volumeConfirmed=(Valid(m_snapshot.volumeRatio) && m_snapshot.volumeRatio>=1.20);
      bool dynamicSupportValid=BuildDynamicLine(rates,copied,lowPivots,true,currentAtr,
                                                m_snapshot.dynamicSupportLine);
      bool dynamicResistanceValid=BuildDynamicLine(rates,copied,highPivots,false,currentAtr,
                                                   m_snapshot.dynamicResistanceLine);
      m_snapshot.dynamicBullBreak=(dynamicResistanceValid && volumeConfirmed &&
                                   rates[0].close>m_snapshot.dynamicResistanceLine+breakBuffer);
      m_snapshot.dynamicBearBreak=(dynamicSupportValid && volumeConfirmed &&
                                   rates[0].close<m_snapshot.dynamicSupportLine-breakBuffer);

      // RSI trendline breaks. Only directionally meaningful lines are accepted:
      // falling RSI highs for bullish breaks, rising RSI lows for bearish breaks.
      if(ArraySize(rsiHighPivots)>=2)
        {
         int newer=rsiHighPivots[0],older=rsiHighPivots[1];
         if(older-newer>=AX_SMI_DEFAULT_MIN_LINE_BARS &&
            newer<=AX_SMI_DEFAULT_MAX_LINE_AGE && rsi[newer]<rsi[older])
           {
            double projected=ProjectLine(newer,rsi[newer],older,rsi[older],0);
            m_snapshot.rsiBullBreak=(Valid(projected) &&
                                     currentRsi>projected+2.0);
           }
        }
      if(ArraySize(rsiLowPivots)>=2)
        {
         int newer=rsiLowPivots[0],older=rsiLowPivots[1];
         if(older-newer>=AX_SMI_DEFAULT_MIN_LINE_BARS &&
            newer<=AX_SMI_DEFAULT_MAX_LINE_AGE && rsi[newer]>rsi[older])
           {
            double projected=ProjectLine(newer,rsi[newer],older,rsi[older],0);
            m_snapshot.rsiBearBreak=(Valid(projected) &&
                                     currentRsi<projected-2.0);
           }
        }

      // Classic regular price/RSI pivot divergence. Pivot confirmation is delayed
      // by the right-wing bars, so the signal is timestamped on the current closed bar.
      if(ArraySize(lowPivots)>=2)
        {
         int recent=lowPivots[0],prior=lowPivots[1];
         int pivotSeparation=prior-recent;
         double priceDisplacement=rates[prior].low-rates[recent].low;
         double rsiDisplacement=rsi[recent]-rsi[prior];
         m_snapshot.pivotBullDivergence=(pivotSeparation>=AX_SMI_DEFAULT_MIN_DIV_BARS &&
                                         priceDisplacement>=AX_SMI_DEFAULT_MIN_DIV_ATR*currentAtr &&
                                         rsiDisplacement>=AX_SMI_DEFAULT_MIN_DIV_RSI);
        }
      if(ArraySize(highPivots)>=2)
        {
         int recent=highPivots[0],prior=highPivots[1];
         int pivotSeparation=prior-recent;
         double priceDisplacement=rates[recent].high-rates[prior].high;
         double rsiDisplacement=rsi[prior]-rsi[recent];
         m_snapshot.pivotBearDivergence=(pivotSeparation>=AX_SMI_DEFAULT_MIN_DIV_BARS &&
                                         priceDisplacement>=AX_SMI_DEFAULT_MIN_DIV_ATR*currentAtr &&
                                         rsiDisplacement>=AX_SMI_DEFAULT_MIN_DIV_RSI);
        }

      // Independent regression divergence. Price slope is normalized by ATR
      // per bar; RSI slope remains RSI points per bar. No pivot is required.
      double closes[];
      if(ArrayResize(closes,copied)!=copied)
        {
         ResetSnapshot("REGRESSION_BUFFER_ALLOCATION_FAILED");
         return(false);
        }
      ArraySetAsSeries(closes,true);
      for(int i=0;i<copied;i++)
         closes[i]=rates[i].close;
      double priceSlope=0.0,rsiSlope=0.0;
      bool priceRegression=RegressionSlope(closes,copied,
                                           AX_SMI_DEFAULT_REG_WINDOW,priceSlope);
      bool rsiRegression=RegressionSlope(rsi,copied,
                                         AX_SMI_DEFAULT_REG_WINDOW,rsiSlope);
      if(priceRegression && rsiRegression)
        {
         double normalizedPriceSlope=MathAbs(priceSlope)/currentAtr;
         m_snapshot.regressionBullDivergence=(priceSlope<0.0 && rsiSlope>0.0 &&
                                               normalizedPriceSlope>=0.05 &&
                                               MathAbs(rsiSlope)>=0.10);
         m_snapshot.regressionBearDivergence=(priceSlope>0.0 && rsiSlope<0.0 &&
                                               normalizedPriceSlope>=0.05 &&
                                               MathAbs(rsiSlope)>=0.10);
        }

      m_lastBarTime=latestClosedBar;
      m_snapshot.status="READY";
      EmitAlerts();
      return(true);
     }

   SAxStructuralMomentumSnapshot Read(void) const
     {
      return(m_snapshot);
     }

   // A snapshot is usable for entry only while it belongs to the latest
   // completed bar on this symbol and timeframe. Old evidence never authorizes
   // a fresh order after history or indicator updates fail.
   bool IsCurrent(void) const
     {
      if(!m_snapshot.available || m_symbol=="" || m_snapshot.barTime<=0)
         return(false);
      datetime latestClosedBar=iTime(m_symbol,m_timeframe,1);
      return(latestClosedBar>0 && latestClosedBar==m_snapshot.barTime);
     }

   // Confirmation only: never manufactures a direction when the base scorer
   // has no action. The existing strategy, risk and execution gates remain final.
   void ApplyConfirmation(SAxScore &score,const double maximumWeight=6.0) const
     {
      if(!m_snapshot.available || score.action==AX_DIR_NONE ||
         !Valid(maximumWeight) || maximumWeight<=0.0)
         return;
      const ENUM_AX_DIR baseDirection=score.action;
      double alignedEvidence=0.0;
      double opposingEvidence=0.0;
      double alignedDivergence=0.0;
      double opposingDivergence=0.0;
      if(score.action==AX_DIR_BUY)
        {
         if(m_snapshot.dynamicBullBreak) alignedEvidence+=3.0;
         else if(m_snapshot.filteredBullBreak) alignedEvidence+=2.5;
         if(m_snapshot.dynamicBearBreak) opposingEvidence+=3.0;
         else if(m_snapshot.filteredBearBreak) opposingEvidence+=2.5;
         if(m_snapshot.rsiBullBreak) alignedEvidence+=0.75;
         if(m_snapshot.rsiBearBreak) opposingEvidence+=0.75;
         if(m_snapshot.pivotBullDivergence) alignedDivergence=0.50;
         if(m_snapshot.regressionBullDivergence)
            alignedDivergence=MathMax(alignedDivergence,0.75);
         if(m_snapshot.pivotBearDivergence) opposingDivergence=0.50;
         if(m_snapshot.regressionBearDivergence)
            opposingDivergence=MathMax(opposingDivergence,0.75);
         double netEvidence=AxClampD(alignedEvidence+alignedDivergence-
                                     opposingEvidence-opposingDivergence,
                                     -maximumWeight,maximumWeight);
         score.buyScore=AxClampD(score.buyScore+netEvidence,0.0,100.0);
        }
      else if(score.action==AX_DIR_SELL)
        {
         if(m_snapshot.dynamicBearBreak) alignedEvidence+=3.0;
         else if(m_snapshot.filteredBearBreak) alignedEvidence+=2.5;
         if(m_snapshot.dynamicBullBreak) opposingEvidence+=3.0;
         else if(m_snapshot.filteredBullBreak) opposingEvidence+=2.5;
         if(m_snapshot.rsiBearBreak) alignedEvidence+=0.75;
         if(m_snapshot.rsiBullBreak) opposingEvidence+=0.75;
         if(m_snapshot.pivotBearDivergence) alignedDivergence=0.50;
         if(m_snapshot.regressionBearDivergence)
            alignedDivergence=MathMax(alignedDivergence,0.75);
         if(m_snapshot.pivotBullDivergence) opposingDivergence=0.50;
         if(m_snapshot.regressionBullDivergence)
            opposingDivergence=MathMax(opposingDivergence,0.75);
         double netEvidence=AxClampD(alignedEvidence+alignedDivergence-
                                     opposingEvidence-opposingDivergence,
                                     -maximumWeight,maximumWeight);
         score.sellScore=AxClampD(score.sellScore+netEvidence,0.0,100.0);
        }
      score.scoreGap=MathAbs(score.buyScore-score.sellScore);
      score.confidence=AxClampD(score.scoreGap*1.15,0.0,100.0);
      score.action=AX_DIR_NONE;
      if(score.scoreGap>=score.minimumGapToAct)
        {
         if(score.buyScore>score.sellScore && score.buyScore>=score.minimumScoreToAct)
            score.action=AX_DIR_BUY;
         else if(score.sellScore>score.buyScore && score.sellScore>=score.minimumScoreToAct)
            score.action=AX_DIR_SELL;
        }
      // Structural confirmation may strengthen or invalidate the base direction,
      // but it must never reverse it. A reverse trade needs a fresh base signal.
      if(score.action!=AX_DIR_NONE && score.action!=baseDirection)
         score.action=AX_DIR_NONE;
     }
  };

#endif // AX_STRUCTURAL_MOMENTUM_INTELLIGENCE_MQH
