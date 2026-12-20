//+------------------------------------------------------------------+
//|                                      SwingIntelligence.mqh        |
//| AUTOPSY X: multi-timeframe swing thesis, observational only.      |
//| Consumes normalized evidence from existing engines.               |
//| No indicators, data handles, orders, or trade-permission authority.|
//+------------------------------------------------------------------+
#property strict
#ifndef AX_SWINGINTELLIGENCE_MQH
#define AX_SWINGINTELLIGENCE_MQH

#define AX_SWING_DIR_BEARISH -1
#define AX_SWING_DIR_NEUTRAL  0
#define AX_SWING_DIR_BULLISH  1

enum ENUM_AX_SWING_THESIS_STATE
  {
   AX_SWING_DATA_INSUFFICIENT = 0,
   AX_SWING_NO_EDGE,
   AX_SWING_BULLISH_THESIS,
   AX_SWING_BEARISH_THESIS,
   AX_SWING_CONFLICTED
  };

struct SAxSwingEvidence
  {
   int      w1Direction;
   int      d1Direction;
   int      h4Direction;
   int      h1Direction;
   int      m15Direction;
   bool     w1Available;
   bool     d1Available;
   bool     h4Available;
   bool     h1Available;
   bool     m15Available;
   bool     h4StructureConfirmed;
   bool     h1StructureConfirmed;
   bool     m15TriggerConfirmed;
   datetime w1ClosedBarTime;
   datetime d1ClosedBarTime;
   datetime h4ClosedBarTime;
   datetime h1ClosedBarTime;
   datetime m15ClosedBarTime;
  };

struct SAxSwingThesis
  {
   ENUM_AX_SWING_THESIS_STATE state;
   int      direction;
   double   directionalScore;
   double   opposingScore;
   double   alignmentRatio;
   bool     strategicAlignment;
   bool     tacticalAlignment;
   bool     entryTimingConfirmed;
   datetime evidenceTime;
   string   reason;
  };

