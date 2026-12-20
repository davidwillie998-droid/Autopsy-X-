//+------------------------------------------------------------------+
//| HybridLotSizeIntelligence.mqh                                    |
//| Opportunity-aware monetary lot allocation for FlipDemon Extreme. |
//| Pure sizing decision only. No order-send or position-management. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_HYBRIDLOTSIZEINTELLIGENCE_MQH
#define AX_HYBRIDLOTSIZEINTELLIGENCE_MQH

#include <AutopsyX/Defs.mqh>

// The survival policy must supply an already-approved monetary budget.
// This component never converts a fixed percentage into risk capacity.
struct SAxHybridLotRequest
  {
   string      symbol;
   ENUM_AX_DIR direction;
   double      entryPrice;
   double      stopPrice;
   double      survivalRiskBudgetMoney;
   double      opportunityScore;          // 0..100, independent evidence aggregate
   double      confidenceScore;           // 0..100, calibrated confidence
   double      minimumOpportunityScore;   // policy input, not hard-coded here
   double      minimumConfidenceScore;    // policy input, not hard-coded here
   double      grossRewardPerLotMoney;    // supplied by the strategy expectancy model
   double      allInCostPerLotMoney;      // spread + commission + swap; exclude execution-stress slippage
   double      executionStressCostPerLotMoney; // p95 adverse entry + exit cost from ExecutionStressEstimator
   double      minimumNetRewardRisk;      // policy input, after all-in costs
  };

struct SAxHybridLotDecision
  {
   bool        approved;
   double      equity;
   double      survivalRiskBudgetMoney;
   double      opportunityAllocationFactor;
   double      oneLotStopLossMoney;
   double      oneLotAllInRiskMoney;
   double      rawLots;
   double      normalizedLots;
   double      projectedStopRiskMoney;
   double      projectedTradingCostMoney;
   double      projectedAllInRiskMoney;
   double      projectedNetRewardMoney;
   double      projectedExecutionStressMoney;
   double      projectedNetRewardRisk;
   double      brokerVolumeMinimum;
   double      brokerVolumeMaximum;
   double      brokerVolumeStep;
   string      rejectionReason;
  };

