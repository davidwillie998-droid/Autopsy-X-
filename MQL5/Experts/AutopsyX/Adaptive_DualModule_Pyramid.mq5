//+------------------------------------------------------------------+
//| Adaptive_DualModule_Pyramid.mq5                                  |
//| Independent MA-retetst continuation and Williams %R reversal     |
//| Symbol-agnostic. Hedging-account validation build.               |
//+------------------------------------------------------------------+
#property strict
#property version   "1.00"
#property description "Two isolated adaptive-risk pyramid modules for the selected chart symbol"

#include <Trade/Trade.mqh>

enum ENUM_MA_TREND_FILTER
  {
   MA_FILTER_SLOPE_AND_SIDE=0,
   MA_FILTER_SLOPE_SIDE_AND_HTF=1
  };

input group "Symbol and shared execution"
input bool InpEnableModuleA=true;
input bool InpEnableModuleB=true;
input ulong InpMagicA=26121311;
input ulong InpMagicB=26121312;
input ENUM_TIMEFRAMES InpSignalTF=PERIOD_CURRENT;
input int InpMaxSpreadPoints=40;
input int InpDeviationPoints=20;
input double InpDailyLossLimitPercent=3.0;

input group "Module A: MA retest continuation"
input ENUM_MA_TREND_FILTER InpMATrendFilter=MA_FILTER_SLOPE_AND_SIDE;
input int InpMAPeriodA=50;
input int InpMASlopeBarsA=5;
input ENUM_TIMEFRAMES InpHigherTF=PERIOD_H4;
input int InpHigherMAPeriod=50;
input int InpATRPeriodA=14;
input double InpRetestATRDistanceA=0.30;
input double InpStopATRMultipleA=1.80;
input double InpInitialRiskPercentA=0.40;
input double InpAddRiskBudgetPercentA=1.20;
input double InpAddATRStepA=1.00;
input double InpAddStepWidenA=0.25;
input double InpAddLotMultiplierA=1.30;
input double InpAddLotMultiplierCapA=1.50;
input int InpMaxAddsA=4;
input double InpMaxTotalLotsA=10.0;
input int InpMaxOpenBasketsPerSymbol=2; // Across the two modules on this symbol

input group "Module B: Williams %R reversal"
input int InpWPRPeriodB=14;
input double InpOversoldLevelB=-95.0;
input double InpOverboughtLevelB=-5.0;
input int InpMAPeriodB=20;
input int InpATRPeriodB=14;
input double InpStopATRMultipleB=1.60;
input double InpInitialRiskPercentB=0.25;
input double InpAddRiskBudgetPercentB=0.75;
input double InpAddATRStepB=1.00;
input double InpAddStepWidenB=0.25;
input double InpAddLotMultiplierB=1.20;
input double InpAddLotMultiplierCapB=1.50;
input int InpMaxAddsB=2;
input double InpMaxTotalLotsB=5.0;


input group "Common basket protection"
input double InpMaxRiskPercentPerBasket=2.0;
input bool InpIncludeSwapAndCommission=true;
input bool InpEnableMAStopTrail=true;

CTrade g_trade;
string g_symbol="";
ENUM_TIMEFRAMES g_tf=PERIOD_CURRENT;
int g_maA=INVALID_HANDLE,g_atrA=INVALID_HANDLE,g_maB=INVALID_HANDLE,g_atrB=INVALID_HANDLE,g_wprB=INVALID_HANDLE,g_htfMA=INVALID_HANDLE;
datetime g_lastBar=0;
double g_dayStartEquity=0.0;
int g_dayKey=-1;
bool g_dailyLock=false;
string g_dailyPrefix="";
string g_quarantineKey="";

struct SModuleBasket
  {
   int count;
   int buys;
   int sells;
   double lots;
   double net;
   double average;
   double lastPrice;
   double lastLots;
   datetime lastTime;
   double stop;
   double initialR;
   ulong tickets[];
  };

double PointSize(){return(SymbolInfoDouble(g_symbol,SYMBOL_POINT));}

double NormalizeStopPrice(const double price,const int direction)
  {
   double tick=SymbolInfoDouble(g_symbol,SYMBOL_TRADE_TICK_SIZE);
   if(tick<=0.0) return(0.0);
   double units=price/tick;
   double aligned=(direction>0?MathFloor(units+1e-9):MathCeil(units-1e-9))*tick;
   return(NormalizeDouble(aligned,(int)SymbolInfoInteger(g_symbol,SYMBOL_DIGITS)));
  }
double PipSize()
  {
   int d=(int)SymbolInfoInteger(g_symbol,SYMBOL_DIGITS);
   return(PointSize()*((d==3 || d==5)?10.0:1.0));
  }

double NormalizeVolume(const double raw)
  {
   double step=SymbolInfoDouble(g_symbol,SYMBOL_VOLUME_STEP);
   double minv=SymbolInfoDouble(g_symbol,SYMBOL_VOLUME_MIN);
   double maxv=SymbolInfoDouble(g_symbol,SYMBOL_VOLUME_MAX);
   if(step<=0.0 || raw<=0.0) return(0.0);
   double v=MathFloor((MathMin(raw,maxv)+1e-10)/step)*step;
   int digits=0;
   while(digits<8 && MathAbs(NormalizeDouble(step,digits)-step)>1e-10) digits++;
   v=NormalizeDouble(v,digits);
   return(v+1e-10>=minv?v:0.0);
  }

bool SpreadOK()
  {
   MqlTick t;
   if(!SymbolInfoTick(g_symbol,t) || PointSize()<=0.0) return(false);
   return((t.ask-t.bid)/PointSize()<=InpMaxSpreadPoints);
  }

