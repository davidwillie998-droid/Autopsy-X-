//+------------------------------------------------------------------+
//|                                                    VWAPEngine.mqh |
//|  VWAP Trend Engine                                                |
//|                                                                    |
//|  Based on Zarattini & Aziz, "Volume Weighted Average Price (VWAP):|
//|  The Holy Grail for Day Trading Systems" (SSRN 4631351, 2023).    |
//|  Their finding: a bar closing on one side of VWAP tends to keep   |
//|  drifting that way. Their strategy anchors VWAP to a single NYSE  |
//|  session open (9:30am) and sizes aggressively (up to 100% of      |
//|  equity) - but ONLY because every trade carries a mechanical,     |
//|  never-skipped exit the instant a bar closes on the wrong side of |
//|  VWAP, which is what bounded their realized losses to roughly     |
//|  -4% even at 3x leverage. This EA's instruments (XAUUSD, major FX)|
//|  trade 24 hours with no single session open, so VWAP here is      |
//|  either a rolling trailing-window read (no session-boundary       |
//|  assumption at all) or anchored to whichever of the four real     |
//|  FX liquidity resets (Sydney/Tokyo/London/New York) most recently |
//|  passed - never the original paper's single NYSE anchor.          |
//|                                                                    |
//|  THE ACTUAL LESSON, restated where it matters most: the aggressive|
//|  sizing this engine can unlock (see CAdaptiveFlipEngine's VWAP    |
//|  alignment bonus) is legitimate ONLY because it is paired with a  |
//|  real, unconditional exit rule (CExitEngine's VWAP mechanical     |
//|  exit) - not because "VWAP predicts direction so size up." A      |
//|  bullish VWAP read alone, without that exit rule actually armed,  |
//|  earns no sizing bonus at all. See both engines' own comments.    |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_VWAPENGINE_MQH
#define AX_VWAPENGINE_MQH
#include "Defs.mqh"

