//+------------------------------------------------------------------+
//|                                                AccountFlipEngine.mqh |
//|  Account-growth milestones and capital-preservation sizing layer. |
//|  Never increases risk, never overrides CRiskEngine or account-wide  |
//|  risk reservations. Reaching the target does not stop compounding.  |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_ACCOUNTFLIPENGINE_MQH
#define AX_ACCOUNTFLIPENGINE_MQH

#include "Defs.mqh"
#include "AccountFlipOutcomeTracker.mqh"

class CAccountFlipEngine
  {
private:
   bool              m_enabled;
   double            m_startingEquity;
   double            m_targetEquity;
   double            m_peakEquity;
   double            m_currentEquity;
   double            m_riskMultiplier;
   int               m_milestone;
   bool              m_targetReached;
   bool              m_dataValid;
   string            m_persistKey;
   string            m_targetPersistKey;
   bool              m_growthBaselineReady;
   double            m_growthBaselineRealized;
   double            m_growthBaselineExternal;
   double            m_growthCurrentRealized;
   double            m_growthCurrentExternal;
   double            m_targetSelectionQuality;
   int               m_targetWindowMinDays;
   int               m_targetWindowMaxDays;
   CAccountFlipOutcomeTracker m_outcomes;

   int               MilestoneForEquity(const double equity) const
     {
      if(m_startingEquity<=0.0) return(0);
      double multiple=equity/m_startingEquity;
      if(multiple>=100.0) return(6);
      if(multiple>=50.0)  return(5);
      if(multiple>=25.0)  return(4);
      if(multiple>=10.0)  return(3);
      if(multiple>=5.0)   return(2);
      if(multiple>=2.0)   return(1);
      return(0);
     }

   double            MultiplierForMilestone(const int milestone) const
     {
      // Equity milestones are telemetry and compounding progress markers only.
      // They must not impose an arbitrary reduction on opportunity allocation.
      // Monetary survival capacity, margin, broker limits and execution integrity
      // remain authoritative for every new entry and pyramid addition.
      return(1.00);
     }

public:
                     CAccountFlipEngine(void)
     {
      m_enabled=true;
      m_startingEquity=100.0;
      m_targetEquity=10000.0;
      m_peakEquity=0.0;
      m_currentEquity=0.0;
      m_riskMultiplier=0.0;
      m_milestone=0;
      m_targetReached=false;
      m_dataValid=false;
      m_persistKey="";
      m_targetPersistKey="";
      m_growthBaselineReady=false;
      m_growthBaselineRealized=0.0;
      m_growthBaselineExternal=0.0;
      m_growthCurrentRealized=0.0;
      m_growthCurrentExternal=0.0;
      m_targetSelectionQuality=0.0;
      m_targetWindowMinDays=2;
      m_targetWindowMaxDays=14;
     }

   void              Configure(const bool enabled,const double startingEquity,
                                const double targetEquity,
                                const int targetWindowMinDays=2,
                                const int targetWindowMaxDays=14)
     {
      m_enabled=enabled;
      m_startingEquity=startingEquity;
      m_targetEquity=targetEquity;
      m_targetWindowMinDays=targetWindowMinDays;
      m_targetWindowMaxDays=targetWindowMaxDays;
     }

   // Select an account objective only after a directional trend has passed
   // the live signal thresholds. These are target ranks, not win probabilities.
   // The 2-14 day window is an objective window, never a forced trade-close timer.
   bool              SelectTarget(const SAxScore &score,string &reason)
     {
      reason="";
      if(!m_enabled || !m_dataValid)
        {
         reason="ACCOUNT_FLIP_TARGET_ENGINE_NOT_READY";
         return(false);
        }
      if(score.action!=AX_DIR_BUY && score.action!=AX_DIR_SELL)
        {
         reason="NO_QUALIFIED_DIRECTIONAL_TREND";
         return(false);
        }
      double selectedScore=(score.action==AX_DIR_BUY)?score.buyScore:score.sellScore;
      double selectedMomentum=(score.action==AX_DIR_BUY)?score.momentumBullScore:score.momentumBearScore;
      double opposingMomentum=(score.action==AX_DIR_BUY)?score.momentumBearScore:score.momentumBullScore;
      double selectedLiquidity=(score.action==AX_DIR_BUY)?score.liquidityBullScore:score.liquidityBearScore;
      double opposingLiquidity=(score.action==AX_DIR_BUY)?score.liquidityBearScore:score.liquidityBullScore;
      double selectedMicro=(score.action==AX_DIR_BUY)?score.microBullScore:score.microBearScore;
      double opposingMicro=(score.action==AX_DIR_BUY)?score.microBearScore:score.microBullScore;
      if(!MathIsValidNumber(selectedScore) || !MathIsValidNumber(score.scoreGap) ||
         !MathIsValidNumber(score.confidence) ||
         !MathIsValidNumber(score.minimumScoreToAct) ||
         !MathIsValidNumber(score.minimumGapToAct) ||
         !MathIsValidNumber(selectedMomentum) || !MathIsValidNumber(opposingMomentum) ||
         !MathIsValidNumber(selectedLiquidity) || !MathIsValidNumber(opposingLiquidity) ||
         !MathIsValidNumber(selectedMicro) || !MathIsValidNumber(opposingMicro) ||
         selectedScore<score.minimumScoreToAct || score.scoreGap<score.minimumGapToAct)
        {
         reason="TREND_EVIDENCE_INVALID_OR_BELOW_ENTRY_THRESHOLD";
         return(false);
        }
      int alignedSources=0;
      if(selectedMomentum>opposingMomentum) alignedSources++;
      if(selectedLiquidity>opposingLiquidity) alignedSources++;
      if(selectedMicro>opposingMicro) alignedSources++;
      double quality=0.55*AxClampD(selectedScore,0.0,100.0)+
                     0.20*AxClampD(score.scoreGap,0.0,100.0)+
                     0.15*AxClampD(score.confidence,0.0,100.0)+
                     0.10*(alignedSources/3.0)*100.0;
      if(!MathIsValidNumber(quality) || quality<0.0 || quality>100.0)
        {
         reason="TARGET_QUALITY_SCORE_INVALID";
         return(false);
        }
      double candidateTarget=m_startingEquity*100.0;
      if(MathAbs(m_startingEquity-10.0)<=0.01) candidateTarget=1000.0;
      else if(MathAbs(m_startingEquity-30.0)<=0.01) candidateTarget=2000.0;
      else if(MathAbs(m_startingEquity-50.0)<=0.01) candidateTarget=5000.0;
      else if(MathAbs(m_startingEquity-1000.0)<=0.01) candidateTarget=100000.0;
      else if(MathAbs(m_startingEquity-2000.0)<=0.01) candidateTarget=1000000.0;
      else if(MathAbs(m_startingEquity-100.0)<=0.01)
        {
         candidateTarget=10000.0;
         if(quality>=88.0 && alignedSources==3)
            candidateTarget=50000.0;
        }
      else if(quality>=88.0 && alignedSources==3)
         candidateTarget=m_startingEquity*500.0;
      if(candidateTarget<=m_startingEquity || !MathIsValidNumber(candidateTarget))
        {
         reason="TARGET_PROFILE_INVALID";
         return(false);
        }
      if(m_outcomes.HasActiveEpisode())
        {
         // Keep one objective and one clock across terminal restarts.
         candidateTarget=m_outcomes.ActiveTarget();
         quality=m_outcomes.ActiveQuality();
         m_targetEquity=candidateTarget;
         m_targetSelectionQuality=quality;
        }
      else
        {
         double realizedBalance=AccountInfoDouble(ACCOUNT_BALANCE);
         if(!MathIsValidNumber(realizedBalance) || realizedBalance<=0.0)
           {
            reason="ACCOUNT_BALANCE_UNAVAILABLE";
            return(false);
           }
         if(candidateTarget<=realizedBalance)
            candidateTarget=realizedBalance*2.0;
         if((m_targetSelectionQuality<=0.0 || candidateTarget>m_targetEquity) &&
            quality>=m_targetSelectionQuality)
           {
            if(GlobalVariableSet(m_targetPersistKey+"_T",candidateTarget)==0 ||
               GlobalVariableSet(m_targetPersistKey+"_Q",quality)==0)
              {
               reason="TARGET_PROFILE_PERSISTENCE_FAILED";
               return(false);
              }
            m_targetEquity=candidateTarget;
            m_targetSelectionQuality=quality;
           }
         else
           {
            candidateTarget=m_targetEquity;
            quality=m_targetSelectionQuality;
           }
         if(candidateTarget<=realizedBalance)
           {
            candidateTarget=realizedBalance*2.0;
            if(GlobalVariableSet(m_targetPersistKey+"_T",candidateTarget)==0 ||
               GlobalVariableSet(m_targetPersistKey+"_Q",quality)==0)
              {
               reason="NEXT_TARGET_PERSISTENCE_FAILED";
               return(false);
              }
            m_targetEquity=candidateTarget;
            m_targetSelectionQuality=quality;
           }
         if(!m_outcomes.StartEpisode(m_targetEquity,quality,
                                     m_targetWindowMinDays,m_targetWindowMaxDays))
           {
            reason="ACCOUNT_FLIP_OUTCOME_EPISODE_PERSISTENCE_FAILED";
            return(false);
           }
        }
      reason=StringFormat("TARGET_SELECTED_QUALITY_%.1f_ALIGNED_%d_WINDOW_%d_TO_%d_DAYS",
                          quality,alignedSources,m_targetWindowMinDays,m_targetWindowMaxDays);
      return(true);
     }

   double            TargetSelectionQuality(void) const { return(m_targetSelectionQuality); }
   bool              EmpiricalTargetRate(double &rate,int &samples) const
     {
      if(!m_outcomes.HasActiveEpisode()) { rate=0.0; samples=0; return(false); }
      return(m_outcomes.EmpiricalRate(m_outcomes.ActiveTarget(),
                                      m_outcomes.ActiveBaseline(),
                                      m_outcomes.ActiveQuality(),m_targetWindowMaxDays,
                                      rate,samples));
     }
   int               CompletedTargetEpisodes(void) const { return(m_outcomes.OutcomeCount()); }
   void              Deinit(void) { m_outcomes.Deinit(); }
   int               TargetWindowMinDays(void) const { return(m_targetWindowMinDays); }
   int               TargetWindowMaxDays(void) const { return(m_targetWindowMaxDays); }

   // Terminal Global Variables persist the equity high-water mark across EA restarts.
   // The key is account-wide, not symbol-specific, so every chart using this magic
   // shares one equity high-water mark and one growth milestone state.
   bool              Init(const ulong magic)
     {
      long login=AccountInfoInteger(ACCOUNT_LOGIN);
      m_persistKey=StringFormat("AXFP_%I64d_%I64u",login,magic);
      m_targetPersistKey=StringFormat("AXFT_%I64d_%I64u",login,magic);
      m_growthBaselineReady=false;
      m_growthBaselineRealized=0.0;
      m_growthBaselineExternal=0.0;
      m_growthCurrentRealized=0.0;
      m_growthCurrentExternal=0.0;
      if(!m_outcomes.Init(magic))
        {
         m_dataValid=false;
         m_riskMultiplier=0.0;
         return(false);
        }
      m_currentEquity=AccountInfoDouble(ACCOUNT_EQUITY);
      if(m_startingEquity<=0.0 || m_targetEquity<=m_startingEquity ||
         !MathIsValidNumber(m_currentEquity) || m_currentEquity<=0.0)
        {
         m_dataValid=false;
         m_riskMultiplier=0.0;
         return(false);
        }

      if(m_targetWindowMinDays<2 || m_targetWindowMaxDays>14 ||
         m_targetWindowMinDays>m_targetWindowMaxDays)
        {
         m_dataValid=false;
         m_riskMultiplier=0.0;
         return(false);
        }
      double storedTarget=GlobalVariableCheck(m_targetPersistKey+"_T") ?
                          GlobalVariableGet(m_targetPersistKey+"_T") : 0.0;
      double storedQuality=GlobalVariableCheck(m_targetPersistKey+"_Q") ?
                           GlobalVariableGet(m_targetPersistKey+"_Q") : 0.0;
      if(MathIsValidNumber(storedTarget) && storedTarget>m_targetEquity &&
         storedTarget>m_startingEquity && MathIsValidNumber(storedQuality) &&
         storedQuality>=0.0 && storedQuality<=100.0)
        {
         m_targetEquity=storedTarget;
         m_targetSelectionQuality=storedQuality;
        }
      else
        {
         m_targetSelectionQuality=0.0;
         if(GlobalVariableSet(m_targetPersistKey+"_T",m_targetEquity)==0 ||
            GlobalVariableSet(m_targetPersistKey+"_Q",m_targetSelectionQuality)==0)
           {
            m_dataValid=false;
            m_riskMultiplier=0.0;
            return(false);
           }
        }
      if(m_outcomes.HasActiveEpisode())
        {
         m_targetEquity=m_outcomes.ActiveTarget();
         m_targetSelectionQuality=m_outcomes.ActiveQuality();
         if(GlobalVariableSet(m_targetPersistKey+"_T",m_targetEquity)==0 ||
            GlobalVariableSet(m_targetPersistKey+"_Q",m_targetSelectionQuality)==0)
           {
            m_dataValid=false;
            m_riskMultiplier=0.0;
            return(false);
           }
        }
      double storedPeak=GlobalVariableCheck(m_persistKey) ?
                        GlobalVariableGet(m_persistKey) : 0.0;
      m_peakEquity=MathMax(m_currentEquity,storedPeak);
      if(m_peakEquity<=0.0 || !MathIsValidNumber(m_peakEquity))
        {
         m_dataValid=false;
         m_riskMultiplier=0.0;
         return(false);
        }
      if(GlobalVariableSet(m_persistKey,m_peakEquity)==0)
        {
         m_dataValid=false;
         m_riskMultiplier=0.0;
         return(false);
        }
      m_dataValid=true;
      OnTickHousekeeping();
      return(true);
     }

   // Call on each valid market tick. Peak equity is monotonic and survives restarts.
   void              OnTickHousekeeping(void)
     {
      if(!m_enabled)
        {
         m_dataValid=true;
         m_riskMultiplier=1.0;
         return;
        }

      double equity=AccountInfoDouble(ACCOUNT_EQUITY);
      if(!MathIsValidNumber(equity) || equity<=0.0 ||
         m_startingEquity<=0.0 || m_targetEquity<=m_startingEquity ||
         m_persistKey=="")
        {
         m_dataValid=false;
         m_riskMultiplier=0.0;
         return;
        }

      m_currentEquity=equity;
      if(!m_outcomes.Observe())
        {
         m_dataValid=false;
         m_riskMultiplier=0.0;
         return;
        }
      if(equity>m_peakEquity)
        {
         m_peakEquity=equity;
         if(GlobalVariableSet(m_persistKey,m_peakEquity)==0)
           {
            m_dataValid=false;
            m_riskMultiplier=0.0;
            return;
           }
        }

      m_milestone=MilestoneForEquity(m_peakEquity);
      m_targetReached=(AccountInfoDouble(ACCOUNT_BALANCE)>=m_targetEquity);
      m_riskMultiplier=MultiplierForMilestone(m_milestone);
      m_riskMultiplier=MathMax(0.0,MathMin(1.0,m_riskMultiplier));
      m_dataValid=true;
     }

   // Returns a scaler in [0,1]. Zero means account state cannot be trusted.
   // Target reached is informational: trading can continue beyond 100x.
   double            RiskMultiplier(void) const
     {
      if(!m_enabled) return(1.0);
      if(!m_dataValid) return(0.0);
      return(MathMax(0.0,MathMin(1.0,m_riskMultiplier)));
     }

   // Bind the existing Account Flip engine to the broker-confirmed capital ledger.
   // The first successful bind snapshots historical totals once. Deposits and
   // withdrawals are tracked separately and never count as trading performance.
   bool              BindCapitalLedger(const double realizedNet,const double externalFlows)
     {
      if(!MathIsValidNumber(realizedNet) || !MathIsValidNumber(externalFlows) ||
         m_persistKey=="")
        {
         m_growthBaselineReady=false;
         return(false);
        }
      string realizedKey=m_persistKey+"_GR";
      string externalKey=m_persistKey+"_GE";
      bool hasRealized=GlobalVariableCheck(realizedKey);
      bool hasExternal=GlobalVariableCheck(externalKey);
      if(hasRealized!=hasExternal)
        {
         m_growthBaselineReady=false;
         return(false);
        }
      if(!hasRealized)
        {
         if(GlobalVariableSet(realizedKey,realizedNet)==0 ||
            GlobalVariableSet(externalKey,externalFlows)==0)
           {
            m_growthBaselineReady=false;
            return(false);
           }
         m_growthBaselineRealized=realizedNet;
         m_growthBaselineExternal=externalFlows;
        }
      else
        {
         m_growthBaselineRealized=GlobalVariableGet(realizedKey);
         m_growthBaselineExternal=GlobalVariableGet(externalKey);
         if(!MathIsValidNumber(m_growthBaselineRealized) ||
            !MathIsValidNumber(m_growthBaselineExternal))
           {
            m_growthBaselineReady=false;
            return(false);
           }
        }
      m_growthCurrentRealized=realizedNet;
      m_growthCurrentExternal=externalFlows;
      m_growthBaselineReady=true;
      return(true);
     }

   // Move the existing persisted V1 baseline into the V2 accounting domain.
   // The current V1-to-V2 delta is applied to the baseline so historical standalone
   // costs do not appear as a new loss on the day of migration.
   bool              MigrateCapitalLedgerBaseline(const double previousRealized,
                                                    const double previousExternal,
                                                    const double currentRealized,
                                                    const double currentExternal)
     {
      if(!m_growthBaselineReady ||
         !MathIsValidNumber(previousRealized) ||
         !MathIsValidNumber(previousExternal) ||
         !MathIsValidNumber(currentRealized) ||
         !MathIsValidNumber(currentExternal) || m_persistKey=="")
         return(false);
      string realizedKey=m_persistKey+"_GR";
      string externalKey=m_persistKey+"_GE";
      string realizedOffsetKey=m_persistKey+"_GV2R";
      string externalOffsetKey=m_persistKey+"_GV2E";
      string stagedRealizedKey=m_persistKey+"_GV2TR";
      string stagedExternalKey=m_persistKey+"_GV2TE";
      string stagedRealizedOffsetKey=m_persistKey+"_GV2SR";
      string stagedExternalOffsetKey=m_persistKey+"_GV2SE";
      string migrationStateKey=m_persistKey+"_GV2S";

      // Recover a previously staged multi-variable update before calculating
      // another offset. The state marker makes interrupted migration repeatable.
      if(GlobalVariableCheck(migrationStateKey) &&
         GlobalVariableGet(migrationStateKey)==1.0)
        {
         if(!GlobalVariableCheck(stagedRealizedKey) ||
            !GlobalVariableCheck(stagedExternalKey) ||
            !GlobalVariableCheck(stagedRealizedOffsetKey) ||
            !GlobalVariableCheck(stagedExternalOffsetKey))
           {
            m_growthBaselineReady=false;
            return(false);
           }
         double stagedRealized=GlobalVariableGet(stagedRealizedKey);
         double stagedExternal=GlobalVariableGet(stagedExternalKey);
         double stagedRealizedOffset=GlobalVariableGet(stagedRealizedOffsetKey);
         double stagedExternalOffset=GlobalVariableGet(stagedExternalOffsetKey);
         if(!MathIsValidNumber(stagedRealized) ||
            !MathIsValidNumber(stagedExternal) ||
            !MathIsValidNumber(stagedRealizedOffset) ||
            !MathIsValidNumber(stagedExternalOffset) ||
            GlobalVariableSet(realizedKey,stagedRealized)==0 ||
            GlobalVariableSet(externalKey,stagedExternal)==0 ||
            GlobalVariableSet(realizedOffsetKey,stagedRealizedOffset)==0 ||
            GlobalVariableSet(externalOffsetKey,stagedExternalOffset)==0 ||
            GlobalVariableSet(migrationStateKey,2.0)==0)
           {
            m_growthBaselineReady=false;
            return(false);
           }
         m_growthBaselineRealized=stagedRealized;
         m_growthBaselineExternal=stagedExternal;
         m_growthCurrentRealized=currentRealized;
         m_growthCurrentExternal=currentExternal;
         return(true);
        }

      bool hasRealizedOffset=GlobalVariableCheck(realizedOffsetKey);
      bool hasExternalOffset=GlobalVariableCheck(externalOffsetKey);
      if(hasRealizedOffset!=hasExternalOffset)
        {
         m_growthBaselineReady=false;
         return(false);
        }
      double previousRealizedOffset=hasRealizedOffset?
         GlobalVariableGet(realizedOffsetKey):0.0;
      double previousExternalOffset=hasExternalOffset?
         GlobalVariableGet(externalOffsetKey):0.0;
      double nextRealizedOffset=currentRealized-previousRealized;
      double nextExternalOffset=currentExternal-previousExternal;
      double nextRealizedBaseline=m_growthBaselineRealized+
                                  nextRealizedOffset-previousRealizedOffset;
      double nextExternalBaseline=m_growthBaselineExternal+
                                  nextExternalOffset-previousExternalOffset;
      if(!MathIsValidNumber(previousRealizedOffset) ||
         !MathIsValidNumber(previousExternalOffset) ||
         !MathIsValidNumber(nextRealizedOffset) ||
         !MathIsValidNumber(nextExternalOffset) ||
         !MathIsValidNumber(nextRealizedBaseline) ||
         !MathIsValidNumber(nextExternalBaseline))
        {
         m_growthBaselineReady=false;
         return(false);
        }

      // Stage every target before publishing the pending marker. Once pending
      // is durable, a restart can finish the same exact migration idempotently.
      if(GlobalVariableSet(stagedRealizedKey,nextRealizedBaseline)==0 ||
         GlobalVariableSet(stagedExternalKey,nextExternalBaseline)==0 ||
         GlobalVariableSet(stagedRealizedOffsetKey,nextRealizedOffset)==0 ||
         GlobalVariableSet(stagedExternalOffsetKey,nextExternalOffset)==0 ||
         GlobalVariableSet(migrationStateKey,1.0)==0)
        {
         m_growthBaselineReady=false;
         return(false);
        }
      if(GlobalVariableSet(realizedKey,nextRealizedBaseline)==0 ||
         GlobalVariableSet(externalKey,nextExternalBaseline)==0 ||
         GlobalVariableSet(realizedOffsetKey,nextRealizedOffset)==0 ||
         GlobalVariableSet(externalOffsetKey,nextExternalOffset)==0 ||
         GlobalVariableSet(migrationStateKey,2.0)==0)
        {
         m_growthBaselineReady=false;
         return(false);
        }
      m_growthBaselineRealized=nextRealizedBaseline;
      m_growthBaselineExternal=nextExternalBaseline;
      m_growthCurrentRealized=currentRealized;
      m_growthCurrentExternal=currentExternal;
      return(true);
     }

   bool              RefreshCapitalLedger(const double realizedNet,const double externalFlows)
     {
      if(!m_growthBaselineReady || !MathIsValidNumber(realizedNet) ||
         !MathIsValidNumber(externalFlows))
         return(false);
      // Realised cumulative P/L is not monotonic: a later losing deal can
      // reduce the total. Journal sequence/checksum validation, not P/L direction,
      // determines integrity.
      m_growthCurrentRealized=realizedNet;
      m_growthCurrentExternal=externalFlows;
      return(true);
     }

   double            RealizedGrowthNet(void) const
     {
      return(m_growthBaselineReady ? m_growthCurrentRealized-m_growthBaselineRealized : 0.0);
     }
   double            ExternalFlowChange(void) const
     {
      return(m_growthBaselineReady ? m_growthCurrentExternal-m_growthBaselineExternal : 0.0);
     }
   void              InvalidateCapitalLedger(void)
     {
      m_growthBaselineReady=false;
      m_growthCurrentRealized=0.0;
      m_growthCurrentExternal=0.0;
     }

   bool              GrowthEvidenceReady(void) const { return(m_growthBaselineReady); }

   double            StartingEquity(void) const { return(m_startingEquity); }
   double            TargetEquity(void) const { return(m_targetEquity); }
   double            CurrentEquity(void) const { return(m_currentEquity); }
   double            PeakEquity(void) const { return(m_peakEquity); }
   double            ProgressMultiple(void) const
     {
      return(m_startingEquity>0.0 ? m_peakEquity/m_startingEquity : 0.0);
     }
   int               Milestone(void) const { return(m_milestone); }
   bool              TargetReached(void) const { return(m_targetReached); }
   bool              DataValid(void) const { return(m_dataValid); }
   bool              Enabled(void) const { return(m_enabled); }
  };

#endif // AX_ACCOUNTFLIPENGINE_MQH
