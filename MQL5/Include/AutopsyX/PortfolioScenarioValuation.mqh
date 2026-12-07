//+------------------------------------------------------------------+
//| PortfolioScenarioValuation.mqh                                   |
//| Position-weighted historical scenario losses in account currency.|
//| Diagnostic only. No policy limit and no order authority.          |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_PORTFOLIOSCENARIOVALUATION_MQH
#define AX_PORTFOLIOSCENARIOVALUATION_MQH

struct SAxPortfolioScenarioLeg
  {
   ulong           ticket;
   string          symbol;
   ENUM_ORDER_TYPE orderType;
   double          volume;
   double          liquidationPrice;
  };

struct SAxPortfolioScenarioRisk
  {
   bool     valid;
   string   accountCurrency;
   datetime latestScenario;
   int      scenarioCount;
   int      legCount;
   double   empiricalVaR95Money;
   double   empiricalExpectedShortfall95Money;
   double   worstScenarioLossMoney;
   string   reason;
  };

class CPortfolioScenarioValuation
  {
private:
   bool Valid(const double value) const
     {
      return(MathIsValidNumber(value));
     }

public:
                     CPortfolioScenarioValuation(void) {}

   // Joint returns are symbol-major by scenario: [scenario*symbolCount+symbol].
   // Each position is repriced from its executable liquidation mark through
   // OrderCalcProfit, which returns account-currency P/L. Gains are not used
   // to offset losses, making this a gross adverse-loss diagnostic.
   bool              EvaluateGrossAdverseLosses(const string &symbols[],
                                                 const double &jointReturns[],
                                                 const int scenarioCount,
                                                 const SAxPortfolioScenarioLeg &legs[],
                                                 const datetime latestScenario,
                                                 SAxPortfolioScenarioRisk &result) const
     {
      result.valid=false;
      result.accountCurrency=AccountInfoString(ACCOUNT_CURRENCY);
      result.latestScenario=latestScenario;
      result.scenarioCount=scenarioCount;
      result.legCount=ArraySize(legs);
      result.empiricalVaR95Money=0.0;
      result.empiricalExpectedShortfall95Money=0.0;
      result.worstScenarioLossMoney=0.0;
      result.reason="UNSET";

      int symbolCount=ArraySize(symbols);
      if(result.accountCurrency=="" || symbolCount<1 || scenarioCount<20 ||
         latestScenario<=0 || ArraySize(legs)<1 ||
         scenarioCount>2147483647/symbolCount ||
         ArraySize(jointReturns)!=scenarioCount*symbolCount)
        {
         result.reason="INVALID_PORTFOLIO_SCENARIO_INPUT_DIMENSIONS";
         return(false);
        }

      int symbolIndex[];
      if(ArrayResize(symbolIndex,ArraySize(legs))!=ArraySize(legs))
        {
         result.reason="PORTFOLIO_SCENARIO_INDEX_ALLOCATION_FAILED";
         return(false);
        }
      for(int leg=0;leg<ArraySize(legs);leg++)
        {
         symbolIndex[leg]=-1;
         if(legs[leg].ticket==0 || legs[leg].symbol=="" ||
            (legs[leg].orderType!=ORDER_TYPE_BUY &&
             legs[leg].orderType!=ORDER_TYPE_SELL) ||
            !Valid(legs[leg].volume) || legs[leg].volume<=0.0 ||
            !Valid(legs[leg].liquidationPrice) || legs[leg].liquidationPrice<=0.0)
           {
            result.reason=StringFormat("INVALID_PORTFOLIO_SCENARIO_LEG index=%d",leg);
            return(false);
           }
         for(int s=0;s<symbolCount;s++)
            if(symbols[s]==legs[leg].symbol)
              {
               symbolIndex[leg]=s;
               break;
              }
         if(symbolIndex[leg]<0)
           {
            result.reason=StringFormat("SCENARIO_SYMBOL_MISSING_FOR_POSITION ticket=%I64u",
                                       legs[leg].ticket);
            return(false);
           }
        }

      double losses[];
      if(ArrayResize(losses,scenarioCount)!=scenarioCount)
        {
         result.reason="PORTFOLIO_SCENARIO_LOSS_ARRAY_ALLOCATION_FAILED";
         return(false);
        }
      for(int scenario=0;scenario<scenarioCount;scenario++)
        {
         double grossLoss=0.0;
         for(int leg=0;leg<ArraySize(legs);leg++)
           {
            double logReturn=jointReturns[scenario*symbolCount+symbolIndex[leg]];
            if(!Valid(logReturn) || MathAbs(logReturn)>20.0)
              {
               result.reason=StringFormat("INVALID_OR_EXTREME_JOINT_RETURN scenario=%d leg=%d",
                                          scenario,leg);
               return(false);
              }
            double stressedPrice=legs[leg].liquidationPrice*MathExp(logReturn);
            if(!Valid(stressedPrice) || stressedPrice<=0.0)
              {
               result.reason="STRESSED_LIQUIDATION_PRICE_INVALID";
               return(false);
              }
            double pnl=0.0;
            ResetLastError();
            if(!OrderCalcProfit(legs[leg].orderType,legs[leg].symbol,
                                legs[leg].volume,legs[leg].liquidationPrice,
                                stressedPrice,pnl) || !Valid(pnl))
              {
               result.reason=StringFormat("SCENARIO_ORDERCALCPROFIT_FAILED ticket=%I64u error=%d",
                                          legs[leg].ticket,GetLastError());
               return(false);
              }
            if(pnl<0.0) grossLoss+=MathAbs(pnl);
            if(!Valid(grossLoss))
              {
               result.reason="PORTFOLIO_SCENARIO_LOSS_OVERFLOW";
               return(false);
              }
           }
         losses[scenario]=grossLoss;
        }

      if(!ArraySort(losses))
        {
         result.reason="PORTFOLIO_SCENARIO_SORT_FAILED";
         return(false);
        }
      int varIndex=(int)MathFloor(0.95*(scenarioCount-1));
      int tailCount=(int)MathCeil(0.05*scenarioCount);
      if(tailCount<1) tailCount=1;
      double tailSum=0.0;
      for(int i=scenarioCount-tailCount;i<scenarioCount;i++)
         tailSum+=losses[i];
      result.empiricalVaR95Money=losses[varIndex];
      result.empiricalExpectedShortfall95Money=tailSum/tailCount;
      result.worstScenarioLossMoney=losses[scenarioCount-1];
      if(!Valid(result.empiricalVaR95Money) ||
         !Valid(result.empiricalExpectedShortfall95Money) ||
         !Valid(result.worstScenarioLossMoney))
        {
         result.reason="PORTFOLIO_SCENARIO_TAIL_STATISTIC_INVALID";
         return(false);
        }
      result.valid=true;
      result.reason="";
      return(true);
     }
  };

#endif // AX_PORTFOLIOSCENARIOVALUATION_MQH