bool DailyRiskOK()
  {
   datetime serverNow=TimeTradeServer();
   if(serverNow<=0) return(false);
   MqlDateTime dt; TimeToStruct(serverNow,dt);
   int key=dt.year*1000+dt.day_of_year;
   if(key!=g_dayKey)
     {
      g_dayKey=key;
      if(GlobalVariableCheck(g_dailyPrefix+"_KEY") &&
         (int)GlobalVariableGet(g_dailyPrefix+"_KEY")==g_dayKey &&
         GlobalVariableCheck(g_dailyPrefix+"_EQUITY"))
        {
         g_dayStartEquity=GlobalVariableGet(g_dailyPrefix+"_EQUITY");
         g_dailyLock=(GlobalVariableCheck(g_dailyPrefix+"_LOCK") &&
                      GlobalVariableGet(g_dailyPrefix+"_LOCK")>0.5);
        }
      else
        {
         g_dayStartEquity=AccountInfoDouble(ACCOUNT_EQUITY);
         g_dailyLock=false;
         GlobalVariableSet(g_dailyPrefix+"_KEY",(double)g_dayKey);
         GlobalVariableSet(g_dailyPrefix+"_EQUITY",g_dayStartEquity);
         GlobalVariableSet(g_dailyPrefix+"_LOCK",0.0);
         GlobalVariablesFlush();
        }
     }
   if(g_dayStartEquity<=0.0) return(false);
   double dd=100.0*(g_dayStartEquity-AccountInfoDouble(ACCOUNT_EQUITY))/g_dayStartEquity;
   if(dd>=InpDailyLossLimitPercent) g_dailyLock=true;
   if(GlobalVariableCheck(g_dailyPrefix+"_LOCK") && GlobalVariableGet(g_dailyPrefix+"_LOCK")>0.5)
      g_dailyLock=true;
   if(g_dailyLock) GlobalVariableSet(g_dailyPrefix+"_LOCK",1.0);
   return(!g_dailyLock);
  }

bool NewBar()
  {
   datetime t=iTime(g_symbol,g_tf,0);
   if(t<=0 || t==g_lastBar) return(false);
   g_lastBar=t;
   return(true);
  }

ulong TextHash(const string value)
  {
   ulong hash=2166136261;
   for(int i=0;i<StringLen(value);i++)
     {
      hash^=(ulong)StringGetCharacter(value,i);
      hash=(hash*16777619)&0xFFFFFFFF;
     }
   return(hash);
  }

string RKey(const ulong magic)
  {
   return(StringFormat("AXDM_R_%I64u_%I64u_%I64u",
                       (ulong)AccountInfoInteger(ACCOUNT_LOGIN),
                       TextHash(AccountInfoString(ACCOUNT_SERVER)+"|"+g_symbol),
                       magic));
  }

string JournalKey(const ulong magic,const string field)
  {
   return(StringFormat("AXJ_%I64u_%I64u_%I64u_%s",
                       (ulong)AccountInfoInteger(ACCOUNT_LOGIN),
                       TextHash(AccountInfoString(ACCOUNT_SERVER)+"|"+g_symbol),
                       TextHash(LongToString((long)magic)),field));
  }

void ClearOrderJournal(const ulong magic)
  {
   string fields[]={"STATE","DIR","LOTS","STOP","BEFORELOTS","BEFORECOUNT","INITIAL"};
   for(int i=0;i<ArraySize(fields);i++)
     {
      string key=JournalKey(magic,fields[i]);
      if(GlobalVariableCheck(key)) GlobalVariableDel(key);
     }
   GlobalVariablesFlush();
  }

bool WriteOrderJournal(const ulong magic,const int direction,const double lots,
                        const double stop,const double beforeLots,const int beforeCount,
                        const bool initial)
  {
   bool ok=true;
   if(GlobalVariableSet(JournalKey(magic,"DIR"),(double)direction)==0) ok=false;
   if(GlobalVariableSet(JournalKey(magic,"LOTS"),lots)==0) ok=false;
   if(GlobalVariableSet(JournalKey(magic,"STOP"),stop)==0) ok=false;
   if(GlobalVariableSet(JournalKey(magic,"BEFORELOTS"),beforeLots)==0) ok=false;
   if(GlobalVariableSet(JournalKey(magic,"BEFORECOUNT"),(double)beforeCount)==0) ok=false;
   if(GlobalVariableSet(JournalKey(magic,"INITIAL"),(initial?1.0:0.0))==0) ok=false;
   if(ok && GlobalVariableSet(JournalKey(magic,"STATE"),1.0)==0) ok=false;
   GlobalVariablesFlush();
   return(ok);
  }

double DealCosts(const ulong identifier)
  {
   if(!InpIncludeSwapAndCommission || !HistorySelectByPosition((long)identifier)) return(0.0);
   double costs=0.0;
   for(int i=0;i<HistoryDealsTotal();i++)
     {
      ulong deal=HistoryDealGetTicket(i);
      if(deal==0) continue;
      costs+=HistoryDealGetDouble(deal,DEAL_COMMISSION)+HistoryDealGetDouble(deal,DEAL_FEE);
     }
   return(costs);
  }

void ReadBasket(const ulong magic,SModuleBasket &b)
  {
   b.count=0;b.buys=0;b.sells=0;b.lots=0.0;b.net=0.0;b.average=0.0;
   b.lastPrice=0.0;b.lastLots=0.0;b.lastTime=0;b.stop=0.0;
   ArrayResize(b.tickets,0);
   double weighted=0.0;
   datetime newest=0; ulong newestTicket=0;
   double minStop=0.0,maxStop=0.0;
   for(int i=PositionsTotal()-1;i>=0;i--)
     {
      ulong ticket=PositionGetTicket(i);
      if(ticket==0 || !PositionSelectByTicket(ticket)) continue;
      if(PositionGetString(POSITION_SYMBOL)!=g_symbol ||
         (ulong)PositionGetInteger(POSITION_MAGIC)!=magic) continue;
      ENUM_POSITION_TYPE type=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      if(type==POSITION_TYPE_BUY) b.buys++; else b.sells++;
      double vol=PositionGetDouble(POSITION_VOLUME);
      double open=PositionGetDouble(POSITION_PRICE_OPEN);
      b.lots+=vol; weighted+=vol*open;
      b.net+=PositionGetDouble(POSITION_PROFIT)+PositionGetDouble(POSITION_SWAP)+DealCosts((ulong)PositionGetInteger(POSITION_IDENTIFIER));
      double sl=PositionGetDouble(POSITION_SL);
      bool validSide=(type==POSITION_TYPE_BUY?sl>0.0 && sl<open:
                                                   sl>open);
      if(validSide)
        {
         if(minStop==0.0 || sl<minStop) minStop=sl;
         if(maxStop==0.0 || sl>maxStop) maxStop=sl;
        }
      int n=ArraySize(b.tickets);ArrayResize(b.tickets,n+1);b.tickets[n]=ticket;
      datetime ot=(datetime)PositionGetInteger(POSITION_TIME);
      if(ot>newest || (ot==newest && ticket>newestTicket))
        {newest=ot;newestTicket=ticket;b.lastPrice=open;b.lastLots=vol;b.lastTime=ot;}
      b.count++;
     }
   if(b.lots>0.0) b.average=weighted/b.lots;
   bool everyTicketHasStop=(b.count>0);
   for(int k=0;k<ArraySize(b.tickets);k++)
     {
      if(!PositionSelectByTicket(b.tickets[k]))
        {everyTicketHasStop=false;break;}
      ENUM_POSITION_TYPE ticketType=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      double ticketStop=PositionGetDouble(POSITION_SL);
      double ticketOpen=PositionGetDouble(POSITION_PRICE_OPEN);
      if(ticketType==POSITION_TYPE_BUY ? (ticketStop<=0.0 || ticketStop>=ticketOpen) :
                                         (ticketStop<=ticketOpen))
        {everyTicketHasStop=false;break;}
     }
   b.stop=(everyTicketHasStop?(b.sells>0?minStop:maxStop):0.0);
   string key=RKey(magic);
   b.initialR=(GlobalVariableCheck(key)?GlobalVariableGet(key):0.0);
   if(b.count==0 && GlobalVariableCheck(key)) GlobalVariableDel(key);
  }

