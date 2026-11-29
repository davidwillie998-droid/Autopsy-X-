//+------------------------------------------------------------------+
//|                         ElliottWaveMatrixHarness.mq5            |
//| Deterministic synthetic fixture harness for ElliottWaveMatrix.   |
//| Run manually in MT5 Strategy Tester or terminal as a Script.     |
//+------------------------------------------------------------------+
#property strict
#property script_show_inputs

#include <AutopsyX/ElliottWaveMatrix.mqh>

#define AX_EW_FIXTURE_BARS 31
#define AX_EW_FIXTURE_PIVOT_SPACING 4

int g_passed=0;
int g_failed=0;

void RecordCheck(const string name,const bool passed,const string detail="")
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

void BuildFixture(const double &prices[],
                  const bool &isHigh[],
                  const int pivotCount,
                  MqlRates &rates[])
  {
   ArrayResize(rates,AX_EW_FIXTURE_BARS);
   ArraySetAsSeries(rates,true);

   for(int i=0;i<AX_EW_FIXTURE_BARS;i++)
     {
      rates[i].time=D'2026.01.01 00:00'+(AX_EW_FIXTURE_BARS-i)*PeriodSeconds(PERIOD_M15);
      rates[i].open=100.5;
      rates[i].close=100.5;
      rates[i].high=101.0;
      rates[i].low=100.0;
      rates[i].tick_volume=100;
      rates[i].real_volume=0;
      rates[i].spread=10;
     }

   // Pivot positions are defined oldest-to-newest. Series indexing reverses
   // their array indices, while the classifier's loop restores chronology.
   for(int p=0;p<pivotCount;p++)
     {
      int chronologicalPosition=3+p*AX_EW_FIXTURE_PIVOT_SPACING;
      int seriesIndex=AX_EW_FIXTURE_BARS-1-chronologicalPosition;
      if(isHigh[p])
        {
         rates[seriesIndex].high=prices[p];
         rates[seriesIndex].low=prices[p]-5.0;
        }
      else
        {
         rates[seriesIndex].high=prices[p]+5.0;
         rates[seriesIndex].low=prices[p];
        }
     }
  }

void OnStart(void)
  {
   CElliottWaveMatrix engine;
   SAxElliottWaveResult result;
   MqlRates rates[];

   double bullishPrices[6]={80.0,120.0,95.0,140.0,110.0,150.0};
   bool bullishTypes[6]={false,true,false,true,false,true};
   BuildFixture(bullishPrices,bullishTypes,6,rates);
   bool ok=engine.Analyze(rates,ArraySize(rates),result);
   RecordCheck("Bullish five-wave fixture",
               ok && result.classification==AX_EW_BULLISH_IMPULSE &&
               result.structurallyValid,
               " classification="+IntegerToString((int)result.classification));

   double bearishPrices[6]={150.0,110.0,135.0,95.0,120.0,80.0};
   bool bearishTypes[6]={true,false,true,false,true,false};
   BuildFixture(bearishPrices,bearishTypes,6,rates);
   ok=engine.Analyze(rates,ArraySize(rates),result);
   RecordCheck("Bearish five-wave fixture",
               ok && result.classification==AX_EW_BEARISH_IMPULSE &&
               result.structurallyValid,
               " classification="+IntegerToString((int)result.classification));

   double correctionPrices[4]={150.0,100.0,130.0,80.0};
   bool correctionTypes[4]={true,false,true,false};
   BuildFixture(correctionPrices,correctionTypes,4,rates);
   ok=engine.Analyze(rates,ArraySize(rates),result);
   RecordCheck("ABC corrective candidate fixture",
               ok && result.classification==AX_EW_CORRECTIVE_CANDIDATE &&
               result.structurallyValid,
               " classification="+IntegerToString((int)result.classification));

   BuildFixture(bullishPrices,bullishTypes,6,rates);
   ArraySetAsSeries(rates,false);
   ok=engine.Analyze(rates,ArraySize(rates),result);
   RecordCheck("Chronological array rejected",
               !ok && result.classification==AX_EW_UNCERTAIN,
               " reason="+result.reason);

   BuildFixture(bullishPrices,bullishTypes,6,rates);
   ok=engine.Analyze(rates,ArraySize(rates)+1,result);
   RecordCheck("Out-of-range rates count rejected",
               !ok && result.classification==AX_EW_UNCERTAIN,
               " reason="+result.reason);

   Print("Elliott Wave harness complete. Passed=",g_passed,
         " Failed=",g_failed);
   if(g_failed>0)
      Print("RESULT: FAIL. Inspect failed fixture diagnostics above.");
   else
      Print("RESULT: PASS. Synthetic structural fixtures passed.");
  }
//+------------------------------------------------------------------+
