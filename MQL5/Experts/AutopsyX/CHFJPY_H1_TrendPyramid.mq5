//+------------------------------------------------------------------+
//| CHFJPY_H1_TrendPyramid.mq5                                       |
//| Pullback sells in established downtrends, profit-only pyramiding |
//| Hedging-account test EA. ANALYSIS/TEST on demo before live use.   |
//+------------------------------------------------------------------+
#property strict
#property version   "1.00"
#property description "CHFJPY H1 pullback trend continuation with risk-in-R pyramiding"

#include <Trade/Trade.mqh>

enum ENUM_TP_TREND_MODE
  {
   TP_TREND_STRUCTURE=0,
   TP_TREND_MA_SLOPE=1,
   TP_TREND_STRUCTURE_AND_MA=2
  };

input group "Instrument and execution"
input string InpTradeSymbol="CHFJPY";                  // Blank = chart symbol
input ENUM_TIMEFRAMES InpSignalTF=PERIOD_H1;
input ulong InpMagic=26121301;
input int InpMaxSpreadPoints=35;                        // Reject wider spreads
input int InpDeviationPoints=20;                        // Maximum requested deviation
input bool InpRequireHedgingAccount=true;               // Per-leg R accounting requires hedging

input group "Trend and pullback"
input ENUM_TP_TREND_MODE InpTrendMode=TP_TREND_STRUCTURE_AND_MA;
input int InpStructureLookback=120;
input int InpPivotLeftBars=2;
input int InpPivotRightBars=2;
input int InpMAPeriod=50;
input int InpMASlopeBars=5;
input double InpMinMASlopePips=1.0;
input int InpATRPeriod=14;
input double InpPullbackNearMAPips=12.0;
input double InpPullbackNearSwingPips=15.0;
input double InpInitialStopATRBuffer=0.25;
input double InpStructureStopATRBuffer=0.25;

input group "Pyramiding progression"
input int InpMaxAdds=4;                                 // Four adds = five total entries
input double InpInitialRiskPercent=0.50;                // Initial position risk as % equity
input double InpFirstAddMultiplier=2.00;                // First add target = previous lot x factor
input double InpMultiplierTaper=0.23;                   // Factor reduction per filled add
input double InpMinimumAddMultiplier=1.20;
input double InpBaseAddDistancePips=20.0;
input double InpAdd2DistancePips=31.0;                  // Gap from add 1 to add 2
input double InpAdd3DistancePips=45.0;                  // Gap from add 2 to add 3
input double InpAdd4DistancePips=46.0;                  // Gap from add 3 to add 4
input double InpAddBeyondFourthIncrementPips=8.0;       // Further widening if max adds is raised
input double InpMaxSingleAddLots=10.0;
input double InpMaxBasketLots=30.0;

input group "R-based portfolio protection"
input double InpMaxBasketRiskR=3.00;                    // Sum of open loss at basket stop / initial 1R
input double InpMaxSingleAddRiskR=0.75;
input double InpDailyLossLimitPercent=3.0;
input int InpBreakEvenAfterAddNumber=2;                  // Move basket stop to net BE after add #2
input bool InpIncludeSwapAndCommission=true;

input group "Diagnostics"
input bool InpPrintLegRisk=true;
input bool InpShowBasketDashboard=true;

CTrade trade;
int g_maHandle=INVALID_HANDLE;
int g_atrHandle=INVALID_HANDLE;
datetime g_lastBar=0;
double g_initialRiskMoney=0.0;
string g_initialRiskKey="";
double g_dayStartEquity=0.0;
int g_dayOfYear=-1;
bool g_dailyLocked=false;
string g_symbol="";

struct STPPosition
  {
   ulong ticket;
   ulong identifier;
   double volume;
   double openPrice;
   double swap;
   double commission;
   double currentProfit;
   double stopLoss;
   datetime openTime;
  };

double PipSize()
  {
   int digits=(int)SymbolInfoInteger(g_symbol,SYMBOL_DIGITS);
   double point=SymbolInfoDouble(g_symbol,SYMBOL_POINT);
   if(digits==3 || digits==5) return(point*10.0);
   return(point);
  }

