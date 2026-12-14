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
      input.stressedExecutionCapacityKnown=false;
      input.concentrationCapacityKnown=false;
      input.openStopRiskKnown=false;
      input.pendingStopRiskKnown=false;
      input.reservedStopRiskKnown=false;
      input.dailyLossCapacityMoney=0.0;
      input.weeklyLossCapacityMoney=0.0;
      input.peakDrawdownCapacityMoney=0.0;
      input.stressedExecutionCapacityMoney=0.0;
      input.concentrationCapacityMoney=0.0;
      input.openStopRiskMoney=0.0;
      input.pendingStopRiskMoney=0.0;
      input.reservedStopRiskMoney=0.0;
     }

public:
                     CAdaptiveSurvivalCapacity(void) {}

   // Captures only values with existing, auditable account-currency producers.
   // A true return means the observed subset was collected, NOT that a complete
   // survival budget is approved. Stress and concentration deliberately remain
   // unknown until dedicated monetary producers and policies are validated.
   bool CaptureKnownSources(CRiskEngine &risk,CAdaptiveFlipEngine &afe,
                            CAccountRiskCalculator &accountRisk,
                            CDistributedRiskCoordinator &coordinator,
                            const bool requireDistributedReservations,
                            const int maximumAgeSeconds,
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
      // No source currently produces a calibrated monetary stress reserve or
      // a policy-backed monetary concentration allowance. Keep both unknown.
      input.stressedExecutionCapacityKnown=false;
      input.concentrationCapacityKnown=false;

      if(!input.dailyCapacityKnown || !input.weeklyCapacityKnown ||
         !input.peakDrawdownCapacityKnown || !input.openStopRiskKnown ||
         !input.pendingStopRiskKnown || !input.reservedStopRiskKnown)
        {
         reason="ONE_OR_MORE_EXISTING_SURVIVAL_SOURCES_UNAVAILABLE";
         return(false);
        }

      reason="PARTIAL_SURVIVAL_INPUTS_CAPTURED_STRESS_AND_CONCENTRATION_UNAVAILABLE";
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
      double &grossCapacityMoney,string &reason) const
     {
      grossCapacityMoney=0.0;
      SAxSurvivalBudgetInput input;
      if(!CaptureKnownSources(risk,afe,accountRisk,coordinator,
                              requireDistributedReservations,maximumAgeSeconds,
                              input,reason))
         return(false);

      // Broker-backed LIVE entries and pyramid additions require every
      // independently measured capacity source. The partial collector remains
      // available for analysis, paper planning and post-fill reconciliation,
      // but missing stress/concentration policies must never authorize new risk.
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
      double &reservedRiskMoney,string &reason,\n       const bool requireCompletePolicy=false) const
     {
      grossCapacityMoney=0.0;
      remainingNewRiskMoney=0.0;
      reservedRiskMoney=0.0;
      SAxSurvivalBudgetInput input;
      if(!CaptureKnownSources(risk,afe,accountRisk,coordinator,
                              requireDistributedReservations,maximumAgeSeconds,
                              input,reason))
         return(false);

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
