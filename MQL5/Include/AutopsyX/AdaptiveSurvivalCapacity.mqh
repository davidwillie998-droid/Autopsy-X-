//+------------------------------------------------------------------+
//| AdaptiveSurvivalCapacity.mqh                                     |
//| Captures independently measured account-currency survival inputs. |
//| Partial capture is diagnostic only until every policy source exists.|
//+------------------------------------------------------------------+
#property strict
#ifndef AX_ADAPTIVESURVIVALCAPACITY_MQH
#define AX_ADAPTIVESURVIVALCAPACITY_MQH

#include "RiskEngine.mqh"
#include "AdaptiveFlipEngine.mqh"
#include "AccountRiskCalculator.mqh"
#include "DistributedRiskCoordinator.mqh"
#include "AccountSurvivalBudget.mqh"

class CAdaptiveSurvivalCapacity
  {
private:
   void Reset(SAxSurvivalBudgetInput &input) const
     {
      input.accountCurrency="";
      input.equity=0.0;
      input.capturedAt=0;
      input.maximumAgeSeconds=0;
      input.dailyCapacityKnown=false;
      input.weeklyCapacityKnown=false;
      input.peakDrawdownCapacityKnown=false;
      input.stressedExecutionReserveKnown=false;
      input.concentrationReserveKnown=false;
      input.openStopRiskKnown=false;
      input.pendingStopRiskKnown=false;
      input.reservedStopRiskKnown=false;
      input.dailyLossCapacityMoney=0.0;
      input.weeklyLossCapacityMoney=0.0;
      input.peakDrawdownCapacityMoney=0.0;
      input.stressedExecutionReserveMoney=0.0;
      input.concentrationReserveMoney=0.0;
      input.openStopRiskMoney=0.0;
      input.pendingStopRiskMoney=0.0;
      input.reservedStopRiskMoney=0.0;
     }

public:
                     CAdaptiveSurvivalCapacity(void) {}

   // Captures only values with existing, auditable account-currency producers.
   // A true return means the observed subset was collected, NOT that a complete
   // survival budget is approved. Concentration is known only after a valid
   // synchronized portfolio stress sample (or verified flat exposure). Execution
   // stress is bound separately to the exact final candidate volume and currency.
   bool CaptureKnownSources(CRiskEngine &risk,CAdaptiveFlipEngine &afe,
                            CAccountRiskCalculator &accountRisk,
                            CDistributedRiskCoordinator &coordinator,
                            const bool requireDistributedReservations,
                            const int maximumAgeSeconds,
                            const ENUM_TIMEFRAMES concentrationTimeframe,
                            const int concentrationLookbackBars,
                            const int concentrationMinimumSamples,
                            SAxSurvivalBudgetInput &input,string &reason) const
     {
      Reset(input);
      reason="";

      if(maximumAgeSeconds<=0)
        {
         reason="INVALID_SURVIVAL_SNAPSHOT_MAXIMUM_AGE";
         return(false);
        }

      datetime captured=TimeCurrent();
      string currency=AccountInfoString(ACCOUNT_CURRENCY);
      double equity=AccountInfoDouble(ACCOUNT_EQUITY);
      if(currency=="" || !MathIsValidNumber(equity) || equity<=0.0 || captured<=0)
        {
         reason="ACCOUNT_CURRENCY_EQUITY_OR_CLOCK_UNAVAILABLE";
         return(false);
        }

      input.accountCurrency=currency;
      input.equity=equity;
      input.maximumAgeSeconds=maximumAgeSeconds;

      double daily=0.0;
      if(risk.RemainingDailyLossCapacityMoney(daily) &&
         MathIsValidNumber(daily) && daily>=0.0)
        {
         input.dailyLossCapacityMoney=daily;
         input.dailyCapacityKnown=true;
        }

      double weekly=0.0;
      if(risk.RemainingWeeklyLossCapacityMoney(weekly) &&
         MathIsValidNumber(weekly) && weekly>=0.0)
        {
         input.weeklyLossCapacityMoney=weekly;
         input.weeklyCapacityKnown=true;
        }

      double drawdown=0.0;
      if(afe.RemainingDrawdownCapacityMoney(drawdown) &&
         MathIsValidNumber(drawdown) && drawdown>=0.0)
        {
         input.peakDrawdownCapacityMoney=drawdown;
         input.peakDrawdownCapacityKnown=true;
        }

      SAxAccountRiskSnapshot exposure;
      bool initialExposureRead=accountRisk.ScanExposure(exposure) && exposure.exposureKnown &&
         MathIsValidNumber(exposure.equity) && exposure.equity>0.0 &&
         MathIsValidNumber(exposure.openStopRiskMoney) && exposure.openStopRiskMoney>=0.0 &&
         MathIsValidNumber(exposure.pendingStopRiskMoney) && exposure.pendingStopRiskMoney>=0.0;
      if(initialExposureRead)
        {
         double liveEquity=AccountInfoDouble(ACCOUNT_EQUITY);
         double tolerance=MathMax(0.01,exposure.equity*0.00000001);
         if(MathIsValidNumber(liveEquity) && liveEquity>0.0 &&
            MathAbs(liveEquity-exposure.equity)<=tolerance &&
            MathAbs(equity-exposure.equity)<=tolerance)
           {
            input.equity=exposure.equity;
            input.openStopRiskMoney=exposure.openStopRiskMoney;
            input.pendingStopRiskMoney=exposure.pendingStopRiskMoney;
            input.openStopRiskKnown=true;
            input.pendingStopRiskKnown=true;
           }
        }

      double reserved=0.0,remaining=0.0;
      int reservationCount=0;
      string reservationError="";
      bool initialReservationRead=!requireDistributedReservations;
      if(requireDistributedReservations)
         initialReservationRead=
            coordinator.ReservationSnapshot(reserved,remaining,reservationCount,reservationError) &&
            MathIsValidNumber(reserved) && reserved>=0.0 &&
            MathIsValidNumber(remaining) && remaining>=0.0 && reservationCount>=0;
      if(initialReservationRead)
        {
         // Use the gross active reservation total. Do not subtract the server's
         // remainingRiskMoney as well, or reservations would be deducted twice.
         input.reservedStopRiskMoney=reserved;
         input.reservedStopRiskKnown=true;
        }

      // Revalidate account, policy, broker exposure and distributed reservations.
      // A coherent timestamp alone is insufficient if positions or reservations
      // changed while the snapshot was assembled.
      string finalCurrency=AccountInfoString(ACCOUNT_CURRENCY);
      double finalEquity=AccountInfoDouble(ACCOUNT_EQUITY);
      datetime finalCaptured=TimeCurrent();
      double consistencyTolerance=MathMax(0.01,equity*0.000001);
      double finalDaily=0.0,finalWeekly=0.0,finalDrawdown=0.0;
      bool finalPolicyRead=
         risk.RemainingDailyLossCapacityMoney(finalDaily) &&
         risk.RemainingWeeklyLossCapacityMoney(finalWeekly) &&
         afe.RemainingDrawdownCapacityMoney(finalDrawdown);

      SAxAccountRiskSnapshot finalExposure;
      bool finalExposureRead=accountRisk.ScanExposure(finalExposure) &&
         finalExposure.exposureKnown &&
         MathIsValidNumber(finalExposure.equity) && finalExposure.equity>0.0 &&
         MathIsValidNumber(finalExposure.openStopRiskMoney) &&
         finalExposure.openStopRiskMoney>=0.0 &&
         MathIsValidNumber(finalExposure.pendingStopRiskMoney) &&
         finalExposure.pendingStopRiskMoney>=0.0;

      double finalReserved=0.0,finalRemaining=0.0;
      int finalReservationCount=0;
      string finalReservationError="";
      bool finalReservationRead=!requireDistributedReservations;
      if(requireDistributedReservations)
         finalReservationRead=coordinator.ReservationSnapshot(
            finalReserved,finalRemaining,finalReservationCount,finalReservationError) &&
            MathIsValidNumber(finalReserved) && finalReserved>=0.0 &&
            MathIsValidNumber(finalRemaining) && finalRemaining>=0.0 &&
            finalReservationCount>=0;

      if(finalCurrency!=currency || !MathIsValidNumber(finalEquity) ||
         finalEquity<=0.0 || finalCaptured<=0 ||
         finalCaptured<captured || finalCaptured-captured>maximumAgeSeconds ||
         MathAbs(finalEquity-equity)>consistencyTolerance ||
         !finalPolicyRead ||
         !MathIsValidNumber(finalDaily) || !MathIsValidNumber(finalWeekly) ||
         !MathIsValidNumber(finalDrawdown) ||
         MathAbs(finalDaily-daily)>consistencyTolerance ||
         MathAbs(finalWeekly-weekly)>consistencyTolerance ||
         MathAbs(finalDrawdown-drawdown)>consistencyTolerance ||
         !initialExposureRead || !finalExposureRead ||
         MathAbs(finalExposure.equity-exposure.equity)>consistencyTolerance ||
         MathAbs(finalExposure.openStopRiskMoney-exposure.openStopRiskMoney)>consistencyTolerance ||
         MathAbs(finalExposure.pendingStopRiskMoney-exposure.pendingStopRiskMoney)>consistencyTolerance ||
         finalExposure.positionCount!=exposure.positionCount ||
         finalExposure.pendingOrderCount!=exposure.pendingOrderCount ||
         !finalReservationRead ||
         MathAbs(finalReserved-reserved)>consistencyTolerance ||
         MathAbs(finalRemaining-remaining)>consistencyTolerance ||
         finalReservationCount!=reservationCount)
        {
         Reset(input);
         reason="ACCOUNT_POLICY_EXPOSURE_OR_RESERVATION_CHANGED_DURING_SURVIVAL_CAPTURE";
         return(false);
        }

      input.equity=finalEquity;
      input.capturedAt=finalCaptured;

      // Reserve the worst observed synchronized portfolio loss in account
      // currency. This is a measured historical loss claim, not a percentage
      // ceiling and not an available-capacity figure.
      double worstConcentrationLossMoney=0.0;
      double p95ConcentrationLossMoney=0.0;
      int concentrationSamples=0;
      string concentrationReason="";
      bool flatBrokerExposure=(initialExposureRead &&
         exposure.positionCount==0 && exposure.pendingOrderCount==0 &&
         input.reservedStopRiskKnown && input.reservedStopRiskMoney<=0.01);
      bool concentrationMeasured=false;
      if(flatBrokerExposure)
        {
         // No existing broker exposure or active reservation means there is
         // no portfolio concentration claim to reserve. Candidate risk is
         // measured separately after its final volume is known.
         concentrationMeasured=true;
         worstConcentrationLossMoney=0.0;
         p95ConcentrationLossMoney=0.0;
         concentrationSamples=0;
        }
      else
         concentrationMeasured=CaptureMonetaryConcentrationStress(
            accountRisk,coordinator,requireDistributedReservations,
            concentrationTimeframe,concentrationLookbackBars,
            concentrationMinimumSamples,worstConcentrationLossMoney,
            p95ConcentrationLossMoney,concentrationSamples,
            concentrationReason);
      if(concentrationMeasured &&
         MathIsValidNumber(worstConcentrationLossMoney) &&
         worstConcentrationLossMoney>=0.0 &&
         MathIsValidNumber(p95ConcentrationLossMoney) &&
         p95ConcentrationLossMoney>=0.0 &&
         (flatBrokerExposure || concentrationSamples>=concentrationMinimumSamples))
        {
         input.concentrationReserveMoney=worstConcentrationLossMoney;
         input.concentrationReserveKnown=true;
        }
      else
        {
         input.concentrationReserveMoney=0.0;
         input.concentrationReserveKnown=false;
        }

      // Execution stress stays unknown until exact final candidate volume is
      // bound to the same account snapshot. Never substitute zero.
      if(!input.dailyCapacityKnown || !input.weeklyCapacityKnown ||
         !input.peakDrawdownCapacityKnown || !input.openStopRiskKnown ||
         !input.pendingStopRiskKnown || !input.reservedStopRiskKnown)
        {
         reason="ONE_OR_MORE_EXISTING_SURVIVAL_SOURCES_UNAVAILABLE";
         return(false);
        }

      reason=input.concentrationReserveKnown
         ?"PARTIAL_SURVIVAL_INPUTS_CAPTURED_EXECUTION_STRESS_UNAVAILABLE"
         :"PARTIAL_SURVIVAL_INPUTS_CAPTURED_CONCENTRATION_OR_EXECUTION_STRESS_UNAVAILABLE";
      return(true);
     }

   // Produces account-currency historical concentration stress from the
   // complete broker exposure universe. Unresolved distributed reservations
   // are rejected because they cannot be assigned to a symbol/scenario without
   // exact durable intent attribution. This reports measured losses only; it
   // does not turn them into an available risk allowance.
   bool CaptureMonetaryConcentrationStress(
      CAccountRiskCalculator &accountRisk,
      CDistributedRiskCoordinator &coordinator,
      const bool requireDistributedReservations,
      const ENUM_TIMEFRAMES timeframe,const int lookbackBars,
      const int minimumSamples,
      double &worstHistoricalLossMoney,double &p95HistoricalLossMoney,
      int &sampleCount,string &reason) const
     {
      worstHistoricalLossMoney=0.0;
      p95HistoricalLossMoney=0.0;
      sampleCount=0;
      reason="UNSET";
      if(PeriodSeconds(timeframe)<=0 || minimumSamples<3 ||
         lookbackBars<minimumSamples+1)
        {
         reason="MONETARY_CONCENTRATION_SCENARIO_POLICY_INVALID";
         return(false);
        }

      if(requireDistributedReservations)
        {
         double reserved=0.0;
         int reservationCount=0,unattributedCount=0;
         bool allAttributed=false;
         string reservationError="";
         if(!coordinator.ReservationAttributionSnapshot(
               reserved,reservationCount,unattributedCount,
               allAttributed,reservationError) ||
            !MathIsValidNumber(reserved) || reserved<0.0 ||
            reservationCount<0 || unattributedCount<0 ||
            unattributedCount>reservationCount)
           {
            reason="MONETARY_CONCENTRATION_RESERVATION_DETAILS_UNKNOWN:"+
                   reservationError;
            return(false);
           }
         if(!allAttributed || unattributedCount>0)
           {
            reason="MONETARY_CONCENTRATION_UNATTRIBUTED_RESERVATIONS_BLOCK_CAPTURE";
            return(false);
           }
         if(reservationCount!=0 || reserved>0.01)
           {
            reason="MONETARY_CONCENTRATION_ATTRIBUTED_RESERVATIONS_STILL_REQUIRE_BROKER_INTENT_RECONCILIATION";
            return(false);
           }
        }

      string accountCurrency=AccountInfoString(ACCOUNT_CURRENCY);
      double equity=AccountInfoDouble(ACCOUNT_EQUITY);
      string symbols[];
      double sensitivities[];
      int positions=0,pendingOrders=0;
      string exposureReason="";
      if(!accountRisk.ScanMonetarySensitivities(
            symbols,sensitivities,positions,pendingOrders,
            accountCurrency,equity,exposureReason))
        {
         reason="MONETARY_CONCENTRATION_EXPOSURE_SCAN_FAILED:"+exposureReason;
         return(false);
        }
      if(ArraySize(symbols)<1 || ArraySize(symbols)!=ArraySize(sensitivities))
        {
         reason="MONETARY_CONCENTRATION_NO_VALUED_BROKER_EXPOSURE";
         return(false);
        }

      CPortfolioCorrelationEngine correlationEngine;
      datetime scenarioTimes[];
      double jointReturns[];
      SAxPortfolioCorrelationSnapshot correlationSnapshot;
      if(!correlationEngine.BuildJointReturns(
            symbols,timeframe,lookbackBars,minimumSamples,
            scenarioTimes,jointReturns,correlationSnapshot))
        {
         reason="MONETARY_CONCENTRATION_JOINT_HISTORY_FAILED:"+
                correlationSnapshot.reason;
         return(false);
        }

      // Re-scan the broker after history retrieval. Any exposure, account or
      // reservation change invalidates this scenario-to-money mapping.
      string finalSymbols[];
      double finalSensitivities[];
      int finalPositions=0,finalPendingOrders=0;
      string finalCurrency="";
      double finalEquity=0.0;
      string finalExposureReason="";
      if(!accountRisk.ScanMonetarySensitivities(
            finalSymbols,finalSensitivities,finalPositions,finalPendingOrders,
            finalCurrency,finalEquity,finalExposureReason))
        {
         reason="MONETARY_CONCENTRATION_FINAL_EXPOSURE_SCAN_FAILED:"+
                finalExposureReason;
         return(false);
        }
      if(finalCurrency!=accountCurrency ||
         MathAbs(finalEquity-equity)>MathMax(0.01,equity*0.000001) ||
         finalPositions!=positions || finalPendingOrders!=pendingOrders ||
         ArraySize(finalSymbols)!=ArraySize(symbols) ||
         ArraySize(finalSensitivities)!=ArraySize(sensitivities))
        {
         reason="MONETARY_CONCENTRATION_EXPOSURE_CHANGED_DURING_SCENARIO_BUILD";
         return(false);
        }
      for(int i=0;i<ArraySize(symbols);i++)
        {
         if(finalSymbols[i]!=symbols[i] ||
            !MathIsValidNumber(finalSensitivities[i]) ||
            MathAbs(finalSensitivities[i]-sensitivities[i])>
               MathMax(0.01,MathAbs(sensitivities[i])*0.000001))
           {
            reason="MONETARY_CONCENTRATION_SYMBOL_SENSITIVITY_CHANGED_DURING_CAPTURE";
            return(false);
           }
        }

      if(requireDistributedReservations)
        {
         double finalReserved=0.0;
         int finalReservationCount=0,finalUnattributedCount=0;
         bool finalAllAttributed=false;
         string finalReservationError="";
         if(!coordinator.ReservationAttributionSnapshot(
               finalReserved,finalReservationCount,finalUnattributedCount,
               finalAllAttributed,finalReservationError) ||
            !MathIsValidNumber(finalReserved) || finalReserved<0.0 ||
            finalReservationCount!=0 || finalUnattributedCount!=0 ||
            !finalAllAttributed || finalReserved>0.01)
           {
            reason="MONETARY_CONCENTRATION_RESERVATION_DETAILS_CHANGED_DURING_CAPTURE:"+
                   finalReservationError;
            return(false);
           }
        }

      if(!correlationEngine.EvaluateMonetaryJointLosses(
            symbols,scenarioTimes,jointReturns,sensitivities,true,
            minimumSamples,worstHistoricalLossMoney,
            p95HistoricalLossMoney,sampleCount,reason))
        {
         worstHistoricalLossMoney=0.0;
         p95HistoricalLossMoney=0.0;
         sampleCount=0;
         return(false);
        }
      reason="";
      return(true);
     }

   // Supplies the independently measured gross monetary budget to the
   // distributed ledger. This deliberately does not reject an over-budget
   // post-fill snapshot: the coordinator must receive it to settle and report
   // the actual broker exposure rather than strand an active reservation.
   bool CalculateGrossCapacityMoney(
      CRiskEngine &risk,CAdaptiveFlipEngine &afe,
      CAccountRiskCalculator &accountRisk,
      CDistributedRiskCoordinator &coordinator,
      const bool requireDistributedReservations,
      const int maximumAgeSeconds,
      double &grossCapacityMoney,string &reason,
      const ENUM_TIMEFRAMES concentrationTimeframe=PERIOD_M15,
      const int concentrationLookbackBars=64,
      const int concentrationMinimumSamples=32) const
     {
      grossCapacityMoney=0.0;
      SAxSurvivalBudgetInput input;
      if(!CaptureKnownSources(risk,afe,accountRisk,coordinator,
                              requireDistributedReservations,maximumAgeSeconds,
                              concentrationTimeframe,concentrationLookbackBars,
                              concentrationMinimumSamples,input,reason))
         return(false);

      if(!input.dailyCapacityKnown || !input.weeklyCapacityKnown ||
         !input.peakDrawdownCapacityKnown)
        {
         reason="GROSS_MONETARY_SURVIVAL_CAPACITY_UNAVAILABLE";
         return(false);
        }
      grossCapacityMoney=MathMin(input.dailyLossCapacityMoney,
                                 MathMin(input.weeklyLossCapacityMoney,
                                         input.peakDrawdownCapacityMoney));
      if(!MathIsValidNumber(grossCapacityMoney) || grossCapacityMoney<0.0)
        {
         grossCapacityMoney=0.0;
         reason="INVALID_GROSS_MONETARY_SURVIVAL_CAPACITY";
         return(false);
        }
      reason="";
      return(true);
     }

   // Uses only independently measured daily, weekly and peak-drawdown
   // monetary capacities. Broker exposure and distributed reservations are
   // deducted once here for sizing. The final account-risk gate rechecks the
   // same gross budget against a fresh broker snapshot before order submission.
   // No fixed percentage, position-count cap or invented concentration reserve
   // is introduced. Unknown source data still blocks the calculation.
   bool CalculateKnownRemainingRiskMoney(
      CRiskEngine &risk,CAdaptiveFlipEngine &afe,
      CAccountRiskCalculator &accountRisk,
      CDistributedRiskCoordinator &coordinator,
      const bool requireDistributedReservations,
      const int maximumAgeSeconds,
      double &grossCapacityMoney,double &remainingNewRiskMoney,
      double &reservedRiskMoney,string &reason,
       const bool requireCompletePolicy=false,
       const ENUM_TIMEFRAMES concentrationTimeframe=PERIOD_M15,
       const int concentrationLookbackBars=64,
       const int concentrationMinimumSamples=32,
       const bool executionReserveKnown=false,
       const double executionReserveMoney=0.0,
       const string executionReserveCurrency="") const
     {
      grossCapacityMoney=0.0;
      remainingNewRiskMoney=0.0;
      reservedRiskMoney=0.0;
      SAxSurvivalBudgetInput input;
      if(!CaptureKnownSources(risk,afe,accountRisk,coordinator,
                              requireDistributedReservations,maximumAgeSeconds,
                              concentrationTimeframe,concentrationLookbackBars,
                              concentrationMinimumSamples,input,reason))
         return(false);

      // Bind measured execution stress only when supplied for the exact
      // final normalized candidate volume and matching account currency.
      if(executionReserveKnown)
        {
         if(executionReserveCurrency=="" ||
            executionReserveCurrency!=input.accountCurrency ||
            !MathIsValidNumber(executionReserveMoney) ||
            executionReserveMoney<0.0)
           {
            reason="EXECUTION_STRESS_RESERVE_CURRENCY_OR_VALUE_INVALID";
            return(false);
           }
         input.stressedExecutionReserveMoney=executionReserveMoney;
         input.stressedExecutionReserveKnown=true;
        }
      else
        {
         input.stressedExecutionReserveMoney=0.0;
         input.stressedExecutionReserveKnown=false;
        }

      // Broker-backed LIVE entries and pyramid additions require every
      // independently measured capacity source. Partial capture remains
      // available for analysis, paper planning and post-fill reconciliation.
      if(requireCompletePolicy)
        {
         CAccountSurvivalBudget completeBudget;
         SAxSurvivalBudgetDecision completeDecision;
         if(!completeBudget.Calculate(input,completeDecision))
           {
            reason="COMPLETE_SURVIVAL_POLICY_REQUIRED:"+
                   completeDecision.rejectionReason;
            return(false);
           }
         grossCapacityMoney=completeDecision.grossSurvivalCapacityMoney;
         remainingNewRiskMoney=completeDecision.remainingNewRiskMoney;
         reservedRiskMoney=input.reservedStopRiskMoney;
         reason="";
         return(true);
        }
      if(!input.dailyCapacityKnown || !input.weeklyCapacityKnown ||
         !input.peakDrawdownCapacityKnown || !input.openStopRiskKnown ||
         !input.pendingStopRiskKnown || !input.reservedStopRiskKnown)
        {
         reason="KNOWN_MONETARY_SURVIVAL_INPUT_UNAVAILABLE";
         return(false);
        }

      grossCapacityMoney=MathMin(input.dailyLossCapacityMoney,
                                 MathMin(input.weeklyLossCapacityMoney,
                                         input.peakDrawdownCapacityMoney));
      reservedRiskMoney=input.reservedStopRiskMoney;
      double committedRisk=input.openStopRiskMoney+
                           input.pendingStopRiskMoney+reservedRiskMoney;
      if(!MathIsValidNumber(grossCapacityMoney) || grossCapacityMoney<0.0 ||
         !MathIsValidNumber(committedRisk) || committedRisk<0.0)
        {
         grossCapacityMoney=0.0;
         reservedRiskMoney=0.0;
         reason="INVALID_MONETARY_SURVIVAL_AGGREGATE";
         return(false);
        }
      if(committedRisk>grossCapacityMoney+0.01)
        {
         remainingNewRiskMoney=0.0;
         reason="EXISTING_EXPOSURE_EXCEEDS_ADAPTIVE_MONETARY_SURVIVAL_CAPACITY";
         return(false);
        }
      remainingNewRiskMoney=MathMax(0.0,grossCapacityMoney-committedRisk);
      if(!MathIsValidNumber(remainingNewRiskMoney))
        {
         grossCapacityMoney=0.0;
         remainingNewRiskMoney=0.0;
         reservedRiskMoney=0.0;
         reason="INVALID_REMAINING_MONETARY_SURVIVAL_CAPACITY";
         return(false);
        }
      reason="";
      return(true);
     }
  };

#endif // AX_ADAPTIVESURVIVALCAPACITY_MQH
