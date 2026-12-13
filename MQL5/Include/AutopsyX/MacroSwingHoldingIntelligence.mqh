//+------------------------------------------------------------------+
//| MacroSwingHoldingIntelligence.mqh                                |
//| Point-in-time macro evidence contract for swing holding review.  |
//| Corroborative only: no standalone entry, order, stop, or exit authority.|
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MACROSWINGHOLDINGINTELLIGENCE_MQH
#define AX_MACROSWINGHOLDINGINTELLIGENCE_MQH

#define AX_MACRO_SWING_DIR_BEARISH -1
#define AX_MACRO_SWING_DIR_NEUTRAL  0
#define AX_MACRO_SWING_DIR_BULLISH  1

enum ENUM_AX_MACRO_SWING_EVIDENCE
  {
   AX_MACRO_SWING_INTEREST_DIFFERENTIAL=0,
   AX_MACRO_SWING_COT_POSITIONING,
   AX_MACRO_SWING_QUARTERLY_SHIFT,
   AX_MACRO_SWING_SEASONALITY
  };

struct SAxMacroSwingObservation
  {
   string   source;
   bool     available;
   int      direction;
   double   confidence;
   datetime observationTime;
   datetime publicationTime;
   datetime receivedTime;
   datetime periodEndTime;
   int      sampleCount;
  };

struct SAxMacroSwingAssessment
  {
   int      advisoryDirection;
   int      supportingCount;
   int      opposingCount;
   double   supportingScore;
   double   opposingScore;
   bool     macroAligned;
   bool     macroOpposed;
   bool     dataQualified;
   datetime latestPublicationTime;
   string   reason;
  };