double NormalizeLotsDown(const double requested)
  {
   double step=SymbolInfoDouble(g_symbol,SYMBOL_VOLUME_STEP);
   double minLot=SymbolInfoDouble(g_symbol,SYMBOL_VOLUME_MIN);
   double maxLot=SymbolInfoDouble(g_symbol,SYMBOL_VOLUME_MAX);
   if(step<=0.0 || requested<=0.0) return(0.0);
   double lots=MathFloor((MathMin(requested,maxLot)+1e-10)/step)*step;
   int precision=2;
   if(step<0.01) precision=3;
   if(step<0.001) precision=4;
   lots=NormalizeDouble(lots,precision);
   if(lots+1e-10<minLot) return(0.0);
   return(lots);
  }

bool SpreadAllowed()
  {
   MqlTick tick;
   if(!SymbolInfoTick(g_symbol,tick)) return(false);
   double point=SymbolInfoDouble(g_symbol,SYMBOL_POINT);
   if(point<=0.0) return(false);
   double spread=(tick.ask-tick.bid)/point;
   return(spread<=InpMaxSpreadPoints);
  }

bool IsNewBar()
  {
   datetime t=iTime(g_symbol,InpSignalTF,0);
   if(t<=0 || t==g_lastBar) return(false);
   g_lastBar=t;
   return(true);
  }

bool GetRates(MqlRates &rates[],const int count)
  {
   ArraySetAsSeries(rates,true);
   return(CopyRates(g_symbol,InpSignalTF,0,count,rates)==count);
  }

bool IsPivotHigh(const MqlRates &r[],const int index)
  {
   if(index-InpPivotRightBars<1 || index+InpPivotLeftBars>=ArraySize(r)) return(false);
   for(int k=1;k<=InpPivotLeftBars;k++)
      if(r[index].high<=r[index+k].high) return(false);
   for(int k=1;k<=InpPivotRightBars;k++)
      if(r[index].high<=r[index-k].high) return(false);
   return(true);
  }

bool IsPivotLow(const MqlRates &r[],const int index)
  {
   if(index-InpPivotRightBars<1 || index+InpPivotLeftBars>=ArraySize(r)) return(false);
   for(int k=1;k<=InpPivotLeftBars;k++)
      if(r[index].low>=r[index+k].low) return(false);
   for(int k=1;k<=InpPivotRightBars;k++)
      if(r[index].low>=r[index-k].low) return(false);
   return(true);
  }

bool LastTwoPivots(const bool highs,double &latest,double &previous)
  {
   MqlRates r[];
   int need=MathMax(InpStructureLookback,InpPivotLeftBars+InpPivotRightBars+10);
   if(!GetRates(r,need)) return(false);
   int found=0;
   for(int i=InpPivotRightBars+1;i<need-InpPivotLeftBars;i++)
     {
      bool pivot=(highs?IsPivotHigh(r,i):IsPivotLow(r,i));
      if(!pivot) continue;
      if(found==0) { latest=(highs?r[i].high:r[i].low); found++; }
      else { previous=(highs?r[i].high:r[i].low); return(true); }
     }
   return(false);
  }

bool StructureDown(double &lastSwingHigh)
  {
   double h1=0.0,h2=0.0,l1=0.0,l2=0.0;
   if(!LastTwoPivots(true,h1,h2) || !LastTwoPivots(false,l1,l2)) return(false);
   lastSwingHigh=h1;
   return(h1<h2 && l1<l2);
  }

bool MASlopeDown()
  {
   double ma[];
   ArraySetAsSeries(ma,true);
   if(CopyBuffer(g_maHandle,0,1,InpMASlopeBars+1,ma)!=InpMASlopeBars+1) return(false);
   double pip=PipSize();
   if(pip<=0.0) return(false);
   double slopePips=(ma[InpMASlopeBars]-ma[0])/pip;
   MqlRates r[];
   if(!GetRates(r,3)) return(false);
   return(slopePips>=InpMinMASlopePips && r[1].close<ma[0]);
  }

