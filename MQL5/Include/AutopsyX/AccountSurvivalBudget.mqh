//+------------------------------------------------------------------+
//| AccountSurvivalBudget.mqh                                        |
//| Monetary survival envelope shared by every FlipDemon entry path. |
//| Pure calculation. No percentage ceiling and no order authority. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_ACCOUNTSURVIVALBUDGET_MQH
#define AX_ACCOUNTSURVIVALBUDGET_MQH

struct SAxSurvivalBudgetInput
  {
   string   accountCurrency;
   double   equity;
   datetime capturedAt;
   int      maximumAgeSeconds;
   bool     dailyCapacityKnown;
   bool     weeklyCapacityKnown;
   bool     peakDrawdownCapacityKnown;
   bool     stressedExecutionReserveKnown;
   bool     concentrationReserveKnown;
   bool     openStopRiskKnown;
   bool     pendingStopRiskKnown;
   bool     reservedStopRiskKnown;
   // Each capacity is the remaining loss allowance in account currency,
   // after current realized/floating loss but before committed stop risk.
   double dailyLossCapacityMoney;
   double weeklyLossCapacityMoney;
   double peakDrawdownCapacityMoney;
   double stressedExecutionReserveMoney;
   double concentrationReserveMoney;
   // Existing broker exposure and unresolved requests are committed claims
   // against the same loss envelope and must not be counted as fresh capacity.
   double openStopRiskMoney;
   double pendingStopRiskMoney;
   double reservedStopRiskMoney;
  };

struct SAxSurvivalBudgetDecision
  {
   bool   valid;
   string accountCurrency;
   double equity;
   double grossSurvivalCapacityMoney;
   double committedRiskMoney;
   double remainingNewRiskMoney;
   string bindingConstraint;
   string rejectionReason;
  };

class CAccountSurvivalBudget
  {
private:
   bool ValidMoney(const double value) const
     {
      return(MathIsValidNumber(value) && value>=0.0);
     }

   void Reject(SAxSurvivalBudgetDecision &decision,const string reason) const
     {
      decision.valid=false;
      decision.grossSurvivalCapacityMoney=0.0;
      decision.committedRiskMoney=0.0;
      decision.remainingNewRiskMoney=0.0;
      decision.bindingConstraint="";
      decision.rejectionReason=reason;
     }

public:
                     CAccountSurvivalBudget(void) {}

   // The caller supplies independently measured loss capacities and monetary
   // loss reserves. Capacity is the minimum independent loss allowance;
   // execution and concentration losses are committed claims deducted once.
   // No capacity can be inferred from an unknown or stale account snapshot.
   bool              Calculate(const SAxSurvivalBudgetInput &input,
                               SAxSurvivalBudgetDecision &decision) const
     {
      decision.valid=false;
      decision.accountCurrency=input.accountCurrency;
      decision.equity=input.equity;
      decision.grossSurvivalCapacityMoney=0.0;
      decision.committedRiskMoney=0.0;
      decision.remainingNewRiskMoney=0.0;
      decision.bindingConstraint="";
      decision.rejectionReason="UNSET";

      string liveCurrency=AccountInfoString(ACCOUNT_CURRENCY);
      datetime now=TimeCurrent();
      if(StringLen(input.accountCurrency)==0 || liveCurrency=="" ||
         input.accountCurrency!=liveCurrency ||
         !MathIsValidNumber(input.equity) || input.equity<=0.0)
        {
         Reject(decision,"INVALID_OR_MISMATCHED_ACCOUNT_CURRENCY_OR_EQUITY");
         return(false);
        }
      if(input.capturedAt<=0 || now<=0 || input.maximumAgeSeconds<=0 ||
         input.capturedAt>now || (now-input.capturedAt)>input.maximumAgeSeconds)
        {
         Reject(decision,"SURVIVAL_INPUT_SNAPSHOT_STALE_OR_INVALID");
         return(false);
        }
      if(!input.dailyCapacityKnown || !input.weeklyCapacityKnown ||
         !input.peakDrawdownCapacityKnown ||
         !input.stressedExecutionReserveKnown ||
         !input.concentrationReserveKnown ||
         !input.openStopRiskKnown || !input.pendingStopRiskKnown ||
         !input.reservedStopRiskKnown)
        {
         Reject(decision,"ONE_OR_MORE_SURVIVAL_INPUTS_UNKNOWN");
         return(false);
        }
      if(!ValidMoney(input.dailyLossCapacityMoney) ||
         !ValidMoney(input.weeklyLossCapacityMoney) ||
         !ValidMoney(input.peakDrawdownCapacityMoney) ||
         !ValidMoney(input.stressedExecutionReserveMoney) ||
         !ValidMoney(input.concentrationReserveMoney) ||
         !ValidMoney(input.openStopRiskMoney) ||
         !ValidMoney(input.pendingStopRiskMoney) ||
         !ValidMoney(input.reservedStopRiskMoney))
        {
         Reject(decision,"UNKNOWN_NEGATIVE_OR_NONFINITE_SURVIVAL_INPUT");
         return(false);
        }

      double capacity=input.dailyLossCapacityMoney;
      decision.bindingConstraint="DAILY_LOSS_CAPACITY";
      if(input.weeklyLossCapacityMoney<capacity)
        {
         capacity=input.weeklyLossCapacityMoney;
         decision.bindingConstraint="WEEKLY_LOSS_CAPACITY";
        }
      if(input.peakDrawdownCapacityMoney<capacity)
        {
         capacity=input.peakDrawdownCapacityMoney;
         decision.bindingConstraint="PEAK_DRAWDOWN_CAPACITY";
        }
      // The independent daily, weekly and peak envelopes intersect here.
      // Monetary execution and concentration reserves are deducted below,
      // not misrepresented as alternative capacity ceilings.
      decision.grossSurvivalCapacityMoney=capacity;
      decision.committedRiskMoney=input.openStopRiskMoney+
                                  input.pendingStopRiskMoney+
                                  input.reservedStopRiskMoney+
                                  input.stressedExecutionReserveMoney+
                                  input.concentrationReserveMoney;
      if(!MathIsValidNumber(decision.committedRiskMoney) ||
         decision.committedRiskMoney<0.0)
        {
         Reject(decision,"COMMITTED_RISK_OVERFLOW_OR_INVALID");
         return(false);
        }

      decision.remainingNewRiskMoney=MathMax(0.0,
         decision.grossSurvivalCapacityMoney-decision.committedRiskMoney);
      if(!MathIsValidNumber(decision.remainingNewRiskMoney))
        {
         Reject(decision,"REMAINING_SURVIVAL_BUDGET_INVALID");
         return(false);
        }

      decision.valid=true;
      decision.rejectionReason=(decision.remainingNewRiskMoney>0.0) ?
                               "SURVIVAL_BUDGET_AVAILABLE" :
                               "NO_REMAINING_SURVIVAL_CAPACITY";
      return(decision.remainingNewRiskMoney>0.0);
     }
  };

#endif // AX_ACCOUNTSURVIVALBUDGET_MQH