class CVWAPEngine
  {
private:
   ENUM_AX_VWAP_MODE m_mode;
   int               m_rollingBars;
   int               m_sydneyHour;    // server-time hours (0-23) - broker-dependent, verify against
   int               m_tokyoHour;     // your broker's actual server timezone before trusting these
   int               m_londonHour;
   int               m_newYorkHour;
   double            m_deadbandAtrMult;

public:
                     CVWAPEngine(void)
     {
      m_mode=AX_VWAP_ROLLING; m_rollingBars=240;
      m_sydneyHour=22; m_tokyoHour=0; m_londonHour=8; m_newYorkHour=13;
      m_deadbandAtrMult=0.1;
     }

   void              Configure(const ENUM_AX_VWAP_MODE mode,const int rollingBars,
                                const int sydneyHour,const int tokyoHour,
                                const int londonHour,const int newYorkHour,
                                const double deadbandAtrMult)
     {
      m_mode         = mode;
      m_rollingBars  = MathMax(10,rollingBars);
      m_sydneyHour   = (int)AxClampD(sydneyHour,0,23);
      m_tokyoHour    = (int)AxClampD(tokyoHour,0,23);
      m_londonHour   = (int)AxClampD(londonHour,0,23);
      m_newYorkHour  = (int)AxClampD(newYorkHour,0,23);
      m_deadbandAtrMult = MathMax(0.0,deadbandAtrMult);
     }

   //--- computed fresh from real OHLCV data every call - no caching inside this method itself, no  ---
   //--- interpolation of missing bars. The EA's own call site chooses to invoke this once per new   ---
   //--- bar (see main.mq5), the same cadence CLiquidityEngine/CRegimeEngine/CVolumeProfileEngine     ---
   //--- already use for structural reads - that is a call-CADENCE choice for tick-loop performance,  ---
   //--- not an approximation of the VWAP value itself, which is exact real data every time this runs. ---
   //--- Returns -1 ("unavailable") rather than 0 when there isn't enough real data to compute a      ---
   //--- meaningful value - callers must treat -1 as "no read", never as a price. ---
   double            GetVWAP(const string symbol,const ENUM_TIMEFRAMES tf) const
     {
      if(m_mode==AX_VWAP_SESSION_ANCHORED) return(GetSessionAnchoredVwap(symbol,tf));
      return(GetRollingVwap(symbol,tf));
     }

   //--- BULLISH/BEARISH if price sits clearly on one side of VWAP, NEUTRAL if VWAP is unavailable  ---
   //--- or price is within m_deadbandAtrMult x ATR of it (avoids flip-flopping on noise at the line) ---
   string            ClassifyVWAPTrend(const double currentClose,const double vwapValue,
                                        const double atrPrice) const
     {
      if(vwapValue<=0) return("NEUTRAL"); // -1 (unavailable) or a defensive <=0 guard either way
      //--- atrPrice<=0 (e.g. CRegimeEngine still warming up, or its own AX_REGIME_UNSAFE guard active)  ---
      //--- means the anti-flip-flop deadband below CANNOT be computed, not that it should collapse to   ---
      //--- 0 - a 0 deadband removes the noise guard at exactly the moment the ATR reading is least       ---
      //--- trustworthy, letting sub-pip noise classify BULLISH/BEARISH (code-review finding). No usable  ---
      //--- ATR means no trustworthy classification either - NEUTRAL, not a guess. ---
      if(atrPrice<=0) return("NEUTRAL");
      double deadband = MathAbs(atrPrice)*m_deadbandAtrMult;
      if(MathAbs(currentClose-vwapValue)<=deadband) return("NEUTRAL");
      return(currentClose>vwapValue ? "BULLISH" : "BEARISH");
     }

   ENUM_AX_VWAP_MODE Mode(void) const { return(m_mode); }

private:
   double            GetRollingVwap(const string symbol,const ENUM_TIMEFRAMES tf) const
     {
      MqlRates rates[];
      ArraySetAsSeries(rates,true);
      //--- shift starts at 1, not 0 - shift 0 is the currently-forming, not-yet-closed bar. Including  ---
      //--- it would mix a partial, still-changing bar into the VWAP average (a real lookahead/staleness ---
      //--- issue: the exact same "no lookahead" rule StructureEngine.mqh's own CopyRates(...,1,...) call ---
      //--- already documents) and contradicts this file's own call site, which compares the result       ---
      //--- against iClose(...,1) - a strictly closed-bar price (code-review finding). ---
      int copied = CopyRates(symbol,tf,1,m_rollingBars,rates);
      // "insufficient bars" per Task 1: didn't get the full configured window - never silently
      // compute on a partial window pretending it's the configured one
      if(copied<m_rollingBars) return(-1);
      return(ComputeVwapFromRates(rates,copied));
     }

   //--- resets at whichever of the 4 configured FX session-open hours (server time) most recently   ---
   //--- passed - a 24-hour market has multiple genuine liquidity resets, not the original paper's    ---
   //--- single NYSE 9:30am anchor, so anchoring to just one of the four would misrepresent exactly    ---
   //--- the thing being adapted for. ---
   double            GetSessionAnchoredVwap(const string symbol,const ENUM_TIMEFRAMES tf) const
     {
      datetime anchor = FindSessionAnchor(TimeCurrent());
      //--- CopyRates(symbol,tf,anchor,TimeCurrent(),rates) (the original implementation) includes the  ---
      //--- currently-forming bar (its time range runs up to "now"), the same lookahead issue fixed in   ---
      //--- GetRollingVwap() above. iBarShift finds the shift of the bar COVERING `anchor` - shift 0 is    ---
      //--- always the forming bar, so this many bars, copied starting at shift 1, are exactly the real,   ---
      //--- CLOSED bars from the anchor to the most recent close (code-review finding). ---
      int barsSinceAnchor = iBarShift(symbol,tf,anchor,false);
      // iBarShift returns -1 on a hard error (no history for this symbol/timeframe) - rejected here
      // EXPLICITLY rather than relying on the <2 guard below to catch it by numeric accident (a real
      // trace found this: -1<2 happens to be true today, but that's not obviously true-by-design to a
      // future reader, and a later change to the threshold below could silently stop catching it).
      if(barsSinceAnchor<0) return(-1);
      // a session anchor can be minutes old right after a reset - require at least a couple of real
      // CLOSED bars before trusting the read, rather than computing VWAP off a single just-formed bar
      if(barsSinceAnchor<2) return(-1);
      MqlRates rates[];
      ArraySetAsSeries(rates,true);
      int copied = CopyRates(symbol,tf,1,barsSinceAnchor,rates);
      if(copied<2) return(-1);
      return(ComputeVwapFromRates(rates,copied));
     }

   datetime          FindSessionAnchor(const datetime now) const
     {
      MqlDateTime dt;
      TimeToStruct(now,dt);
      datetime todayStart = now - (dt.hour*3600+dt.min*60+dt.sec);

      int hours[4] = {m_sydneyHour,m_tokyoHour,m_londonHour,m_newYorkHour};
      for(int i=1;i<4;i++) // small insertion sort, ascending
        {
         int key=hours[i]; int j=i-1;
         while(j>=0 && hours[j]>key) { hours[j+1]=hours[j]; j--; }
         hours[j+1]=key;
        }

      datetime bestAnchor = 0;
      for(int i=0;i<4;i++)
        {
         datetime candidate = todayStart + hours[i]*3600;
         if(candidate<=now && candidate>bestAnchor) bestAnchor=candidate;
        }
      // now is before every one of today's session opens - the true anchor is yesterday's latest one
      if(bestAnchor==0) bestAnchor = todayStart - 86400 + hours[3]*3600;
      return(bestAnchor);
     }

   //--- typical price (H+L+C)/3 weighted by volume. real_volume is checked first across the whole   ---
   //--- window (summed, not per-bar - a feed either genuinely reports real traded size or it        ---
   //--- doesn't, so mixing real/tick weight bar-to-bar would be an inconsistent yardstick) and used  ---
   //--- only if that sum is positive; otherwise falls back to tick_volume, the realistic weight for  ---
   //--- spot FX/CFDs where real_volume is usually 0. If the chosen weight sums to zero across the    ---
   //--- whole window (degenerate/all-zero volume data), returns -1 rather than computing a           ---
   //--- meaningless unweighted average dressed up as a VWAP. ---
   double            ComputeVwapFromRates(const MqlRates &rates[],const int count) const
     {
      double sumRealVol=0;
      int    realVolBarCount=0;
      for(int i=0;i<count;i++)
        {
         double rv=(double)rates[i].real_volume;
         sumRealVol += rv;
         if(rv>0) realVolBarCount++;
        }
      //--- requires real_volume on a genuine STRICT MAJORITY of the window, not merely a positive SUM -  ---
      //--- a feed that only sporadically populates real_volume (a known quirk on some CFD/FX feeds) would---
      //--- otherwise let one or two bars carry the entire window's weight, collapsing what's meant to be  ---
      //--- a representative multi-bar average into effectively a single bar's typical price (code-review ---
      //--- finding). Falls back to tick_volume - reported on every bar this codebase's feeds ever see -   ---
      //--- whenever real_volume coverage isn't broad enough to trust as the weighting scheme.              ---
      //--- realVolBarCount*2>count (not realVolBarCount>=count/2) - integer division in count/2 rounds     ---
      //--- DOWN, so for an odd count (the session-anchored path's count is variable, e.g. a short/gapped    ---
      //--- session with count=3 or count=5) the old form only required 33%-40% coverage, not a genuine       ---
      //--- majority (a second trace caught this: 1 of 3 or 2 of 5 both satisfied `>=count/2` but neither      ---
      //--- is a majority). The multiplication form has no rounding and means exactly "more than half". ---
      bool useReal = (sumRealVol>0) && (realVolBarCount*2>count);

      double sumPV=0, sumV=0;
      for(int i=0;i<count;i++)
        {
         double vol = useReal ? (double)rates[i].real_volume : (double)rates[i].tick_volume;
         if(!MathIsValidNumber(rates[i].high) ||
            !MathIsValidNumber(rates[i].low) ||
            !MathIsValidNumber(rates[i].close) ||
            !MathIsValidNumber(vol) || vol<0.0 ||
            rates[i].high<=0.0 || rates[i].low<=0.0 ||
            rates[i].high<rates[i].low ||
            rates[i].close<rates[i].low || rates[i].close>rates[i].high)
            return(-1.0);
         double typical = (rates[i].high+rates[i].low+rates[i].close)/3.0;
         if(!MathIsValidNumber(typical) || typical<=0.0)
            return(-1.0);
         sumPV += typical*vol;
         sumV  += vol;
        }
      if(sumV<=0) return(-1);
      return(sumPV/sumV);
     }
  };
