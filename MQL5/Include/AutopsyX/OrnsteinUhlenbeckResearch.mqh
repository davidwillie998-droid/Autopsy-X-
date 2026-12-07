//+------------------------------------------------------------------+
//|                                OrnsteinUhlenbeckResearch.mqh      |
//| AUTOPSY X: observational OU fit for supplied equilibrium residuals|
//| No price handles, indicators, orders, or trade-permission authority|
//+------------------------------------------------------------------+
#property strict
#ifndef AX_ORNSTEIN_UHLENBECK_RESEARCH_MQH
#define AX_ORNSTEIN_UHLENBECK_RESEARCH_MQH

enum ENUM_AX_OU_STATE
  {
   AX_OU_INSUFFICIENT_DATA = 0,
   AX_OU_NOT_MEAN_REVERTING,
   AX_OU_WEAK_FIT,
   AX_OU_MEAN_REVERTING
  };

struct SAxOUResult
  {
   ENUM_AX_OU_STATE state;
   int sampleCount;
   double autoregressiveCoefficient;
   double intercept;
   double equilibrium;
   double residualStdDev;
   double stationaryStdDev;
   double meanReversionSpeed;
   double halfLifeSeconds;
   double currentZScore;
   double rSquared;
   double firstHalfBeta;
   double secondHalfBeta;
   double betaDrift;
   string reason;
  };