bool TrendDown(double &swingHigh)
  {
   bool structure=StructureDown(swingHigh);
   bool ma=MASlopeDown();
   if(InpTrendMode==TP_TREND_STRUCTURE) return(structure);
   if(InpTrendMode==TP_TREND_MA_SLOPE) return(ma);
   return(structure && ma);
  }

double CurrentATR()
  {
   double b[];
   ArraySetAsSeries(b,true);
   if(CopyBuffer(g_atrHandle,0,1,1,b)!=1) return(0.0);
   return(b[0]);
  }

bool PullbackSellSignal(double &stopPrice)
  {
   double swingHigh=0.0;
   if(!TrendDown(swingHigh)) return(false);
   MqlRates r[];
   if(!GetRates(r,4)) return(false);
   // A bullish completed candle followed by a bearish rejection candle.
   if(r[2].close<=r[2].open || r[1].close>=r[1].open) return(false);
   if(r[1].close>=r[2].low) return(false);
   double ma[];
   ArraySetAsSeries(ma,true);
   if(CopyBuffer(g_maHandle,0,1,1,ma)!=1) return(false);
   double pip=PipSize();
   if(pip<=0.0) return(false);
   double nearMA=MathAbs(r[1].high-ma[0])/pip;
   double nearSwing=MathAbs(r[1].high-swingHigh)/pip;
   if(nearMA>InpPullbackNearMAPips && nearSwing>InpPullbackNearSwingPips) return(false);
   double atr=CurrentATR();
   if(atr<=0.0) return(false);
   stopPrice=MathMax(r[1].high,swingHigh)+atr*InpInitialStopATRBuffer;
   MqlTick tick;
   if(!SymbolInfoTick(g_symbol,tick) || stopPrice<=tick.bid) return(false);
   return(true);
  }

double CommissionForPosition(const ulong identifier)
  {
   if(!InpIncludeSwapAndCommission) return(0.0);
   if(!HistorySelectByPosition((long)identifier)) return(0.0);
   double total=0.0;
   int n=HistoryDealsTotal();
   for(int i=0;i<n;i++)
     {
      ulong deal=HistoryDealGetTicket(i);
      if(deal==0) continue;
      total+=HistoryDealGetDouble(deal,DEAL_COMMISSION);
      total+=HistoryDealGetDouble(deal,DEAL_FEE);
     }
   return(total);
  }

int CollectPositions(STPPosition &positions[])
  {
   ArrayResize(positions,0);
   for(int i=PositionsTotal()-1;i>=0;i--)
     {
      ulong ticket=PositionGetTicket(i);
      if(ticket==0 || !PositionSelectByTicket(ticket)) continue;
      if(PositionGetString(POSITION_SYMBOL)!=g_symbol ||
         (ulong)PositionGetInteger(POSITION_MAGIC)!=InpMagic ||
         PositionGetInteger(POSITION_TYPE)!=POSITION_TYPE_SELL) continue;
      int n=ArraySize(positions);
      ArrayResize(positions,n+1);
      positions[n].ticket=ticket;
      positions[n].identifier=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
      positions[n].volume=PositionGetDouble(POSITION_VOLUME);
      positions[n].openPrice=PositionGetDouble(POSITION_PRICE_OPEN);
      positions[n].swap=PositionGetDouble(POSITION_SWAP);
      positions[n].commission=CommissionForPosition(positions[n].identifier);
      positions[n].currentProfit=PositionGetDouble(POSITION_PROFIT);
      positions[n].stopLoss=PositionGetDouble(POSITION_SL);
      positions[n].openTime=(datetime)PositionGetInteger(POSITION_TIME);
     }
   return(ArraySize(positions));
  }

double TotalLots(const STPPosition &p[])
  {
   double total=0.0;
   for(int i=0;i<ArraySize(p);i++) total+=p[i].volume;
   return(total);
  }