//+------------------------------------------------------------------+


// Portfolio wrapper: one independently configured VWAP engine and closed-bar
// cache per configured symbol. It never reads chart-symbol price or ATR data.
class CMultiSymbolVWAPRegistry
  {
private:
   CVWAPEngine m_engines[];
   string      m_symbols[];
   datetime    m_barTimes[];
   double      m_values[];
   string      m_trends[];
   int         m_atrHandles[];
   ENUM_TIMEFRAMES m_timeframe;
   int         m_atrPeriod;
   int         m_count;
   bool        m_ready;
   string      m_failureReason;

   int FindSymbol(const string symbol) const
     {
      for(int i=0;i<m_count;i++)
         if(m_symbols[i]==symbol) return(i);
      return(-1);
     }

public:
                     CMultiSymbolVWAPRegistry(void)
     {
      m_count=0;
      m_timeframe=PERIOD_CURRENT;
      m_atrPeriod=14;
      m_ready=false;
      m_failureReason="NOT_INITIALIZED";
     }

   void Release(void)
     {
      ArrayResize(m_engines,0);
      ArrayResize(m_symbols,0);
      ArrayResize(m_barTimes,0);
      ArrayResize(m_values,0);
      ArrayResize(m_trends,0);
      for(int i=0;i<ArraySize(m_atrHandles);i++)
         if(m_atrHandles[i]!=INVALID_HANDLE) IndicatorRelease(m_atrHandles[i]);
      ArrayResize(m_atrHandles,0);
      m_count=0;
      m_ready=false;
      m_failureReason="RELEASED";
     }

   bool Init(const string csvSymbols,const ENUM_TIMEFRAMES timeframe,
             const int atrPeriod,const ENUM_AX_VWAP_MODE mode,
             const int rollingBars,const int sydneyHour,const int tokyoHour,
             const int londonHour,const int newYorkHour,const double deadbandAtrMult)
     {
      Release();
      if(timeframe==PERIOD_CURRENT || atrPeriod<2)
        {
         m_failureReason="INVALID_VWAP_ATR_CONFIGURATION";
         return(false);
        }
      m_timeframe=timeframe;
      m_atrPeriod=atrPeriod;
      string tokens[];
      ushort separator=StringGetCharacter(",",0);
      int tokenCount=StringSplit(csvSymbols,separator,tokens);
      if(tokenCount<=0)
        {
         m_failureReason="EMPTY_VWAP_SYMBOL_UNIVERSE";
         return(false);
        }
      for(int token=0;token<tokenCount;token++)
        {
         string symbol=tokens[token];
         StringTrimLeft(symbol);
         StringTrimRight(symbol);
         if(StringLen(symbol)==0 || FindSymbol(symbol)>=0)
            continue;
         if(!SymbolSelect(symbol,true))
           {
            m_failureReason=StringFormat("VWAP_SYMBOL_SELECT_FAILED:%s",symbol);
            Release();
            m_failureReason=StringFormat("VWAP_SYMBOL_SELECT_FAILED:%s",symbol);
            return(false);
           }
         int next=m_count+1;
         if(ArrayResize(m_engines,next)!=next ||
            ArrayResize(m_symbols,next)!=next ||
            ArrayResize(m_barTimes,next)!=next ||
            ArrayResize(m_values,next)!=next ||
            ArrayResize(m_trends,next)!=next ||
            ArrayResize(m_atrHandles,next)!=next)
           {
            m_failureReason="VWAP_REGISTRY_ALLOCATION_FAILED";
            Release();
            m_failureReason="VWAP_REGISTRY_ALLOCATION_FAILED";
            return(false);
           }
         m_symbols[m_count]=symbol;
         m_engines[m_count].Configure(mode,rollingBars,sydneyHour,tokyoHour,
                                      londonHour,newYorkHour,deadbandAtrMult);
         m_barTimes[m_count]=0;
         m_values[m_count]=-1.0;
         m_trends[m_count]="NEUTRAL";
         m_atrHandles[m_count]=iATR(symbol,m_timeframe,m_atrPeriod);
         if(m_atrHandles[m_count]==INVALID_HANDLE)
           {
            m_failureReason=StringFormat("VWAP_ATR_HANDLE_FAILED:%s",symbol);
            Release();
            m_failureReason=StringFormat("VWAP_ATR_HANDLE_FAILED:%s",symbol);
            return(false);
           }
         m_count++;
        }
      if(m_count<=0)
        {
         m_failureReason="NO_VWAP_SYMBOL_CONTEXTS";
         return(false);
        }
      m_ready=true;
      m_failureReason="";
      return(true);
     }

   bool Read(const string symbol,const ENUM_TIMEFRAMES timeframe,
             double &vwapValue,string &vwapTrend,datetime &closedBarTime)
     {
      vwapValue=-1.0;
      vwapTrend="NEUTRAL";
      closedBarTime=0;
      int index=FindSymbol(symbol);
      if(!m_ready || index<0 || timeframe!=m_timeframe)
         return(false);
      datetime barTime=iTime(symbol,timeframe,1);
      double closedClose=iClose(symbol,timeframe,1);
      if(barTime<=0 || closedClose<=0.0 ||
         !MathIsValidNumber(closedClose))
        {
         m_failureReason=StringFormat("VWAP_CLOSED_BAR_UNAVAILABLE:%s",symbol);
         return(false);
        }

      if(m_barTimes[index]!=barTime)
        {
         double atrBuffer[];
         ArraySetAsSeries(atrBuffer,true);
         if(BarsCalculated(m_atrHandles[index])<m_atrPeriod+2 ||
            CopyBuffer(m_atrHandles[index],0,1,1,atrBuffer)!=1 ||
            ArraySize(atrBuffer)<1 || !MathIsValidNumber(atrBuffer[0]) ||
            atrBuffer[0]<=0.0)
           {
            m_failureReason=StringFormat("VWAP_ATR_UNAVAILABLE:%s",symbol);
            return(false);
           }
         double atrPrice=atrBuffer[0];
         double value=m_engines[index].GetVWAP(symbol,timeframe);
         string trend=m_engines[index].ClassifyVWAPTrend(closedClose,value,atrPrice);
         if(!MathIsValidNumber(value) || value<=0.0 ||
            (trend!="BULLISH" && trend!="BEARISH" && trend!="NEUTRAL"))
           {
            m_values[index]=-1.0;
            m_trends[index]="NEUTRAL";
            m_failureReason=StringFormat("VWAP_UNAVAILABLE_OR_INVALID:%s",symbol);
            return(false);
           }
         m_values[index]=value;
         m_trends[index]=trend;
         m_barTimes[index]=barTime;
        }
      vwapValue=m_values[index];
      vwapTrend=m_trends[index];
      closedBarTime=barTime;
      if(vwapValue<=0.0 || vwapTrend=="NEUTRAL")
        {
         m_failureReason=StringFormat("VWAP_NEUTRAL_OR_UNAVAILABLE:%s",symbol);
         return(false);
        }
      m_failureReason="";
      return(true);
     }

   bool Contains(const string symbol) const { return(FindSymbol(symbol)>=0); }
   int SymbolCount(void) const { return(m_count); }
   bool IsReady(void) const { return(m_ready); }
   string FailureReason(void) const { return(m_failureReason); }
  };

#endif // AX_VWAPENGINE_MQH
