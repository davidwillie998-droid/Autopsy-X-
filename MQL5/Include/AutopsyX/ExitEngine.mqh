//+------------------------------------------------------------------+
//|                                                     ExitEngine.mqh|
//| Initial broker protection and full-campaign thesis exits.        |
//| No fixed TP, partial close, break-even or trailing-stop logic.   |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_EXITENGINE_MQH
#define AX_EXITENGINE_MQH
#include "Defs.mqh"
#include "MarketData.mqh"

class CExitEngine
  {
private:
   double            m_emergencySlPts;
   bool              m_useAtrStops;
   double            m_atrMultiplier;

public:
                     CExitEngine(void)
     {
      m_emergencySlPts=300.0;
      m_useAtrStops=true;
      m_atrMultiplier=1.8;
     }

   void              Configure(const double emergencySlPts,
                                const bool useAtrStops,
                                const double atrMultiplier)
     {
      m_emergencySlPts=emergencySlPts;
      m_useAtrStops=useAtrStops;
      m_atrMultiplier=atrMultiplier;
     }

   // Initial broker protection is set once at entry. The campaign controller
   // does not move this stop, trail it, or issue a fixed take-profit.
   void              ComputeInitialStops(const CMarketData &md,const ENUM_AX_DIR dir,
                                          const double entryPrice,const double currentAtr,
                                          double &slPriceOut,double &tpPriceOut) const
     {
      double point=md.Point();
      double slDist=m_emergencySlPts*point;
      if(m_useAtrStops && currentAtr>0.0)
        {
         double atrDist=currentAtr*m_atrMultiplier;
         if(atrDist>slDist) slDist=atrDist;
        }
      int minStop=md.MinStopDistancePts();
      if(slDist<minStop*point) slDist=minStop*point;

      tpPriceOut=0.0;
      if(dir==AX_DIR_BUY)
         slPriceOut=md.NormalizePrice(entryPrice-slDist);
      else
         slPriceOut=md.NormalizePrice(entryPrice+slDist);
     }

   // Track excursion for research and campaign telemetry only. No stop or
   // partial-close action is emitted from this calculation.
   void              UpdateExcursion(SAxPositionState &st,const double currentBid,
                                      const double currentAsk,const double tickValue,
                                      const double tickSize) const
     {
      if(tickSize<=0.0) return;
      double price=(st.dir==AX_DIR_BUY)?currentBid:currentAsk;
      double favorablePts=(st.dir==AX_DIR_BUY)?
                          (price-st.entryPrice):(st.entryPrice-price);
      double currency=(favorablePts/tickSize)*tickValue*st.lots;
      if(currency>st.mfeCurrency) st.mfeCurrency=currency;
      if(currency<st.maeCurrency) st.maeCurrency=currency;
      bool improved=(st.dir==AX_DIR_BUY)?
                    (price>st.bestFavorablePrice):(price<st.bestFavorablePrice);
      if(st.bestFavorablePrice==0.0 || improved)
         st.bestFavorablePrice=price;
     }

   // The sole strategy exit authority: the position's qualified higher-timeframe
   // campaign thesis has invalidated. Broker stop-outs and operator closes remain
   // external terminal events and are reconciled by the lifecycle journal.
   SAxExitDecision   Evaluate(const SAxPositionState &st,
                               const bool campaignThesisInvalidated=false) const
     {
      SAxExitDecision decision;
      decision.shouldExit=false;
      decision.reason=AX_EXIT_NONE;
      if(!st.active || st.ticket==0)
         return(decision);
      if(campaignThesisInvalidated)
        {
         decision.shouldExit=true;
         decision.reason=AX_EXIT_TREND_QUALIFICATION_LOST;
        }
      return(decision);
     }
  };
//+------------------------------------------------------------------+
#endif // AX_EXITENGINE_MQH