double BasketFloatingNet(const STPPosition &p[])
  {
   double total=0.0;
   for(int i=0;i<ArraySize(p);i++)
      total+=p[i].currentProfit+p[i].swap+p[i].commission;
   return(total);
  }

double BasketBreakEven(const STPPosition &p[])
  {
   double lots=0.0,weighted=0.0,costs=0.0;
   for(int i=0;i<ArraySize(p);i++)
     {
      lots+=p[i].volume;
      weighted+=p[i].volume*p[i].openPrice;
      if(InpIncludeSwapAndCommission) costs+=p[i].swap+p[i].commission;
     }
   if(lots<=0.0) return(0.0);
   double avg=weighted/lots;
   if(!InpIncludeSwapAndCommission || MathAbs(costs)<0.000001) return(avg);
   double pnl=0.0;
   if(!OrderCalcProfit(ORDER_TYPE_SELL,g_symbol,lots,avg,avg+1.0,pnl) ||
      !MathIsValidNumber(pnl) || MathAbs(pnl)<0.000001) return(avg);
   return(avg-costs/(pnl));
  }

double ProfitAtPrice(const STPPosition &p[],const double price)
  {
   double total=0.0;
   for(int i=0;i<ArraySize(p);i++)
     {
      double profit=0.0;
      if(!OrderCalcProfit(ORDER_TYPE_SELL,g_symbol,p[i].volume,p[i].openPrice,price,profit))
         return(DBL_MAX);
      total+=profit;
      if(InpIncludeSwapAndCommission) total+=p[i].swap+p[i].commission;
     }
   return(total);
  }

double RiskAtStopMoney(const STPPosition &p[],const double stopPrice)
  {
   if(stopPrice<=0.0) return(DBL_MAX);
   double loss=0.0;
   for(int i=0;i<ArraySize(p);i++)
     {
      if(p[i].stopLoss<=0.0) return(DBL_MAX);
      double effectiveStop=MathMax(stopPrice,p[i].stopLoss); // Higher sell stop is the worse loss.
      double profit=0.0;
      if(!OrderCalcProfit(ORDER_TYPE_SELL,g_symbol,p[i].volume,p[i].openPrice,effectiveStop,profit))
         return(DBL_MAX);
      if(profit<0.0) loss-=profit;
      if(InpIncludeSwapAndCommission && p[i].swap+p[i].commission<0.0)
         loss-=p[i].swap+p[i].commission;
     }
   return(loss);
  }

double InitialRiskR(const STPPosition &p[],const double stopPrice)
  {
   if(g_initialRiskMoney<=0.0) return(0.0);
   return(RiskAtStopMoney(p,stopPrice)/g_initialRiskMoney);
  }

double LastEntryPrice(const STPPosition &p[])
  {
   datetime newest=0;
   ulong newestTicket=0;
   double price=0.0;
   for(int i=0;i<ArraySize(p);i++)
      if(p[i].openTime>newest || (p[i].openTime==newest && p[i].ticket>newestTicket))
        { newest=p[i].openTime; newestTicket=p[i].ticket; price=p[i].openPrice; }
   return(price);
  }

double LastEntryLots(const STPPosition &p[])
  {
   datetime newest=0;
   ulong newestTicket=0;
   double lots=0.0;
   for(int i=0;i<ArraySize(p);i++)
      if(p[i].openTime>newest || (p[i].openTime==newest && p[i].ticket>newestTicket))
        { newest=p[i].openTime; newestTicket=p[i].ticket; lots=p[i].volume; }
   return(lots);
  }

double BasketStop(const STPPosition &p[])
  {
   double tightest=DBL_MAX;
   for(int i=0;i<ArraySize(p);i++)
     {
      if(p[i].stopLoss<=0.0) return(0.0); // Every leg must have a broker-side protective stop.
      if(p[i].stopLoss<tightest) tightest=p[i].stopLoss;
     }
   if(tightest==DBL_MAX) return(0.0);
   return(tightest);
  }

