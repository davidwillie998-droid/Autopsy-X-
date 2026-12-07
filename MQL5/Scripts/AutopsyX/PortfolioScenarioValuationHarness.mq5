//+------------------------------------------------------------------+
//| PortfolioScenarioValuationHarness.mq5                             |
//| Native MT5 multi-symbol parity harness for portfolio scenarios. |
//| No orders are submitted and no live positions are required.      |
//+------------------------------------------------------------------+
#property strict
#property script_show_inputs

#include <AutopsyX/PortfolioScenarioValuation.mqh>

input string InpScenarioHarnessSecondSymbol="GBPJPY";
input double InpScenarioHarnessVolumeMultiplier=2.0;
input int    InpScenarioHarnessCount=40;
input double InpScenarioHarnessReturnStep=0.001;

bool CloseEnough(const double actual,const double expected)
  {
   double tolerance=MathMax(0.01,MathMax(MathAbs(actual),MathAbs(expected))*0.0000001);
   return(MathIsValidNumber(actual) && MathIsValidNumber(expected) &&
          MathAbs(actual-expected)<=tolerance);
  }

bool LoadHarnessSymbol(const string symbol,MqlTick &tick,
                       double &minimumVolume,double &volumeStep,
                       double &maximumVolume)
  {
   if(StringLen(symbol)==0 || !SymbolSelect(symbol,true) ||
      !SymbolInfoTick(symbol,tick) || tick.bid<=0.0 ||
      tick.ask<tick.bid || tick.ask<=0.0 || tick.time_msc<=0)
      return(false);
   if(!SymbolInfoDouble(symbol,SYMBOL_VOLUME_MIN,minimumVolume) ||
      !SymbolInfoDouble(symbol,SYMBOL_VOLUME_STEP,volumeStep) ||
      !SymbolInfoDouble(symbol,SYMBOL_VOLUME_MAX,maximumVolume))
      return(false);
   return(minimumVolume>0.0 && volumeStep>0.0 &&
          maximumVolume>=minimumVolume);
  }