class CSwingIntelligence
  {
private:
   int m_minDirectionalScore;
   double m_minAlignmentRatio;

   bool ValidDirection(const int direction) const
     {
      return(direction==AX_SWING_DIR_BEARISH ||
             direction==AX_SWING_DIR_NEUTRAL ||
             direction==AX_SWING_DIR_BULLISH);
     }

   void Reset(SAxSwingThesis &out) const
     {
      out.state=AX_SWING_DATA_INSUFFICIENT;
      out.direction=AX_SWING_DIR_NEUTRAL;
      out.directionalScore=0.0;
      out.opposingScore=0.0;
      out.alignmentRatio=0.0;
      out.strategicAlignment=false;
      out.tacticalAlignment=false;
      out.entryTimingConfirmed=false;
      out.evidenceTime=0;
      out.reason="SWING_EVIDENCE_INSUFFICIENT";
     }

public:
   CSwingIntelligence(void)
     {
      m_minDirectionalScore=55;
      m_minAlignmentRatio=0.60;
     }

   bool Configure(const int minDirectionalScore,const double minAlignmentRatio)
     {
      if(minDirectionalScore<1 || minDirectionalScore>100 ||
         !MathIsValidNumber(minAlignmentRatio) ||
         minAlignmentRatio<=0.0 || minAlignmentRatio>1.0)
         return(false);
      m_minDirectionalScore=minDirectionalScore;
      m_minAlignmentRatio=minAlignmentRatio;
      return(true);
     }

   // Evidence must come from existing engines and completed bars.
   // W1/D1 define strategic direction; H4/H1 qualify the swing structure.
   // M15 confirms timing only and cannot create a directional thesis.
   bool Evaluate(const SAxSwingEvidence &evidence,SAxSwingThesis &out) const
     {
      Reset(out);
      if((evidence.w1Available && !ValidDirection(evidence.w1Direction)) ||
         (evidence.d1Available && !ValidDirection(evidence.d1Direction)) ||
         (evidence.h4Available && !ValidDirection(evidence.h4Direction)) ||
         (evidence.h1Available && !ValidDirection(evidence.h1Direction)) ||
         (evidence.m15Available && !ValidDirection(evidence.m15Direction)))
        {
         out.reason="INVALID_DIRECTION_ENUM";
         return(false);
        }

      if(!evidence.w1Available || !evidence.d1Available ||
         !evidence.h4Available || !evidence.h1Available)
         return(false);

      if(evidence.w1ClosedBarTime<=0 || evidence.d1ClosedBarTime<=0 ||
         evidence.h4ClosedBarTime<=0 || evidence.h1ClosedBarTime<=0)
        {
         out.reason="CLOSED_BAR_PROVENANCE_MISSING";
         return(false);
        }

      // Fixed evidence weights total 100. Missing/neutral directions add no vote.
      const int weights[4]={30,25,25,20};
      const int directions[4]={evidence.w1Direction,evidence.d1Direction,
                               evidence.h4Direction,evidence.h1Direction};
      int bullish=0;
      int bearish=0;
      for(int i=0;i<4;i++)
        {
         if(directions[i]==AX_SWING_DIR_BULLISH) bullish+=weights[i];
         if(directions[i]==AX_SWING_DIR_BEARISH) bearish+=weights[i];
        }

      out.direction=(bullish>bearish ? AX_SWING_DIR_BULLISH :
                     (bearish>bullish ? AX_SWING_DIR_BEARISH : AX_SWING_DIR_NEUTRAL));
      out.directionalScore=(double)MathMax(bullish,bearish);
      out.opposingScore=(double)MathMin(bullish,bearish);
      int total=bullish+bearish;
      out.alignmentRatio=(total>0 ? (double)MathMax(bullish,bearish)/(double)total : 0.0);
      out.strategicAlignment=(evidence.w1Direction==out.direction &&
                              evidence.d1Direction==out.direction &&
                              out.direction!=AX_SWING_DIR_NEUTRAL);
      out.tacticalAlignment=(evidence.h4Direction==out.direction &&
                             evidence.h1Direction==out.direction &&
                             evidence.h4StructureConfirmed &&
                             evidence.h1StructureConfirmed &&
                             out.direction!=AX_SWING_DIR_NEUTRAL);
      out.entryTimingConfirmed=(evidence.m15Available &&
                                evidence.m15ClosedBarTime>0 &&
                                evidence.m15TriggerConfirmed &&
                                evidence.m15Direction==out.direction &&
                                out.direction!=AX_SWING_DIR_NEUTRAL);
      out.evidenceTime=(datetime)MathMax((long)evidence.w1ClosedBarTime,
                        MathMax((long)evidence.d1ClosedBarTime,
                        MathMax((long)evidence.h4ClosedBarTime,(long)evidence.h1ClosedBarTime)));

      if(out.direction==AX_SWING_DIR_NEUTRAL ||
         out.directionalScore<m_minDirectionalScore ||
         out.alignmentRatio<m_minAlignmentRatio)
        {
         out.state=AX_SWING_CONFLICTED;
         out.reason="DIRECTIONAL_EVIDENCE_CONFLICT";
         return(true);
        }

      if(!out.strategicAlignment || !out.tacticalAlignment)
        {
         out.state=AX_SWING_NO_EDGE;
         out.reason="SWING_STRUCTURE_NOT_ALIGNED";
         return(true);
        }

      out.state=(out.direction==AX_SWING_DIR_BULLISH ?
                 AX_SWING_BULLISH_THESIS : AX_SWING_BEARISH_THESIS);
      out.reason=(out.entryTimingConfirmed ?
                  "SWING_THESIS_AND_M15_TIMING_CONFIRMED" :
                  "SWING_THESIS_VALID_WAIT_FOR_M15_TRIGGER");
      return(true);
     }
  };

#endif // AX_SWINGINTELLIGENCE_MQH