bool ApplyBasketStop(const STPPosition &p[],const double proposedStop)
  {
   MqlTick tick;
   if(!SymbolInfoTick(g_symbol,tick)) return(false);
   double point=SymbolInfoDouble(g_symbol,SYMBOL_POINT);
   long stops=(long)SymbolInfoInteger(g_symbol,SYMBOL_TRADE_STOPS_LEVEL);
   double minDistance=MathMax((double)stops*point,point);
   double stop=NormalizeDouble(proposedStop,(int)SymbolInfoInteger(g_symbol,SYMBOL_DIGITS));
   if(stop<=tick.ask+minDistance) return(false);
   bool all=true;
   for(int i=0;i<ArraySize(p);i++)
     {
      double old=p[i].stopLoss;
      if(old>0.0 && stop>=old-point*0.5) continue; // sell stop only tightens downward
      if(!trade.PositionModify(p[i].ticket,stop,0.0)) all=false;
     }
   return(all);
  }

bool DailyLossAllowed()
  {
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(),dt);
   if(dt.day_of_year!=g_dayOfYear)
     {
      g_dayOfYear=dt.day_of_year;
      g_dayStartEquity=AccountInfoDouble(ACCOUNT_EQUITY);
      g_dailyLocked=false;
     }
   if(g_dayStartEquity<=0.0) return(false);
   double loss=(g_dayStartEquity-AccountInfoDouble(ACCOUNT_EQUITY))/g_dayStartEquity*100.0;
   if(loss>=InpDailyLossLimitPercent) g_dailyLocked=true;
   return(!g_dailyLocked);
  }

bool GetAddRiskCapacity(const STPPosition &p[],const double stopPrice,
                        double &remainingMoney)
  {
   remainingMoney=0.0;
   if(g_initialRiskMoney<=0.0) return(false);
   double currentRisk=RiskAtStopMoney(p,stopPrice);
   double basketAllowance=InpMaxBasketRiskR*g_initialRiskMoney;
   double remainingBasket=basketAllowance-currentRisk;
   double addAllowance=InpMaxSingleAddRiskR*g_initialRiskMoney;
   remainingMoney=MathMin(remainingBasket,addAllowance);
   return(MathIsValidNumber(remainingMoney) && remainingMoney>0.0);
  }

double MaxLotsForRisk(const double riskMoney,const double entry,const double stop)
  {
   double oneLot=0.0;
   if(!OrderCalcProfit(ORDER_TYPE_SELL,g_symbol,1.0,entry,stop,oneLot) || oneLot>=0.0)
      return(0.0);
   return(riskMoney/MathAbs(oneLot));
  }

void LogBasket(const STPPosition &p[],const double stop)
  {
   if(!InpPrintLegRisk || ArraySize(p)==0) return;
   double equity=AccountInfoDouble(ACCOUNT_EQUITY);
   for(int i=0;i<ArraySize(p);i++)
     {
      double pnlAtStop=0.0;
      double actualStop=MathMax(stop,p[i].stopLoss);
      if(p[i].stopLoss<=0.0 || !OrderCalcProfit(ORDER_TYPE_SELL,g_symbol,p[i].volume,p[i].openPrice,actualStop,pnlAtStop))
         pnlAtStop=-DBL_MAX;
      double legRisk=MathMax(0.0,-pnlAtStop);
      double legR=(g_initialRiskMoney>0.0?legRisk/g_initialRiskMoney:0.0);
      PrintFormat("CHFJPY TP LEG ticket=%I64u entry=%.5f lots=%.2f risk=%.3fR",
                  p[i].ticket,p[i].openPrice,p[i].volume,legR);
     }
   if(stop<=0.0) { Print("CHFJPY TP SAFETY: missing protective stop, new adds blocked."); return; }
   double totalRisk=RiskAtStopMoney(p,stop);
   PrintFormat("CHFJPY TP BASKET lots=%.2f risk=%.3fR riskPctEquity=%.3f%%",
               TotalLots(p),InitialRiskR(p,stop),
               (equity>0.0?100.0*totalRisk/equity:0.0));
   double be=BasketBreakEven(p);
   PrintFormat("CHFJPY TP BASKET BE=%.5f floatingNet=%.2f",be,BasketFloatingNet(p));
   for(int i=0;i<ArraySize(p);i++)
     {
      double projected=ProfitAtPrice(p,p[i].openPrice);
      double ddPct=(equity>0.0 && projected<0.0)?100.0*MathAbs(projected)/equity:0.0;
      PrintFormat("CHFJPY TP RETRACE_TO_ENTRY %.5f projectedNet=%.2f equityDrawdown=%.3f%%",
                  p[i].openPrice,projected,ddPct);
     }
  }

