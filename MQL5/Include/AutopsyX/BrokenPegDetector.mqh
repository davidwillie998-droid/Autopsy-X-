//+------------------------------------------------------------------+
//|                                             BrokenPegDetector.mqh|
//| Closed-bar compression breakout classifier. Bounded score evidence only. |
//| Reuses existing liquidity levels and reflexive evidence.         |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_BROKENPEGDETECTOR_MQH
#define AX_BROKENPEGDETECTOR_MQH

#include "Liquidity.mqh"
#include "ReflexiveMetrics.mqh"

enum ENUM_AX_BROKEN_PEG_STATE
  {
   AX_BROKEN_PEG_UNAVAILABLE=0,
   AX_BROKEN_PEG_NONE,
   AX_BROKEN_PEG_COMPRESSED,
   AX_BROKEN_PEG_BULLISH,
   AX_BROKEN_PEG_BEARISH,
   AX_BROKEN_PEG_CONFLICT
  };

struct SAxBrokenPegSnapshot
  {
   bool valid;
   ENUM_AX_BROKEN_PEG_STATE state;
   int direction;
   double upperBoundary;
   double lowerBoundary;
   double compressionAtr;
   double tickVolumeRatio;
   double bodyRatio;
   double breakoutBuffer;
   datetime signalBarTime;
   string reason;
  };

