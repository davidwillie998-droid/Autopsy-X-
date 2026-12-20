//+------------------------------------------------------------------+
//| AdvancedVWAPIntelligence.mqh                                     |
//| Five closed-bar VWAP research engines for AUTOPSY X FlipDemon.    |
//| Bounded score evidence only. No order, sizing, stop, or risk authority.  |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_ADVANCED_VWAP_INTELLIGENCE_MQH
#define AX_ADVANCED_VWAP_INTELLIGENCE_MQH

#include "Defs.mqh"

struct SAxAdvancedVwapSnapshot
  {
   bool available;
   datetime barTime;
   double dynamicSwingVwap;
   ENUM_AX_DIR dynamicSwingDirection;
   double swingHighAnchoredVwap;
   double swingLowAnchoredVwap;
   datetime swingHighAnchorTime;
   datetime swingLowAnchorTime;
   double mtfExecutionVwap;
   double mtfConfirmationVwap;
   double mtfMacroVwap;
   int mtfBullishVotes;
   int mtfBearishVotes;
   double bandVwap;
   double bandUpper1;
   double bandLower1;
   double bandUpper2;
   double bandLower2;
   double bandZScore;
   double movingVwap;
   double ema;
   double vwapSlopeAtr;
   double priceDistanceAtr;
   int aboveVwapBars;
   int belowVwapBars;
   double acceptanceRatio;
   bool bullishReclaim;
   bool bearishRejection;
   string regime;
   ENUM_AX_DIR crossoverDirection;
   bool bullishCross;
   bool bearishCross;
   int confluenceScore;
   string state;
   string reason;
  };

