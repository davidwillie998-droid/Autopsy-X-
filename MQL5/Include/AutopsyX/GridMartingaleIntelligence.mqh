//+------------------------------------------------------------------+
//| GridMartingaleIntelligence.mqh                                    |
//| Proposal-only grid spacing and bounded recovery-volume model.     |
//| No order submission and no independent risk authority.            |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_GRIDMARTINGALEINTELLIGENCE_MQH
#define AX_GRIDMARTINGALEINTELLIGENCE_MQH

struct SAxGridSpacingInput
  {
   string symbol;
   bool   volatilityKnown;
   bool   spreadCostKnown;
   bool   executionStressKnown;
   bool   structureKnown;
   double volatilityDistance;
   double spreadCostDistance;
   double executionStressDistance;
   double structuralMinimumDistance;
   double policyMaximumDistance;
  };

struct SAxGridSpacingDecision
  {
   bool   valid;
   double spacingDistance;
   string rejectionReason;
  };

struct SAxRecoveryVolumeInput
  {
   string symbol;
   bool   campaignValid;
   bool   fullSequenceReserved;
   bool   antiBlowApproved;
   bool   executionSnapshotKnown;
   double recoveryDeficitMoney;
   double netRecoveryContributionPerLotMoney;
   double survivalVolumeCeiling;
   double campaignRemainingVolume;
   double portfolioRemainingVolume;
   double brokerVolumeMinimum;
   double brokerVolumeMaximum;
   double brokerVolumeStep;
  };

struct SAxRecoveryVolumeDecision
  {
   bool   valid;
   double candidateVolume;
   double limitingVolume;
   double projectedRecoveryContributionMoney;
   string rejectionReason;
  };

