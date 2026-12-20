//+------------------------------------------------------------------+
//|                    TradePermissionMatrixHarness.mq5              |
//| Deterministic tests for institutional permission governance.     |
//| This script evaluates verdicts only and never submits orders.     |
//+------------------------------------------------------------------+
#property strict
#property script_show_inputs

#include <AutopsyX/TradePermissionMatrix.mqh>

int g_passed=0;
int g_failed=0;

void Check(const string name,const bool passed,const string detail="")
  {
   if(passed)
     {
      g_passed++;
      Print("[PASS] ",name,detail);
     }
   else
     {
      g_failed++;
      Print("[FAIL] ",name,detail);
     }
  }

void SetSafeInputs(SAxPermissionInputs &in)
  {
   in.dataIntegrityOk=true;
   in.crisisLevel=AX_CRISIS_NONE;
   in.drawdownState=AX_DD_STATE_NORMAL;
   in.consecutiveLossLimitBreached=false;
   in.executionFailureLimitBreached=false;
   in.volatilityState=AX_VOL_NORMAL;
   in.compositeDirection=AX_COMPOSITE_BULLISH;
   in.executionEligible=true;
   in.liquidityScore=100.0;
   in.executionCostScore=100.0;
   in.priceImpactScore=100.0;
   in.alphaScore=100.0;
   in.capacityScore=100.0;
   in.crowdingProxyScore=0.0;
   in.hiddenRiskScore=0.0;
  }

void OnStart(void)
  {
   CTradePermissionMatrix matrix;
   SAxPermissionInputs input;
   SAxPermissionVerdict verdict;
   SetSafeInputs(input);
   verdict=matrix.Update(input);
   Check("All controls clear grants TRADE",
         verdict.decision==AX_DECISION_TRADE);

   input.dataIntegrityOk=false;
   verdict=matrix.Update(input);
   Check("Data integrity failure has HALT authority",
         verdict.decision==AX_DECISION_HALT);
   SetSafeInputs(input);

   input.crisisLevel=AX_CRISIS_BLACK_SWAN;
   verdict=matrix.Update(input);
   Check("Black swan condition has HALT authority",
         verdict.decision==AX_DECISION_HALT);
   SetSafeInputs(input);

   input.drawdownState=AX_DD_STATE_HALT;
   verdict=matrix.Update(input);
   Check("Drawdown halt has HALT authority",
         verdict.decision==AX_DECISION_HALT);
   SetSafeInputs(input);

   input.consecutiveLossLimitBreached=true;
   verdict=matrix.Update(input);
   Check("Consecutive-loss breach has HALT authority",
         verdict.decision==AX_DECISION_HALT);
   SetSafeInputs(input);

   input.executionFailureLimitBreached=true;
   verdict=matrix.Update(input);
   Check("Execution-failure breach has HALT authority",
         verdict.decision==AX_DECISION_HALT);
   SetSafeInputs(input);

   input.volatilityState=AX_VOL_SHOCK;
   verdict=matrix.Update(input);
   Check("Volatility shock blocks this trade",
         verdict.decision==AX_DECISION_NO_TRADE);
   SetSafeInputs(input);

   input.compositeDirection=AX_COMPOSITE_NEUTRAL;
   verdict=matrix.Update(input);
   Check("Neutral composite direction blocks this trade",
         verdict.decision==AX_DECISION_NO_TRADE);
   SetSafeInputs(input);

   input.executionEligible=false;
   verdict=matrix.Update(input);
   Check("Execution ineligibility blocks this trade",
         verdict.decision==AX_DECISION_NO_TRADE);
   SetSafeInputs(input);

   input.liquidityScore=0.0;
   verdict=matrix.Update(input);
   Check("One soft failure reduces risk",
         verdict.decision==AX_DECISION_REDUCE_RISK &&
         verdict.softGatesFailed==1);
   SetSafeInputs(input);

   input.liquidityScore=0.0;
   input.executionCostScore=0.0;
   input.priceImpactScore=0.0;
   verdict=matrix.Update(input);
   Check("Three soft failures require WAIT",
         verdict.decision==AX_DECISION_WAIT &&
         verdict.softGatesFailed==3);
   SetSafeInputs(input);

   input.liquidityScore=0.0;
   input.executionCostScore=0.0;
   input.priceImpactScore=0.0;
   input.alphaScore=0.0;
   input.capacityScore=0.0;
   verdict=matrix.Update(input);
   Check("Five soft failures block the trade",
         verdict.decision==AX_DECISION_NO_TRADE &&
         verdict.softGatesFailed==5);
   SetSafeInputs(input);

   input.volatilityState=AX_VOL_SHOCK;
   input.dataIntegrityOk=false;
   verdict=matrix.Update(input);
   Check("Systemic HALT outranks trade-level NO_TRADE",
         verdict.decision==AX_DECISION_HALT);

   SetSafeInputs(input);
   input.liquidityScore=101.0;
   verdict=matrix.Update(input);
   Check("Out-of-range score is a data-integrity HALT",
         verdict.decision==AX_DECISION_HALT &&
         verdict.gates[0].passed==false);

   SetSafeInputs(input);
   input.hiddenRiskScore=-1.0;
   verdict=matrix.Update(input);
   Check("Negative hidden-risk score is rejected",
         verdict.decision==AX_DECISION_HALT &&
         verdict.gates[0].passed==false);

   SetSafeInputs(input);
   input.crisisLevel=(ENUM_AX_CRISIS_LEVEL)99;
   verdict=matrix.Update(input);
   Check("Invalid crisis enum is rejected",
         verdict.decision==AX_DECISION_HALT &&
         verdict.gates[0].passed==false);

   Print("Trade permission harness complete. Passed=",g_passed,
         " Failed=",g_failed);
   if(g_failed>0)
      Print("RESULT: FAIL. Review the permission gate diagnostics.");
   else
      Print("RESULT: PASS. All synthetic governance cases passed.");
  }
//+------------------------------------------------------------------+