void UpdateDashboard(const STPPosition &p[],const double stop)
  {
   if(!InpShowBasketDashboard) return;
   double equity=AccountInfoDouble(ACCOUNT_EQUITY);
   double risk=RiskAtStopMoney(p,stop);
   string s="CHFJPY H1 TREND PYRAMID\n";
   s+="Positions: "+IntegerToString(ArraySize(p))+" / "+IntegerToString(InpMaxAdds+1)+"\n";
   s+="Lots: "+DoubleToString(TotalLots(p),2)+" / "+DoubleToString(InpMaxBasketLots,2)+"\n";
   s+="Basket net: "+DoubleToString(BasketFloatingNet(p),2)+"\n";
   s+="Break-even: "+DoubleToString(BasketBreakEven(p),5)+"\n";
   if(stop<=0.0 || risk==DBL_MAX)
      s+="Risk: STOP MISSING, ADDITIONS BLOCKED\n";
   else
      s+="Risk: "+DoubleToString(InitialRiskR(p,stop),3)+"R, "+
         DoubleToString(equity>0.0?100.0*risk/equity:0.0,3)+"% equity\n";
   for(int i=0;i<ArraySize(p);i++)
      double retrace=ProfitAtPrice(p,p[i].openPrice);
      double ddPct=(equity>0.0 && retrace<0.0)?100.0*MathAbs(retrace)/equity:0.0;
      s+="Retrace "+DoubleToString(p[i].openPrice,5)+": "+
         DoubleToString(retrace,2)+" ("+DoubleToString(ddPct,3)+"% eq)\n";
   Comment(s);
  }

bool OpenSell(const double lots,const double stop,const string label)
  {
   if(!SpreadAllowed() || !DailyLossAllowed()) return(false);
   MqlTick tick;
   if(!SymbolInfoTick(g_symbol,tick)) return(false);
   double normalized=NormalizeLotsDown(lots);
   if(normalized<=0.0) return(false);
   double sl=NormalizeDouble(stop,(int)SymbolInfoInteger(g_symbol,SYMBOL_DIGITS));
   trade.SetExpertMagicNumber(InpMagic);
   trade.SetDeviationInPoints(InpDeviationPoints);
   trade.SetTypeFillingBySymbol(g_symbol);
   bool ok=trade.Sell(normalized,g_symbol,0.0,sl,0.0,label);
   if(!ok)
      PrintFormat("CHFJPY TP ORDER REJECTED %s retcode=%u %s",
                  label,trade.ResultRetcode(),trade.ResultRetcodeDescription());
   else
      PrintFormat("CHFJPY TP ORDER SENT %s lots=%.2f price=%.5f sl=%.5f deal=%I64u",
                  label,normalized,trade.ResultPrice(),sl,trade.ResultDeal());
   return(ok);
  }

