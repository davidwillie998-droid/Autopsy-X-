//+------------------------------------------------------------------+
//|                                         ElliottWaveMatrix.mqh    |
//|  Closed-bar Elliott Wave candidate classifier. Observational only.|
//|  Uses supplied, chronological-safe series rates; no trade actions. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_ELLIOTTWAVEMATRIX_MQH
#define AX_ELLIOTTWAVEMATRIX_MQH

#define AX_EW_MAX_PIVOTS 64
#define AX_EW_FRACTAL_WING 2

enum ENUM_AX_EW_CLASS
  {
   AX_EW_UNCERTAIN = 0,
   AX_EW_BULLISH_IMPULSE,
   AX_EW_BEARISH_IMPULSE,
   AX_EW_CORRECTIVE_CANDIDATE
  };

struct SAxElliottWaveResult
  {
   ENUM_AX_EW_CLASS classification;
   bool              structurallyValid;
   int               pivotCount;
   int               waveNumber;
   double            confidence;
   double            wave2Retracement;
   double            wave3Extension;
   double            wave4Retracement;
   double            wave5Extension;
   double            waveBRetracement;
   double            waveCExtension;
   double            invalidationPrice;
   double            objectivePrice;
   datetime          structureTime;
   string            reason;
  };

struct SAxEwPivot
  {
   datetime time;
   double   price;
   bool     isHigh;
  };