bool ReadIndicator(const int handle,const int buffer,const int shift,double &value)
  {
   double a[];ArraySetAsSeries(a,true);
   if(handle==INVALID_HANDLE || CopyBuffer(handle,buffer,shift,1,a)!=1) return(false);
   value=a[0];return(MathIsValidNumber(value));
  }

bool TrendSignalA(int &direction,double &ma,double &atr)
  {
   direction=0;
   if(!ReadIndicator(g_maA,0,1,ma) || !ReadIndicator(g_atrA,0,1,atr) || atr<=0.0) return(false);
   double oldMA=0.0;
   if(!ReadIndicator(g_maA,0,1+InpMASlopeBarsA,oldMA)) return(false);
   MqlRates r[];ArraySetAsSeries(r,true);
   if(CopyRates(g_symbol,g_tf,0,3,r)!=3) return(false);
   bool up=(ma>oldMA && r[1].close>ma);
   bool down=(ma<oldMA && r[1].close<ma);
   if(InpMATrendFilter==MA_FILTER_SLOPE_SIDE_AND_HTF)
     {
      double hma=0.0;
      if(!ReadIndicator(g_htfMA,0,1,hma)) return(false);
      double hOld=0.0;
      if(!ReadIndicator(g_htfMA,0,2,hOld)) return(false);
      up=up && hma>hOld;
      down=down && hma<hOld;
     }
   if(up) direction=1; else if(down) direction=-1;
   return(direction!=0);
  }

bool RetestSignalA(const int direction,const double ma,const double atr,double &stop)
  {
   MqlRates r[];ArraySetAsSeries(r,true);
   if(CopyRates(g_symbol,g_tf,0,4,r)!=4) return(false);
      bool buy=(direction>0 && r[2].close<r[2].open && r[1].close>r[1].open &&
             r[1].low<=ma+atr*InpRetestATRDistanceA && r[1].close>ma && r[1].close>r[2].high);
   bool sell=(direction<0 && r[2].close>r[2].open && r[1].close<r[1].open &&
              r[1].high>=ma-atr*InpRetestATRDistanceA && r[1].close<ma && r[1].close<r[2].low);
   if(!buy && !sell) return(false);
   stop=(buy?MathMin(r[1].low,ma)-atr*InpStopATRMultipleA:
              MathMax(r[1].high,ma)+atr*InpStopATRMultipleA);
   return(true);
  }

bool ReversalSignalB(int &direction,double &stop,double &atr)
  {
   direction=0;double wpr=0.0,ma=0.0;
   if(!ReadIndicator(g_wprB,0,1,wpr) || !ReadIndicator(g_maB,0,1,ma) ||
      !ReadIndicator(g_atrB,0,1,atr) || atr<=0.0) return(false);
   MqlRates r[];ArraySetAsSeries(r,true);
   if(CopyRates(g_symbol,g_tf,0,4,r)!=4) return(false);
   bool higherLow=(r[1].low>r[2].low);
   bool lowerHigh=(r[1].high<r[2].high);
   bool reclaimUp=(r[2].close<ma && r[1].close>ma);
   bool reclaimDown=(r[2].close>ma && r[1].close<ma);
   bool buy=(wpr<=InpOversoldLevelB && (higherLow || reclaimUp) && r[1].close>r[1].open);
   bool sell=(wpr>=InpOverboughtLevelB && (lowerHigh || reclaimDown) && r[1].close<r[1].open);
   if(buy) direction=1; else if(sell) direction=-1;
   if(direction==0) return(false);
   stop=(direction>0?r[1].low-atr*InpStopATRMultipleB:r[1].high+atr*InpStopATRMultipleB);
   return(true);
  }

double MoneyRiskForLots(const int direction,const double lots,const double entry,const double stop)
  {
   double pnl=0.0;
   ENUM_ORDER_TYPE type=(direction>0?ORDER_TYPE_BUY:ORDER_TYPE_SELL);
   if(!OrderCalcProfit(type,g_symbol,lots,entry,stop,pnl)) return(DBL_MAX);
   return(MathMax(0.0,-pnl));
  }

double LotsFromRisk(const int direction,const double riskMoney,const double entry,const double stop)
  {
   double one=MoneyRiskForLots(direction,1.0,entry,stop);
   if(one<=0.0 || one==DBL_MAX) return(0.0);
   return(NormalizeVolume(riskMoney/one));
  }

double BasketRiskMoney(const SModuleBasket &b,const int direction)
  {
   double total=0.0;
   for(int i=0;i<ArraySize(b.tickets);i++)
     {
      if(!PositionSelectByTicket(b.tickets[i])) return(DBL_MAX);
      double vol=PositionGetDouble(POSITION_VOLUME);
      double open=PositionGetDouble(POSITION_PRICE_OPEN);
      double sl=PositionGetDouble(POSITION_SL);
      ENUM_POSITION_TYPE type=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      if((direction>0 && (type!=POSITION_TYPE_BUY || sl<=0.0 || sl>=open)) ||
         (direction<0 && (type!=POSITION_TYPE_SELL || sl<=open))) return(DBL_MAX);
      double risk=MoneyRiskForLots(direction,vol,open,sl);
      if(risk==DBL_MAX) return(DBL_MAX);
      total+=risk;
      if(InpIncludeSwapAndCommission)
        {
         double costs=PositionGetDouble(POSITION_SWAP)+DealCosts((ulong)PositionGetInteger(POSITION_IDENTIFIER));
         if(costs<0.0) total-=costs;
        }
     }
   return(total);
  }