class COrnsteinUhlenbeckResearch
  {
private:
   int m_minSamples;
   double m_minRSquared;
   double m_maxBetaDrift;

   bool EstimateBeta(const double &observations[],const int startIndex,
                     const int pairCount,double &beta) const
     {
      beta=0.0;
      if(startIndex<0 || pairCount<3 ||
         startIndex+pairCount>=ArraySize(observations))
         return(false);
      double meanX=0.0,meanY=0.0;
      for(int i=0;i<pairCount;i++)
        {
         meanX+=observations[startIndex+i];
         meanY+=observations[startIndex+i+1];
        }
      meanX/=(double)pairCount;
      meanY/=(double)pairCount;
      double varianceX=0.0,covariance=0.0;
      for(int i=0;i<pairCount;i++)
        {
         const double dx=observations[startIndex+i]-meanX;
         const double dy=observations[startIndex+i+1]-meanY;
         varianceX+=dx*dx;
         covariance+=dx*dy;
        }
      if(!MathIsValidNumber(varianceX) || varianceX<=1.0e-12)
         return(false);
      beta=covariance/varianceX;
      return(MathIsValidNumber(beta));
     }

   void Reset(SAxOUResult &out) const
     {
      out.state=AX_OU_INSUFFICIENT_DATA;
      out.sampleCount=0;
      out.autoregressiveCoefficient=0.0;
      out.intercept=0.0;
      out.equilibrium=0.0;
      out.residualStdDev=0.0;
      out.stationaryStdDev=0.0;
      out.meanReversionSpeed=0.0;
      out.halfLifeSeconds=0.0;
      out.currentZScore=0.0;
      out.rSquared=0.0;
      out.firstHalfBeta=0.0;
      out.secondHalfBeta=0.0;
      out.betaDrift=0.0;
      out.reason="OU_DATA_INSUFFICIENT";
     }

public:
   COrnsteinUhlenbeckResearch(void)
     {
      m_minSamples=30;
      m_minRSquared=0.20;
      m_maxBetaDrift=0.20;
     }

   bool Configure(const int minSamples,const double minRSquared,
                  const double maxBetaDrift=0.20)
     {
      if(minSamples<30 || minSamples>2048 ||
         !MathIsValidNumber(minRSquared) ||
         minRSquared<0.0 || minRSquared>1.0 ||
         !MathIsValidNumber(maxBetaDrift) ||
         maxBetaDrift<=0.0 || maxBetaDrift>1.0)
         return(false);
      m_minSamples=minSamples;
      m_minRSquared=minRSquared;
      m_maxBetaDrift=maxBetaDrift;
      return(true);
     }

   // observations[] must be oldest-to-newest, equally spaced, closed-bar
   // equilibrium residuals from an existing engine, not raw price guesses.
   bool Evaluate(const double &observations[],const double intervalSeconds,
                 SAxOUResult &out) const
     {
      Reset(out);
      const int count=ArraySize(observations);
      if(count<m_minSamples || count>2048 ||
         !MathIsValidNumber(intervalSeconds) || intervalSeconds<=0.0)
         return(false);

      for(int i=0;i<count;i++)
        {
         if(!MathIsValidNumber(observations[i]))
           {
            out.reason="OU_NONFINITE_OBSERVATION";
            return(false);
           }
        }

      const int pairs=count-1;
      double meanX=0.0,meanY=0.0;
      for(int i=0;i<pairs;i++)
        {
         meanX+=observations[i];
         meanY+=observations[i+1];
        }
      meanX/=(double)pairs;
      meanY/=(double)pairs;

      double varianceX=0.0,covariance=0.0;
      for(int i=0;i<pairs;i++)
        {
         const double dx=observations[i]-meanX;
         const double dy=observations[i+1]-meanY;
         varianceX+=dx*dx;
         covariance+=dx*dy;
        }
      if(!MathIsValidNumber(varianceX) || varianceX<=1.0e-12)
        {
         out.reason="OU_ZERO_OR_NEAR_ZERO_VARIANCE";
         return(false);
        }

      const double beta=covariance/varianceX;
      const double alpha=meanY-beta*meanX;
      if(!MathIsValidNumber(beta) || !MathIsValidNumber(alpha))
        {
         out.reason="OU_INVALID_REGRESSION";
         return(false);
        }

      double sse=0.0,sst=0.0;
      for(int i=0;i<pairs;i++)
        {
         const double predicted=alpha+beta*observations[i];
         const double residual=observations[i+1]-predicted;
         const double centered=observations[i+1]-meanY;
         sse+=residual*residual;
         sst+=centered*centered;
        }
      if(!MathIsValidNumber(sse) || !MathIsValidNumber(sst) || sst<=1.0e-12)
        {
         out.reason="OU_INVALID_RESIDUAL_VARIANCE";
         return(false);
        }

      const double rSquared=1.0-sse/sst;
      const int firstHalfPairs=pairs/2;
      const int secondHalfPairs=pairs-firstHalfPairs;
      if(!EstimateBeta(observations,0,firstHalfPairs,out.firstHalfBeta) ||
         !EstimateBeta(observations,firstHalfPairs,secondHalfPairs,out.secondHalfBeta))
        {
         out.reason="OU_SPLIT_WINDOW_ESTIMATE_FAILED";
         return(false);
        }
      out.betaDrift=MathAbs(out.secondHalfBeta-out.firstHalfBeta);
      out.sampleCount=count;
      out.autoregressiveCoefficient=beta;
      out.intercept=alpha;
      out.rSquared=MathMax(0.0,MathMin(1.0,rSquared));
      out.residualStdDev=MathSqrt(sse/(double)(pairs-2));

      // A stationary discrete AR(1) fit requires 0 < beta < 1.
      // beta <= 0 implies oscillatory/non-OU dynamics; beta >= 1 is
      // non-stationary or explosive. Both are rejected, not forced to fit.
      if(beta<=0.0 || beta>=1.0)
        {
         out.state=AX_OU_NOT_MEAN_REVERTING;
         out.reason="OU_AR_COEFFICIENT_OUTSIDE_STATIONARY_RANGE";
         return(true);
        }

      out.equilibrium=alpha/(1.0-beta);
      out.stationaryStdDev=out.residualStdDev/MathSqrt(1.0-beta*beta);
      out.meanReversionSpeed=-MathLog(beta)/intervalSeconds;
      out.halfLifeSeconds=MathLog(2.0)/out.meanReversionSpeed;
      if(out.stationaryStdDev<=0.0 ||
         !MathIsValidNumber(out.equilibrium) ||
         !MathIsValidNumber(out.stationaryStdDev) ||
         !MathIsValidNumber(out.meanReversionSpeed) ||
         !MathIsValidNumber(out.halfLifeSeconds))
        {
         out.reason="OU_ESTIMATE_NUMERICALLY_INVALID";
         return(false);
        }

      out.currentZScore=(observations[count-1]-out.equilibrium)/out.stationaryStdDev;
      if(!MathIsValidNumber(out.currentZScore))
        {
         out.reason="OU_ZSCORE_INVALID";
         return(false);
        }

      if(out.rSquared<m_minRSquared)
        {
         out.state=AX_OU_WEAK_FIT;
         out.reason="OU_FIT_QUALITY_BELOW_THRESHOLD";
         return(true);
        }

      // A pooled AR(1) coefficient can conceal a regime change. Keep the
      // result observational and downgrade fits whose two chronological
      // half-window estimates disagree beyond the configured tolerance.
      if(out.firstHalfBeta<=0.0 || out.firstHalfBeta>=1.0 ||
         out.secondHalfBeta<=0.0 || out.secondHalfBeta>=1.0 ||
         out.betaDrift>m_maxBetaDrift)
        {
         out.state=AX_OU_WEAK_FIT;
         out.reason="OU_PARAMETER_INSTABILITY_ACROSS_SAMPLE_HALVES";
         return(true);
        }

      out.state=AX_OU_MEAN_REVERTING;
      out.reason="OU_STATIONARY_AR1_FIT_AND_SPLIT_STABILITY_ACCEPTED";
      return(true);
     }
  };

#endif // AX_ORNSTEIN_UHLENBECK_RESEARCH_MQH