class CGridMartingaleIntelligence
  {
private:
   bool ValidPositive(const double value) const
     {
      return(MathIsValidNumber(value) && value>0.0);
     }

   void RejectSpacing(SAxGridSpacingDecision &decision,const string reason) const
     {
      decision.valid=false;
      decision.spacingDistance=0.0;
      decision.rejectionReason=reason;
     }

   void RejectRecovery(SAxRecoveryVolumeDecision &decision,const string reason) const
     {
      decision.valid=false;
      decision.candidateVolume=0.0;
      decision.projectedRecoveryContributionMoney=0.0;
      decision.rejectionReason=reason;
     }

public:
                     CGridMartingaleIntelligence(void) {}

   // Distances are supplied in the symbol's price units by independently
   // validated volatility, spread, execution and structure producers.
   // The widest required distance wins. This class does not invent a
   // volatility multiplier or override the strategy's structural boundary.
   bool CalculateGridSpacing(const SAxGridSpacingInput &input,
                             SAxGridSpacingDecision &decision) const
     {
      decision.valid=false;
      decision.spacingDistance=0.0;
      decision.rejectionReason="UNSET";

      if(input.symbol=="")
        {
         RejectSpacing(decision,"GRID_SPACING_SYMBOL_MISSING");
         return(false);
        }
      if(!input.volatilityKnown || !input.spreadCostKnown ||
         !input.executionStressKnown || !input.structureKnown)
        {
         RejectSpacing(decision,"GRID_SPACING_SOURCE_UNKNOWN");
         return(false);
        }
      if(!ValidPositive(input.volatilityDistance) ||
         !ValidPositive(input.spreadCostDistance) ||
         !ValidPositive(input.executionStressDistance) ||
         !ValidPositive(input.structuralMinimumDistance) ||
         !ValidPositive(input.policyMaximumDistance))
        {
         RejectSpacing(decision,"GRID_SPACING_INPUT_INVALID");
         return(false);
        }

      double requiredDistance=MathMax(input.volatilityDistance,
                              MathMax(input.spreadCostDistance,
                              MathMax(input.executionStressDistance,
                                      input.structuralMinimumDistance)));
      if(!MathIsValidNumber(requiredDistance) ||
         requiredDistance>input.policyMaximumDistance)
        {
         RejectSpacing(decision,"GRID_SPACING_EXCEEDS_POLICY_OR_STRUCTURE_BOUNDARY");
         return(false);
        }

      decision.valid=true;
      decision.spacingDistance=requiredDistance;
      decision.rejectionReason="";
      return(true);
     }

   // Candidate recovery volume is derived from the modeled monetary deficit
   // and net recovery contribution per lot, then clipped by every supplied
   // ceiling. Anti-Blow must independently approve the exact complete
   // sequence and reservation before this proposal can be submitted.
   bool CalculateRecoveryVolume(const SAxRecoveryVolumeInput &input,
                                SAxRecoveryVolumeDecision &decision) const
     {
      decision.valid=false;
      decision.candidateVolume=0.0;
      decision.limitingVolume=0.0;
      decision.projectedRecoveryContributionMoney=0.0;
      decision.rejectionReason="UNSET";

      if(input.symbol=="")
        {
         RejectRecovery(decision,"RECOVERY_SYMBOL_MISSING");
         return(false);
        }
      if(!input.campaignValid)
        {
         RejectRecovery(decision,"RECOVERY_CAMPAIGN_INVALID");
         return(false);
        }
      if(!input.fullSequenceReserved)
        {
         RejectRecovery(decision,"RECOVERY_SEQUENCE_NOT_RESERVED");
         return(false);
        }
      if(!input.antiBlowApproved)
        {
         RejectRecovery(decision,"RECOVERY_ANTIBLOW_VETO_OR_NOT_APPROVED");
         return(false);
        }
      if(!input.executionSnapshotKnown)
        {
         RejectRecovery(decision,"RECOVERY_EXECUTION_SNAPSHOT_UNKNOWN");
         return(false);
        }
      if(!ValidPositive(input.recoveryDeficitMoney) ||
         !ValidPositive(input.netRecoveryContributionPerLotMoney) ||
         !ValidPositive(input.survivalVolumeCeiling) ||
         !ValidPositive(input.campaignRemainingVolume) ||
         !ValidPositive(input.portfolioRemainingVolume) ||
         !ValidPositive(input.brokerVolumeMinimum) ||
         !ValidPositive(input.brokerVolumeMaximum) ||
         !ValidPositive(input.brokerVolumeStep) ||
         input.brokerVolumeMaximum<input.brokerVolumeMinimum)
        {
         RejectRecovery(decision,"RECOVERY_VOLUME_OR_MONETARY_INPUT_INVALID");
         return(false);
        }

      double recoveryVolume=input.recoveryDeficitMoney/
                            input.netRecoveryContributionPerLotMoney;
      double limitingVolume=MathMin(input.survivalVolumeCeiling,
                            MathMin(input.campaignRemainingVolume,
                            MathMin(input.portfolioRemainingVolume,
                                    input.brokerVolumeMaximum)));
      if(!ValidPositive(recoveryVolume) || !ValidPositive(limitingVolume))
        {
         RejectRecovery(decision,"RECOVERY_CANDIDATE_OR_CEILING_INVALID");
         return(false);
        }

      double boundedVolume=MathMin(recoveryVolume,limitingVolume);
      double stepCount=MathFloor(boundedVolume/input.brokerVolumeStep);
      double normalizedVolume=stepCount*input.brokerVolumeStep;
      if(!ValidPositive(normalizedVolume) ||
         normalizedVolume<input.brokerVolumeMinimum ||
         normalizedVolume>input.brokerVolumeMaximum ||
         normalizedVolume>limitingVolume)
        {
         RejectRecovery(decision,"RECOVERY_VOLUME_BELOW_MINIMUM_OR_NOT_FEASIBLE");
         return(false);
        }

      double contribution=normalizedVolume*
                          input.netRecoveryContributionPerLotMoney;
      if(!MathIsValidNumber(contribution) || contribution<=0.0)
        {
         RejectRecovery(decision,"RECOVERY_CONTRIBUTION_INVALID");
         return(false);
        }

      decision.valid=true;
      decision.candidateVolume=normalizedVolume;
      decision.limitingVolume=limitingVolume;
      decision.projectedRecoveryContributionMoney=contribution;
      decision.rejectionReason="";
      return(true);
     }
  };

#endif // AX_GRIDMARTINGALEINTELLIGENCE_MQH
