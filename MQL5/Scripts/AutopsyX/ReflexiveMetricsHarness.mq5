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

void BuildExpansionEvidence(SAxReflexiveSnapshot &evidence,
                             const int direction)
  {
   evidence.valid=false;
   evidence.regimeAllowed=true;
   evidence.directionalAlignment=false;
   evidence.direction=0;
   evidence.state=AX_REFLEX_UNAVAILABLE;
   evidence.efficiency=0.48;
   evidence.atrAcceleration=1.35;
   evidence.tickVelocityAtrPerSecond=(direction>0 ? 0.025 : -0.025);
   evidence.spreadToAtr=0.09;
   evidence.spreadAdjustedRangeExpansion=1.60;
   evidence.rangeExpansionAvailable=true;
   evidence.flowPersistencePct=82.0;
   evidence.flowImbalance=(direction>0 ? 0.31 : -0.31);
   evidence.directionalCoveragePct=68.0;
   evidence.score=0.0;
   evidence.sampleAgeMsc=5000;
   evidence.reason="";
  }

void OnStart(void)
  {
   CReflexiveMetrics engine;
   double ratio=0.0;
   MqlRates rates[];

   BuildRates(rates,13,20.0,10.0,2,0);
   bool ok=engine.MeasureClosedBarRangeExpansion(
      rates,ArraySize(rates),10,0.01,ratio);
   Check("Expansion above median baseline",
         ok && MathAbs(ratio-1.998)<0.0001,
         " ratio="+DoubleToString(ratio,4));

   BuildRates(rates,13,10.0,10.0,0,0);
   ratio=0.0;
   ok=engine.MeasureClosedBarRangeExpansion(
      rates,ArraySize(rates),10,0.01,ratio);
   Check("No expansion at baseline",
         ok && MathAbs(ratio-1.0)<0.0001,
         " ratio="+DoubleToString(ratio,4));

   BuildRates(rates,13,10.0,10.0,2,2);
   ratio=0.0;
   ok=engine.MeasureClosedBarRangeExpansion(
      rates,ArraySize(rates),10,0.01,ratio);
   Check("Spread-adjusted current and baseline ranges",
         ok && MathAbs(ratio-1.0)<0.0001,
         " ratio="+DoubleToString(ratio,4));

   BuildRates(rates,13,10.0,10.0,0,0);
   rates[1].high=101.0;
   rates[1].low=100.0;
   rates[1].close=100.0;
   rates[2].close=80.0; // Prior close creates a 20-point upward gap.
   ratio=0.0;
   ok=engine.MeasureClosedBarRangeExpansion(
      rates,ArraySize(rates),10,0.01,ratio);
   Check("Gap-inclusive true range expansion",
         ok && MathAbs(ratio-2.1)<0.0001,
         " ratio="+DoubleToString(ratio,4));

   BuildRates(rates,13,20.0,10.0,0,0);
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

   BuildRates(rates,13,0.01,10.0,2,0);
   ratio=0.0;
   ok=engine.MeasureClosedBarRangeExpansion(
      rates,ArraySize(rates),10,0.01,ratio);
   Check("Spread-consumed range rejected",
         !ok && ratio==0.0);


   SAxReflexiveSnapshot evidence;

   BuildExpansionEvidence(evidence,1);
   ok=engine.ClassifyEvidence(evidence);
   Check("Bullish reflexive expansion fixture",
         ok && evidence.state==AX_REFLEX_EXPANSION &&
         evidence.direction==1 && evidence.directionalAlignment);

   BuildExpansionEvidence(evidence,-1);
   ok=engine.ClassifyEvidence(evidence);
   Check("Bearish reflexive expansion fixture",
         ok && evidence.state==AX_REFLEX_EXPANSION &&
         evidence.direction==-1 && evidence.directionalAlignment);

   BuildExpansionEvidence(evidence,1);
   evidence.efficiency=0.12;
   evidence.atrAcceleration=0.92;
   evidence.flowImbalance=0.08;
   evidence.tickVelocityAtrPerSecond=0.001;
   ok=engine.ClassifyEvidence(evidence);
   Check("Low-efficiency equilibrium fixture",
         ok && evidence.state==AX_REFLEX_EQUILIBRIUM);

   BuildExpansionEvidence(evidence,1);
   evidence.flowImbalance=-0.31;
   ok=engine.ClassifyEvidence(evidence);
   Check("Conflicting velocity and order-flow fixture",
         ok && evidence.state==AX_REFLEX_RESTRICTED &&
         !evidence.directionalAlignment);

   BuildExpansionEvidence(evidence,1);
   evidence.spreadToAtr=0.21;
   ok=engine.ClassifyEvidence(evidence);
   Check("Wide-spread restriction fixture",
         ok && evidence.state==AX_REFLEX_RESTRICTED &&
         evidence.reason=="SPREAD_COST_RESTRICTED");

   BuildExpansionEvidence(evidence,1);
   evidence.rangeExpansionAvailable=false;
   evidence.spreadAdjustedRangeExpansion=0.0;
   ok=engine.ClassifyEvidence(evidence);
   Check("Missing completed-bar range evidence fixture",
         ok && evidence.state==AX_REFLEX_RESTRICTED);

   BuildExpansionEvidence(evidence,1);
   evidence.efficiency=-1.0;
   ok=engine.ClassifyEvidence(evidence);
   Check("Invalid evidence returns unavailable fixture",
         !ok && evidence.state==AX_REFLEX_UNAVAILABLE);

   Print("REFLEXIVE METRICS HARNESS: passed=",g_passed,
         " failed=",g_failed);
   if(g_failed>0)
      Print("REFLEXIVE METRICS HARNESS RESULT: FAIL");
   else
      Print("REFLEXIVE METRICS HARNESS RESULT: PASS");
  }
//+------------------------------------------------------------------+
