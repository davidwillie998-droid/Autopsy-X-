//+------------------------------------------------------------------+
//|                     BrokenPegDetectorHarness.mq5                 |
//| Deterministic positive and fail-closed broken-peg fixtures.    |
//| Uses no live order functions.                                    |
//+------------------------------------------------------------------+
#property strict
#property script_show_inputs

#define AX_TEST_HARNESS
#include <AutopsyX/BrokenPegDetector.mqh>

int g_passed=0;
int g_failed=0;
int g_fixtureSequence=0;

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

void BuildRates(MqlRates &rates[],const int count,const double range,
                const double volume=100.0)
  {
   g_fixtureSequence++;
   ArrayResize(rates,count);
   ArraySetAsSeries(rates,true);
   for(int i=0;i<count;i++)
     {
      rates[i].time=D'2026.01.01 00:00'+g_fixtureSequence*3600+(count-i)*PeriodSeconds(PERIOD_M1);
      rates[i].open=100.0;
      rates[i].close=100.0;
      rates[i].high=100.0+range;
      rates[i].low=100.0;
      rates[i].tick_volume=(ulong)volume;
      rates[i].real_volume=0;
      rates[i].spread=2;
     }
   // The latest completed signal bar is index 1. Keep it inside the box.
   rates[1].high=100.0+range;
   rates[1].low=100.0;
   rates[1].open=100.0;
   rates[1].close=100.0;
  }

void BuildPegRates(MqlRates &rates[],const bool bullish)
  {
   g_fixtureSequence++;
   ArrayResize(rates,32);
   ArraySetAsSeries(rates,true);
   for(int i=0;i<32;i++)
     {
      rates[i].time=D'2026.01.01 00:00'+g_fixtureSequence*3600+(32-i)*PeriodSeconds(PERIOD_M1);
      rates[i].open=100.0;
      rates[i].close=100.0;
      rates[i].high=101.0;
      rates[i].low=99.0;
      rates[i].tick_volume=100;
      rates[i].real_volume=0;
      rates[i].spread=2;
     }
   // Closed signal bar at index 1, after the repeated equal-high/equal-low box.
   rates[1].tick_volume=250;
   if(bullish)
     {
      rates[1].high=102.0;
      rates[1].low=100.5;
      rates[1].open=100.6;
      rates[1].close=101.8;
     }
   else
     {
      rates[1].high=99.5;
      rates[1].low=98.0;
      rates[1].open=99.4;
      rates[1].close=98.2;
     }
  }

void BuildReflexive(SAxReflexiveSnapshot &snapshot)
  {
   snapshot.valid=true;
   snapshot.regimeAllowed=true;
   snapshot.directionalAlignment=true;
   snapshot.direction=1;
   snapshot.state=AX_REFLEX_EXPANSION;
   snapshot.efficiency=0.5;
   snapshot.atrAcceleration=1.5;
   snapshot.tickVelocityAtrPerSecond=0.03;
   snapshot.spreadToAtr=0.05;
   snapshot.spreadAdjustedRangeExpansion=1.7;
   snapshot.rangeExpansionAvailable=true;
   snapshot.flowPersistencePct=80.0;
   snapshot.flowImbalance=0.3;
   snapshot.directionalCoveragePct=70.0;
   snapshot.score=80.0;
   snapshot.sampleAgeMsc=5000;
   snapshot.reason="HARNESS";
  }