class CElliottWaveMatrix
  {
private:
   SAxEwPivot m_pivots[AX_EW_MAX_PIVOTS];
   int        m_pivotCount;

   void ResetPivots(void)
     {
      m_pivotCount=0;
      for(int i=0;i<AX_EW_MAX_PIVOTS;i++)
        {
         m_pivots[i].time=0;
         m_pivots[i].price=0.0;
         m_pivots[i].isHigh=false;
        }
     }

   void PushPivot(const SAxEwPivot &pivot)
     {
      if(m_pivotCount<AX_EW_MAX_PIVOTS)
        {
         m_pivots[m_pivotCount]=pivot;
         m_pivotCount++;
         return;
        }
      for(int i=1;i<AX_EW_MAX_PIVOTS;i++)
         m_pivots[i-1]=m_pivots[i];
      m_pivots[AX_EW_MAX_PIVOTS-1]=pivot;
     }

   void BuildPivots(const MqlRates &rates[],const int count)
     {
      ResetPivots();
      if(count<(2*AX_EW_FRACTAL_WING+5))
         return;

      SAxEwPivot last;
      bool haveLast=false;

      // rates[] must be series-indexed: [0] is the newest CLOSED bar.
      // Decreasing index walks forward in chronological time.
      for(int i=count-1-AX_EW_FRACTAL_WING;i>=AX_EW_FRACTAL_WING;i--)
        {
         bool swingHigh=true;
         bool swingLow=true;
         for(int w=1;w<=AX_EW_FRACTAL_WING;w++)
           {
            // Strict comparisons reject tied plateaus instead of selecting
            // an arbitrary pivot inside an equal-high/equal-low cluster.
            if(rates[i].high<=rates[i-w].high || rates[i].high<=rates[i+w].high)
               swingHigh=false;
            if(rates[i].low>=rates[i-w].low || rates[i].low>=rates[i+w].low)
               swingLow=false;
           }
         // A wide-range/flat bar can satisfy both tests. It is ambiguous,
         // so it must not be forced into either side of the pivot sequence.
         if(swingHigh==swingLow)
            continue;

         SAxEwPivot candidate;
         candidate.time=rates[i].time;
         candidate.isHigh=swingHigh;
         candidate.price=(swingHigh ? rates[i].high : rates[i].low);

         if(!haveLast)
           {
            last=candidate;
            haveLast=true;
            continue;
           }

         if(candidate.isHigh==last.isHigh)
           {
            bool moreExtreme=(candidate.isHigh ?
                              candidate.price>last.price :
                              candidate.price<last.price);
            if(moreExtreme)
               last=candidate;
            continue;
           }

         PushPivot(last);
         last=candidate;
        }

      if(haveLast)
         PushPivot(last);
     }

   double SafeRatio(const double numerator,const double denominator) const
     {
      if(!MathIsValidNumber(numerator) || !MathIsValidNumber(denominator) ||
         MathAbs(denominator)<=1e-12)
         return(0.0);
      return(numerator/denominator);
     }

   bool ClassifyCorrection(SAxElliottWaveResult &out)
     {
      if(m_pivotCount<4)
         return(false);

      int b=m_pivotCount-4;
      SAxEwPivot a0=m_pivots[b];
      SAxEwPivot a1=m_pivots[b+1];
      SAxEwPivot a2=m_pivots[b+2];
      SAxEwPivot a3=m_pivots[b+3];

      bool bearish=(a0.isHigh && !a1.isHigh && a2.isHigh && !a3.isHigh);
      bool bullish=(!a0.isHigh && a1.isHigh && !a2.isHigh && a3.isHigh);
      if(!bearish && !bullish)
         return(false);

      double legA=0.0,legB=0.0,legC=0.0;
      bool valid=false;
      if(bearish)
        {
         legA=a0.price-a1.price;
         legB=a2.price-a1.price;
         legC=a2.price-a3.price;
         valid=(legA>0.0 && legB>0.0 && legC>0.0 &&
                a2.price<a0.price && a2.price>a1.price &&
                a3.price<a1.price);
        }
      else
        {
         legA=a1.price-a0.price;
         legB=a1.price-a2.price;
         legC=a3.price-a2.price;
         valid=(legA>0.0 && legB>0.0 && legC>0.0 &&
                a2.price>a0.price && a2.price<a1.price &&
                a3.price>a1.price);
        }

      if(!valid)
         return(false);

      double bRetracement=SafeRatio(legB,legA);
      double cExtension=SafeRatio(legC,legA);
      // Broad plausibility bounds only. These do not prove an orthodox zigzag,
      // flat, or triangle; the output is explicitly a corrective candidate.
      if(bRetracement<0.10 || bRetracement>1.20 ||
         cExtension<0.25 || cExtension>3.00)
         return(false);

      out.classification=AX_EW_CORRECTIVE_CANDIDATE;
      out.structurallyValid=true;
      out.waveNumber=3;
      out.waveBRetracement=bRetracement;
      out.waveCExtension=cExtension;
      out.invalidationPrice=a0.price;
      out.objectivePrice=a3.price;
      out.structureTime=a3.time;
      out.confidence=55.0;
      if(bRetracement>=0.382 && bRetracement<=0.886)
         out.confidence+=10.0;
      if(cExtension>=0.618 && cExtension<=1.618)
         out.confidence+=10.0;
      out.reason="ABC corrective candidate; subtype and larger-degree context remain unconfirmed";
      return(true);
     }

public:
                     CElliottWaveMatrix(void)
     {
      ResetPivots();
     }

   // Caller supplies CopyRates(symbol, timeframe, 1, lookback, rates).
   // This deliberately excludes the still-forming bar and avoids hidden I/O.
   bool Analyze(const MqlRates &rates[],const int count,SAxElliottWaveResult &out)
     {
      ZeroMemory(out);
      out.classification=AX_EW_UNCERTAIN;
      out.reason="Insufficient confirmed swing structure";

      // Enforce the indexing contract instead of silently reading a
      // chronological array as though index zero were the newest bar.
      if(!ArrayGetAsSeries(rates))
        {
         out.reason="Input rates must be series-indexed with the newest closed bar at index zero";
         return(false);
        }
      if(count<=0 || count>ArraySize(rates))
        {
         out.reason="Invalid rates count; requested count exceeds supplied array bounds";
         return(false);
        }

      BuildPivots(rates,count);
      out.pivotCount=m_pivotCount;

      if(m_pivotCount<6)
         return(ClassifyCorrection(out));

      // Evaluate the latest six alternating pivots as a candidate 1-2-3-4-5.
      int b=m_pivotCount-6;
      SAxEwPivot p0=m_pivots[b];
      SAxEwPivot p1=m_pivots[b+1];
      SAxEwPivot p2=m_pivots[b+2];
      SAxEwPivot p3=m_pivots[b+3];
      SAxEwPivot p4=m_pivots[b+4];
      SAxEwPivot p5=m_pivots[b+5];

      bool alternating=(p0.isHigh!=p1.isHigh &&
                        p1.isHigh!=p2.isHigh &&
                        p2.isHigh!=p3.isHigh &&
                        p3.isHigh!=p4.isHigh &&
                        p4.isHigh!=p5.isHigh);
      if(!alternating)
        {
         if(ClassifyCorrection(out))
            return(true);
         out.reason="Latest pivots do not form an alternating sequence or a plausible ABC candidate";
         return(false);
        }

      double w1=0.0,w2=0.0,w3=0.0,w4=0.0,w5=0.0;
      bool bullish=(!p0.isHigh && p1.isHigh && !p2.isHigh &&
                    p3.isHigh && !p4.isHigh && p5.isHigh);
      bool bearish=(p0.isHigh && !p1.isHigh && p2.isHigh &&
                    !p3.isHigh && p4.isHigh && !p5.isHigh);

      if(bullish)
        {
         w1=p1.price-p0.price;
         w2=p1.price-p2.price;
         w3=p3.price-p2.price;
         w4=p3.price-p4.price;
         w5=p5.price-p4.price;

         bool rules=(w1>0.0 && w2>=0.0 && w3>0.0 && w4>=0.0 && w5>0.0 &&
                     p2.price>p0.price && p3.price>p1.price &&
                     p4.price>p1.price && w3>=MathMin(w1,w5));
         if(!rules)
           {
            if(ClassifyCorrection(out))
               return(true);
            out.reason="Bullish impulse candidate failed structural rules; no plausible ABC candidate was confirmed";
            return(false);
           }

         out.classification=AX_EW_BULLISH_IMPULSE;
         out.wave2Retracement=SafeRatio(w2,w1);
         out.wave3Extension=SafeRatio(w3,w1);
         out.wave4Retracement=SafeRatio(w4,w3);
         out.wave5Extension=SafeRatio(w5,w1);
         out.invalidationPrice=p0.price;
         out.objectivePrice=p5.price;
        }
      else if(bearish)
        {
         w1=p0.price-p1.price;
         w2=p2.price-p1.price;
         w3=p2.price-p3.price;
         w4=p4.price-p3.price;
         w5=p4.price-p5.price;

         bool rules=(w1>0.0 && w2>=0.0 && w3>0.0 && w4>=0.0 && w5>0.0 &&
                     p2.price<p0.price && p3.price<p1.price &&
                     p4.price<p1.price && w3>=MathMin(w1,w5));
         if(!rules)
           {
            if(ClassifyCorrection(out))
               return(true);
            out.reason="Bearish impulse candidate failed structural rules; no plausible ABC candidate was confirmed";
            return(false);
           }

         out.classification=AX_EW_BEARISH_IMPULSE;
         out.wave2Retracement=SafeRatio(w2,w1);
         out.wave3Extension=SafeRatio(w3,w1);
         out.wave4Retracement=SafeRatio(w4,w3);
         out.wave5Extension=SafeRatio(w5,w1);
         out.invalidationPrice=p0.price;
         out.objectivePrice=p5.price;
        }
      else
        {
         if(ClassifyCorrection(out))
            return(true);
         out.reason="Neither a valid five-wave impulse nor a plausible ABC candidate was confirmed";
         return(false);
        }

      out.structurallyValid=true;
      out.waveNumber=5;
      out.structureTime=p5.time;

      // Confidence is a transparent structural-quality score, not a probability.
      double confidence=60.0;
      if(out.wave2Retracement>=0.382 && out.wave2Retracement<=0.786)
         confidence+=10.0;
      if(out.wave3Extension>=1.0)
         confidence+=10.0;
      if(out.wave4Retracement>=0.236 && out.wave4Retracement<=0.500)
         confidence+=10.0;
      if(out.wave5Extension>=0.382)
         confidence+=10.0;
      out.confidence=MathMin(100.0,confidence);
      out.reason="Structurally valid five-wave impulse candidate; Fibonacci ratios are descriptive filters";
      return(true);
     }

   int PivotCount(void) const { return(m_pivotCount); }
  };

#endif // AX_ELLIOTTWAVEMATRIX_MQH
//+------------------------------------------------------------------+