class CHybridLotSizeIntelligence
  {
private:
   bool Valid(const double value) const
     {
      return(MathIsValidNumber(value));
     }

   int VolumeDigits(const double step) const
     {
      int digits=0;
      double scaled=step;
      while(MathAbs(scaled-MathRound(scaled))>1e-8 && digits<8)
        {
         scaled*=10.0;
         digits++;
        }
      return(digits);
     }

   double NormalizeDown(const double rawLots,const double minimum,
                        const double maximum,const double step) const
     {
      if(!Valid(rawLots) || !Valid(minimum) || !Valid(maximum) || !Valid(step) ||
         rawLots<=0.0 || minimum<=0.0 || maximum<minimum || step<=0.0 ||
         rawLots+1e-12<minimum)
         return(0.0);

      double bounded=MathMin(rawLots,maximum);
      double steps=MathFloor((bounded/step)+1e-10);
      double lots=NormalizeDouble(steps*step,VolumeDigits(step));
      if(lots+1e-12<minimum || lots>maximum+1e-12)
         return(0.0);
      return(lots);
     }

   void Reject(SAxHybridLotDecision &decision,const string reason) const
     {
      decision.approved=false;
      decision.normalizedLots=0.0;
      decision.projectedStopRiskMoney=0.0;
      decision.projectedTradingCostMoney=0.0;
      decision.projectedAllInRiskMoney=0.0;
      decision.projectedNetRewardMoney=0.0;
      decision.projectedExecutionStressMoney=0.0;
      decision.projectedNetRewardRisk=0.0;
      decision.rejectionReason=reason;
     }

public:
                     CHybridLotSizeIntelligence(void) {}

   // Calculates a single opportunity's volume from the monetary survival
   // allowance supplied by the account-survival authority. Opportunity quality
   // changes the share allocated, never the account's underlying risk capacity.
   // Broker metadata and OrderCalcProfit are read live for the requested symbol.
   bool              Calculate(const SAxHybridLotRequest &request,
                               SAxHybridLotDecision &decision) const
     {
      decision.approved=false;
      decision.equity=AccountInfoDouble(ACCOUNT_EQUITY);
      decision.survivalRiskBudgetMoney=request.survivalRiskBudgetMoney;
      decision.opportunityAllocationFactor=0.0;
      decision.oneLotStopLossMoney=0.0;
      decision.oneLotAllInRiskMoney=0.0;
      decision.rawLots=0.0;
      decision.normalizedLots=0.0;
      decision.projectedStopRiskMoney=0.0;
      decision.projectedTradingCostMoney=0.0;
      decision.projectedAllInRiskMoney=0.0;
      decision.projectedNetRewardMoney=0.0;
      decision.projectedExecutionStressMoney=0.0;
      decision.projectedNetRewardRisk=0.0;
      decision.brokerVolumeMinimum=0.0;
      decision.brokerVolumeMaximum=0.0;
      decision.brokerVolumeStep=0.0;
      decision.rejectionReason="UNSET";

      if(StringLen(request.symbol)==0 ||
         (request.direction!=AX_DIR_BUY && request.direction!=AX_DIR_SELL))
        {
         Reject(decision,"INVALID_SYMBOL_OR_DIRECTION");
         return(false);
        }
      if(!Valid(decision.equity) || decision.equity<=0.0 ||
         !Valid(request.survivalRiskBudgetMoney) || request.survivalRiskBudgetMoney<=0.0)
        {
         Reject(decision,"NO_VALID_SURVIVAL_RISK_BUDGET");
         return(false);
        }
      if(!Valid(request.entryPrice) || !Valid(request.stopPrice) ||
         request.entryPrice<=0.0 || request.stopPrice<=0.0 ||
         (request.direction==AX_DIR_BUY && request.stopPrice>=request.entryPrice) ||
         (request.direction==AX_DIR_SELL && request.stopPrice<=request.entryPrice))
        {
         Reject(decision,"INVALID_ENTRY_OR_PROTECTIVE_STOP");
         return(false);
        }
      if(!Valid(request.opportunityScore) || !Valid(request.confidenceScore) ||
         !Valid(request.minimumOpportunityScore) || !Valid(request.minimumConfidenceScore) ||
         request.opportunityScore<request.minimumOpportunityScore ||
         request.confidenceScore<request.minimumConfidenceScore ||
         request.opportunityScore<0.0 || request.opportunityScore>100.0 ||
         request.confidenceScore<0.0 || request.confidenceScore>100.0 ||
         request.minimumOpportunityScore<0.0 || request.minimumOpportunityScore>100.0 ||
         request.minimumConfidenceScore<0.0 || request.minimumConfidenceScore>100.0)
        {
         Reject(decision,"OPPORTUNITY_EVIDENCE_BELOW_POLICY_THRESHOLD");
         return(false);
        }
      if(!Valid(request.grossRewardPerLotMoney) ||
         !Valid(request.allInCostPerLotMoney) ||
         !Valid(request.executionStressCostPerLotMoney) ||
         !Valid(request.minimumNetRewardRisk) ||
         request.grossRewardPerLotMoney<=0.0 ||
         request.allInCostPerLotMoney<0.0 ||
         request.executionStressCostPerLotMoney<0.0 ||
         request.minimumNetRewardRisk<=0.0)
        {
         Reject(decision,"INVALID_EXPECTANCY_OR_COST_INPUT");
         return(false);
        }

      decision.brokerVolumeMinimum=SymbolInfoDouble(request.symbol,SYMBOL_VOLUME_MIN);
      decision.brokerVolumeMaximum=SymbolInfoDouble(request.symbol,SYMBOL_VOLUME_MAX);
      decision.brokerVolumeStep=SymbolInfoDouble(request.symbol,SYMBOL_VOLUME_STEP);
      if(!Valid(decision.brokerVolumeMinimum) ||
         !Valid(decision.brokerVolumeMaximum) ||
         !Valid(decision.brokerVolumeStep) ||
         decision.brokerVolumeMinimum<=0.0 ||
         decision.brokerVolumeMaximum<decision.brokerVolumeMinimum ||
         decision.brokerVolumeStep<=0.0)
        {
         Reject(decision,"BROKER_VOLUME_METADATA_UNAVAILABLE");
         return(false);
        }

      ENUM_ORDER_TYPE orderType=(request.direction==AX_DIR_BUY)?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
      double oneLotPnl=0.0;
      ResetLastError();
      if(!OrderCalcProfit(orderType,request.symbol,1.0,request.entryPrice,
                          request.stopPrice,oneLotPnl))
        {
         Reject(decision,StringFormat("ONE_LOT_STOP_CALCULATION_FAILED_%d",GetLastError()));
         return(false);
        }
      if(!Valid(oneLotPnl) || oneLotPnl>=0.0)
        {
         Reject(decision,"INVALID_ONE_LOT_STOP_LOSS");
         return(false);
        }
      decision.oneLotStopLossMoney=MathAbs(oneLotPnl);
      if(!Valid(decision.oneLotStopLossMoney) || decision.oneLotStopLossMoney<=0.0)
        {
         Reject(decision,"NON_POSITIVE_ONE_LOT_STOP_LOSS");
         return(false);
        }

      // The caller supplies the final opportunity-allocated monetary allowance.
      // Score and confidence above are eligibility gates only. Reapplying them
      // here would double-discount the same evidence and make the approved budget
      // depend on an inverse-budget workaround in the EA entry path.
      decision.opportunityAllocationFactor=1.0;
      if(!Valid(decision.opportunityAllocationFactor) ||
         decision.opportunityAllocationFactor<=0.0 ||
         decision.opportunityAllocationFactor>1.0)
        {
         Reject(decision,"INVALID_OPPORTUNITY_ALLOCATION_FACTOR");
         return(false);
        }

      double allocatedRiskMoney=request.survivalRiskBudgetMoney;
      if(!Valid(allocatedRiskMoney) || allocatedRiskMoney<=0.0)
        {
         Reject(decision,"ZERO_OPPORTUNITY_RISK_ALLOCATION");
         return(false);
        }

      // The survival allowance covers the complete loss at the protective stop,
      // including round-trip trading costs and the measured adverse-execution
      // stress. Sizing on stop loss alone would overstate usable capacity.
      decision.oneLotAllInRiskMoney=decision.oneLotStopLossMoney+
                                    request.allInCostPerLotMoney+
                                    request.executionStressCostPerLotMoney;
      if(!Valid(decision.oneLotAllInRiskMoney) ||
         decision.oneLotAllInRiskMoney<=0.0)
        {
         Reject(decision,"ONE_LOT_ALL_IN_RISK_INVALID");
         return(false);
        }

      decision.rawLots=allocatedRiskMoney/decision.oneLotAllInRiskMoney;
      if(!Valid(decision.rawLots) || decision.rawLots<=0.0)
        {
         Reject(decision,"INVALID_RAW_LOT_SIZE");
         return(false);
        }
      decision.normalizedLots=NormalizeDown(decision.rawLots,
                                            decision.brokerVolumeMinimum,
                                            decision.brokerVolumeMaximum,
                                            decision.brokerVolumeStep);
      if(decision.normalizedLots<=0.0)
        {
         Reject(decision,"MINIMUM_BROKER_VOLUME_EXCEEDS_APPROVED_RISK");
         return(false);
        }

      double stopPnl=0.0;
      if(!OrderCalcProfit(orderType,request.symbol,decision.normalizedLots,
                          request.entryPrice,request.stopPrice,stopPnl) ||
         !Valid(stopPnl) || stopPnl>=0.0)
        {
         Reject(decision,"FINAL_NORMALIZED_STOP_CALCULATION_FAILED");
         return(false);
        }
      decision.projectedStopRiskMoney=MathAbs(stopPnl);
      decision.projectedTradingCostMoney=request.allInCostPerLotMoney*
                                         decision.normalizedLots;
      decision.projectedExecutionStressMoney=request.executionStressCostPerLotMoney*
                                              decision.normalizedLots;
      decision.projectedAllInRiskMoney=decision.projectedStopRiskMoney+
                                       decision.projectedTradingCostMoney+
                                       decision.projectedExecutionStressMoney;
      if(!Valid(decision.projectedAllInRiskMoney) ||
         decision.projectedAllInRiskMoney>allocatedRiskMoney+0.01)
        {
         Reject(decision,"NORMALIZED_VOLUME_EXCEEDS_ALLOCATED_ALL_IN_RISK");
         return(false);
        }

      double netRewardPerLot=request.grossRewardPerLotMoney-
                             request.allInCostPerLotMoney-
                             request.executionStressCostPerLotMoney;
      if(!Valid(netRewardPerLot) || netRewardPerLot<=0.0)
        {
         Reject(decision,"ALL_IN_COSTS_ERASE_EXPECTED_REWARD");
         return(false);
        }
      decision.projectedNetRewardMoney=netRewardPerLot*decision.normalizedLots;
      decision.projectedNetRewardRisk=decision.projectedNetRewardMoney/
                                      decision.projectedAllInRiskMoney;
      if(!Valid(decision.projectedNetRewardRisk) ||
         decision.projectedNetRewardRisk<request.minimumNetRewardRisk)
        {
         Reject(decision,"NET_REWARD_RISK_BELOW_POLICY_THRESHOLD");
         return(false);
        }

      decision.approved=true;
      decision.rejectionReason="HYBRID_ALLOCATION_APPROVED_PENDING_PORTFOLIO_AND_MARGIN_GATES";
      return(true);
     }
  };

#endif // AX_HYBRIDLOTSIZEINTELLIGENCE_MQH