double CombinedBreakEven(const SModuleBasket &b,const int direction)
  {
   if(b.lots<=0.0) return(0.0);
   double costs=0.0;
   for(int i=0;i<ArraySize(b.tickets);i++)
     {
      if(!PositionSelectByTicket(b.tickets[i])) continue;
      costs+=PositionGetDouble(POSITION_SWAP)+DealCosts((ulong)PositionGetInteger(POSITION_IDENTIFIER));
     }
   if(!InpIncludeSwapAndCommission) costs=0.0;
   double unit=0.0;
   double testPrice=b.average+(direction>0?1.0:-1.0);
   if(!OrderCalcProfit((direction>0?ORDER_TYPE_BUY:ORDER_TYPE_SELL),g_symbol,b.lots,b.average,testPrice,unit) || MathAbs(unit)<0.000001)
      return(b.average);
   double be=(direction>0?b.average-costs/unit:b.average+costs/unit);
   return(NormalizeDouble(be,(int)SymbolInfoInteger(g_symbol,SYMBOL_DIGITS)));
  }

bool ModifyBasketStops(const SModuleBasket &b,const int direction,double proposed)
  {
   MqlTick t;
   if(!SymbolInfoTick(g_symbol,t)) return(false);
   double point=PointSize();
   long stopLevel=(long)SymbolInfoInteger(g_symbol,SYMBOL_TRADE_STOPS_LEVEL);
   long freezeLevel=(long)SymbolInfoInteger(g_symbol,SYMBOL_TRADE_FREEZE_LEVEL);
   double minDist=MathMax(point,(double)MathMax(stopLevel,freezeLevel)*point);
   proposed=NormalizeStopPrice(proposed,direction);
   if(proposed<=0.0) return(false);
   if(direction>0 && proposed>=t.bid-minDist) return(false);
   if(direction<0 && proposed<=t.ask+minDist) return(false);
   bool all=true;
   for(int i=0;i<ArraySize(b.tickets);i++)
     {
      if(!PositionSelectByTicket(b.tickets[i])) {all=false;continue;}
      ENUM_POSITION_TYPE type=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      if((direction>0 && type!=POSITION_TYPE_BUY) ||
         (direction<0 && type!=POSITION_TYPE_SELL))
        {all=false;continue;}
      double old=PositionGetDouble(POSITION_SL);
      bool tighter=(direction>0?(old<=0.0 || proposed>old+point*0.5):
                                (old<=0.0 || proposed<old-point*0.5));
      if(tighter)
        {
         double existingTP=PositionGetDouble(POSITION_TP);
         bool sent=g_trade.PositionModify(b.tickets[i],proposed,existingTP);
         uint code=g_trade.ResultRetcode();
         if(!sent || (code!=TRADE_RETCODE_DONE && code!=TRADE_RETCODE_NO_CHANGES))
           {
            PrintFormat("STOP_MODIFY_REJECTED ticket=%I64u retcode=%u %s",b.tickets[i],code,g_trade.ResultRetcodeDescription());
            all=false;
            continue;
           }
        }
      if(!PositionSelectByTicket(b.tickets[i])) {all=false;continue;}
      double actual=PositionGetDouble(POSITION_SL);
      bool protectedStop=(direction>0?(actual>0.0 && actual+point*0.5>=proposed):
                                       (actual>0.0 && actual-point*0.5<=proposed));
      if(!protectedStop)
        {
         PrintFormat("STOP_VERIFY_FAILED ticket=%I64u requested=%.5f actual=%.5f",b.tickets[i],proposed,actual);
         all=false;
        }
     }
   return(all);
  }

void LogModuleState(const string label,const SModuleBasket &b,const ulong magic,const int direction)
  {
   if(b.count==0) return;
   double equity=AccountInfoDouble(ACCOUNT_EQUITY);
   double risk=BasketRiskMoney(b,direction);
   double riskR=(b.initialR>0.0 && risk<DBL_MAX?risk/b.initialR:0.0);
   double be=CombinedBreakEven(b,direction);
   PrintFormat("%s %s positions=%d lots=%.2f avg=%.5f BE=%.5f net=%.2f risk=%.3fR riskEquity=%.3f%%",
               label,(direction>0?"BUY":"SELL"),b.count,b.lots,b.average,be,b.net,riskR,
               (equity>0.0 && risk<DBL_MAX?100.0*risk/equity:0.0));
   ENUM_ORDER_TYPE type=(direction>0?ORDER_TYPE_BUY:ORDER_TYPE_SELL);
   for(int i=0;i<ArraySize(b.tickets);i++)
     {
      if(!PositionSelectByTicket(b.tickets[i])) continue;
      double entry=PositionGetDouble(POSITION_PRICE_OPEN);
      double projected=0.0;
      bool valid=true;
      for(int q=0;q<ArraySize(b.tickets);q++)
        {
         if(!PositionSelectByTicket(b.tickets[q])) {valid=false;break;}
         double leg=0.0;
         if(!OrderCalcProfit(type,g_symbol,PositionGetDouble(POSITION_VOLUME),
                             PositionGetDouble(POSITION_PRICE_OPEN),entry,leg)) {valid=false;break;}
         projected+=leg+PositionGetDouble(POSITION_SWAP)+
                    DealCosts((ulong)PositionGetInteger(POSITION_IDENTIFIER));
        }
      if(valid) PrintFormat("%s RETRACE_ENTRY %.5f basketNet=%.2f equityLossPct=%.3f",
                            label,entry,projected,
                            (equity>0.0 && projected<0.0?100.0*MathAbs(projected)/equity:0.0));
     }
  }

double ModuleLots(const ulong magic,const int direction,int &count)
  {
   double total=0.0;
   count=0;
   for(int i=PositionsTotal()-1;i>=0;i--)
     {
      ulong ticket=PositionGetTicket(i);
      if(ticket==0 || !PositionSelectByTicket(ticket)) continue;
      if(PositionGetString(POSITION_SYMBOL)!=g_symbol ||
         (ulong)PositionGetInteger(POSITION_MAGIC)!=magic) continue;
      ENUM_POSITION_TYPE type=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      if((direction>0 && type!=POSITION_TYPE_BUY) ||
         (direction<0 && type!=POSITION_TYPE_SELL)) continue;
      total+=PositionGetDouble(POSITION_VOLUME);
      count++;
     }
   return(total);
  }

