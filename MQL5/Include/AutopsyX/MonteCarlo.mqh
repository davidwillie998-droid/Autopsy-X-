//+------------------------------------------------------------------+
//|                                                    MonteCarlo.mqh |
//|  Monte Carlo Report Engine (FLIPDEMON EXTREME upgrade, spec       |
//|  section 30) - REPORT ONLY, never touches live risk sizing.       |
//|                                                                    |
//|  Method: circular moving-block bootstrap over closed-trade R.      |
//|  Each path samples contiguous blocks, preserving local outcome     |
//|  order, short-range serial dependence and losing-streak structure. |
//|  REPORT ONLY: no live risk sizing or execution authority.          |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MONTECARLO_MQH
#define AX_MONTECARLO_MQH
#include "Defs.mqh"

#define AX_MC_MIN_SAMPLE 20
#define AX_MC_MIN_SIMULATIONS 100

struct SAxMonteCarloReport
  {
   bool     valid;
   int      sampleTrades;
   int      simulations;
   int      blockSize;
   double   medianMaxDrawdownR;
   double   p95MaxDrawdownR;
   double   worstMaxDrawdownR;
   int      medianLosingStreak;
   int      p95LosingStreak;
   int      worstLosingStreak;
   double   medianTotalReturnR;
   double   p5TotalReturnR;    // pessimistic scenario
   double   p95TotalReturnR;   // optimistic scenario
   uint     randomSeed;         // effective seed; pass a non-zero seed for reproducible runs
   string   note;
  };

class CMonteCarloEngine
  {
private:
   bool RandomIndex(const int upperExclusive,int &index) const
     {
      index=-1;
      if(upperExclusive<=0) return(false);

      // Combine two MathRand draws, then reject the incomplete tail so
      // every historical start index has equal selection probability.
      const long range=1073741824;
      const long limit=range-(range%upperExclusive);
      for(int attempt=0;attempt<16;attempt++)
        {
         const long raw=(long)MathRand()*32768+(long)MathRand();
         if(raw<limit)
           {
            index=(int)(raw%upperExclusive);
            return(true);
           }
        }
      return(false);
     }

public:
   SAxMonteCarloReport Run(const double &rMultiples[],const int simulations=1000,const int blockSize=5,const uint seed=0) const
     {
      SAxMonteCarloReport rep;
      rep.valid=false;
      rep.sampleTrades=ArraySize(rMultiples);
      rep.simulations=simulations;
      rep.blockSize=blockSize;
      rep.medianMaxDrawdownR=0; rep.p95MaxDrawdownR=0; rep.worstMaxDrawdownR=0;
      rep.medianLosingStreak=0; rep.p95LosingStreak=0; rep.worstLosingStreak=0;
      rep.medianTotalReturnR=0; rep.p5TotalReturnR=0; rep.p95TotalReturnR=0;
      rep.randomSeed=0;
      rep.note="";

      if(rep.sampleTrades<AX_MC_MIN_SAMPLE)
        {
         rep.note=StringFormat("Need >=%d closed trades for a meaningful bootstrap (have %d)",
                                AX_MC_MIN_SAMPLE,rep.sampleTrades);
         return(rep);
        }
      if(blockSize<1 || blockSize>rep.sampleTrades)
        {
         rep.note=StringFormat("Block size must be between 1 and the sample length (requested %d, sample %d)",
                               blockSize,rep.sampleTrades);
         return(rep);
        }
      for(int validationIndex=0;validationIndex<rep.sampleTrades;validationIndex++)
        {
         if(!MathIsValidNumber(rMultiples[validationIndex]))
           {
            rep.note=StringFormat("Invalid non-finite R-multiple at sample index %d",validationIndex);
            return(rep);
           }
        }
      if(simulations<AX_MC_MIN_SIMULATIONS)
        {
         rep.note=StringFormat("Need >=%d simulations for a stable distribution read (requested %d)",
                                AX_MC_MIN_SIMULATIONS,simulations);
         return(rep);
        }

      // A caller-supplied seed makes a report exactly reproducible. A zero seed
      // uses the terminal tick counter as a best-effort session seed. Do not claim
      // independent entropy: MathRand is a pseudo-random generator, not a CSPRNG.
      rep.randomSeed=(seed==0 ? (uint)GetTickCount() : seed);
      MathSrand((int)rep.randomSeed);

      double ddResults[];
      int    streakResults[];
      double retResults[];
      if(ArrayResize(ddResults,simulations)!=simulations ||
         ArrayResize(streakResults,simulations)!=simulations ||
         ArrayResize(retResults,simulations)!=simulations)
        {
         rep.note="Unable to allocate Monte Carlo result buffers";
         return(rep);
        }

      for(int s=0;s<simulations;s++)
        {
         double equityR=0, peakR=0, maxDdR=0;
         int curStreak=0, worstStreak=0;
         int t=0;
         while(t<rep.sampleTrades)
           {
            int blockStart=-1;
            if(!RandomIndex(rep.sampleTrades,blockStart))
              {
               rep.note="Random index generation failed during block bootstrap";
               return(rep);
              }

            // Copy one contiguous circular block before selecting another start.
            // The final block is truncated so every path has exactly sampleTrades.
            for(int offset=0;offset<blockSize && t<rep.sampleTrades;offset++)
              {
               const int idx=(blockStart+offset)%rep.sampleTrades;
               const double r=rMultiples[idx];

               equityR += r;
               if(equityR>peakR) peakR=equityR;
               const double dd=peakR-equityR;
               if(dd>maxDdR) maxDdR=dd;

               if(r<0) { curStreak++; if(curStreak>worstStreak) worstStreak=curStreak; }
               else curStreak=0;
               t++;
              }
           }
         ddResults[s]=maxDdR;
         streakResults[s]=worstStreak;
         retResults[s]=equityR;
        }

      ArraySort(ddResults);
      ArraySort(streakResults);
      ArraySort(retResults);

      // Nearest-rank quantiles: rank=ceil(q*N), converted to zero-based index.
      // This avoids the downward percentile bias from truncating q*N.
      int p50 = (int)MathMax(0.0,MathCeil(0.50*simulations)-1.0);
      int p95 = (int)MathMax(0.0,MathCeil(0.95*simulations)-1.0);
      int p5  = (int)MathMax(0.0,MathCeil(0.05*simulations)-1.0);

      rep.medianMaxDrawdownR = ddResults[p50];
      rep.p95MaxDrawdownR    = ddResults[p95];
      rep.worstMaxDrawdownR  = ddResults[simulations-1];

      rep.medianLosingStreak = streakResults[p50];
      rep.p95LosingStreak    = streakResults[p95];
      rep.worstLosingStreak  = streakResults[simulations-1];

      rep.medianTotalReturnR = retResults[p50];
      rep.p5TotalReturnR     = retResults[p5];
      rep.p95TotalReturnR    = retResults[p95];

      rep.valid=true;
      rep.note=StringFormat("Circular moving-block bootstrap: %d simulations, %d trades per path, block size %d, source sample %d",
                             simulations,rep.sampleTrades,blockSize,rep.sampleTrades);
      return(rep);
     }
  };
//+------------------------------------------------------------------+
#endif // AX_MONTECARLO_MQH
