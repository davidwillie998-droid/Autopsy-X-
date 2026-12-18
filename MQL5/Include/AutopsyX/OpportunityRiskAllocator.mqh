//+------------------------------------------------------------------+
//| OpportunityRiskAllocator.mqh                                     |
//| Allocates a share of the live monetary survival capacity by setup |
//| quality. It never creates capacity or overrides account controls. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_OPPORTUNITYRISKALLOCATOR_MQH
#define AX_OPPORTUNITYRISKALLOCATOR_MQH
#include "Defs.mqh"

class COpportunityRiskAllocator
  {
public:
   bool Calculate(const SAxScore &score,double &allocationFraction,
                  string &reason) const
     {
      allocationFraction=0.0;
      reason="";
      if(score.action!=AX_DIR_BUY && score.action!=AX_DIR_SELL)
        {
         reason="NO_DIRECTIONAL_OPPORTUNITY";
         return(false);
        }

      double selectedScore=(score.action==AX_DIR_BUY)?score.buyScore:score.sellScore;
      if(!MathIsValidNumber(selectedScore) ||
         !MathIsValidNumber(score.scoreGap) ||
         !MathIsValidNumber(score.confidence) ||
         !MathIsValidNumber(score.minimumScoreToAct) ||
         !MathIsValidNumber(score.minimumGapToAct) ||
         selectedScore<score.minimumScoreToAct ||
         score.scoreGap<score.minimumGapToAct ||
         score.confidence<=0.0 || score.confidence>100.0)
        {
         reason="OPPORTUNITY_EVIDENCE_INVALID_OR_BELOW_ENTRY_THRESHOLD";
         return(false);
        }

      // Scores and confidence are evidence strengths, not win probabilities.
      // Allocation is a share of independently approved monetary capacity.
      // Confidence is weighted explicitly so a high directional score with
      // weak calibration cannot command an oversized share of the portfolio.
      double directionalStrength=AxClampD(selectedScore/100.0,0.0,1.0);
      double separationStrength=AxClampD(score.scoreGap/100.0,0.0,1.0);
      double confidenceStrength=AxClampD(score.confidence/100.0,0.0,1.0);

      double evidence=AxClampD(0.40*directionalStrength+
                               0.25*separationStrength+
                               0.35*confidenceStrength,0.0,1.0);
      allocationFraction=MathPow(evidence,1.15);
      allocationFraction=AxClampD(allocationFraction,0.0,1.0);
      if(!MathIsValidNumber(allocationFraction) || allocationFraction<=0.0)
        {
         allocationFraction=0.0;
         reason="OPPORTUNITY_ALLOCATION_NOT_POSITIVE";
         return(false);
        }
      reason="OPPORTUNITY_ALLOCATION_APPROVED";
      return(true);
     }
  };

#endif // AX_OPPORTUNITYRISKALLOCATOR_MQH
