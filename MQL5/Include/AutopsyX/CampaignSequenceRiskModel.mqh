//+------------------------------------------------------------------+
//| CampaignSequenceRiskModel.mqh                                    |
//| Conservative full-sequence exposure and margin preflight model.   |
//| Calculation only. No sizing authority and no order submission.   |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_CAMPAIGNSEQUENCERISKMODEL_MQH
#define AX_CAMPAIGNSEQUENCERISKMODEL_MQH

struct SAxCampaignSequenceLevel
  {
   int      levelIndex;
   double   volume;
   double   adverseLossMoney;
   double   executionCostMoney;
   double   cumulativeStressedMarginMoney;
   double   cumulativeExposureMoney;
  };

struct SAxCampaignSequencePolicy
  {
   string   accountCurrency;
   string   symbol;
   string   campaignId;
   int      maximumApprovedDepth;
   bool     marketSnapshotKnown;
   bool     contractMetadataKnown;
   bool     adverseLossModelKnown;
   bool     executionCostModelKnown;
   bool     stressedMarginModelKnown;
   bool     exposureModelKnown;
   double   campaignRiskCeilingMoney;
   double   portfolioRemainingRiskMoney;
   double   campaignExposureCeilingMoney;
   double   portfolioExposureCeilingMoney;
   double   availableMarginMoney;
   double   marginReserveMoney;
  };

struct SAxCampaignSequenceDecision
  {
   bool     valid;
   bool     approved;
   int      evaluatedDepth;
   double   cumulativeVolume;
   double   cumulativeAdverseLossMoney;
   double   cumulativeExecutionCostMoney;
   double   totalStressedLossMoney;
   double   peakStressedMarginMoney;
   double   peakCumulativeExposureMoney;
   double   remainingCampaignRiskMoney;
   double   remainingPortfolioRiskMoney;
   string   rejectionReason;
  };