void TryInitialEntry()
  {
   if(!DailyLossAllowed() || !SpreadAllowed()) return;
   STPPosition p[];
   if(CollectPositions(p)>0) return;
   double stop=0.0;
   if(!PullbackSellSignal(stop)) return;
   MqlTick tick;
   if(!SymbolInfoTick(g_symbol,tick)) return;
   double equity=AccountInfoDouble(ACCOUNT_EQUITY);
   double riskMoney=equity*InpInitialRiskPercent/100.0;
   double oneLot=0.0;
   if(!OrderCalcProfit(ORDER_TYPE_SELL,g_symbol,1.0,tick.bid,stop,oneLot) || oneLot>=0.0)
      return;
   double lots=NormalizeLotsDown(riskMoney/MathAbs(oneLot));
   if(lots<=0.0) return;
   double actualRisk=0.0;
   if(!OrderCalcProfit(ORDER_TYPE_SELL,g_symbol,lots,tick.bid,stop,actualRisk)) return;
   g_initialRiskMoney=MathAbs(actualRisk);
   if(OpenSell(lots,stop,"TP_INITIAL"))
     {
      if(g_initialRiskKey!="") GlobalVariableSet(g_initialRiskKey,g_initialRiskMoney);
      return;
     }
   g_initialRiskMoney=0.0;
  }

void ManageBasket()
  {
   STPPosition p[];
   int count=CollectPositions(p);
   if(count<=0)
     {
      g_initialRiskMoney=0.0;
      if(g_initialRiskKey!="" && GlobalVariableCheck(g_initialRiskKey))
         GlobalVariableDel(g_initialRiskKey);
      return;
     }
   bool newRiskAllowed=DailyLossAllowed(); // Existing positions remain managed after a daily lockout.
   double swingHigh=0.0;
   if(StructureDown(swingHigh))
     {
      double atr=CurrentATR();
      if(atr>0.0)
        {
         double structureStop=swingHigh+atr*InpStructureStopATRBuffer;
         ApplyBasketStop(p,structureStop); // Per-ticket logic tightens only, never widens.
        }
     }
   // Re-read positions after stop modification.
   count=CollectPositions(p);
   if(count<=0) return;
   double stop=BasketStop(p);
   int adds=count-1;
   if(adds>= (int)InpBreakEvenAfterAddNumber)
     {
      double be=BasketBreakEven(p);
      if(be>0.0 && (stop<=0.0 || be<stop))
         ApplyBasketStop(p,be);
     }
   count=CollectPositions(p);
   stop=BasketStop(p);
   if(count<=0) return;
   LogBasket(p,stop);
   UpdateDashboard(p,stop);
   if(!newRiskAllowed || adds>=InpMaxAdds || count>=InpMaxAdds+1 || !SpreadAllowed()) return;
   if(BasketFloatingNet(p)<=0.0) return; // Profit-only additions.
   MqlTick tick;
   if(!SymbolInfoTick(g_symbol,tick)) return;
   double pip=PipSize();
   double lastEntry=LastEntryPrice(p);
   double required=InpBaseAddDistancePips;
   if(adds==1) required=InpAdd2DistancePips;
   else if(adds==2) required=InpAdd3DistancePips;
   else if(adds>=3) required=InpAdd4DistancePips+(adds-3)*InpAddBeyondFourthIncrementPips;
   if((lastEntry-tick.bid)/pip<required) return;
   double trendHigh=0.0;
   if(!TrendDown(trendHigh)) return;
   // Require a fresh pullback rejection for each add, not a new low breakout.
   MqlRates r[];
   if(!GetRates(r,4) || r[2].close<=r[2].open || r[1].close>=r[1].open ||
      r[1].close>=r[2].low) return;
   double ma[];
   ArraySetAsSeries(ma,true);
   if(CopyBuffer(g_maHandle,0,1,1,ma)!=1) return;
   if(MathAbs(r[1].high-ma[0])/pip>InpPullbackNearMAPips &&
      MathAbs(r[1].high-trendHigh)/pip>InpPullbackNearSwingPips) return;
   double addStop=BasketStop(p);
   if(addStop<=tick.bid) return;
   double remainingRisk=0.0;
   if(!GetAddRiskCapacity(p,addStop,remainingRisk)) return;
   double factor=MathMax(InpMinimumAddMultiplier,
                         InpFirstAddMultiplier-InpMultiplierTaper*adds);
   double targetLots=LastEntryLots(p)*factor;
   double basketRoom=InpMaxBasketLots-TotalLots(p);
   double riskLots=MaxLotsForRisk(remainingRisk,tick.bid,addStop);
   double proposed=MathMin(targetLots,MathMin(InpMaxSingleAddLots,MathMin(basketRoom,riskLots)));
   double lots=NormalizeLotsDown(proposed);
   if(lots<=0.0) return;
   double projected=0.0;
   if(!OrderCalcProfit(ORDER_TYPE_SELL,g_symbol,lots,tick.bid,addStop,projected)) return;
   double projectedR=MathMax(0.0,-projected)/g_initialRiskMoney;
   if(projectedR>InpMaxSingleAddRiskR+1e-6) return;
   double totalRisk=RiskAtStopMoney(p,addStop)+MathMax(0.0,-projected);
   if(totalRisk>InpMaxBasketRiskR*g_initialRiskMoney+0.01) return;
   OpenSell(lots,addStop,"TP_ADD_"+IntegerToString(adds+1));
  }

