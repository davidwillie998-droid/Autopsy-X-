//+------------------------------------------------------------------+
//|                                  ElliottWaveMultiTimeframe.mqh   |
//| Multi-timeframe Elliott evidence aggregation. Observational only. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_ELLIOTTWAVEMULTITIMEFRAME_MQH
#define AX_ELLIOTTWAVEMULTITIMEFRAME_MQH

#include <AutopsyX/ElliottWaveMatrix.mqh>

enum ENUM_AX_EW_MTF_BIAS
  {
   AX_EW_MTF_UNAVAILABLE = 0,
   AX_EW_MTF_NEUTRAL,
   AX_EW_MTF_BULLISH,
   AX_EW_MTF_BEARISH,
   AX_EW_MTF_CONFLICT
  };

struct SAxElliottWaveMultiTimeframeResult
  {
   SAxElliottWaveResult w1;
   SAxElliottWaveResult d1;
   SAxElliottWaveResult h4;
   SAxElliottWaveResult h1;
   SAxElliottWaveResult m15;
   ENUM_AX_EW_MTF_BIAS  bias;
   int                  availableFrames;
   int                  bullishFrames;
   int                  bearishFrames;
   int                  conflictingFrames;
   double               directionalAgreement;
   double               aggregateConfidence;
   bool                 conflict;
   string               reason;
  };

class CElliottWaveMultiTimeframe
  {
private:
   CElliottWaveMatrix m_w1;
   CElliottWaveMatrix m_d1;
   CElliottWaveMatrix m_h4;
   CElliottWaveMatrix m_h1;
   CElliottWaveMatrix m_m15;

   void SetUnavailable(SAxElliottWaveResult &out,const string label)
     {
      ZeroMemory(out);
      out.classification=AX_EW_UNCERTAIN;
      out.reason=label+" data unavailable or insufficient";
     }

   bool AnalyzeFrame(CElliottWaveMatrix &engine,
                     const MqlRates &rates[],
                     const int count,
                     const string label,
                     SAxElliottWaveResult &out)
     {
      if(count<=0)
        {
         SetUnavailable(out,label);
         return(false);
        }
      bool valid=engine.Analyze(rates,count,out);
      if(!valid && out.reason=="")
         out.reason=label+" structure uncertain";
      return(valid && out.structurallyValid);
     }

   int Direction(const SAxElliottWaveResult &frame) const
     {
      if(!frame.structurallyValid)
         return(0);
      if(frame.classification==AX_EW_BULLISH_IMPULSE)
         return(1);
      if(frame.classification==AX_EW_BEARISH_IMPULSE)
         return(-1);
      return(0);
     }

   void Aggregate(SAxElliottWaveMultiTimeframeResult &out)
     {
      int directions[5];
      directions[0]=Direction(out.w1);
      directions[1]=Direction(out.d1);
      directions[2]=Direction(out.h4);
      directions[3]=Direction(out.h1);
      directions[4]=Direction(out.m15);

      double confidenceSum=0.0;
      int confidenceCount=0;
      for(int i=0;i<5;i++)
        {
         if(directions[i]>0)
            out.bullishFrames++;
         else if(directions[i]<0)
            out.bearishFrames++;
         if(directions[i]!=0)
           {
            confidenceSum+=MathMax(0.0,MathMin(100.0,
                                (i==0 ? out.w1.confidence :
                                 i==1 ? out.d1.confidence :
                                 i==2 ? out.h4.confidence :
                                 i==3 ? out.h1.confidence : out.m15.confidence)));
            confidenceCount++;
           }
        }

      out.conflictingFrames=MathMin(out.bullishFrames,out.bearishFrames);
      out.conflict=(out.bullishFrames>0 && out.bearishFrames>0);
      int directionalFrames=out.bullishFrames+out.bearishFrames;
      if(directionalFrames==0)
        {
         out.bias=(out.availableFrames==0 ? AX_EW_MTF_UNAVAILABLE : AX_EW_MTF_NEUTRAL);
         out.directionalAgreement=0.0;
         out.aggregateConfidence=0.0;
         out.reason="No confirmed directional impulse; missing and corrective frames remain non-directional";
         return;
        }

      int dominant=MathMax(out.bullishFrames,out.bearishFrames);
      out.directionalAgreement=100.0*(double)dominant/(double)directionalFrames;
      out.aggregateConfidence=(confidenceCount>0 ? confidenceSum/(double)confidenceCount : 0.0);
      if(out.conflict)
        {
         out.bias=AX_EW_MTF_CONFLICT;
         out.aggregateConfidence*=out.directionalAgreement/100.0;
         out.reason="Timeframe impulse directions conflict; confidence reduced and no trade authority granted";
         return;
        }

      out.bias=(out.bullishFrames>0 ? AX_EW_MTF_BULLISH : AX_EW_MTF_BEARISH);
      out.reason="Directional impulse agreement is descriptive evidence only; no trade authority granted";
     }

public:
   bool Analyze(const MqlRates &w1Rates[],const int w1Count,
                const MqlRates &d1Rates[],const int d1Count,
                const MqlRates &h4Rates[],const int h4Count,
                const MqlRates &h1Rates[],const int h1Count,
                const MqlRates &m15Rates[],const int m15Count,
                SAxElliottWaveMultiTimeframeResult &out)
     {
      ZeroMemory(out);
      out.bias=AX_EW_MTF_UNAVAILABLE;

      // A timeframe counts as available only when its supplied closed-bar
      // history produces a structurally classifiable result. A non-empty
      // but insufficient buffer must not inflate coverage.
      bool w1Valid=AnalyzeFrame(m_w1,w1Rates,w1Count,"W1",out.w1);
      bool d1Valid=AnalyzeFrame(m_d1,d1Rates,d1Count,"D1",out.d1);
      bool h4Valid=AnalyzeFrame(m_h4,h4Rates,h4Count,"H4",out.h4);
      bool h1Valid=AnalyzeFrame(m_h1,h1Rates,h1Count,"H1",out.h1);
      bool m15Valid=AnalyzeFrame(m_m15,m15Rates,m15Count,"M15",out.m15);

      out.availableFrames=0;
      if(w1Valid) out.availableFrames++;
      if(d1Valid) out.availableFrames++;
      if(h4Valid) out.availableFrames++;
      if(h1Valid) out.availableFrames++;
      if(m15Valid) out.availableFrames++;

      Aggregate(out);
      return(out.availableFrames>0);
     }
  };

#endif // AX_ELLIOTTWAVEMULTITIMEFRAME_MQH
//+------------------------------------------------------------------+