class CMacroSwingHoldingIntelligence
  {
private:
   int    m_minCompletedHistorySamples;
   double m_minEvidenceConfidence;
   long   m_maxAgeSeconds;

   bool ValidDirection(const int direction) const
     {
      return(direction==AX_MACRO_SWING_DIR_BEARISH ||
             direction==AX_MACRO_SWING_DIR_NEUTRAL ||
             direction==AX_MACRO_SWING_DIR_BULLISH);
     }

   bool ValidObservation(const SAxMacroSwingObservation &item,
                         const datetime asOf,
                         const bool requireCompletedHistory) const
     {
      if(!item.available || !ValidDirection(item.direction) ||
         item.direction==AX_MACRO_SWING_DIR_NEUTRAL)
         return(false);
      if(!MathIsValidNumber(item.confidence) ||
         item.confidence<m_minEvidenceConfidence || item.confidence>100.0)
         return(false);
      if(asOf<=0 || item.observationTime<=0 ||
         item.publicationTime<=0 || item.receivedTime<=0)
         return(false);
      // Publication and receipt must both have occurred by the replay decision time.
      if(item.publicationTime>asOf || item.receivedTime>asOf)
         return(false);
      if(item.observationTime>item.publicationTime ||
         item.receivedTime<item.publicationTime)
         return(false);
      if((long)(asOf-item.publicationTime)>m_maxAgeSeconds)
         return(false);
      if(requireCompletedHistory &&
         (item.periodEndTime<=0 || item.periodEndTime>asOf ||
          item.sampleCount<m_minCompletedHistorySamples))
         return(false);
      return(true);
     }

   void Reset(SAxMacroSwingAssessment &out) const
     {
      out.advisoryDirection=AX_MACRO_SWING_DIR_NEUTRAL;
      out.supportingCount=0;
      out.opposingCount=0;
      out.supportingScore=0.0;
      out.opposingScore=0.0;
      out.macroAligned=false;
      out.macroOpposed=false;
      out.dataQualified=false;
      out.latestPublicationTime=0;
      out.reason="MACRO_EVIDENCE_UNAVAILABLE_OR_STALE";
     }

public:
   CMacroSwingHoldingIntelligence(void)
     {
      m_minCompletedHistorySamples=8;
      m_minEvidenceConfidence=50.0;
      m_maxAgeSeconds=1209600; // 14 days; caller may tighten per source.
     }

   bool Configure(const int minCompletedHistorySamples,
                  const double minEvidenceConfidence,
                  const long maxAgeSeconds)
     {
      if(minCompletedHistorySamples<2 || minCompletedHistorySamples>1000 ||
         !MathIsValidNumber(minEvidenceConfidence) ||
         minEvidenceConfidence<0.0 || minEvidenceConfidence>100.0 ||
         maxAgeSeconds<=0)
         return(false);
      m_minCompletedHistorySamples=minCompletedHistorySamples;
      m_minEvidenceConfidence=minEvidenceConfidence;
      m_maxAgeSeconds=maxAgeSeconds;
      return(true);
     }

   // COT evidence is accepted only when its source explicitly identifies
   // Commercial positioning. Quarterly and seasonal observations must describe
   // completed history, never an in-progress reporting period.
   bool Evaluate(const int swingDirection,
                 const datetime asOf,
                 const SAxMacroSwingObservation &interest,
                 const SAxMacroSwingObservation &cot,
                 const SAxMacroSwingObservation &quarterly,
                 const SAxMacroSwingObservation &seasonal,
                 SAxMacroSwingAssessment &out) const
     {
      Reset(out);
      if(!ValidDirection(swingDirection) ||
         swingDirection==AX_MACRO_SWING_DIR_NEUTRAL || asOf<=0)
        {
         out.reason="SWING_THESIS_OR_ASOF_INVALID";
         return(false);
        }

      SAxMacroSwingObservation items[4];
      items[0]=interest;
      items[1]=cot;
      items[2]=quarterly;
      items[3]=seasonal;
      for(int i=0;i<4;i++)
        {
         bool requiresCompletedHistory=(i>=2);
         if(!ValidObservation(items[i],asOf,requiresCompletedHistory))
            continue;
         if(i==1)
           {
            string cotSource=items[i].source;
            StringToUpper(cotSource);
            if(StringFind(cotSource,"COMMERCIAL")<0)
               continue;
           }
         double weight=items[i].confidence/100.0;
         if(items[i].direction==swingDirection)
           {
            out.supportingCount++;
            out.supportingScore+=weight;
           }
         else
           {
            out.opposingCount++;
            out.opposingScore+=weight;
           }
         if(items[i].publicationTime>out.latestPublicationTime)
            out.latestPublicationTime=items[i].publicationTime;
        }

      out.dataQualified=(out.supportingCount+out.opposingCount)>0;
      out.macroAligned=(out.supportingCount>0 &&
                        out.supportingScore>out.opposingScore);
      out.macroOpposed=(out.opposingCount>0 &&
                        out.opposingScore>out.supportingScore);
      if(out.macroAligned)
        {
         out.advisoryDirection=swingDirection;
         out.reason="MACRO_EVIDENCE_SUPPORTS_SWING_THESIS";
        }
      else if(out.macroOpposed)
        {
         out.advisoryDirection=-swingDirection;
         out.reason="MACRO_EVIDENCE_OPPOSES_SWING_THESIS";
        }
      else
         out.reason=(out.dataQualified ?
                     "MACRO_EVIDENCE_MIXED" :
                     "MACRO_EVIDENCE_UNAVAILABLE_OR_STALE");
      return(true);
     }
  };


// Macro evidence can corroborate, but cannot independently invalidate, a swing thesis.
// Require two opposing W1/D1/H4 structures and at least two qualified opposing macro sources.
bool AxMacroConfirmsStructuralReversal(const SAxMacroSwingAssessment &assessment,
                                       const int opposingStructureCount)
  {
   if(opposingStructureCount<2 || opposingStructureCount>3 ||
      !assessment.dataQualified || !assessment.macroOpposed ||
      assessment.opposingCount<2 ||
      !MathIsValidNumber(assessment.opposingScore) ||
      !MathIsValidNumber(assessment.supportingScore))
      return(false);
   return(assessment.opposingScore>=1.0 &&
          assessment.opposingScore>assessment.supportingScore*1.5);
  }

#endif // AX_MACROSWINGHOLDINGINTELLIGENCE_MQH