void ReconcileStartupModule(const ulong magic,const string label)
  {
   string stateKey=JournalKey(magic,"STATE");
   bool pending=(GlobalVariableCheck(stateKey) && GlobalVariableGet(stateKey)>0.5);
   if(pending)
     {
      int dir=(int)GlobalVariableGet(JournalKey(magic,"DIR"));
      double requested=GlobalVariableGet(JournalKey(magic,"LOTS"));
      double stop=GlobalVariableGet(JournalKey(magic,"STOP"));
      double beforeLots=GlobalVariableGet(JournalKey(magic,"BEFORELOTS"));
      int beforeCount=(int)GlobalVariableGet(JournalKey(magic,"BEFORECOUNT"));
      bool initial=(GlobalVariableGet(JournalKey(magic,"INITIAL"))>0.5);
      int afterCount=0;
      double afterLots=ModuleLots(magic,dir,afterCount);
      double observed=afterLots-beforeLots;
      double step=SymbolInfoDouble(g_symbol,SYMBOL_VOLUME_STEP);
      double tolerance=MathMax(step*0.5,0.0000001);
      if(afterCount>beforeCount && observed+tolerance>=requested &&
         observed-requested<=tolerance)
        {
         if(initial)
           {
            ulong oldest=0;datetime oldestTime=0;double oldestPrice=0.0;
            for(int i=PositionsTotal()-1;i>=0;i--)
              {
               ulong ticket=PositionGetTicket(i);
               if(ticket==0 || !PositionSelectByTicket(ticket)) continue;
               if(PositionGetString(POSITION_SYMBOL)!=g_symbol ||
                  (ulong)PositionGetInteger(POSITION_MAGIC)!=magic ||
                  (int)PositionGetInteger(POSITION_TYPE)!=(dir>0?(int)POSITION_TYPE_BUY:(int)POSITION_TYPE_SELL)) continue;
               datetime opened=(datetime)PositionGetInteger(POSITION_TIME);
               if(oldest==0 || opened<oldestTime || (opened==oldestTime && ticket<oldest))
                 {oldest=ticket;oldestTime=opened;oldestPrice=PositionGetDouble(POSITION_PRICE_OPEN);}
              }
            double risk=(oldest>0?MoneyRiskForLots(dir,observed,oldestPrice,stop):DBL_MAX);
            if(risk<=0.0 || risk>=DBL_MAX)
              {
               GlobalVariableSet(g_quarantineKey,1.0);
               PrintFormat("%s STARTUP_RECONCILIATION_FAILED initial R recovery unavailable",label);
               return;
              }
            if(GlobalVariableSet(RKey(magic),risk)==0)
              {
               GlobalVariableSet(g_quarantineKey,1.0);
               GlobalVariablesFlush();
               PrintFormat("%s STARTUP_INITIAL_R_PERSIST_FAILED, quarantine retained",label);
               return;
              }
           }
         ClearOrderJournal(magic);
         PrintFormat("%s STARTUP_ORDER_RECONCILED volume=%.4f",label,observed);
        }
      else
        {
         GlobalVariableSet(g_quarantineKey,1.0);
         GlobalVariablesFlush();
         PrintFormat("%s STARTUP_ORDER_AMBIGUOUS requested=%.4f observed=%.4f, quarantine retained",
                     label,requested,observed);
         return;
        }
     }
   int count=0;
   ModuleLots(magic,1,count);
   if(count==0) ModuleLots(magic,-1,count);
   if(count>0 && !GlobalVariableCheck(RKey(magic)))
     {
      GlobalVariableSet(g_quarantineKey,1.0);
      GlobalVariablesFlush();
      PrintFormat("%s STARTUP_INITIAL_R_MISSING, execution quarantined",label);
     }
  }

bool OpenModuleOrder(const ulong magic,const int direction,const double lots,double stop,const string tag)
  {
   if(GlobalVariableCheck(g_quarantineKey) && GlobalVariableGet(g_quarantineKey)>0.5)
     {
      PrintFormat("%s BLOCKED_EXECUTION_QUARANTINE key=%s",tag,g_quarantineKey);
      return(false);
     }
   if(!SpreadOK() || !DailyRiskOK()) return(false);
   double minStop=SymbolInfoDouble(g_symbol,SYMBOL_TRADE_STOPS_LEVEL)*PointSize();
   double freezeDist=SymbolInfoDouble(g_symbol,SYMBOL_TRADE_FREEZE_LEVEL)*PointSize();
   minStop=MathMax(minStop,freezeDist);
   MqlTick validationTick;
   if(!SymbolInfoTick(g_symbol,validationTick) || stop<=0.0) return(false);
   double alignedStop=NormalizeStopPrice(stop,direction);
   if(alignedStop<=0.0 ||
      (direction>0 && (alignedStop>=validationTick.bid-minStop || alignedStop>=validationTick.ask)) ||
      (direction<0 && (alignedStop<=validationTick.ask+minStop || alignedStop<=validationTick.bid)))
     {
      PrintFormat("%s INVALID_INITIAL_OR_ADD_STOP stop=%.5f",tag,stop);
      return(false);
     }
   stop=alignedStop;
   int beforeCount=0;
   double beforeLots=ModuleLots(magic,direction,beforeCount);
   bool initialOrder=(StringFind(tag,"_INITIAL")>=0);
   if(!WriteOrderJournal(magic,direction,lots,stop,beforeLots,beforeCount,initialOrder))
     {
      GlobalVariableSet(g_quarantineKey,1.0);
      GlobalVariablesFlush();
      PrintFormat("%s EXECUTION_QUARANTINED, durable intent journal write failed",tag);
      return(false);
     }
   g_trade.SetExpertMagicNumber(magic);
   g_trade.SetDeviationInPoints(InpDeviationPoints);
   g_trade.SetTypeFillingBySymbol(g_symbol);
   bool ok=(direction>0?g_trade.Buy(lots,g_symbol,0.0,stop,0.0,tag):
                        g_trade.Sell(lots,g_symbol,0.0,stop,0.0,tag));
   uint code=g_trade.ResultRetcode();
   if(!ok || (code!=TRADE_RETCODE_DONE && code!=TRADE_RETCODE_DONE_PARTIAL))
     {
      if(code==TRADE_RETCODE_PLACED || code==TRADE_RETCODE_TIMEOUT ||
         code==TRADE_RETCODE_CONNECTION)
        {
         GlobalVariableSet(g_quarantineKey,1.0);
         PrintFormat("%s EXECUTION_QUARANTINED ambiguous retcode=%u",tag,code);
        }
      if(code!=TRADE_RETCODE_PLACED && code!=TRADE_RETCODE_TIMEOUT &&
         code!=TRADE_RETCODE_CONNECTION)
         ClearOrderJournal(magic);
      PrintFormat("%s ORDER_NOT_CONFIRMED retcode=%u %s",tag,code,g_trade.ResultRetcodeDescription());
      return(false);
     }
   int afterCount=0;
   double afterLots=ModuleLots(magic,direction,afterCount);
   double filled=g_trade.ResultVolume();
   double step=SymbolInfoDouble(g_symbol,SYMBOL_VOLUME_STEP);
   double observed=afterLots-beforeLots;
   if(filled<=0.0 || g_trade.ResultPrice()<=0.0 ||
      afterCount<=beforeCount || observed+MathMax(step*0.5,0.0000001)<filled ||
      observed-filled>MathMax(step*0.5,0.0000001))
     {
      GlobalVariableSet(g_quarantineKey,1.0);
      PrintFormat("%s EXECUTION_QUARANTINED fill reconciliation failed result=%.4f observed=%.4f before=%d after=%d",
                  tag,filled,observed,beforeCount,afterCount);
      return(false);
     }
   if(initialOrder)
     {
      double initialRisk=MoneyRiskForLots(direction,filled,g_trade.ResultPrice(),stop);
      if(initialRisk<=0.0 || initialRisk>=DBL_MAX)
        {
         GlobalVariableSet(g_quarantineKey,1.0);
         PrintFormat("%s EXECUTION_QUARANTINED initial R could not be persisted",tag);
         return(false);
        }
      if(GlobalVariableSet(RKey(magic),initialRisk)==0)
        {
         GlobalVariableSet(g_quarantineKey,1.0);
         GlobalVariablesFlush();
         PrintFormat("%s EXECUTION_QUARANTINED, initial R persistence failed",tag);
         return(false);
        }
     }
   if(GlobalVariableSet(JournalKey(magic,"STATE"),0.0)==0)
     {
      GlobalVariableSet(g_quarantineKey,1.0);
      GlobalVariablesFlush();
      PrintFormat("%s EXECUTION_QUARANTINED, journal completion could not be persisted",tag);
      return(false);
     }
   GlobalVariablesFlush();
   PrintFormat("%s ORDER_FILLED requested=%.2f filled=%.2f observed=%.2f price=%.5f stop=%.5f deal=%I64u",
               tag,lots,filled,observed,g_trade.ResultPrice(),stop,g_trade.ResultDeal());
   return(true);
  }

