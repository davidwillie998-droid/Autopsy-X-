//+------------------------------------------------------------------+
//|                                      HasbrouckImpact.mqh          |
//|  Bounded bivariate VAR for quote returns and inferred signed flow|
//|  Research/diagnostic only. Never grants trade or sizing authority.|
//+------------------------------------------------------------------+
#property strict
#ifndef AX_HASBROUCKIMPACT_MQH
#define AX_HASBROUCKIMPACT_MQH

#include "Defs.mqh"
#include "MarketData.mqh"

#define AX_HF_VAR_LAGS       5
#define AX_HF_MAX_SAMPLES    128
#define AX_HF_MIN_OBS        40
#define AX_HF_REGRESSORS     (1+(2*AX_HF_VAR_LAGS))
#define AX_HF_IRF_HORIZON    12

struct SAxHasbrouckSnapshot
  {
   bool   available;
   int    sampleCount;
   int    observationCount;
   int    lagOrder;
   ulong  sourceSequence;
   double immediateImpactPoints;
   double cumulativeImpactPoints12;
   double meanSampleVolume;
   string volumeEvidence;
   string reason;
  };

class CHasbrouckImpact
  {
private:
   SAxHasbrouckSnapshot m_snapshot;
   ulong                m_lastSequence;
   int                  m_ticksSinceFit;

   void ResetSnapshot(const string reason)
     {
      m_snapshot.available=false;
      m_snapshot.sampleCount=0;
      m_snapshot.observationCount=0;
      m_snapshot.lagOrder=AX_HF_VAR_LAGS;
      m_snapshot.sourceSequence=0;
      m_snapshot.immediateImpactPoints=0.0;
      m_snapshot.cumulativeImpactPoints12=0.0;
      m_snapshot.meanSampleVolume=0.0;
      m_snapshot.volumeEvidence="UNAVAILABLE";
      m_snapshot.reason=reason;
     }

   bool SolveLinear(double &matrix[],double &rhs[],double &solution[],
                    const int dimension) const
     {
      if(dimension<=0 || dimension>AX_HF_REGRESSORS)
         return(false);

      double augmented[AX_HF_REGRESSORS*(AX_HF_REGRESSORS+1)];
      ArrayInitialize(augmented,0.0);
      for(int row=0;row<dimension;row++)
        {
         for(int col=0;col<dimension;col++)
            augmented[row*(dimension+1)+col]=matrix[row*dimension+col];
         augmented[row*(dimension+1)+dimension]=rhs[row];
        }

      for(int pivot=0;pivot<dimension;pivot++)
        {
         int bestRow=pivot;
         double bestValue=MathAbs(augmented[pivot*(dimension+1)+pivot]);
         for(int row=pivot+1;row<dimension;row++)
           {
            double candidate=MathAbs(augmented[row*(dimension+1)+pivot]);
            if(candidate>bestValue)
              {
               bestValue=candidate;
               bestRow=row;
              }
           }
         if(!MathIsValidNumber(bestValue) || bestValue<1.0e-12)
            return(false);

         if(bestRow!=pivot)
           {
            for(int col=pivot;col<=dimension;col++)
              {
               double swap=augmented[pivot*(dimension+1)+col];
               augmented[pivot*(dimension+1)+col]=augmented[bestRow*(dimension+1)+col];
               augmented[bestRow*(dimension+1)+col]=swap;
              }
           }

         double divisor=augmented[pivot*(dimension+1)+pivot];
         if(!MathIsValidNumber(divisor) || MathAbs(divisor)<1.0e-12)
            return(false);
         for(int col=pivot;col<=dimension;col++)
            augmented[pivot*(dimension+1)+col]/=divisor;

         for(int row=0;row<dimension;row++)
           {
            if(row==pivot) continue;
            double factor=augmented[row*(dimension+1)+pivot];
            for(int col=pivot;col<=dimension;col++)
               augmented[row*(dimension+1)+col]-=
                  factor*augmented[pivot*(dimension+1)+col];
           }
        }

      for(int row=0;row<dimension;row++)
        {
         solution[row]=augmented[row*(dimension+1)+dimension];
         if(!MathIsValidNumber(solution[row]))
            return(false);
        }
      return(true);
     }

   bool FitEquation(const double &design[],const double &target[],
                    const int observations,const int equation,
                    double &coefficients[]) const
     {
      if(observations<AX_HF_MIN_OBS || equation<0 || equation>1)
         return(false);

      double normal[AX_HF_REGRESSORS*AX_HF_REGRESSORS];
      double rhs[AX_HF_REGRESSORS];
      double solution[AX_HF_REGRESSORS];
      ArrayInitialize(normal,0.0);
      ArrayInitialize(rhs,0.0);
      ArrayInitialize(solution,0.0);

      for(int row=0;row<observations;row++)
        {
         double y=target[equation*AX_HF_MAX_SAMPLES+row];
         if(!MathIsValidNumber(y)) return(false);
         for(int a=0;a<AX_HF_REGRESSORS;a++)
           {
            double xa=design[row*AX_HF_REGRESSORS+a];
            if(!MathIsValidNumber(xa)) return(false);
            rhs[a]+=xa*y;
            for(int b=0;b<AX_HF_REGRESSORS;b++)
               normal[a*AX_HF_REGRESSORS+b]+=
                  xa*design[row*AX_HF_REGRESSORS+b];
           }
        }

      // Small ridge term stabilizes near-collinear lag matrices without
      // pretending that an under-sampled or singular fit is informative.
      for(int diagonal=1;diagonal<AX_HF_REGRESSORS;diagonal++)
         normal[diagonal*AX_HF_REGRESSORS+diagonal]+=1.0e-8;

      if(!SolveLinear(normal,rhs,solution,AX_HF_REGRESSORS))
         return(false);

      for(int i=0;i<AX_HF_REGRESSORS;i++)
         coefficients[equation*AX_HF_REGRESSORS+i]=solution[i];
      return(true);
     }

   bool Fit(const CMarketData &md)
     {
      ResetSnapshot("INSUFFICIENT_OR_INVALID_TICK_HISTORY");
      const int sampleCount=(int)MathMin(AX_HF_MAX_SAMPLES,md.Count());
      if(sampleCount<AX_HF_MIN_OBS+AX_HF_VAR_LAGS+1 || md.Point()<=0.0)
         return(false);

      SAxTick ticks[AX_HF_MAX_SAMPLES];
      double meanVolume=0.0;
      long volumeSamples=0;
      int realVolumeSamples=0;
      int brokerVolumeSamples=0;
      int tickCountSamples=0;

      for(int i=0;i<sampleCount;i++)
        {
         int back=sampleCount-1-i;
         if(!md.GetSample(back,ticks[i]) ||
            !MathIsValidNumber(ticks[i].mid) || ticks[i].mid<=0.0 ||
            !MathIsValidNumber(ticks[i].volume) || ticks[i].volume<0 ||
            !MathIsValidNumber(ticks[i].spreadPts) || ticks[i].spreadPts<0.0)
            {
             ResetSnapshot("INVALID_TICK_SAMPLE");
             return(false);
            }
         meanVolume+=(double)ticks[i].volume;
         volumeSamples++;
         if(ticks[i].volumeSource==AX_VOLUME_SOURCE_REAL) realVolumeSamples++;
         else if(ticks[i].volumeSource==AX_VOLUME_SOURCE_TICK_VOLUME) brokerVolumeSamples++;
         else if(ticks[i].volumeSource==AX_VOLUME_SOURCE_TICK_COUNT) tickCountSamples++;
        }

      if(volumeSamples<=0 || meanVolume<=0.0)
        {
         ResetSnapshot("NO_USABLE_VOLUME_OBSERVATIONS");
         return(false);
        }
      meanVolume/=(double)volumeSamples;

      double returns[AX_HF_MAX_SAMPLES];
      double signedFlow[AX_HF_MAX_SAMPLES];
      ArrayInitialize(returns,0.0);
      ArrayInitialize(signedFlow,0.0);
      double returnVariance=0.0;
      double flowVariance=0.0;

      for(int i=1;i<sampleCount;i++)
        {
         returns[i]=(ticks[i].mid-ticks[i-1].mid)/md.Point();
         signedFlow[i]=(double)ticks[i].dir*(double)ticks[i].volume/meanVolume;
         signedFlow[i]=MathMax(-5.0,MathMin(5.0,signedFlow[i]));
         if(!MathIsValidNumber(returns[i]) || !MathIsValidNumber(signedFlow[i]))
           {
            ResetSnapshot("NONFINITE_RETURN_OR_FLOW");
            return(false);
           }
         returnVariance+=returns[i]*returns[i];
         flowVariance+=signedFlow[i]*signedFlow[i];
        }
      if(returnVariance<1.0e-10 || flowVariance<1.0e-10)
        {
         ResetSnapshot("INSUFFICIENT_RETURN_OR_FLOW_VARIATION");
         return(false);
        }

      const int observations=sampleCount-AX_HF_VAR_LAGS;
      if(observations<AX_HF_MIN_OBS)
        {
         ResetSnapshot("INSUFFICIENT_VAR_OBSERVATIONS");
         return(false);
        }

      double design[AX_HF_MAX_SAMPLES*AX_HF_REGRESSORS];
      double target[2*AX_HF_MAX_SAMPLES];
      double coefficients[2*AX_HF_REGRESSORS];
      ArrayInitialize(design,0.0);
      ArrayInitialize(target,0.0);
      ArrayInitialize(coefficients,0.0);

      for(int row=0;row<observations;row++)
        {
         int t=row+AX_HF_VAR_LAGS;
         design[row*AX_HF_REGRESSORS]=1.0; // Intercept, no deterministic trend.
         for(int lag=1;lag<=AX_HF_VAR_LAGS;lag++)
           {
            int offset=1+((lag-1)*2);
            design[row*AX_HF_REGRESSORS+offset]=returns[t-lag];
            design[row*AX_HF_REGRESSORS+offset+1]=signedFlow[t-lag];
           }
         target[row]=returns[t];
         target[AX_HF_MAX_SAMPLES+row]=signedFlow[t];
        }

      if(!FitEquation(design,target,observations,0,coefficients) ||
         !FitEquation(design,target,observations,1,coefficients))
        {
         ResetSnapshot("VAR_ESTIMATION_SINGULAR_OR_INVALID");
         return(false);
        }

      // Orthogonalized unit signed-flow innovation: flow receives a unit
      // shock and return receives zero contemporaneous shock. The recursive
      // response is an approximate diagnostic, not a structural causal claim.
      double responseReturn[AX_HF_IRF_HORIZON+1];
      double responseFlow[AX_HF_IRF_HORIZON+1];
      ArrayInitialize(responseReturn,0.0);
      ArrayInitialize(responseFlow,0.0);
      responseFlow[0]=1.0;
      double cumulativeImpact=0.0;

      for(int horizon=1;horizon<=AX_HF_IRF_HORIZON;horizon++)
        {
         double nextReturn=0.0;
         double nextFlow=0.0;
         for(int lag=1;lag<=AX_HF_VAR_LAGS;lag++)
           {
            int prior=horizon-lag;
            if(prior<0) continue;
            int offset=1+((lag-1)*2);
            nextReturn+=coefficients[offset]*responseReturn[prior]+
                        coefficients[offset+1]*responseFlow[prior];
            nextFlow+=coefficients[AX_HF_REGRESSORS+offset]*responseReturn[prior]+
                      coefficients[AX_HF_REGRESSORS+offset+1]*responseFlow[prior];
           }
         if(!MathIsValidNumber(nextReturn) || !MathIsValidNumber(nextFlow))
           {
            ResetSnapshot("INVALID_IMPULSE_RESPONSE");
            return(false);
           }
         responseReturn[horizon]=nextReturn;
         responseFlow[horizon]=nextFlow;
         cumulativeImpact+=nextReturn;
        }

      m_snapshot.available=true;
      m_snapshot.sampleCount=sampleCount;
      m_snapshot.observationCount=observations;
      m_snapshot.lagOrder=AX_HF_VAR_LAGS;
      m_snapshot.sourceSequence=ticks[sampleCount-1].sequence;
      m_snapshot.immediateImpactPoints=responseReturn[1];
      m_snapshot.cumulativeImpactPoints12=cumulativeImpact;
      m_snapshot.meanSampleVolume=meanVolume;
      if(realVolumeSamples==sampleCount) m_snapshot.volumeEvidence="REAL_VOLUME_WITH_QUOTE_DIRECTION";
      else if(brokerVolumeSamples==sampleCount) m_snapshot.volumeEvidence="BROKER_TICK_VOLUME_WITH_QUOTE_DIRECTION";
      else if(tickCountSamples==sampleCount) m_snapshot.volumeEvidence="TICK_COUNT_PROXY_WITH_QUOTE_DIRECTION";
      else m_snapshot.volumeEvidence="MIXED_VOLUME_PROVENANCE_WITH_QUOTE_DIRECTION";
      m_snapshot.reason="OBSERVATIONAL_VAR_FIT";
      return(true);
     }

public:
                     CHasbrouckImpact(void)
     {
      m_lastSequence=0;
      m_ticksSinceFit=0;
      ResetSnapshot("NOT_INITIALIZED");
     }

   // Call once after CMarketData::OnTickUpdate accepted a genuinely new tick.
   // Refit every four accepted ticks to bound per-tick CPU cost.
   bool Update(const CMarketData &md)
     {
      SAxTick latest;
      if(md.Count()<=0 || !md.GetSample(0,latest) || latest.sequence==0)
        {
         ResetSnapshot("LATEST_TICK_UNAVAILABLE");
         return(false);
        }
      if(latest.sequence==m_lastSequence)
         return(m_snapshot.available);
      m_lastSequence=latest.sequence;
      m_ticksSinceFit++;
      if(m_ticksSinceFit<4)
         return(m_snapshot.available);
      m_ticksSinceFit=0;
      return(Fit(md));
     }

   void Snapshot(SAxHasbrouckSnapshot &out) const { out=m_snapshot; }
   bool Available(void) const { return(m_snapshot.available); }
  };

#endif // AX_HASBROUCKIMPACT_MQH
