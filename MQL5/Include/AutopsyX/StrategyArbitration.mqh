//+------------------------------------------------------------------+
//| StrategyArbitration.mqh                                          |
//| Resolves qualified strategy evidence; never grants trade permission|
//+------------------------------------------------------------------+
#property strict
#ifndef AX_STRATEGY_ARBITRATION_MQH
#define AX_STRATEGY_ARBITRATION_MQH

#include "Defs.mqh"

enum ENUM_AX_STRATEGY_ID
  {
   AX_STRATEGY_MOMENTUM=0,
   AX_STRATEGY_MEAN_REVERSION,
   AX_STRATEGY_TREND_FOLLOWING,
   AX_STRATEGY_PAIRS_TRADING,
   AX_STRATEGY_BREAKOUT,
   AX_STRATEGY_GRID_MARTINGALE
  };

struct SAxStrategyEvidence
  {
   ENUM_AX_STRATEGY_ID strategy;
   ENUM_AX_DIR direction;
   bool qualified;
   double confidence;
   double edgeQuality;
   datetime sourceBarTime;
   double sourceIntervalSeconds;
   string reason;
  };

struct SAxStrategyArbitration
  {
   bool resolved;
   ENUM_AX_DIR direction;
   ENUM_AX_STRATEGY_ID primaryStrategy;
   double buyWeight;
   double sellWeight;
   double agreement;
   int acceptedSignals;
   int rejectedSignals;
   bool progressionEvidencePresent;
   bool progressionApproved;
   string reason;
  };