double ScaledHarnessVolume(const double minimumVolume,
                           const double volumeStep,
                           const double maximumVolume,
                           const double multiplier)
  {
   double volume=MathFloor(minimumVolume*multiplier/volumeStep+0.00000001)*volumeStep;
   volume=NormalizeDouble(volume,8);
   if(volume<minimumVolume) volume=minimumVolume;
   if(volume>maximumVolume) return(0.0);
   return(volume);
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
   if(InpScenarioHarnessSecondSymbol==_Symbol)
     {
      Print("AX PORTFOLIO SCENARIO HARNESS FAIL: choose a second symbol different from the chart symbol.");
      return;
     }

   MqlTick firstTick,secondTick;
   double firstMinimum=0.0,firstStep=0.0,firstMaximum=0.0;
   double secondMinimum=0.0,secondStep=0.0,secondMaximum=0.0;
   if(!LoadHarnessSymbol(_Symbol,firstTick,firstMinimum,firstStep,firstMaximum))
     {
      PrintFormat("AX PORTFOLIO SCENARIO HARNESS FAIL: chart symbol metadata/quote unavailable (%s).",
                  _Symbol);
      return;
     }
   if(!LoadHarnessSymbol(InpScenarioHarnessSecondSymbol,secondTick,
                         secondMinimum,secondStep,secondMaximum))
     {
      PrintFormat("AX PORTFOLIO SCENARIO HARNESS FAIL: second symbol metadata/quote unavailable (%s).",
                  InpScenarioHarnessSecondSymbol);
      return;
     }

   double firstVolume=firstMinimum;
   double firstScaled=ScaledHarnessVolume(firstMinimum,firstStep,firstMaximum,
                                          InpScenarioHarnessVolumeMultiplier);
   double secondVolume=secondMinimum;
   double secondScaled=ScaledHarnessVolume(secondMinimum,secondStep,secondMaximum,
                                           InpScenarioHarnessVolumeMultiplier);
   if(firstScaled<=0.0 || secondScaled<=0.0)
     {
      Print("AX PORTFOLIO SCENARIO HARNESS FAIL: broker volume range cannot represent test legs.");
      return;
     }

   string symbols[];
   if(ArrayResize(symbols,2)!=2)
     {
      Print("AX PORTFOLIO SCENARIO HARNESS FAIL: symbol array allocation failed.");
      return;
     }
   symbols[0]=_Symbol;
   symbols[1]=InpScenarioHarnessSecondSymbol;

   // Three synthetic legs exercise repeated positions on one symbol and a
   // second instrument with its own scenario return series.
   SAxPortfolioScenarioLeg legs[];
   if(ArrayResize(legs,3)!=3)
     {
      Print("AX PORTFOLIO SCENARIO HARNESS FAIL: leg array allocation failed.");
      return;
     }
   legs[0].ticket=1000000001;
   legs[0].symbol=symbols[0];
   legs[0].orderType=ORDER_TYPE_BUY;
   legs[0].volume=firstVolume;
   legs[0].liquidationPrice=firstTick.bid;
   legs[1].ticket=1000000002;
   legs[1].symbol=symbols[1];
   legs[1].orderType=ORDER_TYPE_SELL;
   legs[1].volume=secondScaled;
   legs[1].liquidationPrice=secondTick.ask;
   legs[2].ticket=1000000003;
   legs[2].symbol=symbols[0];
   legs[2].orderType=ORDER_TYPE_SELL;
   legs[2].volume=firstScaled;
   legs[2].liquidationPrice=firstTick.ask;

   double jointReturns[];
   double referenceLosses[];
   int matrixSize=InpScenarioHarnessCount*2;
   if(ArrayResize(jointReturns,matrixSize)!=matrixSize ||
      ArrayResize(referenceLosses,InpScenarioHarnessCount)!=InpScenarioHarnessCount)
     {
      Print("AX PORTFOLIO SCENARIO HARNESS FAIL: scenario array allocation failed.");
      return;
     }

   for(int scenario=0;scenario<InpScenarioHarnessCount;scenario++)
     {
      // Distinct deterministic paths make symbol-to-column mapping observable.
      double centered=(double)scenario-
                      (double)(InpScenarioHarnessCount-1)/2.0;
      double firstReturn=centered*InpScenarioHarnessReturnStep;
      double secondReturn=-centered*InpScenarioHarnessReturnStep*0.7;
      if(!MathIsValidNumber(firstReturn) || !MathIsValidNumber(secondReturn) ||
         MathAbs(firstReturn)>0.25 || MathAbs(secondReturn)>0.25)
        {
         Print("AX PORTFOLIO SCENARIO HARNESS FAIL: configured return range is invalid.");
         return;
        }
      jointReturns[scenario*2]=firstReturn;
      jointReturns[scenario*2+1]=secondReturn;

      double grossLoss=0.0;
      for(int leg=0;leg<ArraySize(legs);leg++)
        {
         int symbolColumn=(legs[leg].symbol==symbols[0])?0:1;
         double logReturn=jointReturns[scenario*2+symbolColumn];
         double stressedPrice=legs[leg].liquidationPrice*MathExp(logReturn);
         double pnl=0.0;
         ResetLastError();
         if(!OrderCalcProfit(legs[leg].orderType,legs[leg].symbol,
                             legs[leg].volume,legs[leg].liquidationPrice,
                             stressedPrice,pnl) || !MathIsValidNumber(pnl))
           {
            PrintFormat("AX PORTFOLIO SCENARIO HARNESS FAIL: reference OrderCalcProfit failed ticket=%I64u error=%d.",
                        legs[leg].ticket,GetLastError());
            return;
           }
         if(pnl<0.0) grossLoss+=MathAbs(pnl);
         if(!MathIsValidNumber(grossLoss))
           {
            Print("AX PORTFOLIO SCENARIO HARNESS FAIL: reference loss overflow.");
            return;
           }
        }
      referenceLosses[scenario]=grossLoss;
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
   if(result.scenarioCount!=InpScenarioHarnessCount || result.legCount!=3)
     {
      Print("AX PORTFOLIO SCENARIO HARNESS FAIL: production result dimensions do not match the test portfolio.");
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

   PrintFormat("AX PORTFOLIO SCENARIO HARNESS PASS: symbols=%s,%s currency=%s scenarios=%d legs=%d VaR95=%.8f ES95=%.8f worst=%.8f. No broker orders submitted.",
               symbols[0],symbols[1],result.accountCurrency,
               result.scenarioCount,result.legCount,
               result.empiricalVaR95Money,
               result.empiricalExpectedShortfall95Money,
               result.worstScenarioLossMoney);
  }
//+------------------------------------------------------------------+