void ManageAddsAndProtection(const ulong magic,const string label,const bool moduleA,
                             const int maxAdds,const double maxLots,const double riskBudgetPercent,
                             const double multiplier,const double multiplierCap,const double atrStep,
                             const double widen,const double atr,const double ma,const bool allowAdds)
  {
   SModuleBasket b;ReadBasket(magic,b);
   if(b.count==0) return;
   if(b.buys>0 && b.sells>0) return;
   int dir=(b.buys>0?1:-1);
   if(allowAdds) LogModuleState(label,b,magic,dir);
   if(b.stop<=0.0) {Print(label," safety: missing stop, additions blocked.");return;}
   double proposedStop=b.stop;
   if(moduleA && InpEnableMAStopTrail && ma>0.0)
     {
      double trail=(dir>0?ma-atr*InpStopATRMultipleA:ma+atr*InpStopATRMultipleA);
      if(dir>0) proposedStop=MathMax(proposedStop,trail);
      else proposedStop=MathMin(proposedStop,trail);
      if(!ModifyBasketStops(b,dir,proposedStop))
        {
         PrintFormat("%s TRAIL_PROTECTION_UNCONFIRMED, additions blocked",label);
         return;
        }
      ReadBasket(magic,b);
     }
   if(!allowAdds || (moduleA && !InpEnableModuleA) || (!moduleA && !InpEnableModuleB)) return;
   int adds=b.count-1;
   if(adds>=maxAdds || b.net<=0.0 || atr<=0.0 || !DailyRiskOK() || !SpreadOK()) return;
   MqlTick t;if(!SymbolInfoTick(g_symbol,t)) return;
   double favorable=(dir>0?t.bid-b.lastPrice:b.lastPrice-t.ask);
   double required=atrStep*atr*(1.0+widen*adds);
   if(favorable<required) return;
   double nextStop=b.stop;
   double equity=AccountInfoDouble(ACCOUNT_EQUITY);
   double riskCap=equity*MathMin(riskBudgetPercent,InpMaxRiskPercentPerBasket)/100.0;
   double basketRisk=BasketRiskMoney(b,dir);
   if(basketRisk==DBL_MAX) {Print(label," invalid basket risk, additions blocked.");return;}
   if(basketRisk>=riskCap || basketRisk>=DBL_MAX) return;
   double remaining=riskCap-basketRisk;
   double proposedLots=MathMin(b.lastLots*MathMin(multiplier,multiplierCap),maxLots-b.lots);
   double riskLots=LotsFromRisk(dir,remaining, (dir>0?t.ask:t.bid),nextStop);
   double lots=NormalizeVolume(MathMin(proposedLots,riskLots));
   if(lots<=0.0) return;
   double addRisk=MoneyRiskForLots(dir,lots,(dir>0?t.ask:t.bid),nextStop);
   if(addRisk<=0.0 || addRisk>remaining) return;
   if(!OpenModuleOrder(magic,dir,lots,nextStop,label+"_ADD_"+IntegerToString(adds+1))) return;
   double filledAddRisk=MoneyRiskForLots(dir,g_trade.ResultVolume(),g_trade.ResultPrice(),nextStop);
   PrintFormat("%s ADD_RISK %.3fR budgetRemaining=%.2f filledLots=%.2f",label,
               (b.initialR>0.0 && filledAddRisk<DBL_MAX?filledAddRisk/b.initialR:0.0),
               remaining,g_trade.ResultVolume());
   {
      SModuleBasket after;ReadBasket(magic,after);
      if(after.count>0)
        {
         double be=CombinedBreakEven(after,dir);
         bool protectedStops=ModifyBasketStops(after,dir,be);
         SModuleBasket verified;
         ReadBasket(magic,verified);
         bool allAtOrBeyondBE=true;
         for(int k=0;k<ArraySize(verified.tickets);k++)
           {
            if(!PositionSelectByTicket(verified.tickets[k]))
              {allAtOrBeyondBE=false;break;}
            double actualSL=PositionGetDouble(POSITION_SL);
            if(dir>0 ? actualSL+PointSize()*0.5<be :
                       actualSL-PointSize()*0.5>be)
              {allAtOrBeyondBE=false;break;}
           }
         if(!protectedStops || !allAtOrBeyondBE)
           {
            GlobalVariableSet(g_quarantineKey,1.0);
            GlobalVariablesFlush();
            PrintFormat("%s CRITICAL_BASKET_BE_UNCONFIRMED target=%.5f, execution quarantined",label,be);
            return;
           }
         double postFillRisk=BasketRiskMoney(verified,dir);
         double postFillCap=AccountInfoDouble(ACCOUNT_EQUITY)*
                            MathMin(riskBudgetPercent,InpMaxRiskPercentPerBasket)/100.0;
         if(postFillRisk==DBL_MAX || postFillRisk>postFillCap+0.01)
           {
            GlobalVariableSet(g_quarantineKey,1.0);
            GlobalVariablesFlush();
            PrintFormat("%s POST_FILL_RISK_CAP_BREACH risk=%.2f cap=%.2f, execution quarantined",
                        label,postFillRisk,postFillCap);
            return;
           }
         PrintFormat("%s BASKET_BE_CONFIRMED %.5f POST_FILL_RISK=%.2f",label,be,postFillRisk);
        }
     }
  }