class CAdvancedVWAPIntelligence
  {
private:
   string m_symbol;
   ENUM_TIMEFRAMES m_executionTf;
   ENUM_TIMEFRAMES m_confirmationTf;
   ENUM_TIMEFRAMES m_macroTf;
   int m_swingLeft;
   int m_swingRight;
   int m_historyBars;
   int m_movingVwapPeriod;
   int m_emaPeriod;
   double m_bandDeviation;
   datetime m_lastBar;
   SAxAdvancedVwapSnapshot m_read;

   void Reset(void)
     {
      m_read.available=false;
      m_read.barTime=0;
      m_read.dynamicSwingVwap=-1.0;
      m_read.dynamicSwingDirection=AX_DIR_NONE;
      m_read.swingHighAnchoredVwap=-1.0;
      m_read.swingLowAnchoredVwap=-1.0;
      m_read.swingHighAnchorTime=0;
      m_read.swingLowAnchorTime=0;
      m_read.mtfExecutionVwap=-1.0;
      m_read.mtfConfirmationVwap=-1.0;
      m_read.mtfMacroVwap=-1.0;
      m_read.mtfBullishVotes=0;
      m_read.mtfBearishVotes=0;
      m_read.bandVwap=-1.0;
      m_read.bandUpper1=-1.0;
      m_read.bandLower1=-1.0;
      m_read.bandUpper2=-1.0;
      m_read.bandLower2=-1.0;
      m_read.bandZScore=0.0;
      m_read.movingVwap=-1.0;
      m_read.ema=-1.0;
      m_read.vwapSlopeAtr=0.0;
      m_read.priceDistanceAtr=0.0;
      m_read.aboveVwapBars=0;
      m_read.belowVwapBars=0;
      m_read.acceptanceRatio=0.0;
      m_read.bullishReclaim=false;
      m_read.bearishRejection=false;
      m_read.regime="UNAVAILABLE";
      m_read.crossoverDirection=AX_DIR_NONE;
      m_read.bullishCross=false;
      m_read.bearishCross=false;
      m_read.confluenceScore=0;
      m_read.state="UNAVAILABLE";
      m_read.reason="NOT_EVALUATED";
     }

   bool ValidRates(const MqlRates &rates[],const int count) const
     {
      if(count<2 || ArraySize(rates)<count) return(false);
      for(int i=0;i<count;i++)
        {
         if(!MathIsValidNumber(rates[i].open) ||
            !MathIsValidNumber(rates[i].high) ||
            !MathIsValidNumber(rates[i].low) ||
            !MathIsValidNumber(rates[i].close) ||
            rates[i].high<=0.0 || rates[i].low<=0.0 ||
            rates[i].high<rates[i].low || rates[i].close<=0.0 ||
            rates[i].close<rates[i].low || rates[i].close>rates[i].high)
            return(false);
        }
      return(true);
     }

   double BarVolume(const MqlRates &bar,const bool useReal) const
     {
      return(useReal ? (double)bar.real_volume : (double)bar.tick_volume);
     }

   bool UseRealVolume(const MqlRates &rates[],const int first,const int count) const
     {
      if(first<0 || count<1 || first+count>ArraySize(rates)) return(false);
      int positive=0;
      for(int i=first;i<first+count;i++)
         if(rates[i].real_volume>0) positive++;
      return(positive*2>count);
     }

   double WindowVWAP(const MqlRates &rates[],const int first,const int count) const
     {
      if(first<0 || count<2 || first+count>ArraySize(rates)) return(-1.0);
      bool useReal=UseRealVolume(rates,first,count);
      double sumPV=0.0,sumV=0.0;
      for(int i=first;i<first+count;i++)
        {
         double volume=BarVolume(rates[i],useReal);
         if(!MathIsValidNumber(volume) || volume<0.0) return(-1.0);
         double typical=(rates[i].high+rates[i].low+rates[i].close)/3.0;
         sumPV+=typical*volume;
         sumV+=volume;
        }
      if(!MathIsValidNumber(sumPV) || !MathIsValidNumber(sumV) || sumV<=0.0)
         return(-1.0);
      double result=sumPV/sumV;
      return(MathIsValidNumber(result) && result>0.0 ? result : -1.0);
     }

   bool IsSwingHigh(const MqlRates &rates[],const int shift) const
     {
      if(shift<m_swingRight || shift+m_swingLeft>=ArraySize(rates)) return(false);
      double pivot=rates[shift].high;
      for(int j=1;j<=m_swingRight;j++)
         if(pivot<=rates[shift-j].high) return(false);
      for(int j=1;j<=m_swingLeft;j++)
         if(pivot<rates[shift+j].high) return(false);
      return(true);
     }

   bool IsSwingLow(const MqlRates &rates[],const int shift) const
     {
      if(shift<m_swingRight || shift+m_swingLeft>=ArraySize(rates)) return(false);
      double pivot=rates[shift].low;
      for(int j=1;j<=m_swingRight;j++)
         if(pivot>=rates[shift-j].low) return(false);
      for(int j=1;j<=m_swingLeft;j++)
         if(pivot>rates[shift+j].low) return(false);
      return(true);
     }

   bool FindLatestSwings(const MqlRates &rates[],const int count,
                         int &highShift,int &lowShift) const
     {
      highShift=-1;
      lowShift=-1;
      for(int i=m_swingRight;i+m_swingLeft<count;i++)
        {
         if(highShift<0 && IsSwingHigh(rates,i)) highShift=i;
         if(lowShift<0 && IsSwingLow(rates,i)) lowShift=i;
         if(highShift>=0 && lowShift>=0) break;
        }
      return(highShift>=0 || lowShift>=0);
     }

   double AnchoredVWAP(const MqlRates &rates[],const int anchorShift,
                       const int count) const
     {
      if(anchorShift<0 || anchorShift>=count) return(-1.0);
      return(WindowVWAP(rates,0,anchorShift+1));
     }

   double CalculateEMA(const MqlRates &rates[],const int count,const int period,
                       const int startShift) const
     {
      if(period<2 || startShift<0 || startShift+period>count) return(-1.0);
      double alpha=2.0/((double)period+1.0);
      int oldest=startShift+period-1;
      double ema=rates[oldest].close;
      for(int i=oldest-1;i>=startShift;i--)
         ema=alpha*rates[i].close+(1.0-alpha)*ema;
      return(MathIsValidNumber(ema) && ema>0.0 ? ema : -1.0);
     }

   double CalculateMovingVWAP(const MqlRates &rates[],const int count,
                              const int period,const int window,const int startShift=0) const
     {
      if(period<2 || window<2 || startShift<0 || startShift+period+window-1>count) return(-1.0);
      double sum=0.0;
      for(int i=0;i<period;i++)
        {
         double value=WindowVWAP(rates,startShift+i,window);
         if(value<=0.0) return(-1.0);
         sum+=value;
        }
      double result=sum/(double)period;
      return(MathIsValidNumber(result) && result>0.0 ? result : -1.0);
     }

   bool CalculateBands(const MqlRates &rates[],const int count,
                       const double &vwap,double &deviation) const
     {
      deviation=0.0;
      if(count<2 || vwap<=0.0) return(false);
      bool useReal=UseRealVolume(rates,0,count);
      double sumVariance=0.0,sumVolume=0.0;
      for(int i=0;i<count;i++)
        {
         double volume=BarVolume(rates[i],useReal);
         double typical=(rates[i].high+rates[i].low+rates[i].close)/3.0;
         if(!MathIsValidNumber(volume) || volume<0.0) return(false);
         double delta=typical-vwap;
         sumVariance+=volume*delta*delta;
         sumVolume+=volume;
        }
      if(sumVolume<=0.0 || !MathIsValidNumber(sumVariance)) return(false);
      deviation=MathSqrt(sumVariance/sumVolume);
      return(MathIsValidNumber(deviation) && deviation>0.0);
     }

   double TimeframeVWAP(const ENUM_TIMEFRAMES tf) const
     {
      MqlRates rates[];
      ArraySetAsSeries(rates,true);
      int copied=CopyRates(m_symbol,tf,1,m_historyBars,rates);
      if(copied<m_historyBars || !ValidRates(rates,copied)) return(-1.0);
      return(WindowVWAP(rates,0,copied));
     }

   double CalculateATRFromRates(const MqlRates &rates[],const int count,
                                const int period) const
     {
      if(period<2 || count<period+1 || ArraySize(rates)<count) return(-1.0);
      double total=0.0;
      for(int i=0;i<period;i++)
        {
         double previousClose=rates[i+1].close;
         double trueRange=MathMax(rates[i].high-rates[i].low,
                           MathMax(MathAbs(rates[i].high-previousClose),
                                   MathAbs(rates[i].low-previousClose)));
         if(!MathIsValidNumber(trueRange) || trueRange<=0.0) return(-1.0);
         total+=trueRange;
        }
      double atr=total/(double)period;
      return(MathIsValidNumber(atr) && atr>0.0 ? atr : -1.0);
     }

   void CalculateAcceptance(const MqlRates &rates[],const int count)
     {
      const int window=8;
      if(count<m_historyBars+window-1) return;
      int above=0,below=0;
      for(int i=0;i<window;i++)
        {
         double historicalVwap=WindowVWAP(rates,i,m_historyBars);
         if(historicalVwap<=0.0) return;
         if(rates[i].close>historicalVwap) above++;
         else if(rates[i].close<historicalVwap) below++;
        }
      m_read.aboveVwapBars=above;
      m_read.belowVwapBars=below;
      m_read.acceptanceRatio=(double)MathMax(above,below)/(double)window;
     }

   void BuildConfluence(const double closePrice)
     {
      int score=0;
      if(m_read.dynamicSwingVwap>0.0 && m_read.dynamicSwingDirection!=AX_DIR_NONE)
         score+=(m_read.dynamicSwingDirection==AX_DIR_BUY ? 1 : -1)*2;
      if(m_read.mtfBullishVotes>=2) score+=2;
      else if(m_read.mtfBearishVotes>=2) score-=2;
      if(m_read.bandVwap>0.0 && MathAbs(m_read.bandZScore)<=1.0)
         score+=(closePrice>m_read.bandVwap ? 1 : closePrice<m_read.bandVwap ? -1 : 0);
      if(m_read.crossoverDirection!=AX_DIR_NONE)
         score+=(m_read.crossoverDirection==AX_DIR_BUY ? 1 : -1)*2;
      if(MathAbs(m_read.vwapSlopeAtr)>=0.10)
         score+=(m_read.vwapSlopeAtr>0.0 ? 1 : -1)*2;
      if(m_read.acceptanceRatio>=0.625)
        {
         if(m_read.aboveVwapBars>m_read.belowVwapBars) score++;
         else if(m_read.belowVwapBars>m_read.aboveVwapBars) score--;
        }
      if(m_read.bullishReclaim) score++;
      else if(m_read.bearishRejection) score--;
      // Extreme extension is not rewarded as continuation evidence. It is
      // explicitly classified so callers can avoid chasing stretched price.
      if(MathAbs(m_read.priceDistanceAtr)>=2.5)
         score=(int)MathRound((double)score*0.5);
      m_read.confluenceScore=(int)AxClampD((double)score,-10.0,10.0);
     }

public:
                     CAdvancedVWAPIntelligence(void)
     {
      m_symbol="";
      m_executionTf=PERIOD_M1;
      m_confirmationTf=PERIOD_M5;
      m_macroTf=PERIOD_H1;
      m_swingLeft=3;
      m_swingRight=3;
      m_historyBars=240;
      m_movingVwapPeriod=10;
      m_emaPeriod=20;
      m_bandDeviation=1.0;
      m_lastBar=0;
      Reset();
     }

   bool Configure(const string symbol,const ENUM_TIMEFRAMES executionTf,
                  const ENUM_TIMEFRAMES confirmationTf,const ENUM_TIMEFRAMES macroTf,
                  const int historyBars=240,const int swingLeft=3,
                  const int swingRight=3,const int movingVwapPeriod=10,
                  const int emaPeriod=20,const double bandDeviation=1.0)
     {
      if(StringLen(symbol)<1 || executionTf<=0 || confirmationTf<=0 || macroTf<=0 ||
         historyBars<30 || historyBars>2048 || swingLeft<1 || swingLeft>20 ||
         swingRight<1 || swingRight>20 || movingVwapPeriod<2 ||
         movingVwapPeriod>100 || emaPeriod<2 || emaPeriod>200 ||
         !MathIsValidNumber(bandDeviation) || bandDeviation<=0.0 || bandDeviation>5.0)
         return(false);
      m_symbol=symbol;
      m_executionTf=executionTf;
      m_confirmationTf=confirmationTf;
      m_macroTf=macroTf;
      m_historyBars=historyBars;
      m_swingLeft=swingLeft;
      m_swingRight=swingRight;
      m_movingVwapPeriod=movingVwapPeriod;
      m_emaPeriod=emaPeriod;
      m_bandDeviation=bandDeviation;
      m_lastBar=0;
      Reset();
      return(true);
     }

   bool Update(const bool force=false)
     {
      if(StringLen(m_symbol)<1) { Reset(); m_read.reason="NOT_CONFIGURED"; return(false); }
      datetime closedBarTime=iTime(m_symbol,m_executionTf,1);
      if(closedBarTime<=0) { Reset(); m_read.reason="EXECUTION_TIMEFRAME_HISTORY_UNAVAILABLE"; return(false); }
      if(!force && closedBarTime==m_lastBar) return(m_read.available);

      Reset();
      MqlRates rates[];
      ArraySetAsSeries(rates,true);
      int required=movingRequired();
      int copied=CopyRates(m_symbol,m_executionTf,1,required,rates);
      if(copied<required || !ValidRates(rates,copied))
        {
         m_read.reason="EXECUTION_OHLCV_HISTORY_INCOMPLETE_OR_INVALID";
         m_lastBar=closedBarTime;
         return(false);
        }
      m_read.barTime=closedBarTime;

      int highShift=-1,lowShift=-1;
      if(FindLatestSwings(rates,copied,highShift,lowShift))
        {
         if(highShift>=0)
           {
            m_read.swingHighAnchoredVwap=AnchoredVWAP(rates,highShift,copied);
            m_read.swingHighAnchorTime=rates[highShift].time;
           }
         if(lowShift>=0)
           {
            m_read.swingLowAnchoredVwap=AnchoredVWAP(rates,lowShift,copied);
            m_read.swingLowAnchorTime=rates[lowShift].time;
           }
         int dynamicShift=-1;
         if(highShift>=0 && lowShift>=0)
            dynamicShift=(highShift<lowShift ? highShift : lowShift);
         else dynamicShift=(highShift>=0 ? highShift : lowShift);
         m_read.dynamicSwingVwap=AnchoredVWAP(rates,dynamicShift,copied);
         if(m_read.dynamicSwingVwap>0.0)
           {
            if(rates[0].close>m_read.dynamicSwingVwap) m_read.dynamicSwingDirection=AX_DIR_BUY;
            else if(rates[0].close<m_read.dynamicSwingVwap) m_read.dynamicSwingDirection=AX_DIR_SELL;
           }
        }

      m_read.mtfExecutionVwap=WindowVWAP(rates,0,m_historyBars);
      m_read.mtfConfirmationVwap=TimeframeVWAP(m_confirmationTf);
      m_read.mtfMacroVwap=TimeframeVWAP(m_macroTf);
      if(m_read.mtfExecutionVwap>0.0 && rates[0].close>m_read.mtfExecutionVwap) m_read.mtfBullishVotes++;
      else if(m_read.mtfExecutionVwap>0.0 && rates[0].close<m_read.mtfExecutionVwap) m_read.mtfBearishVotes++;
      if(m_read.mtfConfirmationVwap>0.0)
        {
         double c=iClose(m_symbol,m_confirmationTf,1);
         if(c>m_read.mtfConfirmationVwap) m_read.mtfBullishVotes++;
         else if(c>0.0 && c<m_read.mtfConfirmationVwap) m_read.mtfBearishVotes++;
        }
      if(m_read.mtfMacroVwap>0.0)
        {
         double c=iClose(m_symbol,m_macroTf,1);
         if(c>m_read.mtfMacroVwap) m_read.mtfBullishVotes++;
         else if(c>0.0 && c<m_read.mtfMacroVwap) m_read.mtfBearishVotes++;
        }

      m_read.bandVwap=m_read.mtfExecutionVwap;
      double atr=CalculateATRFromRates(rates,copied,14);
      if(atr>0.0 && m_read.bandVwap>0.0)
        {
         m_read.priceDistanceAtr=(rates[0].close-m_read.bandVwap)/atr;
         double olderVwap=WindowVWAP(rates,5,m_historyBars);
         if(olderVwap>0.0)
            m_read.vwapSlopeAtr=(m_read.bandVwap-olderVwap)/atr;
        }
      CalculateAcceptance(rates,copied);
      double priorClose=rates[1].close;
      double priorVwap=WindowVWAP(rates,1,m_historyBars);
      if(priorVwap>0.0 && m_read.bandVwap>0.0)
        {
         m_read.bullishReclaim=(priorClose<=priorVwap && rates[0].close>m_read.bandVwap);
         m_read.bearishRejection=(priorClose>=priorVwap && rates[0].close<m_read.bandVwap);
        }
      if(MathAbs(m_read.vwapSlopeAtr)>=0.10 &&
         m_read.acceptanceRatio>=0.625 &&
         MathAbs(m_read.priceDistanceAtr)<2.5)
         m_read.regime=(m_read.vwapSlopeAtr>0.0 ? "TREND_UP" : "TREND_DOWN");
      else if(MathAbs(m_read.priceDistanceAtr)>=2.5)
         m_read.regime="EXTENDED";
      else
         m_read.regime="BALANCED";
      double deviation=0.0;
      if(CalculateBands(rates,m_historyBars,m_read.bandVwap,deviation))
        {
         m_read.bandUpper1=m_read.bandVwap+deviation*m_bandDeviation;
         m_read.bandLower1=m_read.bandVwap-deviation*m_bandDeviation;
         m_read.bandUpper2=m_read.bandVwap+deviation*m_bandDeviation*2.0;
         m_read.bandLower2=m_read.bandVwap-deviation*m_bandDeviation*2.0;
         m_read.bandZScore=(rates[0].close-m_read.bandVwap)/deviation;
        }

      m_read.movingVwap=CalculateMovingVWAP(rates,copied,m_movingVwapPeriod,m_historyBars);
      m_read.ema=CalculateEMA(rates,copied,m_emaPeriod,0);
      double priorMoving=CalculateMovingVWAP(rates,copied,m_movingVwapPeriod,m_historyBars,1);
      double priorEma=CalculateEMA(rates,copied,m_emaPeriod,1);
      if(m_read.movingVwap>0.0 && m_read.ema>0.0 &&
         priorVwap>0.0 && priorMoving>0.0 && priorEma>0.0)
        {
         m_read.bullishCross=(priorVwap<=priorMoving && m_read.mtfExecutionVwap>m_read.movingVwap &&
                              rates[0].close>m_read.ema);
         m_read.bearishCross=(priorVwap>=priorMoving && m_read.mtfExecutionVwap<m_read.movingVwap &&
                              rates[0].close<m_read.ema);
         if(m_read.bullishCross) m_read.crossoverDirection=AX_DIR_BUY;
         else if(m_read.bearishCross) m_read.crossoverDirection=AX_DIR_SELL;
        }

      // Advanced confluence is available only when execution, confirmation
      // and macro VWAPs plus volatility-normalized context are all valid.
      // A partial snapshot remains inspectable but cannot add entry score.
      m_read.available=(m_read.mtfExecutionVwap>0.0 &&
                        m_read.mtfConfirmationVwap>0.0 &&
                        m_read.mtfMacroVwap>0.0 &&
                        atr>0.0 && m_read.movingVwap>0.0 && m_read.ema>0.0);
      m_read.state=m_read.available ? "READY" : "PARTIAL";
      m_read.reason=m_read.available ? "CLOSED_BAR_VWAP_ENGINES_UPDATED" :
                                       "ADVANCED_VWAP_REQUIRED_CONTEXT_MISSING";
      BuildConfluence(rates[0].close);
      m_lastBar=closedBarTime;
      return(m_read.available);
     }

   SAxAdvancedVwapSnapshot Read(void) const { return(m_read); }
   datetime LastBarTime(void) const { return(m_lastBar); }

private:
   int movingRequired(void) const
     {
      return(m_historyBars+m_movingVwapPeriod);
     }
  };

