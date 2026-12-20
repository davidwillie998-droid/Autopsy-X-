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
   SAxScore      score;
   datetime      signalTime;
   string        rejectionReason;
  };

class CMultiSymbolAIOpportunitySelector
  {
private:
   SAxAIOpportunity m_best;
   SAxAIOpportunity m_candidates[];
   int              m_count;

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

   bool IsBetter(const SAxAIOpportunity &left,
                 const SAxAIOpportunity &right) const
     {
      if(left.intelligenceScore!=right.intelligenceScore)
         return(left.intelligenceScore>right.intelligenceScore);
      if(left.confidence!=right.confidence)
         return(left.confidence>right.confidence);
      if(left.directionalScore!=right.directionalScore)
         return(left.directionalScore>right.directionalScore);
      return(StringCompare(left.symbol,right.symbol)<0);
     }

public:
                     CMultiSymbolAIOpportunitySelector(void)
     {
      m_count=0;
      ClearCandidate();
     }

   void Reset(void)
     {
      m_count=0;
      int resizeResult=ArrayResize(m_candidates,0);
      if(resizeResult<0)
         Print("FLIPDEMON AI SELECTOR: candidate array reset failed; ranked results remain empty.");
      ClearCandidate();
     }

   // This is a local, deterministic intelligence layer. It does not call an
   // external LLM, invent signals, or override symbol-specific entry authority.
   // Every candidate must already pass that symbol's own signal and trend gates.
   // All eligible symbols are retained in deterministic rank order so a rejected
   // top-ranked market cannot starve the next executable opportunity.
   bool Consider(const string symbol,const SAxScore &score,
                 const bool initialized,const bool directionReady,
                 const bool signalReady,const bool allowsBuy,
                 const bool allowsSell,const bool trendAllowsBuy,
                 const bool trendAllowsSell,const double bid,const double ask,
                 const datetime now,const int maximumSignalAgeSeconds)
     {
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

      SAxAIOpportunity candidate;
      candidate.valid=true;
      candidate.symbol=symbol;
      candidate.direction=direction;
      candidate.confidence=AxClampD(score.confidence,0.0,100.0);
      candidate.directionalScore=AxClampD(directionalScore,0.0,100.0);
      candidate.trendConfluence=trendConfluence;
      candidate.score=score;
      candidate.intelligenceScore=AxClampD(
         0.50*candidate.confidence+
         0.35*candidate.directionalScore+
         0.15*candidate.trendConfluence,0.0,100.0);
      candidate.signalTime=score.time;
      candidate.rejectionReason="";

      bool becameBest=(m_count==0 || IsBetter(candidate,m_best));
      int insertAt=m_count;
      for(int i=0;i<m_count;i++)
        {
         if(IsBetter(candidate,m_candidates[i]))
           {
            insertAt=i;
            break;
           }
        }

      int next=m_count+1;
      if(ArrayResize(m_candidates,next)!=next)
        {
         PrintFormat("FLIPDEMON AI SELECTOR: could not retain ranked candidate for %s.",symbol);
         return(false);
        }
      for(int move=m_count;move>insertAt;move--)
         m_candidates[move]=m_candidates[move-1];
      m_candidates[insertAt]=candidate;
      m_count=next;
      if(insertAt==0)
         m_best=candidate;
      return(becameBest);
     }

   bool GetAt(const int rank,SAxAIOpportunity &opportunity) const
     {
      if(rank<0 || rank>=m_count)
         return(false);
      opportunity=m_candidates[rank];
      return(opportunity.valid);
     }

   int Count(void) const
     {
      return(m_count);
     }

   bool GetBest(SAxAIOpportunity &opportunity) const
     {
      if(m_count>0)
        {
         opportunity=m_candidates[0];
         return(opportunity.valid);
        }
      opportunity=m_best;
      return(false);
     }
  };

#endif // AX_MULTISYMBOL_AI_OPPORTUNITY_SELECTOR_MQH