void TryEntryA()
  {
   if(!InpEnableModuleA || !DailyRiskOK() || !SpreadOK()) return;
   SModuleBasket b;ReadBasket(InpMagicA,b);
   if(b.count>0 || CountModuleBaskets()>=InpMaxOpenBasketsPerSymbol) return;
   int dir=0;double ma=0.0,atr=0.0,stop=0.0;
   if(!TrendSignalA(dir,ma,atr) || !RetestSignalA(dir,ma,atr,stop)) return;
   MqlTick t;if(!SymbolInfoTick(g_symbol,t)) return;
   double entry=(dir>0?t.ask:t.bid);
   double riskMoney=AccountInfoDouble(ACCOUNT_EQUITY)*MathMin(InpInitialRiskPercentA,InpMaxRiskPercentPerBasket)/100.0;
   double lots=LotsFromRisk(dir,riskMoney,entry,stop);
   double maxAllowed=InpMaxTotalLotsA;
   int existingCount=0;
   double existingLots=ModuleLots(InpMagicA,dir,existingCount);
   lots=NormalizeVolume(MathMin(lots,MathMax(0.0,maxAllowed-existingLots)));
   if(lots<=0.0) return;
   double actualRisk=MoneyRiskForLots(dir,lots,entry,stop);
   if(actualRisk>riskMoney+0.01) return;
   if(OpenModuleOrder(InpMagicA,dir,lots,stop,"MODULE_A_INITIAL"))
     {
      double filledRisk=MoneyRiskForLots(dir,g_trade.ResultVolume(),g_trade.ResultPrice(),stop);
      if(filledRisk>0.0 && filledRisk<DBL_MAX) GlobalVariableSet(RKey(InpMagicA),filledRisk);
     }
  }

void TryEntryB()
  {
   if(!InpEnableModuleB || !DailyRiskOK() || !SpreadOK()) return;
   SModuleBasket b;ReadBasket(InpMagicB,b);
   if(b.count>0 || CountModuleBaskets()>=InpMaxOpenBasketsPerSymbol) return;
   int dir=0;double stop=0.0,atr=0.0;
   if(!ReversalSignalB(dir,stop,atr)) return;
   MqlTick t;if(!SymbolInfoTick(g_symbol,t)) return;
   double entry=(dir>0?t.ask:t.bid);
   double riskMoney=AccountInfoDouble(ACCOUNT_EQUITY)*MathMin(InpInitialRiskPercentB,InpMaxRiskPercentPerBasket)/100.0;
   double lots=LotsFromRisk(dir,riskMoney,entry,stop);
   int existingCount=0;
   double existingLots=ModuleLots(InpMagicB,dir,existingCount);
   lots=NormalizeVolume(MathMin(lots,MathMax(0.0,InpMaxTotalLotsB-existingLots)));
   if(lots<=0.0) return;
   double actualRisk=MoneyRiskForLots(dir,lots,entry,stop);
   if(actualRisk>riskMoney+0.01) return;
   if(OpenModuleOrder(InpMagicB,dir,lots,stop,"MODULE_B_INITIAL"))
     {
      double filledRisk=MoneyRiskForLots(dir,g_trade.ResultVolume(),g_trade.ResultPrice(),stop);
      if(filledRisk>0.0 && filledRisk<DBL_MAX) GlobalVariableSet(RKey(InpMagicB),filledRisk);
     }
  }

int CountModuleBaskets()
  {
   bool hasA=false,hasB=false;
   for(int i=PositionsTotal()-1;i>=0;i--)
     {
      ulong ticket=PositionGetTicket(i);
      if(ticket==0 || !PositionSelectByTicket(ticket)) continue;
      if(PositionGetString(POSITION_SYMBOL)!=g_symbol) continue;
      ulong magic=(ulong)PositionGetInteger(POSITION_MAGIC);
      if(magic==InpMagicA) hasA=true;
      if(magic==InpMagicB) hasB=true;
     }
   return((hasA?1:0)+(hasB?1:0));
  }