// Portfolio-wide advanced VWAP registry. Each symbol owns its own swing
// anchors, MTF history and closed-bar cache. One symbol's missing history
// never substitutes another symbol's price, ATR or volume observations.
class CMultiSymbolAdvancedVWAPRegistry
  {
private:
   CAdvancedVWAPIntelligence m_engines[];
   string m_symbols[];
   int m_count;
   bool m_ready;
   string m_failureReason;

   int FindSymbol(const string symbol) const
     {
      for(int i=0;i<m_count;i++)
         if(m_symbols[i]==symbol) return(i);
      return(-1);
     }

public:
                     CMultiSymbolAdvancedVWAPRegistry(void)
     {
      m_count=0;
      m_ready=false;
      m_failureReason="NOT_INITIALIZED";
     }

   void Release(void)
     {
      ArrayResize(m_engines,0);
      ArrayResize(m_symbols,0);
      m_count=0;
      m_ready=false;
      m_failureReason="RELEASED";
     }

   bool Init(const string csvSymbols,const ENUM_TIMEFRAMES executionTf,
             const ENUM_TIMEFRAMES confirmationTf,const ENUM_TIMEFRAMES macroTf,
             const int historyBars=240,const int swingLeft=3,
             const int swingRight=3,const int movingVwapPeriod=10,
             const int emaPeriod=20,const double bandDeviation=1.0)
     {
      Release();
      string tokens[];
      ushort separator=StringGetCharacter(",",0);
      int tokenCount=StringSplit(csvSymbols,separator,tokens);
      if(tokenCount<=0)
        {
         m_failureReason="EMPTY_ADVANCED_VWAP_SYMBOL_UNIVERSE";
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
            m_failureReason=StringFormat("ADVANCED_VWAP_SYMBOL_SELECT_FAILED:%s",symbol);
            Release();
            m_failureReason=StringFormat("ADVANCED_VWAP_SYMBOL_SELECT_FAILED:%s",symbol);
            return(false);
           }
         int next=m_count+1;
         if(ArrayResize(m_engines,next)!=next || ArrayResize(m_symbols,next)!=next)
           {
            m_failureReason="ADVANCED_VWAP_REGISTRY_ALLOCATION_FAILED";
            Release();
            m_failureReason="ADVANCED_VWAP_REGISTRY_ALLOCATION_FAILED";
            return(false);
           }
         if(!m_engines[m_count].Configure(symbol,executionTf,confirmationTf,
                                           macroTf,historyBars,swingLeft,swingRight,
                                           movingVwapPeriod,emaPeriod,bandDeviation))
           {
            m_failureReason=StringFormat("ADVANCED_VWAP_CONFIGURATION_FAILED:%s",symbol);
            Release();
            m_failureReason=StringFormat("ADVANCED_VWAP_CONFIGURATION_FAILED:%s",symbol);
            return(false);
           }
         m_symbols[m_count]=symbol;
         m_count++;
        }
      if(m_count<=0)
        {
         m_failureReason="NO_ADVANCED_VWAP_SYMBOL_CONTEXTS";
         return(false);
        }
      m_ready=true;
      m_failureReason="";
      return(true);
     }

   bool UpdateAll(void)
     {
      if(!m_ready) return(false);
      bool allReady=true;
      for(int i=0;i<m_count;i++)
         if(!m_engines[i].Update(false))
            allReady=false;
      return(allReady);
     }

   bool Read(const string symbol,SAxAdvancedVwapSnapshot &snapshot) const
     {
      int index=FindSymbol(symbol);
      if(!m_ready || index<0)
         return(false);
      snapshot=m_engines[index].Read();
      return(snapshot.available);
     }

   bool Contains(const string symbol) const { return(FindSymbol(symbol)>=0); }
   int SymbolCount(void) const { return(m_count); }
   bool IsReady(void) const { return(m_ready); }
   string FailureReason(void) const { return(m_failureReason); }
  };

#endif // AX_ADVANCED_VWAP_INTELLIGENCE_MQH