class CCampaignSequenceRiskModel
  {
private:
   bool ValidNonNegative(const double value) const
     {
      return(MathIsValidNumber(value) && value>=0.0);
     }

   void Reject(SAxCampaignSequenceDecision &decision,const string reason) const
     {
      decision.valid=false;
      decision.approved=false;
      decision.rejectionReason=reason;
     }

public:
                     CCampaignSequenceRiskModel(void) {}

   // Every level must already contain symbol-specific monetary loss,
   // execution-cost, stressed-margin and exposure estimates. This class
   // validates and aggregates the complete sequence; it does not invent
   // those estimates or infer missing values as zero.
   bool Evaluate(const SAxCampaignSequencePolicy &policy,
                 const SAxCampaignSequenceLevel &levels[],
                 SAxCampaignSequenceDecision &decision) const
     {
      decision.valid=false;
      decision.approved=false;
      decision.evaluatedDepth=0;
      decision.cumulativeVolume=0.0;
      decision.cumulativeAdverseLossMoney=0.0;
      decision.cumulativeExecutionCostMoney=0.0;
      decision.totalStressedLossMoney=0.0;
      decision.peakStressedMarginMoney=0.0;
      decision.peakCumulativeExposureMoney=0.0;
      decision.remainingCampaignRiskMoney=0.0;
      decision.remainingPortfolioRiskMoney=0.0;
      decision.rejectionReason="UNSET";

      if(policy.accountCurrency=="" || policy.symbol=="" ||
         policy.campaignId=="" || policy.maximumApprovedDepth<=0 ||
         ArraySize(levels)<=0 || ArraySize(levels)>policy.maximumApprovedDepth)
        {
         Reject(decision,"INVALID_CAMPAIGN_IDENTITY_OR_SEQUENCE_DEPTH");
         return(false);
        }

      if(!policy.marketSnapshotKnown || !policy.contractMetadataKnown ||
         !policy.adverseLossModelKnown || !policy.executionCostModelKnown ||
         !policy.stressedMarginModelKnown || !policy.exposureModelKnown)
        {
         Reject(decision,"CAMPAIGN_SEQUENCE_INPUT_UNKNOWN");
         return(false);
        }

      if(!ValidNonNegative(policy.campaignRiskCeilingMoney) ||
         !ValidNonNegative(policy.portfolioRemainingRiskMoney) ||
         !ValidNonNegative(policy.campaignExposureCeilingMoney) ||
         !ValidNonNegative(policy.portfolioExposureCeilingMoney) ||
         !ValidNonNegative(policy.availableMarginMoney) ||
         !ValidNonNegative(policy.marginReserveMoney) ||
         policy.campaignRiskCeilingMoney<=0.0 ||
         policy.portfolioRemainingRiskMoney<=0.0 ||
         policy.campaignExposureCeilingMoney<=0.0 ||
         policy.portfolioExposureCeilingMoney<=0.0 ||
         policy.availableMarginMoney<=0.0)
        {
         Reject(decision,"CAMPAIGN_SEQUENCE_POLICY_OR_CAPACITY_INVALID");
         return(false);
        }

      double cumulativeVolume=0.0;
      double adverseLoss=0.0;
      double executionCost=0.0;
      double peakMargin=0.0;
      double peakExposure=0.0;

      for(int i=0;i<ArraySize(levels);i++)
        {
         const SAxCampaignSequenceLevel level=levels[i];
         if(level.levelIndex!=i || !MathIsValidNumber(level.volume) ||
            level.volume<=0.0 ||
            !ValidNonNegative(level.adverseLossMoney) ||
            !ValidNonNegative(level.executionCostMoney) ||
            !ValidNonNegative(level.cumulativeStressedMarginMoney) ||
            !ValidNonNegative(level.cumulativeExposureMoney) ||
            level.cumulativeStressedMarginMoney<=0.0 ||
            level.cumulativeExposureMoney<=0.0)
           {
            Reject(decision,"CAMPAIGN_SEQUENCE_LEVEL_INVALID_OR_OUT_OF_ORDER");
            return(false);
           }

         cumulativeVolume+=level.volume;
         adverseLoss+=level.adverseLossMoney;
         executionCost+=level.executionCostMoney;
         peakMargin=MathMax(peakMargin,level.cumulativeStressedMarginMoney);
         peakExposure=MathMax(peakExposure,level.cumulativeExposureMoney);

         if(!MathIsValidNumber(cumulativeVolume) ||
            !MathIsValidNumber(adverseLoss) ||
            !MathIsValidNumber(executionCost) ||
            !MathIsValidNumber(peakMargin) ||
            !MathIsValidNumber(peakExposure))
           {
            Reject(decision,"CAMPAIGN_SEQUENCE_AGGREGATE_NONFINITE");
            return(false);
           }
        }

      double totalLoss=adverseLoss+executionCost;
      double riskCeiling=MathMin(policy.campaignRiskCeilingMoney,
                                 policy.portfolioRemainingRiskMoney);
      double exposureCeiling=MathMin(policy.campaignExposureCeilingMoney,
                                     policy.portfolioExposureCeilingMoney);
      double usableMargin=policy.availableMarginMoney-policy.marginReserveMoney;

      decision.evaluatedDepth=ArraySize(levels);
      decision.cumulativeVolume=cumulativeVolume;
      decision.cumulativeAdverseLossMoney=adverseLoss;
      decision.cumulativeExecutionCostMoney=executionCost;
      decision.totalStressedLossMoney=totalLoss;
      decision.peakStressedMarginMoney=peakMargin;
      decision.peakCumulativeExposureMoney=peakExposure;
      decision.remainingCampaignRiskMoney=MathMax(
         0.0,policy.campaignRiskCeilingMoney-totalLoss);
      decision.remainingPortfolioRiskMoney=MathMax(
         0.0,policy.portfolioRemainingRiskMoney-totalLoss);
      decision.valid=true;

      if(!MathIsValidNumber(totalLoss) || !MathIsValidNumber(riskCeiling) ||
         !MathIsValidNumber(exposureCeiling) || !MathIsValidNumber(usableMargin))
        {
         Reject(decision,"CAMPAIGN_SEQUENCE_FINAL_AGGREGATE_INVALID");
         return(false);
        }
      if(totalLoss>riskCeiling)
        {
         Reject(decision,"CAMPAIGN_SEQUENCE_EXCEEDS_ANTIBLOW_RISK_CAPACITY");
         return(false);
        }
      if(peakExposure>exposureCeiling)
        {
         Reject(decision,"CAMPAIGN_SEQUENCE_EXCEEDS_EXPOSURE_CEILING");
         return(false);
        }
      if(usableMargin<=0.0 || peakMargin>usableMargin)
        {
         Reject(decision,"CAMPAIGN_SEQUENCE_EXCEEDS_STRESSED_MARGIN_CAPACITY");
         return(false);
        }

      decision.approved=true;
      decision.rejectionReason="";
      return(true);
     }
  };

#endif // AX_CAMPAIGNSEQUENCERISKMODEL_MQH