int OnInit()
  {
   g_symbol=_Symbol;
   g_dailyPrefix=StringFormat("AXDM_D_%I64u_%I64u",(ulong)AccountInfoInteger(ACCOUNT_LOGIN),TextHash(AccountInfoString(ACCOUNT_SERVER)));
   g_quarantineKey=StringFormat("AXDM_Q_%I64u_%I64u_%I64u",(ulong)AccountInfoInteger(ACCOUNT_LOGIN),TextHash(AccountInfoString(ACCOUNT_SERVER)+"|"+g_symbol),TextHash(g_symbol));
   g_tf=(InpSignalTF==PERIOD_CURRENT?(ENUM_TIMEFRAMES)_Period:InpSignalTF);
   if(!SymbolSelect(g_symbol,true)) return(INIT_FAILED);
   if(!InpEnableModuleA && !InpEnableModuleB) return(INIT_PARAMETERS_INCORRECT);
   if(InpMaxSpreadPoints<=0 || InpDailyLossLimitPercent<=0.0 ||
      InpMaxRiskPercentPerBasket<=0.0 ||
      InpAddLotMultiplierA<=1.0 || InpAddLotMultiplierA>InpAddLotMultiplierCapA ||
      InpAddLotMultiplierCapA>1.5 || InpAddLotMultiplierB<=1.0 ||
      InpAddLotMultiplierB>InpAddLotMultiplierCapB || InpAddLotMultiplierCapB>1.5 ||
      InpMaxAddsA<0 || InpMaxAddsB<0 || InpMaxTotalLotsA<=0.0 || InpMaxTotalLotsB<=0.0 ||
      InpInitialRiskPercentA<=0.0 || InpInitialRiskPercentB<=0.0 ||
      InpAddRiskBudgetPercentA<=0.0 || InpAddRiskBudgetPercentB<=0.0 ||
      InpMaxOpenBasketsPerSymbol<1 || InpMaxOpenBasketsPerSymbol>2 || InpMagicA==InpMagicB ||
      InpOversoldLevelB>=InpOverboughtLevelB || InpOversoldLevelB<-100.0 || InpOverboughtLevelB>0.0)
      return(INIT_PARAMETERS_INCORRECT);
   if((ENUM_ACCOUNT_MARGIN_MODE)AccountInfoInteger(ACCOUNT_MARGIN_MODE)!=ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
     {
      Print("Adaptive DualModule requires hedging mode to keep module positions and magic numbers isolated.");
      return(INIT_FAILED);
     }
   g_maA=iMA(g_symbol,g_tf,InpMAPeriodA,0,MODE_EMA,PRICE_CLOSE);
   g_atrA=iATR(g_symbol,g_tf,InpATRPeriodA);
   g_maB=iMA(g_symbol,g_tf,InpMAPeriodB,0,MODE_EMA,PRICE_CLOSE);
   g_atrB=iATR(g_symbol,g_tf,InpATRPeriodB);
   g_wprB=iWPR(g_symbol,g_tf,InpWPRPeriodB);
   g_htfMA=iMA(g_symbol,InpHigherTF,InpHigherMAPeriod,0,MODE_EMA,PRICE_CLOSE);
   if(g_maA==INVALID_HANDLE || g_atrA==INVALID_HANDLE || g_maB==INVALID_HANDLE ||
      g_atrB==INVALID_HANDLE || g_wprB==INVALID_HANDLE || g_htfMA==INVALID_HANDLE)
     {
      if(g_maA!=INVALID_HANDLE) IndicatorRelease(g_maA);
      if(g_atrA!=INVALID_HANDLE) IndicatorRelease(g_atrA);
      if(g_maB!=INVALID_HANDLE) IndicatorRelease(g_maB);
      if(g_atrB!=INVALID_HANDLE) IndicatorRelease(g_atrB);
      if(g_wprB!=INVALID_HANDLE) IndicatorRelease(g_wprB);
      if(g_htfMA!=INVALID_HANDLE) IndicatorRelease(g_htfMA);
      g_maA=INVALID_HANDLE;g_atrA=INVALID_HANDLE;g_maB=INVALID_HANDLE;
      g_atrB=INVALID_HANDLE;g_wprB=INVALID_HANDLE;g_htfMA=INVALID_HANDLE;
      return(INIT_FAILED);
     }
   MqlDateTime dt;TimeToStruct(TimeTradeServer(),dt);
   g_dayKey=dt.year*1000+dt.day_of_year;
   if(GlobalVariableCheck(g_dailyPrefix+"_KEY") &&
      (int)GlobalVariableGet(g_dailyPrefix+"_KEY")==g_dayKey &&
      GlobalVariableCheck(g_dailyPrefix+"_EQUITY"))
     {
      g_dayStartEquity=GlobalVariableGet(g_dailyPrefix+"_EQUITY");
      g_dailyLock=(GlobalVariableCheck(g_dailyPrefix+"_LOCK") && GlobalVariableGet(g_dailyPrefix+"_LOCK")>0.5);
     }
   else
     {
      g_dayStartEquity=AccountInfoDouble(ACCOUNT_EQUITY);
      g_dailyLock=false;
      GlobalVariableSet(g_dailyPrefix+"_KEY",(double)g_dayKey);
      GlobalVariableSet(g_dailyPrefix+"_EQUITY",g_dayStartEquity);
      GlobalVariableSet(g_dailyPrefix+"_LOCK",0.0);
     }
   ReconcileStartupModule(InpMagicA,"MODULE_A");
   ReconcileStartupModule(InpMagicB,"MODULE_B");
   g_lastBar=iTime(g_symbol,g_tf,0);
   PrintFormat("Adaptive DualModule initialized symbol=%s timeframe=%s A=%s B=%s",
               g_symbol,EnumToString(g_tf),string(InpEnableModuleA),string(InpEnableModuleB));
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   if(g_maA!=INVALID_HANDLE) IndicatorRelease(g_maA);
   if(g_atrA!=INVALID_HANDLE) IndicatorRelease(g_atrA);
   if(g_maB!=INVALID_HANDLE) IndicatorRelease(g_maB);
   if(g_atrB!=INVALID_HANDLE) IndicatorRelease(g_atrB);
   if(g_wprB!=INVALID_HANDLE) IndicatorRelease(g_wprB);
   if(g_htfMA!=INVALID_HANDLE) IndicatorRelease(g_htfMA);
   Comment("");
  }

void OnTick()
  {
   bool newBar=NewBar();
   double maA=0.0,atrA=0.0,maB=0.0,atrB=0.0;
   ReadIndicator(g_maA,0,1,maA);
   ReadIndicator(g_atrA,0,1,atrA);
   ReadIndicator(g_maB,0,1,maB);
   ReadIndicator(g_atrB,0,1,atrB);
   // Existing positions remain protected even when a module is switched off.
   ManageAddsAndProtection(InpMagicA,"MODULE_A",true,InpMaxAddsA,InpMaxTotalLotsA,
                           InpAddRiskBudgetPercentA,InpAddLotMultiplierA,InpAddLotMultiplierCapA,
                           InpAddATRStepA,InpAddStepWidenA,atrA,maA,newBar);
   ManageAddsAndProtection(InpMagicB,"MODULE_B",false,InpMaxAddsB,InpMaxTotalLotsB,
                           InpAddRiskBudgetPercentB,InpAddLotMultiplierB,InpAddLotMultiplierCapB,
                           InpAddATRStepB,InpAddStepWidenB,atrB,maB,newBar);
   if(newBar && InpEnableModuleA) TryEntryA();
   if(newBar && InpEnableModuleB) TryEntryB();
  }
//+------------------------------------------------------------------+
