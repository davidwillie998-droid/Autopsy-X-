//+------------------------------------------------------------------+
//| MeanReversionQualification.mqh                                    |
//| Statistical qualification only. No sizing or execution authority. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MEAN_REVERSION_QUALIFICATION_MQH
#define AX_MEAN_REVERSION_QUALIFICATION_MQH

#include "Defs.mqh"
#include "OrnsteinUhlenbeckResearch.mqh"

struct SAxMeanReversionDecision
  {
   bool qualified;
   ENUM_AX_DIR direction;
   double currentZScore;
   double estimatedHalfLifeBars;
   double estimatedNetEdgeZ;
   string reason;
  };

class CMeanReversionQualification
  {
private:
   double m_minAbsZ;
   double m_maxAbsZ;
   double m_minNetEdgeZ;
   double m_minRSquared;
   double m_maxBetaDrift;
   double m_minHalfLifeBars;
   double m_maxHalfLifeBars;
   int    m_maxSourceAgeSeconds;

   void Reset(SAxMeanReversionDecision &decision,const string reason) const
     {
      decision.qualified=false;
      decision.direction=AX_DIR_NONE;
      decision.currentZScore=0.0;
      decision.estimatedHalfLifeBars=0.0;
      decision.estimatedNetEdgeZ=0.0;
      decision.reason=reason;
     }

public:
   CMeanReversionQualification(void)
     {
      m_minAbsZ=1.50;
      m_maxAbsZ=4.00;
      m_minNetEdgeZ=0.50;
      m_minRSquared=0.20;
      m_maxBetaDrift=0.20;
      m_minHalfLifeBars=1.0;
      m_maxHalfLifeBars=48.0;
      m_maxSourceAgeSeconds=180;
     }

   bool Configure(const double minAbsZ,const double maxAbsZ,
                  const double minNetEdgeZ,const double minRSquared,
                  const double maxBetaDrift,const double minHalfLifeBars,
                  const double maxHalfLifeBars,const int maxSourceAgeSeconds)
     {
      if(!MathIsValidNumber(minAbsZ) || minAbsZ<=0.0 ||
         !MathIsValidNumber(maxAbsZ) || maxAbsZ<=minAbsZ ||
         !MathIsValidNumber(minNetEdgeZ) || minNetEdgeZ<0.0 ||
         !MathIsValidNumber(minRSquared) || minRSquared<0.0 ||
         minRSquared>1.0 ||
         !MathIsValidNumber(maxBetaDrift) || maxBetaDrift<=0.0 ||
         maxBetaDrift>1.0 ||
         !MathIsValidNumber(minHalfLifeBars) || minHalfLifeBars<=0.0 ||
         !MathIsValidNumber(maxHalfLifeBars) || maxHalfLifeBars<minHalfLifeBars ||
         maxSourceAgeSeconds<=0)
         return(false);

      m_minAbsZ=minAbsZ;
      m_maxAbsZ=maxAbsZ;
      m_minNetEdgeZ=minNetEdgeZ;
      m_minRSquared=minRSquared;
      m_maxBetaDrift=maxBetaDrift;
      m_minHalfLifeBars=minHalfLifeBars;
      m_maxHalfLifeBars=maxHalfLifeBars;
      m_maxSourceAgeSeconds=maxSourceAgeSeconds;
      return(true);
     }

   // This is a strategy-evidence filter, not an entry permission.
   // residualCostZ is the estimated round-trip execution cost expressed
   // in residual standard deviations. sourceBarTime must identify the
   // completed bar used by the OU estimator.
   bool Evaluate(const SAxOUResult &ou,const ENUM_AX_REGIME regime,
                 const double intervalSeconds,const double residualCostZ,
                 const datetime sourceBarTime,const datetime now,
                 SAxMeanReversionDecision &decision) const
     {
      Reset(decision,"MEAN_REVERSION_NOT_EVALUATED");

      if(regime!=AX_REGIME_RANGE && regime!=AX_REGIME_MEAN_REVERSION)
        {
         decision.reason="MEAN_REVERSION_REGIME_NOT_ALLOWED";
         return(false);
        }
      if(ou.state!=AX_OU_MEAN_REVERTING)
        {
         decision.reason="OU_MODEL_NOT_ACCEPTED";
         return(false);
        }
      if(!MathIsValidNumber(intervalSeconds) || intervalSeconds<=0.0 ||
         !MathIsValidNumber(residualCostZ) || residualCostZ<0.0 ||
         sourceBarTime<=0 || now<sourceBarTime)
        {
         decision.reason="MEAN_REVERSION_INPUT_STALE_OR_INVALID";
         return(false);
        }

      // MQL5 bar timestamps identify the bar OPEN, not its close. Permit
      // one full source interval plus the configured delivery tolerance.
      // A fixed 180-second ceiling would incorrectly reject every H1/H4
      // completed-bar observation once the next bar had started.
      const double maximumSourceAge=intervalSeconds+(double)m_maxSourceAgeSeconds;
      const double sourceAge=(double)(now-sourceBarTime);
      if(!MathIsValidNumber(maximumSourceAge) ||
         !MathIsValidNumber(sourceAge) ||
         sourceAge>maximumSourceAge)
        {
         decision.reason="MEAN_REVERSION_INPUT_STALE_OR_INVALID";
         return(false);
        }

      if(!MathIsValidNumber(ou.currentZScore) ||
         !MathIsValidNumber(ou.halfLifeSeconds) ||
         !MathIsValidNumber(ou.rSquared) ||
         !MathIsValidNumber(ou.betaDrift) ||
         !MathIsValidNumber(ou.autoregressiveCoefficient) ||
         ou.halfLifeSeconds<=0.0 ||
         ou.rSquared<0.0 || ou.rSquared>1.0 ||
         ou.betaDrift<0.0 ||
         ou.autoregressiveCoefficient<=0.0 ||
         ou.autoregressiveCoefficient>=1.0 ||
         ou.rSquared<m_minRSquared ||
         ou.betaDrift>m_maxBetaDrift)
        {
         decision.reason="MEAN_REVERSION_MODEL_QUALITY_REJECTED";
         return(false);
        }

      const double halfLifeBars=ou.halfLifeSeconds/intervalSeconds;
      const double absZ=MathAbs(ou.currentZScore);
      const double netEdgeZ=absZ-residualCostZ;
      if(!MathIsValidNumber(halfLifeBars) ||
         halfLifeBars<m_minHalfLifeBars ||
         halfLifeBars>m_maxHalfLifeBars)
        {
         decision.reason="MEAN_REVERSION_HALF_LIFE_OUT_OF_RANGE";
         return(false);
        }
      if(absZ<m_minAbsZ || absZ>m_maxAbsZ ||
         netEdgeZ<m_minNetEdgeZ)
        {
         decision.reason="MEAN_REVERSION_NET_EDGE_INSUFFICIENT";
         return(false);
        }

      decision.qualified=true;
      decision.direction=(ou.currentZScore>0.0 ? AX_DIR_SELL : AX_DIR_BUY);
      decision.currentZScore=ou.currentZScore;
      decision.estimatedHalfLifeBars=halfLifeBars;
      decision.estimatedNetEdgeZ=netEdgeZ;
      decision.reason="MEAN_REVERSION_STATISTICAL_QUALIFICATION_ONLY";
      return(true);
     }
  };

#endif // AX_MEAN_REVERSION_QUALIFICATION_MQH