void OnStart(void)
  {
   CBrokenPegDetector detector;
   CLiquidityEngine liquidity;
   SAxReflexiveSnapshot reflexive;
   SAxBrokenPegSnapshot result;
   MqlRates rates[];
   bool ok=detector.Configure(10,1.0,0.10,0.10,1.80,0.65);
   Check("Valid configuration accepted",ok);

   Check("Invalid compression window rejected",
         !detector.Configure(3,1.0,0.10,0.10,1.80,0.65));
   ok=detector.Configure(10,1.0,0.10,0.10,1.80,0.65);
   Check("Valid configuration restored",ok);

   liquidity.Init(_Symbol,PERIOD_M1);
   BuildReflexive(reflexive);

   BuildRates(rates,32,0.20);
   ok=detector.EvaluateClosedBar(rates,ArraySize(rates),liquidity,
                                 reflexive,1.0,0.02,result);
   Check("Compression without tracked equal liquidity is not a breakout",
         ok && result.valid &&
         result.state==AX_BROKEN_PEG_COMPRESSED &&
         result.reason=="COMPRESSION_WITHOUT_TRACKED_EQUAL_LEVEL",
         " reason="+result.reason);

   BuildRates(rates,32,2.0);
   ok=detector.EvaluateClosedBar(rates,ArraySize(rates),liquidity,
                                 reflexive,1.0,0.02,result);
   Check("Wide range is rejected as non-compression",
         ok && result.valid && result.state==AX_BROKEN_PEG_NONE &&
         result.reason=="NO_QUALIFYING_COMPRESSION");

   BuildRates(rates,10,0.20);
   ok=detector.EvaluateClosedBar(rates,ArraySize(rates),liquidity,
                                 reflexive,1.0,0.02,result);
   Check("Insufficient bar history fails closed",
         !ok && !result.valid &&
         result.reason=="INVALID_OR_INSUFFICIENT_BAR_HISTORY");

   BuildRates(rates,32,0.20);
   ArraySetAsSeries(rates,false);
   ok=detector.EvaluateClosedBar(rates,ArraySize(rates),liquidity,
                                 reflexive,1.0,0.02,result);
   Check("Chronological rates array rejected",
         !ok && !result.valid);

   CLiquidityEngine missingLiquidity;
   missingLiquidity.Init(_Symbol,PERIOD_M1);
   missingLiquidity.SetTestEqualLevels(101.0,99.0);
   BuildPegRates(rates,true);
   SAxReflexiveSnapshot missing;
   BuildReflexive(missing);
   missing.valid=false;
   ok=detector.EvaluateClosedBar(rates,ArraySize(rates),missingLiquidity,
                                 missing,3.0,0.02,result);
   Check("Unavailable reflexive snapshot does not create signal",
         !ok && !result.valid &&
         result.reason=="REFLEXIVE_CONFIRMATION_UNAVAILABLE");

   // Positive-path fixtures use test-only injected equal liquidity levels.
   // The test hook is excluded from production builds by AX_TEST_HARNESS.
   CLiquidityEngine bullishLiquidity;
   bullishLiquidity.Init(_Symbol,PERIOD_M1);
   bullishLiquidity.SetTestEqualLevels(101.0,99.0);
   CBrokenPegDetector bullishDetector;
   bullishDetector.Configure(10,1.0,0.10,0.10,1.80,0.65);
   BuildPegRates(rates,true);
   BuildReflexive(reflexive);
   reflexive.direction=1;
   ok=bullishDetector.EvaluateClosedBar(rates,ArraySize(rates),
         bullishLiquidity,reflexive,3.0,0.02,result);
   Check("Bullish equal-high peg breakout confirmed",
         ok && result.valid && result.state==AX_BROKEN_PEG_BULLISH &&
         result.direction==1 &&
         result.reason=="BULLISH_BROKEN_PEG_CONFIRMED",
         " reason="+result.reason);

   ok=bullishDetector.EvaluateClosedBar(rates,ArraySize(rates),
         bullishLiquidity,reflexive,3.0,0.02,result);
   Check("Duplicate bullish signal bar rejected",
         !ok && !result.valid &&
         result.reason=="DUPLICATE_OR_OUT_OF_ORDER_SIGNAL_BAR");

   CLiquidityEngine bearishLiquidity;
   bearishLiquidity.Init(_Symbol,PERIOD_M1);
   bearishLiquidity.SetTestEqualLevels(101.0,99.0);
   CBrokenPegDetector bearishDetector;
   bearishDetector.Configure(10,1.0,0.10,0.10,1.80,0.65);
   BuildPegRates(rates,false);
   BuildReflexive(reflexive);
   reflexive.direction=-1;
   ok=bearishDetector.EvaluateClosedBar(rates,ArraySize(rates),
         bearishLiquidity,reflexive,3.0,0.02,result);
   Check("Bearish equal-low peg breakout confirmed",
         ok && result.valid && result.state==AX_BROKEN_PEG_BEARISH &&
         result.direction==-1 &&
         result.reason=="BEARISH_BROKEN_PEG_CONFIRMED",
         " reason="+result.reason);

   Print("BROKEN PEG DETECTOR HARNESS: passed=",g_passed,
         " failed=",g_failed);
   if(g_failed>0)
      Print("BROKEN PEG DETECTOR HARNESS RESULT: FAIL");
   else
      Print("BROKEN PEG DETECTOR HARNESS RESULT: PASS");
  }
//+------------------------------------------------------------------+
