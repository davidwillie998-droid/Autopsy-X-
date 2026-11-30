//+------------------------------------------------------------------+
//|                       ReflexiveMetricsHarness.mq5                |
//| Deterministic fixtures for completed-bar range expansion.        |
//| Run manually in MT5. This harness never submits or modifies trades|
//+------------------------------------------------------------------+
#property strict
#property script_show_inputs

#include <AutopsyX/ReflexiveMetrics.mqh>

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

void BuildRates(MqlRates &rates[],const int count,
                const double currentRange,const double baselineRange,
                const int currentSpread,const int baselineSpread)
  {
   ArrayResize(rates,count);
   ArraySetAsSeries(rates,true);
   for(int i=0;i<count;i++)
     {
      rates[i].time=D'2026.01.01 00:00'+(count-i)*PeriodSeconds(PERIOD_M1);
      rates[i].open=100.0;
      rates[i].close=100.0;
      rates[i].high=100.0;
      rates[i].low=100.0;
      rates[i].tick_volume=100;
      rates[i].real_volume=0;
      rates[i].spread=baselineSpread;
     }

   // Index 1 is the latest completed candle. Index 0 is still forming.
   rates[1].high=100.0+currentRange;
   rates[1].low=100.0;
   rates[1].spread=currentSpread;

   for(int i=2;i<count;i++)
     {
      rates[i].high=100.0+baselineRange;
      rates[i].low=100.0;
      rates[i].spread=baselineSpread;
     }
  }

void OnStart(void)
  {
   CReflexiveMetrics engine;
   double ratio=0.0;
   MqlRates rates[];

   BuildRates(rates,12,20.0,10.0,2,0);
   bool ok=engine.MeasureClosedBarRangeExpansion(
      rates,ArraySize(rates),10,0.01,ratio);
   Check("Expansion above median baseline",
         ok && MathAbs(ratio-1.998)<0.0001,
         " ratio="+DoubleToString(ratio,4));

   BuildRates(rates,12,10.0,10.0,0,0);
   ratio=0.0;
   ok=engine.MeasureClosedBarRangeExpansion(
      rates,ArraySize(rates),10,0.01,ratio);
   Check("No expansion at baseline",
         ok && MathAbs(ratio-1.0)<0.0001,
         " ratio="+DoubleToString(ratio,4));

   BuildRates(rates,12,10.0,10.0,2,2);
   ratio=0.0;
   ok=engine.MeasureClosedBarRangeExpansion(
      rates,ArraySize(rates),10,0.01,ratio);
   Check("Spread-adjusted current and baseline ranges",
         ok && MathAbs(ratio-1.0)<0.0001,
         " ratio="+DoubleToString(ratio,4));

   BuildRates(rates,12,20.0,10.0,0,0);
   ArraySetAsSeries(rates,false);
   ratio=0.0;
   ok=engine.MeasureClosedBarRangeExpansion(
      rates,ArraySize(rates),10,0.01,ratio);
   Check("Chronological array rejected",
         !ok && ratio==0.0);

   BuildRates(rates,6,20.0,10.0,0,0);
   ratio=0.0;
   ok=engine.MeasureClosedBarRangeExpansion(
      rates,ArraySize(rates),10,0.01,ratio);
   Check("Insufficient lookback rejected",
         !ok && ratio==0.0);

   BuildRates(rates,12,0.01,10.0,2,0);
   ratio=0.0;
   ok=engine.MeasureClosedBarRangeExpansion(
      rates,ArraySize(rates),10,0.01,ratio);
   Check("Spread-consumed range rejected",
         !ok && ratio==0.0);

   Print("REFLEXIVE METRICS HARNESS: passed=",g_passed,
         " failed=",g_failed);
   if(g_failed>0)
      Print("REFLEXIVE METRICS HARNESS RESULT: FAIL");
   else
      Print("REFLEXIVE METRICS HARNESS RESULT: PASS");
  }
//+------------------------------------------------------------------+
