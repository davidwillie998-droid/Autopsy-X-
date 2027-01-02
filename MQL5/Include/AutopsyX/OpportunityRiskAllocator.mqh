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

      // AUTOPSY X is an opportunity-driven account-flipping system.
      // Once the complete upstream entry gate has produced a valid direction,
      // score, separation and confidence above their configured thresholds,
      // allocate the full remaining monetary survival capacity to this setup.
      // This is NOT a claim that 100% of equity is safe to lose: the supplied
      // capacity is already net of open, pending and reserved stop exposure,
      // and downstream hybrid sizing, broker volume, margin and execution
      // preflights remain mandatory.
      allocationFraction=1.0;
      reason="FULL_REMAINING_SURVIVAL_CAPACITY_ALLOCATED";
      return(true);
     }
  };

#endif // AX_OPPORTUNITYRISKALLOCATOR_MQH