class CStrategyArbitration
  {
private:
   double m_minConfidence;
   double m_minEdgeQuality;
   double m_minDirectionalMargin;
   double m_minAgreement;
   int    m_sourceAgeToleranceSeconds;

   bool IsSignalStrategy(const ENUM_AX_STRATEGY_ID strategy) const
     {
      return(strategy==AX_STRATEGY_MOMENTUM ||
             strategy==AX_STRATEGY_MEAN_REVERSION ||
             strategy==AX_STRATEGY_TREND_FOLLOWING ||
             strategy==AX_STRATEGY_PAIRS_TRADING ||
             strategy==AX_STRATEGY_BREAKOUT);
     }

   bool IsRegimeCompatible(const ENUM_AX_STRATEGY_ID strategy,
                           const ENUM_AX_REGIME regime) const
     {
      if(strategy==AX_STRATEGY_MOMENTUM ||
         strategy==AX_STRATEGY_TREND_FOLLOWING)
         return(regime==AX_REGIME_TREND ||
                regime==AX_REGIME_STRONG_TREND ||
                regime==AX_REGIME_BREAKOUT);

      if(strategy==AX_STRATEGY_BREAKOUT)
         return(regime==AX_REGIME_BREAKOUT ||
                regime==AX_REGIME_STRONG_TREND);

      if(strategy==AX_STRATEGY_MEAN_REVERSION ||
         strategy==AX_STRATEGY_PAIRS_TRADING)
         return(regime==AX_REGIME_RANGE ||
                regime==AX_REGIME_MEAN_REVERSION);

      return(false);
     }

   void Reset(SAxStrategyArbitration &out,const string reason) const
     {
      out.resolved=false;
      out.direction=AX_DIR_NONE;
      out.primaryStrategy=AX_STRATEGY_MOMENTUM;
      out.buyWeight=0.0;
      out.sellWeight=0.0;
      out.agreement=0.0;
      out.acceptedSignals=0;
      out.rejectedSignals=0;
      out.progressionEvidencePresent=false;
      out.progressionApproved=false;
      out.reason=reason;
     }

public:
   CStrategyArbitration(void)
     {
      m_minConfidence=55.0;
      m_minEdgeQuality=0.0;
      m_minDirectionalMargin=0.15;
      m_minAgreement=0.60;
      m_sourceAgeToleranceSeconds=180;
     }

   bool Configure(const double minConfidence,const double minEdgeQuality,
                  const double minDirectionalMargin,const double minAgreement,
                  const int sourceAgeToleranceSeconds)
     {
      if(!MathIsValidNumber(minConfidence) || minConfidence<0.0 || minConfidence>100.0 ||
         !MathIsValidNumber(minEdgeQuality) || minEdgeQuality<0.0 || minEdgeQuality>1.0 ||
         !MathIsValidNumber(minDirectionalMargin) || minDirectionalMargin<0.0 ||
         !MathIsValidNumber(minAgreement) || minAgreement<0.0 || minAgreement>1.0 ||
         sourceAgeToleranceSeconds<=0)
         return(false);

      m_minConfidence=minConfidence;
      m_minEdgeQuality=minEdgeQuality;
      m_minDirectionalMargin=minDirectionalMargin;
      m_minAgreement=minAgreement;
      m_sourceAgeToleranceSeconds=sourceAgeToleranceSeconds;
      return(true);
     }

   // Grid/martingale is intentionally not a directional voting strategy.
   // It can only be approved by the separate campaign progression gate.
   bool Evaluate(const SAxStrategyEvidence &evidence[],
                 const ENUM_AX_REGIME regime,const datetime now,
                 const bool progressionGateApproved,
                 SAxStrategyArbitration &out) const
     {
      Reset(out,"NO_QUALIFIED_STRATEGY_EVIDENCE");
      if(regime==AX_REGIME_UNSAFE || now<=0)
        {
         out.reason="UNSAFE_REGIME_OR_INVALID_CLOCK";
         return(false);
        }

      out.progressionEvidencePresent=false;
      out.progressionApproved=false;
      double totalWeight=0.0;
      double bestBuy=-1.0;
      double bestSell=-1.0;
      ENUM_AX_STRATEGY_ID bestBuyStrategy=AX_STRATEGY_MOMENTUM;
      ENUM_AX_STRATEGY_ID bestSellStrategy=AX_STRATEGY_MOMENTUM;

      for(int i=0;i<ArraySize(evidence);i++)
        {
         const SAxStrategyEvidence item=evidence[i];

         if(item.strategy==AX_STRATEGY_GRID_MARTINGALE)
           {
            // Progression evidence must be explicitly qualified, non-directional,
            // and fresh. The separate campaign/risk gate remains the authority.
            if(item.qualified && item.direction==AX_DIR_NONE &&
               item.sourceBarTime>0 && item.sourceIntervalSeconds>0.0 &&
               MathIsValidNumber(item.sourceIntervalSeconds) &&
               now>=item.sourceBarTime)
              {
               const double progressionMaxAge=item.sourceIntervalSeconds+
                                              (double)m_sourceAgeToleranceSeconds;
               const double progressionAge=(double)(now-item.sourceBarTime);
               if(MathIsValidNumber(progressionMaxAge) &&
                  MathIsValidNumber(progressionAge) &&
                  progressionAge<=progressionMaxAge)
                 {
                  out.progressionEvidencePresent=true;
                  out.progressionApproved=progressionGateApproved;
                 }
               else
                  out.rejectedSignals++;
              }
            else
               out.rejectedSignals++;
            continue;
           }

         if(!IsSignalStrategy(item.strategy) ||
            !item.qualified ||
            (item.direction!=AX_DIR_BUY && item.direction!=AX_DIR_SELL) ||
            !MathIsValidNumber(item.confidence) ||
            !MathIsValidNumber(item.edgeQuality) || item.edgeQuality<0.0 || item.edgeQuality>1.0 ||
            !MathIsValidNumber(item.sourceIntervalSeconds) ||
            item.confidence<m_minConfidence ||
            item.confidence>100.0 ||
            item.edgeQuality<m_minEdgeQuality ||
            item.sourceBarTime<=0 ||
            item.sourceIntervalSeconds<=0.0 ||
            now<item.sourceBarTime ||
            !IsRegimeCompatible(item.strategy,regime))
           {
            out.rejectedSignals++;
            continue;
           }

         // Bar times are normally bar-open times in MQL5. Allow the
         // source interval plus a bounded data-delivery tolerance.
         const double maximumAge=item.sourceIntervalSeconds+
                                 (double)m_sourceAgeToleranceSeconds;
         const double sourceAge=(double)(now-item.sourceBarTime);
         if(!MathIsValidNumber(maximumAge) ||
            !MathIsValidNumber(sourceAge) ||
            sourceAge>maximumAge)
           {
            out.rejectedSignals++;
            continue;
           }

         const double weight=(item.confidence/100.0)*
                             (1.0+item.edgeQuality);
         if(!MathIsValidNumber(weight) || weight<=0.0)
           {
            out.rejectedSignals++;
            continue;
           }

         if(item.direction==AX_DIR_BUY)
           {
            out.buyWeight+=weight;
            if(weight>bestBuy)
              {
               bestBuy=weight;
               bestBuyStrategy=item.strategy;
              }
           }
         else
           {
            out.sellWeight+=weight;
            if(weight>bestSell)
              {
               bestSell=weight;
               bestSellStrategy=item.strategy;
              }
           }
         out.acceptedSignals++;
        }

      totalWeight=out.buyWeight+out.sellWeight;
      if(out.acceptedSignals<=0 || totalWeight<=0.0)
        {
         out.reason="NO_QUALIFIED_STRATEGY_EVIDENCE";
         return(false);
        }

      const double dominant=MathMax(out.buyWeight,out.sellWeight);
      const double subordinate=MathMin(out.buyWeight,out.sellWeight);
      out.agreement=dominant/totalWeight;
      const double directionalMargin=(dominant-subordinate)/totalWeight;
      if(directionalMargin<m_minDirectionalMargin ||
         out.agreement<m_minAgreement)
        {
         out.reason="STRATEGY_EVIDENCE_CONFLICT";
         return(false);
        }

      out.direction=(out.buyWeight>out.sellWeight ? AX_DIR_BUY : AX_DIR_SELL);
      out.primaryStrategy=(out.direction==AX_DIR_BUY ? bestBuyStrategy : bestSellStrategy);
      out.resolved=true;
      out.reason="STRATEGY_EVIDENCE_RESOLVED_EXECUTION_PERMISSION_NOT_GRANTED";
      return(true);
     }
  };

#endif // AX_STRATEGY_ARBITRATION_MQH
