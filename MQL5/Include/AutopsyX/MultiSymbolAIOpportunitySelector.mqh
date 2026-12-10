//+------------------------------------------------------------------+
//| MultiSymbolAIOpportunitySelector.mqh                             |
//| Deterministic AI-assisted ranking of independent symbol signals. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MULTISYMBOL_AI_OPPORTUNITY_SELECTOR_MQH
#define AX_MULTISYMBOL_AI_OPPORTUNITY_SELECTOR_MQH

#include "Defs.mqh"

struct SAxAIOpportunity
  {
   bool          valid;
   string        symbol;
   ENUM_AX_DIR   direction;
   double        intelligenceScore;
   double        confidence;
   double        directionalScore;
   double        trendConfluence;
   datetime      signalTime;
   string        rejectionReason;
  };

class CMultiSymbolAIOpportunitySelector
  {
private:
   SAxAIOpportunity m_best;

   void ClearCandidate(void)
     {
      m_best.valid=false;
      m_best.symbol="";
      m_best.direction=AX_DIR_NONE;
      m_best.intelligenceScore=0.0;
      m_best.confidence=0.0;
      m_best.directionalScore=0.0;
      m_best.trendConfluence=0.0;
      m_best.signalTime=0;
      m_best.rejectionReason="NO_ELIGIBLE_OPPORTUNITY";
     }

public:
                     CMultiSymbolAIOpportunitySelector(void)
     {
      ClearCandidate();
     }

   void Reset(void)
     {
      ClearCandidate();
     }

   // This is a local, deterministic intelligence layer. It does not call an
   // external LLM, invent signals, or override symbol-specific entry authority.
   // Every candidate must already pass that symbol's own signal and trend gates.
   bool Consider(const string symbol,const SAxScore &score,
                 const bool initialized,const bool directionReady,
                 const bool signalReady,const bool allowsBuy,
                 const bool allowsSell,const bool trendAllowsBuy,
                 const bool trendAllowsSell,const double bid,const double ask,
                 const datetime now,const int maximumSignalAgeSeconds)
     {
      // A directional score without a current executable quote is not an
      // opportunity. Reject missing, crossed or otherwise invalid markets here,
      // before this symbol can win portfolio ranking.
      if(StringLen(symbol)==0 || !initialized || !directionReady || !signalReady ||
         !MathIsValidNumber(bid) || !MathIsValidNumber(ask) ||
         bid<=0.0 || ask<=0.0 || ask<bid)
         return(false);
      if(maximumSignalAgeSeconds<=0 || score.time<=0 || now<score.time)
         return(false);
      if((now-score.time)>maximumSignalAgeSeconds)
         return(false);

      ENUM_AX_DIR direction=AX_DIR_NONE;
      double directionalScore=0.0;
      double trendConfluence=0.0;
      if(allowsBuy && !allowsSell && trendAllowsBuy)
        {
         direction=AX_DIR_BUY;
         directionalScore=score.buyScore;
         trendConfluence=100.0;
        }
      else if(allowsSell && !allowsBuy && trendAllowsSell)
        {
         direction=AX_DIR_SELL;
         directionalScore=score.sellScore;
         trendConfluence=100.0;
        }
      else
         return(false);

      double confidence=AxClampD(score.confidence,0.0,100.0);
      directionalScore=AxClampD(directionalScore,0.0,100.0);
      // Confidence leads; directional strength confirms; trend agreement is
      // mandatory above and receives a bounded contribution to the ranking.
      double intelligenceScore=0.50*confidence+
                               0.35*directionalScore+
                               0.15*trendConfluence;
      intelligenceScore=AxClampD(intelligenceScore,0.0,100.0);

      bool better=(!m_best.valid ||
                   intelligenceScore>m_best.intelligenceScore ||
                   (intelligenceScore==m_best.intelligenceScore &&
                    confidence>m_best.confidence) ||
                   (intelligenceScore==m_best.intelligenceScore &&
                    confidence==m_best.confidence &&
                    directionalScore>m_best.directionalScore) ||
                   (intelligenceScore==m_best.intelligenceScore &&
                    confidence==m_best.confidence &&
                    directionalScore==m_best.directionalScore &&
                    StringCompare(symbol,m_best.symbol)<0));
      if(!better)
         return(false);

      m_best.valid=true;
      m_best.symbol=symbol;
      m_best.direction=direction;
      m_best.intelligenceScore=intelligenceScore;
      m_best.confidence=confidence;
      m_best.directionalScore=directionalScore;
      m_best.trendConfluence=trendConfluence;
      m_best.signalTime=score.time;
      m_best.rejectionReason="";
      return(true);
     }

   bool GetBest(SAxAIOpportunity &opportunity) const
     {
      opportunity=m_best;
      return(m_best.valid);
     }
  };

#endif // AX_MULTISYMBOL_AI_OPPORTUNITY_SELECTOR_MQH
