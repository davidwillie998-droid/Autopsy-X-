//+------------------------------------------------------------------+
//| PortfolioScenarioValuationHarness.mq5                             |
//| Native MT5 parity harness for portfolio scenario valuation.      |
//| No orders are submitted and no live positions are required.      |
//+------------------------------------------------------------------+
#property strict
#property script_show_inputs

#include <AutopsyX/PortfolioScenarioValuation.mqh>

input double InpScenarioHarnessVolumeMultiplier=2.0;
input int    InpScenarioHarnessCount=40;
input double InpScenarioHarnessReturnStep=0.001;

bool CloseEnough(const double actual,const double expected)
  {
   double tolerance=MathMax(0.01,MathMax(MathAbs(actual),MathAbs(expected))*0.0000001);
   return(MathIsValidNumber(actual) && MathIsValidNumber(expected) &&
          MathAbs(actual-expected)<=tolerance);
  }

void OnStart()
  {
   if(InpScenarioHarnessCount<20 || InpScenarioHarnessCount>500 ||
      !MathIsValidNumber(InpScenarioHarnessVolumeMultiplier) ||
      InpScenarioHarnessVolumeMultiplier<=1.0 ||
      !MathIsValidNumber(InpScenarioHarnessReturnStep) ||
      InpScenarioHarnessReturnStep<=0.0)
     {
      Print("AX PORTFOLIO SCENARIO HARNESS FAIL: invalid harness inputs.");
      return;
     }

   MqlTick tick;
   if(!SymbolSelect(_Symbol,true) || !SymbolInfoTick(_Symbol,tick) ||
      tick.bid<=0.0 || tick.ask<tick.bid || tick.ask<=0.0)
     {
      PrintFormat("AX PORTFOLIO SCENARIO HARNESS FAIL: current symbol quote unavailable (%s).",
                  _Symbol);
      return;
     }

   double minimumVolume=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN);
   double volumeStep=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   double maximumVolume=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MAX);
   if(minimumVolume<=0.0 || volumeStep<=0.0 || maximumVolume<=0.0)
     {
      Print("AX PORTFOLIO SCENARIO HARNESS FAIL: broker volume metadata unavailable.");
      return;
     }

   double firstVolume=minimumVolume;
   double secondVolume=minimumVolume*InpScenarioHarnessVolumeMultiplier;
   secondVolume=MathFloor(secondVolume/volumeStep+0.00000001)*volumeStep;
   if(secondVolume<minimumVolume) secondVolume=minimumVolume;
   if(firstVolume>maximumVolume || secondVolume>maximumVolume)
     {
      Print("AX PORTFOLIO SCENARIO HARNESS FAIL: broker volume range cannot represent test legs.");
      return;
     }

   string symbols[];
   if(ArrayResize(symbols,1)!=1)
     {
      Print("AX PORTFOLIO SCENARIO HARNESS FAIL: symbol array allocation failed.");
      return;
     }
   symbols[0]=_Symbol;

   SAxPortfolioScenarioLeg legs[];
   if(ArrayResize(legs,2)!=2)
     {
      Print("AX PORTFOLIO SCENARIO HARNESS FAIL: leg array allocation failed.");
      return;
     }
   legs[0].ticket=1000000001;
   legs[0].symbol=_Symbol;
   legs[0].orderType=ORDER_TYPE_BUY;
   legs[0].volume=firstVolume;
   legs[0].liquidationPrice=tick.bid;
   legs[1].ticket=1000000002;
   legs[1].symbol=_Symbol;
   legs[1].orderType=ORDER_TYPE_SELL;
   legs[1].volume=secondVolume;
   legs[1].liquidationPrice=tick.ask;

   double jointReturns[];
   double referenceLosses[];
   if(ArrayResize(jointReturns,InpScenarioHarnessCount)!=InpScenarioHarnessCount ||
      ArrayResize(referenceLosses,InpScenarioHarnessCount)!=InpScenarioHarnessCount)
     {
      Print("AX PORTFOLIO SCENARIO HARNESS FAIL: scenario array allocation failed.");
      return;
     }

   for(int scenario=0;scenario<InpScenarioHarnessCount;scenario++)
     {
      // Deterministic return panel spanning both positive and negative moves.
      double logReturn=((double)scenario-
                        (double)(InpScenarioHarnessCount-1)/2.0)*
                       InpScenarioHarnessReturnStep;
      if(!MathIsValidNumber(logReturn) || MathAbs(logReturn)>0.25)
        {
         Print("AX PORTFOLIO SCENARIO HARNESS FAIL: configured return range is invalid.");
         return;
        }
      jointReturns[scenario]=logReturn;

      double stressedPriceBuy=legs[0].liquidationPrice*MathExp(logReturn);
      double stressedPriceSell=legs[1].liquidationPrice*MathExp(logReturn);
      double buyPnl=0.0;
      double sellPnl=0.0;
      ResetLastError();
      if(!OrderCalcProfit(ORDER_TYPE_BUY,_Symbol,firstVolume,
                          legs[0].liquidationPrice,stressedPriceBuy,buyPnl) ||
         !MathIsValidNumber(buyPnl))
        {
         PrintFormat("AX PORTFOLIO SCENARIO HARNESS FAIL: direct BUY OrderCalcProfit failed error=%d.",
                     GetLastError());
         return;
        }
      ResetLastError();
      if(!OrderCalcProfit(ORDER_TYPE_SELL,_Symbol,secondVolume,
                          legs[1].liquidationPrice,stressedPriceSell,sellPnl) ||
         !MathIsValidNumber(sellPnl))
        {
         PrintFormat("AX PORTFOLIO SCENARIO HARNESS FAIL: direct SELL OrderCalcProfit failed error=%d.",
                     GetLastError());
         return;
        }
      referenceLosses[scenario]=MathMax(0.0,-buyPnl)+MathMax(0.0,-sellPnl);
      if(!MathIsValidNumber(referenceLosses[scenario]))
        {
         Print("AX PORTFOLIO SCENARIO HARNESS FAIL: direct reference loss is invalid.");
         return;
        }
     }

   CPortfolioScenarioValuation valuation;
   SAxPortfolioScenarioRisk result;
   datetime scenarioTime=TimeCurrent();
   if(!valuation.EvaluateGrossAdverseLosses(symbols,jointReturns,
                                            InpScenarioHarnessCount,legs,
                                            scenarioTime,result))
     {
      PrintFormat("AX PORTFOLIO SCENARIO HARNESS FAIL: production valuation rejected panel (%s).",
                  result.reason);
      return;
     }

   if(!ArraySort(referenceLosses))
     {
      Print("AX PORTFOLIO SCENARIO HARNESS FAIL: reference loss sort failed.");
      return;
     }
   int varIndex=(int)MathFloor(0.95*(InpScenarioHarnessCount-1));
   int tailCount=(int)MathCeil(0.05*InpScenarioHarnessCount);
   if(tailCount<1) tailCount=1;
   double tailSum=0.0;
   for(int i=InpScenarioHarnessCount-tailCount;i<InpScenarioHarnessCount;i++)
      tailSum+=referenceLosses[i];
   double expectedVaR=referenceLosses[varIndex];
   double expectedES=tailSum/tailCount;
   double expectedWorst=referenceLosses[InpScenarioHarnessCount-1];

   if(!CloseEnough(result.empiricalVaR95Money,expectedVaR) ||
      !CloseEnough(result.empiricalExpectedShortfall95Money,expectedES) ||
      !CloseEnough(result.worstScenarioLossMoney,expectedWorst))
     {
      PrintFormat("AX PORTFOLIO SCENARIO HARNESS FAIL: parity mismatch VaR %.8f/%.8f ES %.8f/%.8f worst %.8f/%.8f.",
                  result.empiricalVaR95Money,expectedVaR,
                  result.empiricalExpectedShortfall95Money,expectedES,
                  result.worstScenarioLossMoney,expectedWorst);
      return;
     }

   PrintFormat("AX PORTFOLIO SCENARIO HARNESS PASS: symbol=%s currency=%s scenarios=%d legs=%d VaR95=%.8f ES95=%.8f worst=%.8f. No broker orders submitted.",
               _Symbol,result.accountCurrency,result.scenarioCount,result.legCount,
               result.empiricalVaR95Money,
               result.empiricalExpectedShortfall95Money,
               result.worstScenarioLossMoney);
  }
//+------------------------------------------------------------------+