int OnInit()
  {
   g_symbol=(InpTradeSymbol==""?_Symbol:InpTradeSymbol);
   g_initialRiskKey=StringFormat("CHJTP_%s_%I64u_R",g_symbol,InpMagic);
   if(GlobalVariableCheck(g_initialRiskKey))
      g_initialRiskMoney=GlobalVariableGet(g_initialRiskKey);
   if(!SymbolSelect(g_symbol,true)) return(INIT_FAILED);
   if(InpMaxAdds<0 || InpInitialRiskPercent<=0.0 ||
      InpMaxBasketRiskR<=0.0 || InpMaxSingleAddRiskR<=0.0 ||
      InpMaxSingleAddLots<=0.0 || InpMaxBasketLots<=0.0 ||
      InpFirstAddMultiplier<=1.0 || InpMinimumAddMultiplier<=1.0 ||
      InpMultiplierTaper<0.0 || InpBaseAddDistancePips<=0.0 ||
      InpAdd2DistancePips<InpBaseAddDistancePips ||
      InpAdd3DistancePips<InpAdd2DistancePips ||
      InpAdd4DistancePips<InpAdd3DistancePips || InpAddBeyondFourthIncrementPips<0.0 ||
      InpDailyLossLimitPercent<=0.0)
      return(INIT_PARAMETERS_INCORRECT);
   ENUM_ACCOUNT_MARGIN_MODE marginMode=(ENUM_ACCOUNT_MARGIN_MODE)AccountInfoInteger(ACCOUNT_MARGIN_MODE);
   if(InpRequireHedgingAccount && marginMode!=ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
     {
      Print("CHFJPY TP requires a hedging account for independent leg risk and add reporting.");
      return(INIT_FAILED);
     }
   g_maHandle=iMA(g_symbol,InpSignalTF,InpMAPeriod,0,MODE_EMA,PRICE_CLOSE);
   g_atrHandle=iATR(g_symbol,InpSignalTF,InpATRPeriod);
   if(g_maHandle==INVALID_HANDLE || g_atrHandle==INVALID_HANDLE) return(INIT_FAILED);
   trade.SetExpertMagicNumber(InpMagic);
   trade.SetDeviationInPoints(InpDeviationPoints);
   trade.SetTypeFillingBySymbol(g_symbol);
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(),dt);
   g_dayOfYear=dt.day_of_year;
   g_dayStartEquity=AccountInfoDouble(ACCOUNT_EQUITY);
   g_lastBar=iTime(g_symbol,InpSignalTF,0);
   PrintFormat("CHFJPY H1 TrendPyramid initialized on %s TF=%s. Demo testing required.",
               g_symbol,EnumToString(InpSignalTF));
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   if(g_maHandle!=INVALID_HANDLE) IndicatorRelease(g_maHandle);
   if(g_atrHandle!=INVALID_HANDLE) IndicatorRelease(g_atrHandle);
   Comment("");
  }

void OnTick()
  {
   ManageBasket();
   if(IsNewBar()) TryInitialEntry();
  }
//+------------------------------------------------------------------+
