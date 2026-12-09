//+------------------------------------------------------------------+
//| MultiSymbolTrendContext.mqh                                      |
//| Independent per-symbol market and directional authority context. |
//| This class is a building block for the one-chart portfolio host.  |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MULTISYMBOL_TREND_CONTEXT_MQH
#define AX_MULTISYMBOL_TREND_CONTEXT_MQH

#include "Defs.mqh"
#include "MarketData.mqh"
#include "W1InstitutionalDirection.mqh"
#include "D1InstitutionalLevels.mqh"
#include "H4TrendBreakoutEngine.mqh"
#include "PrecisionEntryEngine.mqh"

class CMultiSymbolTrendContext
  {
private:
   string                       m_symbol;
   CMarketData                  m_market;
   CW1InstitutionalDirection    m_w1;
   CD1InstitutionalLevels       m_d1;
   CH4TrendBreakoutEngine       m_h4;
   CPrecisionEntryEngine        m_precision;
   bool                         m_initialized;
   bool                         m_w1Ready;
   bool                         m_d1Ready;
   bool                         m_h4Ready;
   bool                         m_precisionReady;
   string                       m_failureReason;

public:
                              CMultiSymbolTrendContext(void)
     {
      m_symbol="";
      m_initialized=false;
      m_w1Ready=false;
      m_d1Ready=false;
      m_h4Ready=false;
      m_precisionReady=false;
      m_failureReason="NOT_INITIALIZED";
     }

   bool Init(const string symbol,
             const ENUM_TIMEFRAMES precisionTimeframe,
             const double precisionMinBodyRatio,
             const double precisionMinRangeAtr,
             const double precisionCloseLocation)
     {
      Release();
      if(StringLen(symbol)==0 || !SymbolSelect(symbol,true))
        {
         m_failureReason="SYMBOL_SELECTION_FAILED";
         return(false);
        }
      m_symbol=symbol;
      if(!m_market.Init(m_symbol))
        {
         m_failureReason="MARKET_DATA_INIT_FAILED";
         return(false);
        }

      // Each context owns its own symbol-bound indicator and structure engines.
      // A missing timeframe history leaves that symbol directionally unavailable;
      // it never borrows the chart symbol's trend state.
      m_w1Ready=m_w1.Init(m_symbol,260,30);
      m_d1Ready=m_d1.Init(m_symbol,180,30);
      m_h4Ready=m_h4.Init(m_symbol,PERIOD_H4,400,20);
      m_precisionReady=m_precision.Init(m_symbol,precisionTimeframe,20,50,14,
                                         precisionMinBodyRatio,precisionMinRangeAtr,
                                         precisionCloseLocation);
      m_initialized=true;
      if(!m_w1Ready || !m_d1Ready || !m_h4Ready || !m_precisionReady)
        {
         m_failureReason=StringFormat("DIRECTION_CONTEXT_INCOMPLETE W1=%s D1=%s H4=%s M15=%s",
                                      m_w1Ready?"READY":"UNAVAILABLE",
                                      m_d1Ready?"READY":"UNAVAILABLE",
                                      m_h4Ready?"READY":"UNAVAILABLE",
                                      m_precisionReady?"READY":"UNAVAILABLE");
         return(false);
        }
      m_failureReason="";
      return(true);
     }

   void Release(void)
     {
      m_h4.Release();
      m_precision.Release();
      m_initialized=false;
      m_w1Ready=false;
      m_d1Ready=false;
      m_h4Ready=false;
      m_precisionReady=false;
     }

   bool Update(const bool force=false)
     {
      if(!m_initialized) return(false);
      m_market.OnTickUpdate();
      m_w1Ready=m_w1.Update(force);
      m_d1Ready=m_d1.Update(force);
      m_h4Ready=m_h4.Update(force);
      // PrecisionEntryEngine reads only completed bars in AllowsDirection().
      m_precisionReady=m_precision.Ready();
      if(!m_w1Ready || !m_d1Ready || !m_h4Ready || !m_precisionReady)
        {
         m_failureReason=StringFormat("DIRECTION_CONTEXT_UNAVAILABLE W1=%s D1=%s H4=%s M15=%s",
                                      m_w1Ready?"READY":"UNAVAILABLE",
                                      m_d1Ready?"READY":"UNAVAILABLE",
                                      m_h4Ready?"READY":"UNAVAILABLE",
                                      m_precisionReady?"READY":"UNAVAILABLE");
         return(false);
        }
      m_failureReason="";
      return(true);
     }

   bool AllowsDirection(const ENUM_AX_DIR direction) const
     {
      if(!m_initialized || !m_w1Ready || !m_d1Ready ||
         !m_h4Ready || !m_precisionReady)
         return(false);
      return(m_w1.AllowsDirection(direction) &&
             m_d1.AllowsDirection(direction) &&
             m_h4.AllowsDirection(direction) &&
             m_precision.AllowsDirection(direction));
     }

   string Symbol(void) const { return(m_symbol); }
   bool IsInitialized(void) const { return(m_initialized); }
   bool IsDirectionReady(void) const
     {
      return(m_initialized && m_w1Ready && m_d1Ready &&
             m_h4Ready && m_precisionReady);
     }
   double Bid(void) const { return(m_market.CurrentBid()); }
   double Ask(void) const { return(m_market.CurrentAsk()); }
   double SpreadPoints(void) const { return(m_market.CurrentSpreadPts()); }
   string FailureReason(void) const { return(m_failureReason); }
   string DirectionSummary(void) const
     {
      return(StringFormat("%s | %s | %s | %s",
                          m_w1.Summary(),m_d1.Summary(),
                          m_h4.Summary(),m_failureReason));
     }
  };

#endif // AX_MULTISYMBOL_TREND_CONTEXT_MQH