class CBrokenPegDetector
  {
private:
   int    m_compressionBars;
   double m_maxCompressionAtr;
   double m_boundaryToleranceAtr;
   double m_breakoutBufferAtr;
   double m_minTickVolumeRatio;
   double m_minBodyRatio;
   datetime m_lastSignalBar;

   void Reset(SAxBrokenPegSnapshot &out) const
     {
      out.valid=false;
      out.state=AX_BROKEN_PEG_UNAVAILABLE;
      out.direction=0;
      out.upperBoundary=0.0;
      out.lowerBoundary=0.0;
      out.compressionAtr=0.0;
      out.tickVolumeRatio=0.0;
      out.bodyRatio=0.0;
      out.breakoutBuffer=0.0;
      out.signalBarTime=0;
      out.reason="UNINITIALIZED";
     }

   double Median(double &values[],const int count) const
     {
      if(count<=0 || count>30 || ArraySize(values)<count)
         return(0.0);
      for(int i=1;i<count;i++)
        {
         double key=values[i];
         int j=i-1;
         while(j>=0 && values[j]>key)
           {
            values[j+1]=values[j];
            j--;
           }
         values[j+1]=key;
        }
      if((count%2)==1) return(values[count/2]);
      return((values[count/2-1]+values[count/2])*0.5);
     }

   bool HasEqualBoundary(const CLiquidityEngine &liquidity,
                         const bool wantHigh,const double boundary,
                         const double tolerance) const
     {
      for(int i=0;i<liquidity.LevelCount();i++)
        {
         SAxLevel level;
         if(!liquidity.GetLevel(i,level)) return(false);
         if(level.isHigh!=wantHigh || !liquidity.IsEqualLevel(i))
            continue;
         if(MathAbs(level.price-boundary)<=tolerance)
            return(true);
        }
      return(false);
     }

public:
                     CBrokenPegDetector(void)
     {
      m_compressionBars=10;
      m_maxCompressionAtr=1.0;
      m_boundaryToleranceAtr=0.10;
      m_breakoutBufferAtr=0.10;
      m_minTickVolumeRatio=1.80;
      m_minBodyRatio=0.65;
      m_lastSignalBar=0;
     }

   bool Configure(const int compressionBars,
                  const double maxCompressionAtr,
                  const double boundaryToleranceAtr,
                  const double breakoutBufferAtr,
                  const double minTickVolumeRatio,
                  const double minBodyRatio)
     {
      if(compressionBars<5 || compressionBars>30 ||
         !MathIsValidNumber(maxCompressionAtr) ||
         !MathIsValidNumber(boundaryToleranceAtr) ||
         !MathIsValidNumber(breakoutBufferAtr) ||
         !MathIsValidNumber(minTickVolumeRatio) ||
         !MathIsValidNumber(minBodyRatio) ||
         maxCompressionAtr<=0.0 || maxCompressionAtr>3.0 ||
         boundaryToleranceAtr<=0.0 || boundaryToleranceAtr>0.5 ||
         breakoutBufferAtr<=0.0 || breakoutBufferAtr>0.5 ||
         minTickVolumeRatio<1.0 || minTickVolumeRatio>10.0 ||
         minBodyRatio<=0.0 || minBodyRatio>1.0)
         return(false);

      m_compressionBars=compressionBars;
      m_maxCompressionAtr=maxCompressionAtr;
      m_boundaryToleranceAtr=boundaryToleranceAtr;
      m_breakoutBufferAtr=breakoutBufferAtr;
      m_minTickVolumeRatio=minTickVolumeRatio;
      m_minBodyRatio=minBodyRatio;
      return(true);
     }

   // rates[] is a series array: index 1 is the signal bar, indices 2+
   // are the preceding completed compression and volume-baseline bars.
   // No order, score, or permission changes are made here.
   bool EvaluateClosedBar(const MqlRates &rates[],const int count,
                          const CLiquidityEngine &liquidity,
                          const SAxReflexiveSnapshot &reflexive,
                          const double atr,const double spreadPrice,
                          SAxBrokenPegSnapshot &out)
     {
      Reset(out);
      int required=(int)MathMax(m_compressionBars+2,22);
      if(!ArrayGetAsSeries(rates) || count>ArraySize(rates) ||
         count<required || atr<=0.0 || spreadPrice<0.0 ||
         !MathIsValidNumber(atr) || !MathIsValidNumber(spreadPrice))
        {
         out.reason="INVALID_OR_INSUFFICIENT_BAR_HISTORY";
         return(false);
        }

      datetime signalTime=rates[1].time;
      if(signalTime<=0 || signalTime<=m_lastSignalBar)
        {
         out.reason="DUPLICATE_OR_OUT_OF_ORDER_SIGNAL_BAR";
         return(false);
        }

      double boxHigh=-DBL_MAX;
      double boxLow=DBL_MAX;
      for(int i=2;i<m_compressionBars+2;i++)
        {
         if(!MathIsValidNumber(rates[i].high) ||
            !MathIsValidNumber(rates[i].low) ||
            rates[i].high<=0.0 || rates[i].low<=0.0 ||
            rates[i].high<rates[i].low)
           {
            out.reason="INVALID_COMPRESSION_BAR";
            return(false);
           }
         boxHigh=MathMax(boxHigh,rates[i].high);
         boxLow=MathMin(boxLow,rates[i].low);
        }

      double width=boxHigh-boxLow;
      out.upperBoundary=boxHigh;
      out.lowerBoundary=boxLow;
      out.compressionAtr=width/atr;
      out.signalBarTime=signalTime;
      if(width<=0.0 || out.compressionAtr>m_maxCompressionAtr)
        {
         out.valid=true;
         out.state=AX_BROKEN_PEG_NONE;
         out.reason="NO_QUALIFYING_COMPRESSION";
         m_lastSignalBar=signalTime;
         return(true);
        }

      // Require evidence that both edges were repeatedly tested.
      double tolerance=atr*m_boundaryToleranceAtr;
      int upperTouches=0;
      int lowerTouches=0;
      for(int i=2;i<m_compressionBars+2;i++)
        {
         if(boxHigh-rates[i].high<=tolerance) upperTouches++;
         if(rates[i].low-boxLow<=tolerance) lowerTouches++;
        }
      if(upperTouches<2 || lowerTouches<2)
        {
         out.valid=true;
         out.state=AX_BROKEN_PEG_NONE;
         out.reason="INSUFFICIENT_BOUNDARY_TESTS";
         m_lastSignalBar=signalTime;
         return(true);
        }

      // The compressed range edge must coincide with a pre-existing equal
      // high/low level. Do not fabricate an institutional liquidity pool.
      bool upperPeg=HasEqualBoundary(liquidity,true,boxHigh,tolerance);
      bool lowerPeg=HasEqualBoundary(liquidity,false,boxLow,tolerance);
      if(!upperPeg && !lowerPeg)
        {
         out.valid=true;
         out.state=AX_BROKEN_PEG_COMPRESSED;
         out.reason="COMPRESSION_WITHOUT_TRACKED_EQUAL_LEVEL";
         m_lastSignalBar=signalTime;
         return(true);
        }

      double volumeBaseline[];
      if(ArrayResize(volumeBaseline,20)!=20)
        {
         out.reason="VOLUME_BUFFER_ALLOCATION_FAILED";
         return(false);
        }
      for(int i=0;i<20;i++)
        {
         ulong volume=rates[i+2].tick_volume;
         if(volume==0)
           {
            out.reason="ZERO_TICK_VOLUME_BASELINE";
            return(false);
           }
         volumeBaseline[i]=(double)volume;
        }
      double medianVolume=Median(volumeBaseline,20);
      if(medianVolume<=0.0 || rates[1].tick_volume==0)
        {
         out.reason="INVALID_TICK_VOLUME";
         return(false);
        }

      out.tickVolumeRatio=(double)rates[1].tick_volume/medianVolume;
      double signalHigh=rates[1].high;
      double signalLow=rates[1].low;
      double signalOpen=rates[1].open;
      double signalClose=rates[1].close;
      if(!MathIsValidNumber(signalHigh) || !MathIsValidNumber(signalLow) ||
         !MathIsValidNumber(signalOpen) || !MathIsValidNumber(signalClose) ||
         signalHigh<=0.0 || signalLow<=0.0 || signalHigh<signalLow ||
         signalOpen<signalLow || signalOpen>signalHigh ||
         signalClose<signalLow || signalClose>signalHigh)
        {
         out.reason="INVALID_SIGNAL_BAR_OHLC";
         return(false);
        }
      double signalRange=signalHigh-signalLow;
      if(signalRange<=0.0)
        {
         out.reason="ZERO_SIGNAL_RANGE";
         return(false);
        }
      out.bodyRatio=MathAbs(signalClose-signalOpen)/signalRange;
      out.breakoutBuffer=MathMax(1.5*spreadPrice,m_breakoutBufferAtr*atr);

      if(!reflexive.valid || reflexive.state!=AX_REFLEX_EXPANSION ||
         !reflexive.directionalAlignment ||
         !reflexive.rangeExpansionAvailable ||
         !MathIsValidNumber(reflexive.spreadToAtr) ||
         !MathIsValidNumber(reflexive.spreadAdjustedRangeExpansion) ||
         reflexive.spreadToAtr<0.0 || reflexive.spreadToAtr>0.15 ||
         reflexive.spreadAdjustedRangeExpansion<=0.0 ||
         (reflexive.direction!=1 && reflexive.direction!=-1))
        {
         // Do not consume this completed bar when its companion reflexive
         // snapshot is unavailable. A later accepted tick may supply valid evidence.
         out.reason="REFLEXIVE_CONFIRMATION_UNAVAILABLE";
         return(false);
        }

      bool bullish=(upperPeg && signalClose>boxHigh+out.breakoutBuffer &&
                    signalClose>signalOpen &&
                    reflexive.direction>0);
      bool bearish=(lowerPeg && signalClose<boxLow-out.breakoutBuffer &&
                    signalClose<signalOpen &&
                    reflexive.direction<0);

      if(out.tickVolumeRatio<m_minTickVolumeRatio ||
         out.bodyRatio<m_minBodyRatio)
        {
         out.valid=true;
         out.state=AX_BROKEN_PEG_COMPRESSED;
         out.reason="DISPLACEMENT_OR_PARTICIPATION_BELOW_THRESHOLD";
         m_lastSignalBar=signalTime;
         return(true);
        }

      out.valid=true;
      if(bullish && bearish)
        {
         out.state=AX_BROKEN_PEG_CONFLICT;
         out.reason="CONFLICTING_DIRECTIONAL_BREAKS";
        }
      else if(bullish)
        {
         out.state=AX_BROKEN_PEG_BULLISH;
         out.direction=1;
         out.reason="BULLISH_BROKEN_PEG_CONFIRMED";
        }
      else if(bearish)
        {
         out.state=AX_BROKEN_PEG_BEARISH;
         out.direction=-1;
         out.reason="BEARISH_BROKEN_PEG_CONFIRMED";
        }
      else
        {
         out.state=AX_BROKEN_PEG_COMPRESSED;
         out.reason="NO_CONFIRMED_BOUNDARY_BREAK";
        }
      m_lastSignalBar=signalTime;
      return(true);
     }
  };

#endif // AX_BROKENPEGDETECTOR_MQH
