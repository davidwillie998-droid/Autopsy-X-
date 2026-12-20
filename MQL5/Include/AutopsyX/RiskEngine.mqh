//+------------------------------------------------------------------+
//|                                                    RiskEngine.mqh|
//|  Risk Engine - hard protections (spec section 12)                |
//|  No martingale. No averaging down. No unlimited risk, ever.       |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_RISKENGINE_MQH
#define AX_RISKENGINE_MQH
#include "Defs.mqh"
#include "MarketData.mqh"

#define AX_RISK_TRADE_BUFFER 256

// Auditable base-sizing decision. This is not an order/fill confirmation and does not
// replace the campaign ledger; it records the risk engine's proposed size and rejection.
struct SAxRiskSizingDecision
  {
   double equity;
   double baseRiskPercent;
   double riskBudgetMoney;
   double oneLotStopLossMoney;
   double rawLots;
   double normalizedLots;
   double projectedRiskMoney;
   double projectedRiskPercent;
   string rejectionReason;
  };

class CRiskEngine
  {
private:
   //--- configuration ---
   double            m_dailyLossLimitPercent;
   int               m_maxConsecutiveLosses;
   int               m_maxFlipsPerDay;
   int               m_maxTradesPerRollingPeriod;
   int               m_rollingPeriodSec;
   double            m_maxSpreadPts;
   double            m_maxSlippagePts;
   double            m_minFreeMarginPercent;

   //--- FLIPDEMON EXTREME upgrade (spec section 18): additional hard circuit breakers ---
   double            m_weeklyLossLimitPercent;
   int               m_maxExecutionFailures;    // consecutive failed order attempts (send rejected,
                                                  // fill unconfirmed) before this becomes a hard block -
                                                  // distinct from AFE's poor-FILL-quality tracking,
                                                  // which is about slippage/latency on FILLED orders

   //--- state ---
   double            m_dayStartEquity;
   datetime          m_dayStartTime;
   double            m_weekStartEquity;
   datetime          m_weekStartTime;
   int               m_consecutiveLosses;
   int               m_flipsToday;
   int               m_consecutiveExecutionFailures;
   bool              m_dailyLockout;
   bool              m_weeklyLockout;
   bool              m_periodStateReady;
   datetime          m_cashFlowDayStart;
   datetime          m_cashFlowWeekStart;
   datetime          m_dayBaselineCapturedAt;
   datetime          m_weekBaselineCapturedAt;
   datetime          m_cashFlowDayCapturedAt;
   datetime          m_cashFlowWeekCapturedAt;
   double            m_dayCashFlows;
   double            m_weekCashFlows;
   bool              m_cashFlowsReady;
   string            m_lockoutReason;

   datetime          m_tradeTimes[AX_RISK_TRADE_BUFFER];
   int               m_tradeTimeCount;

   bool              m_killed;
   string            m_killReason;

   //--- Monday 00:00 server time of the week containing t - a fixed, deterministic week boundary   ---
   //--- (not "7 days ago", which would drift and never actually reset) ---
   datetime          WeekStart(const datetime t) const
     {
      MqlDateTime dt;
      TimeToStruct(t,dt);
      datetime dayStart = t-(dt.hour*3600+dt.min*60+dt.sec);
      // MqlDateTime.day_of_week: 0=Sunday..6=Saturday. Days since Monday = (day_of_week+6)%7.
      // Same datetime-minus-int arithmetic pattern already used for dayStart above and elsewhere
      // in this codebase (e.g. OnTickHousekeeping below), not a new/uncertain construct.
      int daysSinceMonday = (dt.day_of_week+6)%7;
      return(dayStart-daysSinceMonday*86400);
     }

   void              PushTradeTime(const datetime t)
     {
      if(m_tradeTimeCount<AX_RISK_TRADE_BUFFER) { m_tradeTimes[m_tradeTimeCount]=t; m_tradeTimeCount++; }
      else
        {
         for(int i=1;i<AX_RISK_TRADE_BUFFER;i++) m_tradeTimes[i-1]=m_tradeTimes[i];
         m_tradeTimes[AX_RISK_TRADE_BUFFER-1]=t;
        }
     }

   // Period baselines are shared by every symbol engine on the same broker
   // account and survive terminal restarts. The period start is part of the key,
   // so a new server day/week receives a new baseline without overwriting history.
   uint              ServerIdentityHash(void) const
     {
      string server=AccountInfoString(ACCOUNT_SERVER);
      uint hash=2166136261;
      for(int i=0;i<StringLen(server);i++)
        {
         hash^=(uint)StringGetCharacter(server,i);
         hash*=16777619;
        }
      return(hash);
     }

   string            PeriodStateKey(const string period,const datetime start,
                                    const string state) const
     {
      long login=AccountInfoInteger(ACCOUNT_LOGIN);
      return(StringFormat("AXR_%s_%I64d_%u_%I64d_%s",
                          period,login,ServerIdentityHash(),(long)start,state));
     }

   bool              LoadOrCreatePeriodState(const string period,const datetime start,
                                              double &baseline,bool &locked,datetime &capturedAt) const
     {
      baseline=0.0;
      locked=false;
      capturedAt=0;
      double equity=AccountInfoDouble(ACCOUNT_EQUITY);
      if(start<=0 || !MathIsValidNumber(equity) || equity<=0.0)
         return(false);
      string baselineKey=PeriodStateKey(period,start,"EQ");
      string captureKey=PeriodStateKey(period,start,"TS");
      string lockKey=PeriodStateKey(period,start,"LK");
      if(GlobalVariableCheck(baselineKey))
         baseline=GlobalVariableGet(baselineKey);
      else
        {
         if(GlobalVariableSet(baselineKey,equity)==0)
            return(false);
         baseline=GlobalVariableGet(baselineKey);
         if(GlobalVariableSet(captureKey,(double)TimeCurrent())==0) return(false);
        }
      if(!GlobalVariableCheck(captureKey)) return(false);
      capturedAt=(datetime)GlobalVariableGet(captureKey);
      if(capturedAt<=0 || capturedAt<start) return(false);
      if(!MathIsValidNumber(baseline) || baseline<=0.0)
         return(false);
      if(GlobalVariableCheck(lockKey))
         locked=(GlobalVariableGet(lockKey)>0.5);
      return(true);
     }

   double AdjustedDailyBaseline(void) const { return(m_dayStartEquity+m_dayCashFlows); }
   double AdjustedWeeklyBaseline(void) const { return(m_weekStartEquity+m_weekCashFlows); }

   bool              PersistPeriodLockout(const string period,const datetime start) const
     {
      if(start<=0) return(false);
      string lockKey=PeriodStateKey(period,start,"LK");
      if(GlobalVariableSet(lockKey,1.0)==0)
         return(false);
      return(GlobalVariableCheck(lockKey) && GlobalVariableGet(lockKey)>0.5);
     }

public:
                     CRiskEngine(void)
     {
      m_dailyLossLimitPercent=8.0; m_maxConsecutiveLosses=5;
      m_maxFlipsPerDay=0;
      m_maxTradesPerRollingPeriod=0; m_rollingPeriodSec=300;
      m_maxSpreadPts=250; m_maxSlippagePts=30; m_minFreeMarginPercent=150.0;
      m_weeklyLossLimitPercent=15.0;
      m_maxExecutionFailures=5;
      m_dayStartEquity=0; m_dayStartTime=0; m_weekStartEquity=0; m_weekStartTime=0;
      m_consecutiveLosses=0; m_flipsToday=0; m_consecutiveExecutionFailures=0;
      m_dailyLockout=false; m_weeklyLockout=false; m_periodStateReady=false;
      m_cashFlowDayStart=0; m_cashFlowWeekStart=0; m_dayBaselineCapturedAt=0; m_weekBaselineCapturedAt=0;
      m_cashFlowDayCapturedAt=0; m_cashFlowWeekCapturedAt=0;
      m_dayCashFlows=0.0; m_weekCashFlows=0.0; m_cashFlowsReady=false;
      m_tradeTimeCount=0; m_killed=false;
     }

   void              Configure(const double dailyLossLimitPercent,
                                const int maxConsecutiveLosses,
                                const int maxFlipsPerDay,
                                const int maxTradesPerRollingPeriod,const int rollingPeriodSec,
                                const double maxSpreadPts,const double maxSlippagePts,
                                const double minFreeMarginPercent,
                                const double weeklyLossLimitPercent=15.0,
                                const int maxExecutionFailures=5)
     {
      m_dailyLossLimitPercent     = dailyLossLimitPercent;
      m_maxConsecutiveLosses      = maxConsecutiveLosses;
      m_maxFlipsPerDay            = maxFlipsPerDay;
      m_maxTradesPerRollingPeriod = maxTradesPerRollingPeriod;
      m_rollingPeriodSec          = rollingPeriodSec;
      m_maxSpreadPts              = maxSpreadPts;
      m_maxSlippagePts            = maxSlippagePts;
      m_minFreeMarginPercent      = minFreeMarginPercent;
      m_weeklyLossLimitPercent    = weeklyLossLimitPercent;
      m_maxExecutionFailures      = maxExecutionFailures;
     }

   datetime DayBaselineCapturedAt(void) const { return(m_dayBaselineCapturedAt); }
   datetime WeekBaselineCapturedAt(void) const { return(m_weekBaselineCapturedAt); }

   void SetPeriodCashFlows(const datetime dayPeriodStart,const datetime dayCapturedAt,const double dayFlows,
                           const datetime weekPeriodStart,const datetime weekCapturedAt,const double weekFlows,const bool ready)
     {
      m_cashFlowDayStart=dayPeriodStart; m_cashFlowWeekStart=weekPeriodStart;
      m_cashFlowDayCapturedAt=dayCapturedAt; m_cashFlowWeekCapturedAt=weekCapturedAt;
      m_dayCashFlows=dayFlows; m_weekCashFlows=weekFlows;
      m_cashFlowsReady=(ready && dayPeriodStart>0 && weekPeriodStart>0 && dayCapturedAt>0 && weekCapturedAt>0 &&
                        MathIsValidNumber(dayFlows) && MathIsValidNumber(weekFlows));
      if(!m_cashFlowsReady) m_periodStateReady=false;
     }

   //--- call every tick: restore the same account-wide day/week baselines on every instance ---
   void              OnTickHousekeeping(void)
     {
      MqlDateTime dtNow;
      TimeToStruct(TimeCurrent(),dtNow);
      datetime dayStart=TimeCurrent()-(dtNow.hour*3600+dtNow.min*60+dtNow.sec);
      datetime weekStart=WeekStart(TimeCurrent());
      bool dayReady=true;
      bool weekReady=true;

      if(dayStart!=m_dayStartTime || m_dayStartEquity<=0.0)
        {
         m_dayStartTime=dayStart;
         m_consecutiveLosses=0;
         m_flipsToday=0;
         dayReady=LoadOrCreatePeriodState("D",dayStart,m_dayStartEquity,m_dailyLockout,m_dayBaselineCapturedAt);
         if(!dayReady)
           {
            m_dayStartEquity=0.0;
            m_dailyLockout=true;
            m_lockoutReason="PERSISTENT_DAILY_BASELINE_UNAVAILABLE";
           }
         else if(m_dailyLockout)
            m_lockoutReason="PERSISTED_DAILY_LOSS_LOCKOUT_ACTIVE";
         else
            m_lockoutReason="";
        }

      if(weekStart!=m_weekStartTime || m_weekStartEquity<=0.0)
        {
         m_weekStartTime=weekStart;
         weekReady=LoadOrCreatePeriodState("W",weekStart,m_weekStartEquity,m_weeklyLockout,m_weekBaselineCapturedAt);
         if(!weekReady)
           {
            m_weekStartEquity=0.0;
            m_weeklyLockout=true;
            m_lockoutReason="PERSISTENT_WEEKLY_BASELINE_UNAVAILABLE";
           }
         else if(m_weeklyLockout)
            m_lockoutReason="PERSISTED_WEEKLY_LOSS_LOCKOUT_ACTIVE";
        }

      m_periodStateReady=(dayReady && weekReady && m_cashFlowsReady && m_cashFlowDayStart==dayStart && m_cashFlowWeekStart==weekStart && m_dayBaselineCapturedAt>0 && m_weekBaselineCapturedAt>0 &&
                          m_cashFlowDayCapturedAt==m_dayBaselineCapturedAt &&
                          m_cashFlowWeekCapturedAt==m_weekBaselineCapturedAt &&
                          m_dayStartEquity>0.0 && m_weekStartEquity>0.0);
     }

   // Legacy percentage sizing is deliberately disabled. Active EA entries must
   // use CalculateLotSizeFromMoney with a current survival-capacity allowance.
   double            CalculateLotSize(const CMarketData &md,const double entryPrice,
                                      const double stopPrice,const ENUM_AX_DIR direction,
                                      SAxRiskSizingDecision &decision) const
     {
      decision.equity=AccountInfoDouble(ACCOUNT_EQUITY);
      decision.baseRiskPercent=0.0;
      decision.riskBudgetMoney=0.0;
      decision.oneLotStopLossMoney=0.0;
      decision.rawLots=0.0;
      decision.normalizedLots=0.0;
      decision.projectedRiskMoney=0.0;
      decision.projectedRiskPercent=0.0;
      decision.rejectionReason="LEGACY_PERCENT_SIZING_DISABLED_USE_MONETARY_ALLOWANCE";
      return(0.0);
     }

   // Adaptive monetary sizing. The caller must supply a freshly calculated
   // account-currency allowance after portfolio exposure and reservations.
   // This method has no percentage input and cannot manufacture a budget.
   double            CalculateLotSizeFromMoney(const CMarketData &md,const double entryPrice,
                                                const double stopPrice,const ENUM_AX_DIR direction,
                                                const double availableRiskMoney,
                                                SAxRiskSizingDecision &decision) const
     {
      decision.equity=AccountInfoDouble(ACCOUNT_EQUITY);
      decision.baseRiskPercent=0.0;
      decision.riskBudgetMoney=availableRiskMoney;
      decision.oneLotStopLossMoney=0.0;
      decision.rawLots=0.0;
      decision.normalizedLots=0.0;
      decision.projectedRiskMoney=0.0;
      decision.projectedRiskPercent=0.0;
      decision.rejectionReason="UNSET";

      if(!MathIsValidNumber(entryPrice) || !MathIsValidNumber(stopPrice) ||
         entryPrice<=0.0 || stopPrice<=0.0 || direction==AX_DIR_NONE)
        { decision.rejectionReason="INVALID_ENTRY_STOP_OR_DIRECTION"; return(0.0); }
      if((direction==AX_DIR_BUY && stopPrice>=entryPrice) ||
         (direction==AX_DIR_SELL && stopPrice<=entryPrice))
        { decision.rejectionReason="STOP_NOT_ON_LOSS_SIDE"; return(0.0); }
      if(!MathIsValidNumber(availableRiskMoney) || availableRiskMoney<=0.0)
        { decision.rejectionReason="INVALID_MONETARY_SURVIVAL_ALLOWANCE"; return(0.0); }
      if(!MathIsValidNumber(decision.equity) || decision.equity<=0.0)
        { decision.rejectionReason="INVALID_EQUITY"; return(0.0); }

      ENUM_ORDER_TYPE orderType=(direction==AX_DIR_BUY) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
      double oneLotProfit=0.0;
      if(!OrderCalcProfit(orderType,md.Symbol(),1.0,entryPrice,stopPrice,oneLotProfit))
        { decision.rejectionReason="ORDER_CALC_PROFIT_FAILED"; return(0.0); }
      if(!MathIsValidNumber(oneLotProfit) || oneLotProfit>=0.0)
        { decision.rejectionReason="INVALID_ONE_LOT_STOP_LOSS"; return(0.0); }

      decision.oneLotStopLossMoney=MathAbs(oneLotProfit);
      if(!MathIsValidNumber(decision.oneLotStopLossMoney) ||
         decision.oneLotStopLossMoney<=0.0)
        { decision.rejectionReason="NON_POSITIVE_ONE_LOT_STOP_LOSS"; return(0.0); }

      decision.rawLots=availableRiskMoney/decision.oneLotStopLossMoney;
      if(!MathIsValidNumber(decision.rawLots) || decision.rawLots<=0.0)
        { decision.rejectionReason="INVALID_RAW_VOLUME"; return(0.0); }

      double lots=md.NormalizeVolume(decision.rawLots);
      if(lots<=0.0)
        { decision.rejectionReason="MIN_LOT_EXCEEDS_MONETARY_ALLOWANCE_OR_INVALID_VOLUME"; return(0.0); }

      double sizedProfit=0.0;
      if(!OrderCalcProfit(orderType,md.Symbol(),lots,entryPrice,stopPrice,sizedProfit))
        { decision.rejectionReason="FINAL_ORDER_CALC_PROFIT_FAILED"; return(0.0); }
      if(!MathIsValidNumber(sizedProfit) || sizedProfit>=0.0)
        { decision.rejectionReason="INVALID_NORMALIZED_STOP_LOSS"; return(0.0); }

      decision.projectedRiskMoney=MathAbs(sizedProfit);
      decision.projectedRiskPercent=decision.projectedRiskMoney/decision.equity*100.0;
      if(decision.projectedRiskMoney>availableRiskMoney+0.01)
        { decision.rejectionReason="NORMALIZED_VOLUME_EXCEEDS_MONETARY_ALLOWANCE"; return(0.0); }

      decision.normalizedLots=lots;
      decision.rejectionReason="ADAPTIVE_MONETARY_SIZE_APPROVED";
      return(lots);
     }

   //--- daily loss limit: once breached, session is done. No auto-recovery, ever. ---
   bool              DailyLossLimitBreached(void)
     {
      if(!m_periodStateReady)
        {
         m_lockoutReason="PERSISTENT_DAILY_WEEKLY_BASELINE_NOT_READY";
         return(true);
        }
      if(m_dailyLockout) return(true);
      double adjustedBaseline=AdjustedDailyBaseline();
       if(!MathIsValidNumber(adjustedBaseline) || adjustedBaseline<=0.0) return(true);
      double equity = AccountInfoDouble(ACCOUNT_EQUITY);
      double lossPct = (adjustedBaseline-equity)/adjustedBaseline*100.0;
      if(lossPct>=m_dailyLossLimitPercent)
        {
         m_dailyLockout=true;
         m_lockoutReason=StringFormat("Daily loss limit hit: -%.2f%% (limit %.2f%%)",lossPct,m_dailyLossLimitPercent);
         if(!PersistPeriodLockout("D",m_dayStartTime))
            m_lockoutReason="DAILY_LIMIT_BREACHED_BUT_LOCKOUT_PERSISTENCE_FAILED";
         return(true);
        }
      return(false);
     }

   bool              ConsecutiveLossLimitBreached(void) const
     {
      return(m_maxConsecutiveLosses>0 && m_consecutiveLosses>=m_maxConsecutiveLosses);
     }

   //--- weekly loss limit - same "no auto-recovery" discipline as the daily one, on a Monday-      ---
   //--- anchored week boundary rather than a rolling 7-day window (spec section 18) ---
   bool              WeeklyLossLimitBreached(void)
     {
      if(!m_periodStateReady)
        {
         m_lockoutReason="PERSISTENT_DAILY_WEEKLY_BASELINE_NOT_READY";
         return(true);
        }
      if(m_weeklyLockout) return(true);
      double adjustedBaseline=AdjustedWeeklyBaseline();
       if(!MathIsValidNumber(adjustedBaseline) || adjustedBaseline<=0.0) return(true);
      double equity = AccountInfoDouble(ACCOUNT_EQUITY);
      double lossPct = (adjustedBaseline-equity)/adjustedBaseline*100.0;
      if(lossPct>=m_weeklyLossLimitPercent)
        {
         m_weeklyLockout=true;
         m_lockoutReason=StringFormat("Weekly loss limit hit: -%.2f%% (limit %.2f%%)",lossPct,m_weeklyLossLimitPercent);
         if(!PersistPeriodLockout("W",m_weekStartTime))
            m_lockoutReason="WEEKLY_LIMIT_BREACHED_BUT_LOCKOUT_PERSISTENCE_FAILED";
         return(true);
        }
      return(false);
     }

   // Return remaining realized-plus-floating loss capacity in account currency.
   // These are portfolio survival inputs, not per-trade risk percentages.
   // The caller must still intersect them with drawdown, stress, concentration,
   // broker and unresolved-reservation constraints before authorizing an entry.
   bool              RemainingDailyLossCapacityMoney(double &capacityMoney) const
     {
      capacityMoney=0.0;
      double equity=AccountInfoDouble(ACCOUNT_EQUITY);
      double baseline=AdjustedDailyBaseline();
      if(!m_periodStateReady || !MathIsValidNumber(equity) || equity<=0.0 ||
         !MathIsValidNumber(baseline) || baseline<=0.0 ||
         !MathIsValidNumber(m_dailyLossLimitPercent) || m_dailyLossLimitPercent<0.0)
         return(false);
      double totalAllowance=baseline*(m_dailyLossLimitPercent/100.0);
      double lossSoFar=MathMax(0.0,baseline-equity);
      capacityMoney=MathMax(0.0,totalAllowance-lossSoFar);
      return(MathIsValidNumber(capacityMoney));
     }

   bool              RemainingWeeklyLossCapacityMoney(double &capacityMoney) const
     {
      capacityMoney=0.0;
      double equity=AccountInfoDouble(ACCOUNT_EQUITY);
      double baseline=AdjustedWeeklyBaseline();
      if(!m_periodStateReady || !MathIsValidNumber(equity) || equity<=0.0 ||
         !MathIsValidNumber(baseline) || baseline<=0.0 ||
         !MathIsValidNumber(m_weeklyLossLimitPercent) || m_weeklyLossLimitPercent<0.0)
         return(false);
      double totalAllowance=baseline*(m_weeklyLossLimitPercent/100.0);
      double lossSoFar=MathMax(0.0,baseline-equity);
      capacityMoney=MathMax(0.0,totalAllowance-lossSoFar);
      return(MathIsValidNumber(capacityMoney));
     }

   //--- consecutive execution failures (order send rejected, fill never confirmed) - distinct from  ---
   //--- AFE's poor-FILL-quality tracking (slippage/latency on orders that DID fill). A string of raw ---
   //--- failures to even get an order accepted is a different, more basic signal that something is   ---
   //--- wrong (connectivity, broker-side account issue, invalid parameters) and blocks new entries    ---
   //--- until a success resets the streak - existing positions are still managed regardless. ---
   void              RegisterExecutionFailure(void) { m_consecutiveExecutionFailures++; }
   void              RegisterExecutionSuccess(void) { m_consecutiveExecutionFailures=0; }
   bool              ExecutionFailureLimitBreached(void) const
     {
      return(m_consecutiveExecutionFailures>=m_maxExecutionFailures);
     }
   int               ConsecutiveExecutionFailures(void) const { return(m_consecutiveExecutionFailures); }

   void              RegisterTradeClosed(const double netProfit)
     {
      if(netProfit<0) m_consecutiveLosses++;
      else if(netProfit>0) m_consecutiveLosses=0;
      PushTradeTime(TimeCurrent());
     }

   // Restore the durable loss streak at startup without pretending that old
   // campaigns closed inside the current rolling trade-count window.
   void              RestoreTradeClosed(const double netProfit)
     {
      if(netProfit<0) m_consecutiveLosses++;
      else if(netProfit>0) m_consecutiveLosses=0;
     }

   void              RegisterFlip(void) { m_flipsToday++; }

   int               TradesInRollingWindow(void) const
     {
      datetime now = TimeCurrent();
      int c=0;
      for(int i=0;i<m_tradeTimeCount;i++)
         if((now-m_tradeTimes[i])<=m_rollingPeriodSec) c++;
      return(c);
     }

   // Position counts are deliberately absent from this gate. They remain broker
   // observations; account stop-risk, margin, spread, loss and execution controls
   // determine whether another position can be admitted.
   bool              PreTradeAllowed(const double spreadPts,string &reason)
     {

      if(m_killed) { reason="Kill switch active"; return(false); }
      if(DailyLossLimitBreached()) { reason=m_lockoutReason; return(false); }
      if(WeeklyLossLimitBreached()) { reason=m_lockoutReason; return(false); }
      if(ConsecutiveLossLimitBreached()) { reason="Max consecutive losses reached - session paused"; return(false); }
      if(ExecutionFailureLimitBreached())
        { reason=StringFormat("Max consecutive execution failures reached (%d)",m_consecutiveExecutionFailures); return(false); }
      // A zero limit disables the frequency cap. Valid opportunities remain governed by all
      // Independent signal, exposure, loss, margin, spread and account-risk controls remain active.
      if(m_maxFlipsPerDay>0 && m_flipsToday>=m_maxFlipsPerDay)
         { reason="Max flips per day reached"; return(false); }
      if(m_maxTradesPerRollingPeriod>0 && TradesInRollingWindow()>=m_maxTradesPerRollingPeriod)
         { reason="Max trades in rolling window reached"; return(false); }
      if(spreadPts>m_maxSpreadPts) { reason="Spread above maximum allowed"; return(false); }

      double marginFree  = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
      double marginLevel = AccountInfoDouble(ACCOUNT_MARGIN_LEVEL); // 0 when no margin is currently used
      if(marginLevel>0 && marginLevel<m_minFreeMarginPercent)
        { reason="Margin level below minimum threshold"; return(false); }
      if(marginFree<=0) { reason="No free margin"; return(false); }

      reason="";
      return(true);
     }

   bool              SlippageAcceptable(const double slippagePts) const
     {
      return(MathAbs(slippagePts)<=m_maxSlippagePts);
     }

   void              ActivateKillSwitch(const string reasonText)
     {
      m_killed = true;
      m_killReason = reasonText;
     }
   void              DeactivateKillSwitch(void) { m_killed=false; m_killReason=""; }
   bool              IsKilled(void) const { return(m_killed); }
   string            KillReason(void) const { return(m_killReason); }

   int               ConsecutiveLosses(void) const { return(m_consecutiveLosses); }
   int               FlipsToday(void) const { return(m_flipsToday); }
   bool              DailyLockout(void) const { return(m_dailyLockout); }
   string            LockoutReason(void) const { return(m_lockoutReason); }
   double            DayStartEquity(void) const { return(m_dayStartEquity); }
   double            DailyPnL(void) const
     {
      if(m_dayStartEquity<=0) return(0.0);
      return(AccountInfoDouble(ACCOUNT_EQUITY)-m_dayStartEquity);
     }
   double            DailyPnLPercent(void) const
     {
      if(m_dayStartEquity<=0) return(0.0);
      return(DailyPnL()/m_dayStartEquity*100.0);
     }

   bool              WeeklyLockout(void) const { return(m_weeklyLockout); }
   double            WeekStartEquity(void) const { return(m_weekStartEquity); }
   double            WeeklyPnL(void) const
     {
      if(m_weekStartEquity<=0) return(0.0);
      return(AccountInfoDouble(ACCOUNT_EQUITY)-m_weekStartEquity);
     }
   double            WeeklyPnLPercent(void) const
     {
      if(m_weekStartEquity<=0) return(0.0);
      return(WeeklyPnL()/m_weekStartEquity*100.0);
     }
   //--- dashboard/reporting accessor - returns 0.0 (not an error) when equity is unavailable, since  ---
   //--- Observational margin utilisation metric for dashboard reporting only. ---
   double            MarginUsagePercent(void) const
     {
      double equity = AccountInfoDouble(ACCOUNT_EQUITY);
      if(equity<=0) return(0.0);
      return((AccountInfoDouble(ACCOUNT_MARGIN)/equity)*100.0);
     }
  };
//+------------------------------------------------------------------+
#endif // AX_RISKENGINE_MQH
