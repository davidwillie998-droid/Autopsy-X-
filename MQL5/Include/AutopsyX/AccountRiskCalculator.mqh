//+------------------------------------------------------------------+
//|                                      AccountRiskCalculator.mqh   |
//|  Broker-confirmed account-wide stop-risk calculation.            |
//|  This component observes exposure; it does not send orders.      |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_ACCOUNTRISKCALCULATOR_MQH
#define AX_ACCOUNTRISKCALCULATOR_MQH

#include <AutopsyX/PortfolioCorrelationEngine.mqh>

struct SAxSymbolExposure
  {
   string symbol;
   string symbolPath;
   string baseCurrency;
   string profitCurrency;
   string marginCurrency;
   long   tradeCalcMode;
   double contractSize;
   double tickSize;
   bool   metadataKnown;
   double buyStopRiskMoney;
   double sellStopRiskMoney;
   int    buyPositionCount;
   int    sellPositionCount;
   int    buyPendingCount;
   int    sellPendingCount;
  };

struct SAxCurrencyExposure
  {
   string currency;
   double netUnits;
   double grossLongUnits;
   double grossShortUnits;
  };

struct SAxPortfolioScenarioLeg
  {
   ulong          ticket;
   string         symbol;
   ENUM_ORDER_TYPE orderType;
   double         volume;
   double         liquidationPrice;
   long           quoteTimeMsc;
  };

struct SAxAccountRiskSnapshot
  {
   double equity;
   long   capturedAtMs;
   double maxRiskPercent;
   double existingRiskMoney;
   double openStopRiskMoney;
   double pendingStopRiskMoney;
   double existingRiskPercent;
   double hardRiskBudgetMoney;
   double remainingRiskBudgetMoney;
   int    positionCount;
   int    pendingOrderCount;
   bool   exposureKnown;
   string failureReason;
  };

struct SAxAccountRiskDecision
  {
   datetime evaluatedAt;
   long     login;
   string   server;
   double   equity;
   double   existingRiskMoney;
   double   existingRiskPercent;
   double   proposedRiskMoney;
   int      adverseSlippagePoints;
   double   worstCaseEntryPrice;
   double   remainingRiskBudgetMoney;
   int      positionCount;
   int      pendingOrderCount;
   bool     approved;
   string   decision;
   string   rejectionReason;
   string   calculationError;
  };

class CAccountRiskCalculator
  {
private:
   string m_auditFile;

   bool ValidNumber(const double value) const
     {
      return(MathIsValidNumber(value));
     }

   // OrderCalcProfit returns P/L in the account deposit currency. A positive
   // stop outcome locks profit and therefore contributes zero downside risk.
   bool CalculateStopRisk(const ENUM_ORDER_TYPE orderType,const string symbol,
                          const double volume,const double entryPrice,
                          const double stopPrice,const bool pending,
                          double &riskMoney,string &error) const
     {
      riskMoney=0.0;
      if(StringLen(symbol)==0 || volume<=0.0 || entryPrice<=0.0 ||
         stopPrice<=0.0 || !ValidNumber(volume) ||
         !ValidNumber(entryPrice) || !ValidNumber(stopPrice))
        {
         error="INVALID_SYMBOL_VOLUME_ENTRY_OR_STOP";
         return(false);
        }

      if(pending)
        {
         if((orderType==ORDER_TYPE_BUY && stopPrice>=entryPrice) ||
            (orderType==ORDER_TYPE_SELL && stopPrice<=entryPrice))
           {
            error="PENDING_ORDER_STOP_NOT_ON_LOSS_SIDE";
            return(false);
           }
        }

      double result=0.0;
      ResetLastError();
      if(!OrderCalcProfit(orderType,symbol,volume,entryPrice,stopPrice,result))
        {
         error=StringFormat("ORDERCALCPROFIT_FAILED symbol=%s error=%d",symbol,GetLastError());
         return(false);
        }
      if(!ValidNumber(result))
        {
         error=StringFormat("ORDERCALCPROFIT_NONFINITE symbol=%s",symbol);
         return(false);
        }
      riskMoney=(result<0.0)?MathAbs(result):0.0;
      return(true);
     }

   bool PositionRisk(const ulong ticket,double &riskMoney,string &error) const
     {
      riskMoney=0.0;
      if(ticket==0 || !PositionSelectByTicket(ticket))
        {
         error="POSITION_SELECTION_FAILED";
         return(false);
        }

      string symbol=PositionGetString(POSITION_SYMBOL);
      long type=PositionGetInteger(POSITION_TYPE);
      double volume=PositionGetDouble(POSITION_VOLUME);
      double entry=PositionGetDouble(POSITION_PRICE_OPEN);
      double stop=PositionGetDouble(POSITION_SL);
      if(type!=POSITION_TYPE_BUY && type!=POSITION_TYPE_SELL)
        {
         error=StringFormat("UNKNOWN_POSITION_TYPE ticket=%I64u",ticket);
         return(false);
        }
      if(stop<=0.0)
        {
         error=StringFormat("UNPROTECTED_POSITION ticket=%I64u symbol=%s",ticket,symbol);
         return(false);
        }

      // A stop already crossed by the current market is not accepted as reliable
      // protection. The broker may still be processing a stop-triggered close.
      MqlTick tick;
      if(!SymbolInfoTick(symbol,tick) || tick.bid<=0.0 || tick.ask<=0.0 || tick.ask<tick.bid)
        {
         error=StringFormat("POSITION_QUOTE_UNAVAILABLE ticket=%I64u symbol=%s",ticket,symbol);
         return(false);
        }
      if((type==POSITION_TYPE_BUY && stop>=tick.bid) ||
         (type==POSITION_TYPE_SELL && stop<=tick.ask))
        {
         error=StringFormat("POSITION_STOP_CROSSED_OR_INVALID ticket=%I64u symbol=%s",ticket,symbol);
         return(false);
        }

      ENUM_ORDER_TYPE orderType=(type==POSITION_TYPE_BUY)?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
      return(CalculateStopRisk(orderType,symbol,volume,entry,stop,false,riskMoney,error));
     }

   bool PendingOrderRisk(const ulong ticket,double &riskMoney,string &error) const
     {
      riskMoney=0.0;
      if(ticket==0 || !OrderSelect(ticket))
        {
         error="PENDING_ORDER_SELECTION_FAILED";
         return(false);
        }

      ENUM_ORDER_TYPE pendingType=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      ENUM_ORDER_TYPE calcType;
      if(pendingType==ORDER_TYPE_BUY_LIMIT || pendingType==ORDER_TYPE_BUY_STOP ||
         pendingType==ORDER_TYPE_BUY_STOP_LIMIT)
         calcType=ORDER_TYPE_BUY;
      else if(pendingType==ORDER_TYPE_SELL_LIMIT || pendingType==ORDER_TYPE_SELL_STOP ||
              pendingType==ORDER_TYPE_SELL_STOP_LIMIT)
         calcType=ORDER_TYPE_SELL;
      else
        {
         error=StringFormat("UNSUPPORTED_ACTIVE_ORDER_TYPE ticket=%I64u type=%s",
                            ticket,EnumToString(pendingType));
         return(false);
        }

      string symbol=OrderGetString(ORDER_SYMBOL);
      double volume=OrderGetDouble(ORDER_VOLUME_CURRENT); // remaining, unfilled volume only
      double entry=OrderGetDouble(ORDER_PRICE_OPEN);
      if(pendingType==ORDER_TYPE_BUY_STOP_LIMIT || pendingType==ORDER_TYPE_SELL_STOP_LIMIT)
        {
         double limitPrice=OrderGetDouble(ORDER_PRICE_STOPLIMIT);
         if(limitPrice>0.0) entry=limitPrice;
        }
      double stop=OrderGetDouble(ORDER_SL);
      if(stop<=0.0)
        {
         error=StringFormat("UNPROTECTED_PENDING_ORDER ticket=%I64u symbol=%s",ticket,symbol);
         return(false);
        }

      // The position scan counts only broker-filled volume. ORDER_VOLUME_CURRENT
      // is the unfilled remainder, so a partial fill is not counted twice.
      return(CalculateStopRisk(calcType,symbol,volume,entry,stop,true,riskMoney,error));
     }

   bool LoadSymbolProfile(const string symbol,SAxSymbolExposure &row,
                          string &error) const
     {
      if(StringLen(symbol)==0 || !SymbolSelect(symbol,true))
        {
         error=StringFormat("SYMBOL_PROFILE_UNAVAILABLE symbol=%s",symbol);
         return(false);
        }

      row.symbol=symbol;
      row.symbolPath=SymbolInfoString(symbol,SYMBOL_PATH);
      row.baseCurrency=SymbolInfoString(symbol,SYMBOL_CURRENCY_BASE);
      row.profitCurrency=SymbolInfoString(symbol,SYMBOL_CURRENCY_PROFIT);
      row.marginCurrency=SymbolInfoString(symbol,SYMBOL_CURRENCY_MARGIN);
      row.tradeCalcMode=SymbolInfoInteger(symbol,SYMBOL_TRADE_CALC_MODE);
      row.contractSize=SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE);
      row.tickSize=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
      row.metadataKnown=false;

      if(!ValidNumber(row.contractSize) || row.contractSize<=0.0 ||
         !ValidNumber(row.tickSize) || row.tickSize<=0.0 ||
         row.tradeCalcMode<0)
        {
         error=StringFormat("SYMBOL_PROFILE_INCOMPLETE symbol=%s path=%s calc_mode=%I64d contract=%.8f tick=%.8f",
                            symbol,row.symbolPath,row.tradeCalcMode,
                            row.contractSize,row.tickSize);
         return(false);
        }

      // Blank currency fields are retained as unknown. They are not guessed
      // from the ticker name, and downstream relationship logic must not treat
      // an unknown currency or product path as an uncorrelated asset.
      row.metadataKnown=true;
      return(true);
     }

   bool AccumulateCurrencyExposure(SAxCurrencyExposure &rows[],
                                     const string currency,const double signedUnits,
                                     string &error) const
     {
      if(StringLen(currency)==0 || !ValidNumber(signedUnits))
        {
         error="INVALID_CURRENCY_EXPOSURE_INPUT";
         return(false);
        }
      int count=ArraySize(rows);
      int index=-1;
      for(int i=0;i<count;i++)
         if(rows[i].currency==currency)
           {
            index=i;
            break;
           }
      if(index<0)
        {
         if(ArrayResize(rows,count+1)!=count+1)
           {
            error="CURRENCY_EXPOSURE_ARRAY_RESIZE_FAILED";
            return(false);
           }
         index=count;
         rows[index].currency=currency;
         rows[index].netUnits=0.0;
         rows[index].grossLongUnits=0.0;
         rows[index].grossShortUnits=0.0;
        }
      rows[index].netUnits+=signedUnits;
      if(signedUnits>0.0) rows[index].grossLongUnits+=signedUnits;
      if(signedUnits<0.0) rows[index].grossShortUnits+=MathAbs(signedUnits);
      if(!ValidNumber(rows[index].netUnits) ||
         !ValidNumber(rows[index].grossLongUnits) ||
         !ValidNumber(rows[index].grossShortUnits))
        {
         error="CURRENCY_EXPOSURE_AGGREGATE_OVERFLOW";
         return(false);
        }
      return(true);
     }

   bool AccumulateSymbolExposure(SAxSymbolExposure &rows[],
                                  SAxCurrencyExposure &currencyRows[],
                                  bool &currencyMappingComplete,
                                  const string symbol,const ENUM_AX_DIR direction,
                                  const double volume,const double entryPrice,
                                  const double riskMoney,const bool pending,
                                  string &error) const
     {
      if(StringLen(symbol)==0 ||
         (direction!=AX_DIR_BUY && direction!=AX_DIR_SELL) ||
         !ValidNumber(volume) || volume<=0.0 ||
         !ValidNumber(entryPrice) || entryPrice<=0.0 ||
         !ValidNumber(riskMoney) || riskMoney<0.0)
        {
         error="INVALID_SYMBOL_EXPOSURE_ROW";
         return(false);
        }

      int count=ArraySize(rows);
      int index=-1;
      for(int i=0;i<count;i++)
         if(rows[i].symbol==symbol)
           {
            index=i;
            break;
           }
      if(index<0)
        {
         if(ArrayResize(rows,count+1)!=count+1)
           {
            error="SYMBOL_EXPOSURE_ARRAY_RESIZE_FAILED";
            return(false);
           }
         index=count;
         string profileError="";
         if(!LoadSymbolProfile(symbol,rows[index],profileError))
           {
            ArrayResize(rows,count);
            error=profileError;
            return(false);
           }
         rows[index].buyStopRiskMoney=0.0;
         rows[index].sellStopRiskMoney=0.0;
         rows[index].buyPositionCount=0;
         rows[index].sellPositionCount=0;
         rows[index].buyPendingCount=0;
         rows[index].sellPendingCount=0;
        }

      if(direction==AX_DIR_BUY)
        {
         rows[index].buyStopRiskMoney+=riskMoney;
         if(pending) rows[index].buyPendingCount++;
         else        rows[index].buyPositionCount++;
        }
      else
        {
         rows[index].sellStopRiskMoney+=riskMoney;
         if(pending) rows[index].sellPendingCount++;
         else        rows[index].sellPositionCount++;
        }

      if(!ValidNumber(rows[index].buyStopRiskMoney) ||
         !ValidNumber(rows[index].sellStopRiskMoney))
        {
         error="SYMBOL_EXPOSURE_AGGREGATE_OVERFLOW";
         return(false);
        }
      if(rows[index].tradeCalcMode==SYMBOL_CALC_MODE_FOREX ||
         rows[index].tradeCalcMode==SYMBOL_CALC_MODE_FOREX_NO_LEVERAGE)
        {
         if(rows[index].baseCurrency=="" || rows[index].profitCurrency=="")
           {
            error=StringFormat("FOREX_CURRENCY_METADATA_MISSING symbol=%s",symbol);
            return(false);
           }
         double baseUnits=volume*rows[index].contractSize;
         double profitUnits=baseUnits*entryPrice;
         if(!ValidNumber(baseUnits) || baseUnits<=0.0 ||
            !ValidNumber(profitUnits) || profitUnits<=0.0)
           {
            error=StringFormat("FOREX_NOTIONAL_EXPOSURE_INVALID symbol=%s",symbol);
            return(false);
           }
         double baseSigned=(direction==AX_DIR_BUY)?baseUnits:-baseUnits;
         double profitSigned=(direction==AX_DIR_BUY)?-profitUnits:profitUnits;
         if(!AccumulateCurrencyExposure(currencyRows,rows[index].baseCurrency,
                                        baseSigned,error) ||
            !AccumulateCurrencyExposure(currencyRows,rows[index].profitCurrency,
                                        profitSigned,error))
            return(false);
        }
      else
        {
         // CFDs, metals, crypto, indices and synthetic products need their
         // own verified exposure conversion/correlation model. Do not label
         // them uncorrelated merely because their calculation mode differs.
         currencyMappingComplete=false;
        }

      return(true);
     }

   bool WriteAudit(const SAxAccountRiskDecision &decision) const
     {
      int handle=FileOpen(m_auditFile,FILE_READ|FILE_WRITE|FILE_CSV|FILE_ANSI|
                         FILE_SHARE_READ|FILE_SHARE_WRITE,',');
      if(handle==INVALID_HANDLE)
        {
         PrintFormat("FLIPDEMON RISK AUDIT ERROR: FileOpen failed file=%s error=%d",
                     m_auditFile,GetLastError());
         return(false);
        }

      if(FileSize(handle)==0)
         FileWrite(handle,"timestamp","login","server","equity","existing_risk_money",
                   "existing_risk_percent","proposed_risk_money","adverse_slippage_points",
                   "worst_case_entry_price","remaining_budget_money","positions","pending_orders","decision","rejection_reason","calculation_error");
      FileSeek(handle,0,SEEK_END);
      uint written=FileWrite(handle,TimeToString(decision.evaluatedAt,TIME_DATE|TIME_SECONDS),
                              decision.login,decision.server,decision.equity,
                              decision.existingRiskMoney,decision.existingRiskPercent,
                              decision.proposedRiskMoney,decision.adverseSlippagePoints,
                              decision.worstCaseEntryPrice,decision.remainingRiskBudgetMoney,
                              decision.positionCount,decision.pendingOrderCount,
                              decision.decision,decision.rejectionReason,decision.calculationError);
      FileFlush(handle);
      FileClose(handle);
      if(written==0)
        {
         Print("FLIPDEMON RISK AUDIT ERROR: decision row write failed; entry must remain blocked.");
         return(false);
        }
      return(true);
     }

   // Shared decision setup for market and pending-order risk evaluation.
   void ResetDecision(SAxAccountRiskDecision &decision,const int slippagePoints,
                      const double intendedEntry) const
     {
      decision.evaluatedAt=TimeCurrent();
      decision.login=AccountInfoInteger(ACCOUNT_LOGIN);
      decision.server=AccountInfoString(ACCOUNT_SERVER);
      decision.equity=AccountInfoDouble(ACCOUNT_EQUITY);
      decision.existingRiskMoney=0.0;
      decision.existingRiskPercent=0.0;
      decision.proposedRiskMoney=0.0;
      decision.adverseSlippagePoints=slippagePoints;
      decision.worstCaseEntryPrice=intendedEntry;
      decision.remainingRiskBudgetMoney=0.0;
      decision.positionCount=0;
      decision.pendingOrderCount=0;
      decision.approved=false;
      decision.decision="REJECTED";
      decision.rejectionReason="";
      decision.calculationError="";
     }

   bool LoadSnapshot(SAxAccountRiskSnapshot &snapshot,
                     SAxAccountRiskDecision &decision,string &reason) const
     {
      if(!Scan(snapshot))
        {
         reason="EXISTING_EXPOSURE_UNKNOWN";
         decision.calculationError=snapshot.failureReason;
         return(false);
        }
      decision.equity=snapshot.equity;
      decision.existingRiskMoney=snapshot.existingRiskMoney;
      decision.existingRiskPercent=snapshot.existingRiskPercent;
      decision.remainingRiskBudgetMoney=snapshot.remainingRiskBudgetMoney;
      decision.positionCount=snapshot.positionCount;
      decision.pendingOrderCount=snapshot.pendingOrderCount;
      return(true);
     }

   bool EvaluateAtEntry(const string symbol,const ENUM_AX_DIR direction,
                        const double volume,const double entryPrice,
                        const double stopPrice,const double perEntryRiskPercent,
                        const bool pending,const SAxAccountRiskSnapshot &snapshot,
                        SAxAccountRiskDecision &decision,string &reason) const
     {
      if(direction!=AX_DIR_BUY && direction!=AX_DIR_SELL)
         reason="INVALID_PROPOSED_DIRECTION";
      else if(!ValidNumber(volume) || volume<=0.0 ||
              !ValidNumber(entryPrice) || entryPrice<=0.0 ||
              !ValidNumber(stopPrice) || stopPrice<=0.0)
         reason=pending?"INVALID_PENDING_LIMIT_VOLUME_OR_PRICE":"INVALID_PROPOSED_VOLUME_OR_PRICE";
      else if(!ValidNumber(perEntryRiskPercent) || perEntryRiskPercent<=0.0)
         reason="INVALID_PER_ENTRY_RISK_LIMIT";
      else
        {
         bool stopOnLossSide=(direction==AX_DIR_BUY)?(stopPrice<entryPrice):(stopPrice>entryPrice);
         if(!stopOnLossSide)
            reason=pending?"PENDING_LIMIT_STOP_NOT_ON_LOSS_SIDE":"PROPOSED_STOP_NOT_ON_LOSS_SIDE";
         else
           {
            ENUM_ORDER_TYPE orderType=(direction==AX_DIR_BUY)?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
            string calcError="";
            if(!CalculateStopRisk(orderType,symbol,volume,entryPrice,stopPrice,pending,
                                  decision.proposedRiskMoney,calcError))
              {
               reason=pending?"PENDING_LIMIT_RISK_UNKNOWN":"PROPOSED_ORDER_RISK_UNKNOWN";
               decision.calculationError=calcError;
              }
            else if(snapshot.existingRiskMoney>snapshot.hardRiskBudgetMoney+0.01)
               reason="EXISTING_ACCOUNT_RISK_ALREADY_EXCEEDS_CONFIGURED_MAXIMUM";
            else if(decision.proposedRiskMoney>
                    snapshot.equity*perEntryRiskPercent/100.0+0.01)
               reason=pending?"PENDING_LIMIT_EXCEEDS_PER_ENTRY_RISK_LIMIT"
                             :"PROPOSED_ORDER_EXCEEDS_PER_ENTRY_RISK_LIMIT";
            else if(snapshot.existingRiskMoney+decision.proposedRiskMoney>
                    snapshot.hardRiskBudgetMoney+0.01)
               reason=pending?"PENDING_LIMIT_EXCEEDS_CONFIGURED_ACCOUNT_STOP_RISK"
                             :"PROPOSED_ORDER_EXCEEDS_CONFIGURED_ACCOUNT_STOP_RISK";
           }
        }
      return(reason=="");
     }

   bool FinalizeDecision(SAxAccountRiskDecision &decision,string &reason,
                         const string context) const
     {
      if(reason=="")
        {
         decision.approved=true;
         decision.decision="APPROVED";
         decision.rejectionReason="NONE";
        }
      else
        {
         decision.approved=false;
         decision.decision="REJECTED";
         decision.rejectionReason=reason;
        }

      if(!WriteAudit(decision))
        {
         decision.approved=false;
         decision.decision="REJECTED";
         decision.rejectionReason="RISK_AUDIT_PERSISTENCE_FAILED";
         reason=decision.rejectionReason;
         return(false);
        }
      if(!decision.approved)
        {
         reason=decision.rejectionReason;
         PrintFormat("FLIPDEMON %s RISK BLOCK: %s existing=%.2f proposed=%.2f remaining=%.2f equity=%.2f",
                     context,reason,decision.existingRiskMoney,decision.proposedRiskMoney,
                     decision.remainingRiskBudgetMoney,decision.equity);
         return(false);
        }

      PrintFormat("FLIPDEMON %s RISK APPROVED: entry=%.8f existing=%.2f proposed=%.2f remaining=%.2f equity=%.2f",
                  context,decision.worstCaseEntryPrice,decision.existingRiskMoney,
                  decision.proposedRiskMoney,decision.remainingRiskBudgetMoney,decision.equity);
      return(true);
     }


public:
                     CAccountRiskCalculator(void)
     {
      m_auditFile=StringFormat("FlipDemon_AccountRisk_%I64d.csv",
                               AccountInfoInteger(ACCOUNT_LOGIN));
     }

   // Account-currency P/L sensitivity to a +1% log-price shock, grouped by
   // broker symbol. Every live position and unfilled pending remainder is
   // valued with OrderCalcProfit at the current executable midpoint. This is
   // exposure evidence only, not a risk allowance. Distributed reservations
   // are intentionally not inferred here; callers must reconcile them by ID.
   bool ScanMonetarySensitivities(string &symbols[],
                                  double &signedExposureMoney[],
                                  int &positionCount,int &pendingOrderCount,
                                  string &accountCurrency,double &equity,
                                  string &reason) const
     {
      ArrayResize(symbols,0);
      ArrayResize(signedExposureMoney,0);
      positionCount=0;
      pendingOrderCount=0;
      accountCurrency=AccountInfoString(ACCOUNT_CURRENCY);
      equity=AccountInfoDouble(ACCOUNT_EQUITY);
      reason="UNSET";
      if(accountCurrency=="" || !ValidNumber(equity) || equity<=0.0)
        {
         reason="MONETARY_SENSITIVITY_ACCOUNT_CURRENCY_OR_EQUITY_INVALID";
         return(false);
        }

      // A 1% log return is a common shock unit across symbols. OrderCalcProfit
      // supplies each instrument's broker-specific contract and deposit-currency
      // conversion, including CFDs and synthetic instruments when supported.
      const double shock=0.01;
      const double shockFactor=MathExp(shock);
      if(!ValidNumber(shockFactor) || shockFactor<=1.0)
        {
         reason="MONETARY_SENSITIVITY_SHOCK_FACTOR_INVALID";
         return(false);
        }

      int initialPositions=PositionsTotal();
      for(int i=0;i<initialPositions;i++)
        {
         ulong ticket=PositionGetTicket(i);
         if(ticket==0 || !PositionSelectByTicket(ticket))
           {
            reason=StringFormat("MONETARY_SENSITIVITY_POSITION_SELECT_FAILED index=%d",i);
            return(false);
           }
         string symbol=PositionGetString(POSITION_SYMBOL);
         long positionType=PositionGetInteger(POSITION_TYPE);
         double volume=PositionGetDouble(POSITION_VOLUME);
         if(symbol=="" || (positionType!=POSITION_TYPE_BUY &&
                           positionType!=POSITION_TYPE_SELL) ||
            !ValidNumber(volume) || volume<=0.0)
           {
            reason=StringFormat("MONETARY_SENSITIVITY_POSITION_INVALID ticket=%I64u",ticket);
            return(false);
           }
         MqlTick quote;
         if(!SymbolInfoTick(symbol,quote) || !ValidNumber(quote.bid) ||
            !ValidNumber(quote.ask) || quote.bid<=0.0 || quote.ask<quote.bid)
           {
            reason=StringFormat("MONETARY_SENSITIVITY_QUOTE_INVALID symbol=%s",symbol);
            return(false);
           }
         double midpoint=(quote.bid+quote.ask)*0.5;
         double shockedPrice=midpoint*shockFactor;
         ENUM_ORDER_TYPE orderType=(positionType==POSITION_TYPE_BUY)
                                   ?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
         double pnl=0.0;
         ResetLastError();
         if(!OrderCalcProfit(orderType,symbol,volume,midpoint,shockedPrice,pnl) ||
            !ValidNumber(pnl))
           {
            reason=StringFormat("MONETARY_SENSITIVITY_POSITION_CONVERSION_FAILED symbol=%s error=%d",
                                symbol,GetLastError());
            return(false);
           }
         int index=-1;
         for(int j=0;j<ArraySize(symbols);j++)
            if(symbols[j]==symbol) { index=j; break; }
         if(index<0)
           {
            int count=ArraySize(symbols);
            if(ArrayResize(symbols,count+1)!=count+1 ||
               ArrayResize(signedExposureMoney,count+1)!=count+1)
              {
               reason="MONETARY_SENSITIVITY_ARRAY_ALLOCATION_FAILED";
               return(false);
              }
            index=count;
            symbols[index]=symbol;
            signedExposureMoney[index]=0.0;
           }
         signedExposureMoney[index]+=pnl;
         if(!ValidNumber(signedExposureMoney[index]))
           {
            reason=StringFormat("MONETARY_SENSITIVITY_POSITION_AGGREGATE_OVERFLOW symbol=%s",symbol);
            return(false);
           }
         positionCount++;
        }

      int initialOrders=OrdersTotal();
      for(int i=0;i<initialOrders;i++)
        {
         ulong ticket=OrderGetTicket(i);
         if(ticket==0)
           {
            reason=StringFormat("MONETARY_SENSITIVITY_PENDING_ORDER_SELECT_FAILED index=%d",i);
            return(false);
           }
         ENUM_ORDER_TYPE pendingType=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
         ENUM_ORDER_TYPE orderType;
         if(pendingType==ORDER_TYPE_BUY_LIMIT || pendingType==ORDER_TYPE_BUY_STOP ||
            pendingType==ORDER_TYPE_BUY_STOP_LIMIT)
            orderType=ORDER_TYPE_BUY;
         else if(pendingType==ORDER_TYPE_SELL_LIMIT || pendingType==ORDER_TYPE_SELL_STOP ||
                 pendingType==ORDER_TYPE_SELL_STOP_LIMIT)
            orderType=ORDER_TYPE_SELL;
         else
           {
            reason=StringFormat("MONETARY_SENSITIVITY_UNSUPPORTED_ORDER ticket=%I64u type=%s",
                                ticket,EnumToString(pendingType));
            return(false);
           }
         string symbol=OrderGetString(ORDER_SYMBOL);
         double volume=OrderGetDouble(ORDER_VOLUME_CURRENT);
         if(symbol=="" || !ValidNumber(volume) || volume<=0.0)
           {
            reason=StringFormat("MONETARY_SENSITIVITY_PENDING_VOLUME_INVALID ticket=%I64u",ticket);
            return(false);
           }
         MqlTick quote;
         if(!SymbolInfoTick(symbol,quote) || !ValidNumber(quote.bid) ||
            !ValidNumber(quote.ask) || quote.bid<=0.0 || quote.ask<quote.bid)
           {
            reason=StringFormat("MONETARY_SENSITIVITY_PENDING_QUOTE_INVALID symbol=%s",symbol);
            return(false);
           }
         double midpoint=(quote.bid+quote.ask)*0.5;
         double shockedPrice=midpoint*shockFactor;
         double pnl=0.0;
         ResetLastError();
         if(!OrderCalcProfit(orderType,symbol,volume,midpoint,shockedPrice,pnl) ||
            !ValidNumber(pnl))
           {
            reason=StringFormat("MONETARY_SENSITIVITY_PENDING_CONVERSION_FAILED symbol=%s error=%d",
                                symbol,GetLastError());
            return(false);
           }
         int index=-1;
         for(int j=0;j<ArraySize(symbols);j++)
            if(symbols[j]==symbol) { index=j; break; }
         if(index<0)
           {
            int count=ArraySize(symbols);
            if(ArrayResize(symbols,count+1)!=count+1 ||
               ArrayResize(signedExposureMoney,count+1)!=count+1)
              {
               reason="MONETARY_SENSITIVITY_ARRAY_ALLOCATION_FAILED";
               return(false);
              }
            index=count;
            symbols[index]=symbol;
            signedExposureMoney[index]=0.0;
           }
         signedExposureMoney[index]+=pnl;
         if(!ValidNumber(signedExposureMoney[index]))
           {
            reason=StringFormat("MONETARY_SENSITIVITY_PENDING_AGGREGATE_OVERFLOW symbol=%s",symbol);
            return(false);
           }
         pendingOrderCount++;
        }

      // Do not publish a mixed snapshot if the broker exposure universe changed
      // while prices and monetary sensitivities were being calculated.
      if(PositionsTotal()!=initialPositions || OrdersTotal()!=initialOrders ||
         AccountInfoString(ACCOUNT_CURRENCY)!=accountCurrency ||
         MathAbs(AccountInfoDouble(ACCOUNT_EQUITY)-equity)>
            MathMax(0.01,equity*0.000001))
        {
         ArrayResize(symbols,0);
         ArrayResize(signedExposureMoney,0);
         reason="MONETARY_SENSITIVITY_ACCOUNT_OR_EXPOSURE_CHANGED_DURING_SCAN";
         return(false);
        }
      reason="";
      return(true);
     }

   // Broker-confirmed stop-risk grouped by symbol and direction. This is
   // raw exposure evidence, not a correlation model or a survival allowance.
   // Every live position and unfilled pending remainder is valued in account
   // currency through OrderCalcProfit; unknown rows reject the whole scan.
   bool              ScanPortfolioExposure(SAxSymbolExposure &rows[],
                                             SAxCurrencyExposure &currencyRows[],
                                             bool &currencyMappingComplete,
                                             string &reason) const
     {
      ArrayResize(rows,0);
      ArrayResize(currencyRows,0);
      currencyMappingComplete=true;
      reason="UNSET";
      bool hedging=(AccountInfoInteger(ACCOUNT_MARGIN_MODE)==ACCOUNT_MARGIN_MODE_RETAIL_HEDGING);
      string seenSymbols[];
      int seenCount=0;

      int positions=PositionsTotal();
      for(int i=0;i<positions;i++)
        {
         ulong ticket=PositionGetTicket(i);
         if(ticket==0)
           {
            reason=StringFormat("POSITION_ENUMERATION_FAILED index=%d",i);
            return(false);
           }
         string symbol=PositionGetString(POSITION_SYMBOL);
         long type=PositionGetInteger(POSITION_TYPE);
         if(type!=POSITION_TYPE_BUY && type!=POSITION_TYPE_SELL)
           {
            reason=StringFormat("UNKNOWN_POSITION_TYPE ticket=%I64u",ticket);
            return(false);
           }
         if(!hedging)
           {
            for(int j=0;j<seenCount;j++)
               if(seenSymbols[j]==symbol)
                 {
                  reason=StringFormat("AMBIGUOUS_NETTING_DUPLICATE_SYMBOL symbol=%s",symbol);
                  return(false);
                 }
            if(ArrayResize(seenSymbols,seenCount+1)!=seenCount+1)
              {
               reason="NETTING_SYMBOL_TRACKER_RESIZE_FAILED";
               return(false);
              }
            seenSymbols[seenCount]=symbol;
            seenCount++;
           }

         double risk=0.0;
         string error="";
         if(!PositionRisk(ticket,risk,error))
           {
            reason=error;
            return(false);
           }
         ENUM_AX_DIR direction=(type==POSITION_TYPE_BUY)?AX_DIR_BUY:AX_DIR_SELL;
         double volume=PositionGetDouble(POSITION_VOLUME);
         double entryPrice=PositionGetDouble(POSITION_PRICE_OPEN);
         if(!AccumulateSymbolExposure(rows,currencyRows,currencyMappingComplete,
                                       symbol,direction,volume,entryPrice,
                                       risk,false,error))
           {
            reason=error;
            return(false);
           }
        }

      int orders=OrdersTotal();
      for(int i=0;i<orders;i++)
        {
         ulong ticket=OrderGetTicket(i);
         if(ticket==0)
           {
            reason=StringFormat("PENDING_ORDER_ENUMERATION_FAILED index=%d",i);
            return(false);
           }
         ENUM_ORDER_TYPE type=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
         ENUM_AX_DIR direction;
         if(type==ORDER_TYPE_BUY_LIMIT || type==ORDER_TYPE_BUY_STOP ||
            type==ORDER_TYPE_BUY_STOP_LIMIT)
            direction=AX_DIR_BUY;
         else if(type==ORDER_TYPE_SELL_LIMIT || type==ORDER_TYPE_SELL_STOP ||
                 type==ORDER_TYPE_SELL_STOP_LIMIT)
            direction=AX_DIR_SELL;
         else
           {
            reason=StringFormat("UNSUPPORTED_ACTIVE_ORDER_TYPE ticket=%I64u type=%s",
                                ticket,EnumToString(type));
            return(false);
           }

         string symbol=OrderGetString(ORDER_SYMBOL);
         double risk=0.0;
         string error="";
         if(!PendingOrderRisk(ticket,risk,error))
           {
            reason=error;
            return(false);
           }
         double volume=OrderGetDouble(ORDER_VOLUME_CURRENT);
         double entryPrice=OrderGetDouble(ORDER_PRICE_OPEN);
         if(type==ORDER_TYPE_BUY_STOP_LIMIT || type==ORDER_TYPE_SELL_STOP_LIMIT)
           {
            double limitPrice=OrderGetDouble(ORDER_PRICE_STOPLIMIT);
            if(limitPrice>0.0) entryPrice=limitPrice;
           }
         if(!AccumulateSymbolExposure(rows,currencyRows,currencyMappingComplete,
                                       symbol,direction,volume,entryPrice,
                                       risk,true,error))
           {
            reason=error;
            return(false);
           }
        }

      // A completed scan is only trustworthy when every row carries broker
      // metadata. No ticker-name heuristics are used to invent relationships.
      for(int i=0;i<ArraySize(rows);i++)
         if(!rows[i].metadataKnown)
           {
            reason=StringFormat("SYMBOL_RELATIONSHIP_METADATA_UNKNOWN symbol=%s",rows[i].symbol);
            return(false);
           }

      reason="";
      return(true);
     }

   // Captures executable liquidation marks for live positions. Pending orders
   // are rejected here until their activation and gap treatment is modelled.
   bool              CaptureOpenPositionScenarioLegs(SAxPortfolioScenarioLeg &legs[],
                                                       datetime &capturedAt,
                                                       double &capturedEquity,
                                                       string &reason) const
     {
      ArrayResize(legs,0);
      capturedAt=0;
      capturedEquity=0.0;
      reason="UNSET";
      if(OrdersTotal()>0)
        {
         reason="PENDING_ORDERS_NOT_YET_MODELLED_IN_PORTFOLIO_SCENARIOS";
         return(false);
        }
      int total=PositionsTotal();
      if(total<1)
        {
         reason="NO_OPEN_POSITIONS_FOR_PORTFOLIO_SCENARIOS";
         return(false);
        }
      double equity=AccountInfoDouble(ACCOUNT_EQUITY);
      datetime now=TimeCurrent();
      if(!ValidNumber(equity) || equity<=0.0 || now<=0)
        {
         reason="PORTFOLIO_SCENARIO_ACCOUNT_SNAPSHOT_INVALID";
         return(false);
        }
      for(int i=0;i<total;i++)
        {
         ulong ticket=PositionGetTicket(i);
         if(ticket==0 || !PositionSelectByTicket(ticket))
           {
            reason=StringFormat("PORTFOLIO_SCENARIO_POSITION_SELECTION_FAILED index=%d",i);
            ArrayResize(legs,0);
            return(false);
           }
         string symbol=PositionGetString(POSITION_SYMBOL);
         long type=PositionGetInteger(POSITION_TYPE);
         double volume=PositionGetDouble(POSITION_VOLUME);
         MqlTick tick;
         if((type!=POSITION_TYPE_BUY && type!=POSITION_TYPE_SELL) ||
            StringLen(symbol)==0 || !ValidNumber(volume) || volume<=0.0 ||
            !SymbolInfoTick(symbol,tick) || tick.bid<=0.0 ||
            tick.ask<tick.bid || tick.ask<=0.0 || tick.time_msc<=0)
           {
            reason=StringFormat("PORTFOLIO_SCENARIO_POSITION_METADATA_INVALID ticket=%I64u",ticket);
            ArrayResize(legs,0);
            return(false);
           }
         int n=ArraySize(legs);
         if(ArrayResize(legs,n+1)!=n+1)
           {
            reason="PORTFOLIO_SCENARIO_LEG_ALLOCATION_FAILED";
            ArrayResize(legs,0);
            return(false);
           }
         legs[n].ticket=ticket;
         legs[n].symbol=symbol;
         legs[n].orderType=(type==POSITION_TYPE_BUY)?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
         legs[n].volume=volume;
         legs[n].liquidationPrice=(type==POSITION_TYPE_BUY)?tick.bid:tick.ask;
         legs[n].quoteTimeMsc=tick.time_msc;
        }
      // Position count and equity alone do not detect an in-place partial close,
      // volume amendment, or same-count ticket replacement. Revalidate every
      // captured identity and size before accepting the snapshot.
      for(int verify=0;verify<ArraySize(legs);verify++)
        {
         if(!PositionSelectByTicket(legs[verify].ticket))
           {
            reason=StringFormat("PORTFOLIO_SCENARIO_POSITION_MUTATED_DURING_CAPTURE ticket=%I64u",
                                legs[verify].ticket);
            ArrayResize(legs,0);
            return(false);
           }
         string verifySymbol=PositionGetString(POSITION_SYMBOL);
         long verifyType=PositionGetInteger(POSITION_TYPE);
         double verifyVolume=PositionGetDouble(POSITION_VOLUME);
         double volumeTolerance=MathMax(0.00000001,legs[verify].volume*0.00000001);
         ENUM_ORDER_TYPE expectedType=legs[verify].orderType;
         long expectedPositionType=(expectedType==ORDER_TYPE_BUY)?POSITION_TYPE_BUY:POSITION_TYPE_SELL;
         if(verifySymbol!=legs[verify].symbol || verifyType!=expectedPositionType ||
            !ValidNumber(verifyVolume) || verifyVolume<=0.0 ||
            MathAbs(verifyVolume-legs[verify].volume)>volumeTolerance)
           {
            reason=StringFormat("PORTFOLIO_SCENARIO_POSITION_MUTATED_DURING_CAPTURE ticket=%I64u",
                                legs[verify].ticket);
            ArrayResize(legs,0);
            return(false);
           }
         // Reject a mixed-time inventory if the executable quote changed while
         // the position list was being captured.
         MqlTick verifyTick;
         if(!SymbolInfoTick(legs[verify].symbol,verifyTick) ||
            verifyTick.time_msc<=0 ||
            verifyTick.time_msc!=legs[verify].quoteTimeMsc)
           {
            reason=StringFormat("PORTFOLIO_SCENARIO_QUOTE_CHANGED_DURING_CAPTURE ticket=%I64u",
                                legs[verify].ticket);
            ArrayResize(legs,0);
            return(false);
           }
         double verifyMark=(expectedType==ORDER_TYPE_BUY)?verifyTick.bid:verifyTick.ask;
         double point=SymbolInfoDouble(legs[verify].symbol,SYMBOL_POINT);
         double priceTolerance=MathMax(0.0000000001,point*0.0000001);
         if(!ValidNumber(verifyMark) || verifyMark<=0.0 ||
            MathAbs(verifyMark-legs[verify].liquidationPrice)>priceTolerance)
           {
            reason=StringFormat("PORTFOLIO_SCENARIO_LIQUIDATION_MARK_CHANGED ticket=%I64u",
                                legs[verify].ticket);
            ArrayResize(legs,0);
            return(false);
           }
        }
      double equityAfter=AccountInfoDouble(ACCOUNT_EQUITY);
      double equityTolerance=MathMax(0.01,equity*0.00000001);
      if(PositionsTotal()!=total || OrdersTotal()!=0 ||
         !ValidNumber(equityAfter) || equityAfter<=0.0 ||
         MathAbs(equityAfter-equity)>equityTolerance)
        {
         reason="PORTFOLIO_SCENARIO_SNAPSHOT_CHANGED_DURING_CAPTURE";
         ArrayResize(legs,0);
         return(false);
        }
      capturedAt=TimeCurrent();
      capturedEquity=equityAfter;
      if(capturedAt<=0)
        {
         reason="PORTFOLIO_SCENARIO_CAPTURE_TIME_UNAVAILABLE";
         ArrayResize(legs,0);
         return(false);
        }
      reason="";
      return(true);
     }

   // Converts the broker-reconciled symbol inventory into a timestamp-aligned
   // correlation matrix. Unknown broker metadata or incomplete market history
   // invalidates the result; this remains an observation, not a monetary limit.
   bool              EvaluatePortfolioCorrelation(const SAxSymbolExposure &rows[],
                                                    const ENUM_TIMEFRAMES timeframe,
                                                    const int lookbackBars,
                                                    const int minimumSamples,
                                                    string &symbols[],
                                                    double &correlationMatrix[],
                                                    SAxPortfolioCorrelationSnapshot &snapshot) const
     {
      ArrayResize(symbols,0);
      ArrayResize(correlationMatrix,0);
      snapshot.symbolCount=ArraySize(rows);
      snapshot.minimumSamples=minimumSamples;
      snapshot.lookbackBars=lookbackBars;
      snapshot.latestCommonBar=0;
      snapshot.valid=false;
      snapshot.reason="UNINITIALIZED_PORTFOLIO_CORRELATION";

      int count=ArraySize(rows);
      if(count<1)
        {
         snapshot.reason="EMPTY_RECONCILED_PORTFOLIO";
         return(false);
        }
      if(ArrayResize(symbols,count)!=count)
        {
         snapshot.reason="PORTFOLIO_SYMBOL_ARRAY_ALLOCATION_FAILED";
         return(false);
        }
      for(int i=0;i<count;i++)
        {
         if(!rows[i].metadataKnown || StringLen(rows[i].symbol)==0)
           {
            snapshot.reason=StringFormat("PORTFOLIO_SYMBOL_METADATA_UNKNOWN index=%d",i);
            ArrayResize(symbols,0);
            return(false);
           }
         symbols[i]=rows[i].symbol;
        }

      CPortfolioCorrelationEngine correlationEngine;
      if(!correlationEngine.Evaluate(symbols,timeframe,lookbackBars,minimumSamples,
                                     correlationMatrix,snapshot))
        {
         ArrayResize(correlationMatrix,0);
         return(false);
        }
      return(true);
     }

   // Measures whether a proposed direction would add to or offset the
   // stop-risk-weighted direction of the broker-confirmed open portfolio.
   // This is a signed diagnostic, not a score haircut or entry veto.
   bool              EvaluateCandidateDirectionalCorrelation(
                                      const string candidateSymbol,
                                      const ENUM_AX_DIR candidateDirection,
                                      const ENUM_TIMEFRAMES timeframe,
                                      const int lookbackBars,
                                      const int minimumSamples,
                                      double &directionalAlignment,
                                      double &grossExistingStopRisk,
                                      string &reason) const
     {
      directionalAlignment=0.0;
      grossExistingStopRisk=0.0;
      reason="UNSET";
      if(StringLen(candidateSymbol)==0 ||
         (candidateDirection!=AX_DIR_BUY && candidateDirection!=AX_DIR_SELL))
        {
         reason="INVALID_CANDIDATE_SYMBOL_OR_DIRECTION";
         return(false);
        }

      SAxSymbolExposure rows[];
      SAxCurrencyExposure currencyRows[];
      bool currencyMappingComplete=true;
      if(!ScanPortfolioExposure(rows,currencyRows,currencyMappingComplete,reason))
         return(false);

      int candidateIndex=-1;
      for(int i=0;i<ArraySize(rows);i++)
         if(rows[i].symbol==candidateSymbol)
           {
            candidateIndex=i;
            break;
           }
      if(candidateIndex<0)
        {
         int count=ArraySize(rows);
         if(ArrayResize(rows,count+1)!=count+1)
           {
            reason="CANDIDATE_CORRELATION_UNIVERSE_ALLOCATION_FAILED";
            return(false);
           }
         string profileError="";
         if(!LoadSymbolProfile(candidateSymbol,rows[count],profileError))
           {
            ArrayResize(rows,count);
            reason=profileError;
            return(false);
           }
         rows[count].buyStopRiskMoney=0.0;
         rows[count].sellStopRiskMoney=0.0;
         rows[count].buyPositionCount=0;
         rows[count].sellPositionCount=0;
         rows[count].buyPendingCount=0;
         rows[count].sellPendingCount=0;
         candidateIndex=count;
        }

      string symbols[];
      double matrix[];
      SAxPortfolioCorrelationSnapshot snapshot;
      if(!EvaluatePortfolioCorrelation(rows,timeframe,lookbackBars,minimumSamples,
                                      symbols,matrix,snapshot))
        {
         reason=StringFormat("CANDIDATE_CORRELATION_UNKNOWN: %s",snapshot.reason);
         return(false);
        }

      double candidateSign=(candidateDirection==AX_DIR_BUY)?1.0:-1.0;
      double weightedAlignment=0.0;
      for(int i=0;i<ArraySize(rows);i++)
        {
         double buyRisk=rows[i].buyStopRiskMoney;
         double sellRisk=rows[i].sellStopRiskMoney;
         double grossRisk=buyRisk+sellRisk;
         double netRisk=buyRisk-sellRisk;
         if(!ValidNumber(grossRisk) || !ValidNumber(netRisk) ||
            grossRisk<0.0)
           {
            reason=StringFormat("CANDIDATE_CORRELATION_EXPOSURE_INVALID symbol=%s",rows[i].symbol);
            return(false);
           }
         grossExistingStopRisk+=grossRisk;
         if(grossRisk<=0.0)
            continue;
         int matrixIndex=candidateIndex*ArraySize(rows)+i;
         if(matrixIndex<0 || matrixIndex>=ArraySize(matrix))
           {
            reason="CANDIDATE_CORRELATION_MATRIX_INDEX_INVALID";
            return(false);
           }
         weightedAlignment+=matrix[matrixIndex]*candidateSign*netRisk;
        }
      if(!ValidNumber(grossExistingStopRisk) ||
         !ValidNumber(weightedAlignment))
        {
         reason="CANDIDATE_CORRELATION_AGGREGATE_NONFINITE";
         return(false);
        }
      if(grossExistingStopRisk>0.0)
         directionalAlignment=weightedAlignment/grossExistingStopRisk;
      directionalAlignment=MathMax(-1.0,MathMin(1.0,directionalAlignment));
      reason=(grossExistingStopRisk>0.0)?"MEASURED":"NO_EXISTING_STOP_RISK_EXPOSURE";
      return(true);
     }

   bool              ScanWithBudget(const double hardRiskBudgetMoney,
                                     SAxAccountRiskSnapshot &snapshot) const
     {
      snapshot.equity=AccountInfoDouble(ACCOUNT_EQUITY);
      snapshot.capturedAtMs=0;
      snapshot.maxRiskPercent=0.0;
      snapshot.existingRiskMoney=0.0;
      snapshot.openStopRiskMoney=0.0;
      snapshot.pendingStopRiskMoney=0.0;
      snapshot.existingRiskPercent=0.0;
      snapshot.hardRiskBudgetMoney=0.0;
      snapshot.remainingRiskBudgetMoney=0.0;
      snapshot.positionCount=0;
      snapshot.pendingOrderCount=0;
      snapshot.exposureKnown=false;
      snapshot.failureReason="UNINITIALIZED";

      if(!ValidNumber(snapshot.equity) || snapshot.equity<=0.0)
        {
         snapshot.failureReason="INVALID_ACCOUNT_EQUITY";
         return(false);
        }
      // Zero is valid for an exposure-only scan. It deliberately approves
      // no new risk; callers must use EvaluateMonetary with a positive,
      // independently calculated survival budget before submitting an order.
      if(!ValidNumber(hardRiskBudgetMoney) || hardRiskBudgetMoney<0.0)
        {
         snapshot.failureReason="INVALID_NEGATIVE_OR_NONFINITE_MONETARY_SURVIVAL_BUDGET";
         return(false);
        }
      snapshot.hardRiskBudgetMoney=hardRiskBudgetMoney;

      bool hedging=(AccountInfoInteger(ACCOUNT_MARGIN_MODE)==ACCOUNT_MARGIN_MODE_RETAIL_HEDGING);
      string seenSymbols[];
      int seenCount=0;

      int positions=PositionsTotal();
      for(int i=0;i<positions;i++)
        {
         ulong ticket=PositionGetTicket(i);
         if(ticket==0)
           {
            snapshot.failureReason=StringFormat("POSITION_ENUMERATION_FAILED index=%d",i);
            return(false);
           }
         string symbol=PositionGetString(POSITION_SYMBOL);
         if(!hedging)
           {
            for(int j=0;j<seenCount;j++)
               if(seenSymbols[j]==symbol)
                 {
                  snapshot.failureReason=StringFormat("AMBIGUOUS_NETTING_DUPLICATE_SYMBOL symbol=%s",symbol);
                  return(false);
                 }
            ArrayResize(seenSymbols,seenCount+1);
            seenSymbols[seenCount]=symbol;
            seenCount++;
           }

         double risk=0.0;
         string error="";
         if(!PositionRisk(ticket,risk,error))
           {
            snapshot.failureReason=error;
            return(false);
           }
         snapshot.openStopRiskMoney+=risk;
         snapshot.positionCount++;
        }

      int orders=OrdersTotal();
      for(int i=0;i<orders;i++)
        {
         ulong ticket=OrderGetTicket(i);
         if(ticket==0)
           {
            snapshot.failureReason=StringFormat("PENDING_ORDER_ENUMERATION_FAILED index=%d",i);
            return(false);
           }
         double risk=0.0;
         string error="";
         if(!PendingOrderRisk(ticket,risk,error))
           {
            snapshot.failureReason=error;
            return(false);
           }
         snapshot.pendingStopRiskMoney+=risk;
         snapshot.pendingOrderCount++;
        }

      if(!ValidNumber(snapshot.openStopRiskMoney) || snapshot.openStopRiskMoney<0.0 ||
         !ValidNumber(snapshot.pendingStopRiskMoney) || snapshot.pendingStopRiskMoney<0.0)
        {
         snapshot.failureReason="INVALID_OPEN_OR_PENDING_RISK";
         return(false);
        }
      snapshot.existingRiskMoney=snapshot.openStopRiskMoney+
                                 snapshot.pendingStopRiskMoney;
      if(!ValidNumber(snapshot.existingRiskMoney) || snapshot.existingRiskMoney<0.0)
        {
         snapshot.failureReason="INVALID_AGGREGATE_RISK";
         return(false);
        }
      snapshot.existingRiskPercent=snapshot.existingRiskMoney/snapshot.equity*100.0;
      snapshot.remainingRiskBudgetMoney=MathMax(0.0,
                                         snapshot.hardRiskBudgetMoney-snapshot.existingRiskMoney);
      // Timestamp the completed broker enumeration, not the later HTTP request.
      // This prevents a stale snapshot from being made fresh by serialization.
      static long lastCapturedAtMs=0;
      long capturedAtMs=(long)TimeGMT()*1000+(long)(GetTickCount64()%1000);
      if(capturedAtMs<=lastCapturedAtMs) capturedAtMs=lastCapturedAtMs+1;
      lastCapturedAtMs=capturedAtMs;
      snapshot.capturedAtMs=capturedAtMs;
      snapshot.exposureKnown=true;
      snapshot.failureReason="";
      return(true);
     }

   // Measures broker-confirmed open-position and pending-order stop risk
   // without applying a policy budget. This is an observation API only:
   // zero remaining budget is intentional and cannot authorize an entry.
   bool              ScanExposure(SAxAccountRiskSnapshot &snapshot) const
     {
      return(ScanWithBudget(0.0,snapshot));
     }

   // Observation-only compatibility scan. It never manufactures a
   // percentage-based account budget. Entry approval must receive an
   // independently calculated adaptive monetary survival allowance.
   bool              Scan(SAxAccountRiskSnapshot &snapshot) const
     {
      return(ScanExposure(snapshot));
     }

   // Market execution reserves configured adverse slippage before calculating risk.
   // Pending limits use their exact intended entry. Both routes share all account-risk
   // validation, audit persistence and approval/rejection handling.
   bool Evaluate(const string symbol,const ENUM_AX_DIR direction,const double volume,
                 const double stopPrice,const int maxAdverseSlippagePoints,
                 const double perEntryRiskPercent,SAxAccountRiskDecision &decision,
                 string &reason) const
     {
      ResetDecision(decision,maxAdverseSlippagePoints,0.0);
      reason="";
      SAxAccountRiskSnapshot snapshot;
      bool snapshotKnown=LoadSnapshot(snapshot,decision,reason);

      if(snapshotKnown && reason=="")
        {
         if(direction!=AX_DIR_BUY && direction!=AX_DIR_SELL)
            reason="INVALID_PROPOSED_DIRECTION";
         else
           {
            MqlTick tick;
            double point=SymbolInfoDouble(symbol,SYMBOL_POINT);
            if(!SymbolInfoTick(symbol,tick) || tick.bid<=0.0 || tick.ask<=0.0 || tick.ask<tick.bid)
               reason="PROPOSED_SYMBOL_QUOTE_UNAVAILABLE";
            else if(maxAdverseSlippagePoints<0 || !ValidNumber(point) || point<=0.0)
               reason="INVALID_ADVERSE_SLIPPAGE_ALLOWANCE";
            else
              {
               double slippageBuffer=maxAdverseSlippagePoints*point;
               double entry=(direction==AX_DIR_BUY)?tick.ask+slippageBuffer:tick.bid-slippageBuffer;
               if(!ValidNumber(entry) || entry<=0.0)
                  reason="INVALID_WORST_CASE_ENTRY_PRICE";
               else
                 {
                  decision.worstCaseEntryPrice=entry;
                  EvaluateAtEntry(symbol,direction,volume,entry,stopPrice,perEntryRiskPercent,
                                  false,snapshot,decision,reason);
                 }
              }
           }
        }
      return(FinalizeDecision(decision,reason,"ACCOUNT"));
     }

   // Monetary evaluation path for the adaptive survival-budget migration.
   // It has no per-entry percentage argument and checks only the remaining
   // approved account-currency allowance after broker-confirmed exposure.
   bool              EvaluateMonetaryAtEntry(const string symbol,const ENUM_AX_DIR direction,
                                              const double volume,const double entryPrice,
                                              const double stopPrice,const bool pending,
                                              const SAxAccountRiskSnapshot &snapshot,
                                              SAxAccountRiskDecision &decision,
                                              string &reason) const
     {
      if(direction!=AX_DIR_BUY && direction!=AX_DIR_SELL)
         reason="INVALID_PROPOSED_DIRECTION";
      else if(!ValidNumber(volume) || volume<=0.0 ||
              !ValidNumber(entryPrice) || entryPrice<=0.0 ||
              !ValidNumber(stopPrice) || stopPrice<=0.0)
         reason="INVALID_PROPOSED_VOLUME_OR_PRICE";
      else if(!ValidNumber(snapshot.hardRiskBudgetMoney) ||
              snapshot.hardRiskBudgetMoney<=0.0 ||
              !snapshot.exposureKnown)
         reason="MONETARY_SURVIVAL_BUDGET_OR_EXPOSURE_UNKNOWN";
      else
        {
         bool stopOnLossSide=(direction==AX_DIR_BUY)?(stopPrice<entryPrice):(stopPrice>entryPrice);
         if(!stopOnLossSide)
            reason=pending?"PENDING_LIMIT_STOP_NOT_ON_LOSS_SIDE":"PROPOSED_STOP_NOT_ON_LOSS_SIDE";
         else
           {
            ENUM_ORDER_TYPE orderType=(direction==AX_DIR_BUY)?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
            string calcError="";
            if(!CalculateStopRisk(orderType,symbol,volume,entryPrice,stopPrice,pending,
                                  decision.proposedRiskMoney,calcError))
              {
               reason="PROPOSED_ORDER_RISK_UNKNOWN";
               decision.calculationError=calcError;
              }
            else if(snapshot.existingRiskMoney>snapshot.hardRiskBudgetMoney+0.01)
               reason="EXISTING_ACCOUNT_RISK_EXCEEDS_SURVIVAL_BUDGET";
            else if(decision.proposedRiskMoney>
                    snapshot.remainingRiskBudgetMoney+0.01)
               reason="PROPOSED_ORDER_EXCEEDS_REMAINING_SURVIVAL_BUDGET";
           }
        }
      return(reason=="");
     }

   bool              EvaluateMonetary(const string symbol,const ENUM_AX_DIR direction,
                                      const double volume,const double stopPrice,
                                      const int maxAdverseSlippagePoints,
                                      const double survivalRiskBudgetMoney,
                                      SAxAccountRiskDecision &decision,
                                      string &reason) const
     {
      ResetDecision(decision,maxAdverseSlippagePoints,0.0);
      reason="";
      SAxAccountRiskSnapshot snapshot;
      bool snapshotKnown=ScanWithBudget(survivalRiskBudgetMoney,snapshot);
      if(!snapshotKnown)
        {
         reason="EXISTING_EXPOSURE_OR_SURVIVAL_BUDGET_UNKNOWN";
         decision.calculationError=snapshot.failureReason;
        }
      else
        {
         decision.equity=snapshot.equity;
         decision.existingRiskMoney=snapshot.existingRiskMoney;
         decision.existingRiskPercent=snapshot.existingRiskPercent;
         decision.remainingRiskBudgetMoney=snapshot.remainingRiskBudgetMoney;
         decision.positionCount=snapshot.positionCount;
         decision.pendingOrderCount=snapshot.pendingOrderCount;
         MqlTick tick;
         double point=SymbolInfoDouble(symbol,SYMBOL_POINT);
         if(direction!=AX_DIR_BUY && direction!=AX_DIR_SELL)
            reason="INVALID_PROPOSED_DIRECTION";
         else if(!SymbolInfoTick(symbol,tick) || tick.bid<=0.0 || tick.ask<=0.0 || tick.ask<tick.bid)
            reason="PROPOSED_SYMBOL_QUOTE_UNAVAILABLE";
         else if(maxAdverseSlippagePoints<0 || !ValidNumber(point) || point<=0.0)
            reason="INVALID_ADVERSE_SLIPPAGE_ALLOWANCE";
         else
           {
            double buffer=maxAdverseSlippagePoints*point;
            double entry=(direction==AX_DIR_BUY)?tick.ask+buffer:tick.bid-buffer;
            if(!ValidNumber(entry) || entry<=0.0)
               reason="INVALID_WORST_CASE_ENTRY_PRICE";
            else
              {
               decision.worstCaseEntryPrice=entry;
               EvaluateMonetaryAtEntry(symbol,direction,volume,entry,stopPrice,false,
                                       snapshot,decision,reason);
              }
           }
        }
      return(FinalizeDecision(decision,reason,"MONETARY ACCOUNT"));
     }

   // Same monetary approval path, with cross-terminal reservations deducted
   // from the account-currency allowance before the proposed order is evaluated.
   // The reservation total must come from a fresh authenticated coordinator snapshot.
   bool              EvaluateMonetaryWithReservations(
                                      const string symbol,const ENUM_AX_DIR direction,
                                      const double volume,const double stopPrice,
                                      const int maxAdverseSlippagePoints,
                                      const double survivalRiskBudgetMoney,
                                      const double reservedRiskMoney,
                                      SAxAccountRiskDecision &decision,
                                      string &reason) const
     {
      ResetDecision(decision,maxAdverseSlippagePoints,0.0);
      reason="";
      if(!ValidNumber(reservedRiskMoney) || reservedRiskMoney<0.0)
        {
         reason="CROSS_TERMINAL_RESERVED_RISK_UNKNOWN_OR_INVALID";
         return(FinalizeDecision(decision,reason,"MONETARY DISTRIBUTED ACCOUNT"));
        }
      SAxAccountRiskSnapshot snapshot;
      if(!ScanWithBudget(survivalRiskBudgetMoney,snapshot))
        {
         reason="EXISTING_EXPOSURE_OR_SURVIVAL_BUDGET_UNKNOWN";
         decision.calculationError=snapshot.failureReason;
        }
      else
        {
         decision.equity=snapshot.equity;
         decision.existingRiskMoney=snapshot.existingRiskMoney+reservedRiskMoney;
         decision.existingRiskPercent=decision.existingRiskMoney/snapshot.equity*100.0;
         decision.remainingRiskBudgetMoney=MathMax(0.0,
            snapshot.remainingRiskBudgetMoney-reservedRiskMoney);
         decision.positionCount=snapshot.positionCount;
         decision.pendingOrderCount=snapshot.pendingOrderCount;
         snapshot.existingRiskMoney=decision.existingRiskMoney;
         snapshot.remainingRiskBudgetMoney=decision.remainingRiskBudgetMoney;
         MqlTick tick;
         double point=SymbolInfoDouble(symbol,SYMBOL_POINT);
         if(direction!=AX_DIR_BUY && direction!=AX_DIR_SELL)
            reason="INVALID_PROPOSED_DIRECTION";
         else if(!SymbolInfoTick(symbol,tick) || tick.bid<=0.0 ||
                 tick.ask<=0.0 || tick.ask<tick.bid)
            reason="PROPOSED_SYMBOL_QUOTE_UNAVAILABLE";
         else if(maxAdverseSlippagePoints<0 || !ValidNumber(point) || point<=0.0)
            reason="INVALID_ADVERSE_SLIPPAGE_ALLOWANCE";
         else
           {
            double buffer=maxAdverseSlippagePoints*point;
            double entry=(direction==AX_DIR_BUY)?tick.ask+buffer:tick.bid-buffer;
            if(!ValidNumber(entry) || entry<=0.0)
               reason="INVALID_WORST_CASE_ENTRY_PRICE";
            else
              {
               decision.worstCaseEntryPrice=entry;
               EvaluateMonetaryAtEntry(symbol,direction,volume,entry,stopPrice,false,
                                       snapshot,decision,reason);
              }
           }
        }
      return(FinalizeDecision(decision,reason,"MONETARY DISTRIBUTED ACCOUNT"));
     }

   bool              EvaluatePendingMonetary(const string symbol,const ENUM_AX_DIR direction,
                                             const double volume,const double limitPrice,
                                             const double stopPrice,
                                             const double survivalRiskBudgetMoney,
                                             SAxAccountRiskDecision &decision,
                                             string &reason) const
     {
      ResetDecision(decision,0,limitPrice);
      reason="";
      SAxAccountRiskSnapshot snapshot;
      if(!ScanWithBudget(survivalRiskBudgetMoney,snapshot))
        {
         reason="EXISTING_EXPOSURE_OR_SURVIVAL_BUDGET_UNKNOWN";
         decision.calculationError=snapshot.failureReason;
        }
      else
        {
         decision.equity=snapshot.equity;
         decision.existingRiskMoney=snapshot.existingRiskMoney;
         decision.existingRiskPercent=snapshot.existingRiskPercent;
         decision.remainingRiskBudgetMoney=snapshot.remainingRiskBudgetMoney;
         decision.positionCount=snapshot.positionCount;
         decision.pendingOrderCount=snapshot.pendingOrderCount;
         EvaluateMonetaryAtEntry(symbol,direction,volume,limitPrice,stopPrice,true,
                                 snapshot,decision,reason);
        }
      return(FinalizeDecision(decision,reason,"PENDING MONETARY"));
     }

   // Passive limit risk is valued at the exact intended entry, not at the live
   // bid/ask plus market-order slippage allowance.
   bool EvaluatePendingLimit(const string symbol,const ENUM_AX_DIR direction,
                             const double volume,const double limitPrice,
                             const double stopPrice,const double perEntryRiskPercent,
                             SAxAccountRiskDecision &decision,string &reason) const
     {
      ResetDecision(decision,0,limitPrice);
      reason="";
      SAxAccountRiskSnapshot snapshot;
      bool snapshotKnown=LoadSnapshot(snapshot,decision,reason);
      if(snapshotKnown && reason=="")
         EvaluateAtEntry(symbol,direction,volume,limitPrice,stopPrice,perEntryRiskPercent,
                         true,snapshot,decision,reason);
      return(FinalizeDecision(decision,reason,"PENDING LIMIT"));
     }

  };
//+------------------------------------------------------------------+

// Terminal-local account mutex. It serializes risk scan -> order submission ->
// broker-confirmed post-fill scan across EA instances in ONE MT5 terminal.
// MT5 terminal global variables are not shared across separate terminals/devices.
class CAccountRiskCoordinator
  {
private:
   string m_lockName;
   double m_ownerToken;
   bool   m_initialized;
   bool   m_owned;

public:
                     CAccountRiskCoordinator(void)
     {
      m_lockName="";
      m_ownerToken=0.0;
      m_initialized=false;
      m_owned=false;
     }

   bool              Init(void)
     {
      long login=AccountInfoInteger(ACCOUNT_LOGIN);
      string server=AccountInfoString(ACCOUNT_SERVER);
      if(login<=0 || StringLen(server)==0)
         return(false);

      long serverHash=0;
      for(int i=0;i<StringLen(server);i++)
         serverHash=(serverHash*31+(long)StringGetCharacter(server,i))%1000000007;
      m_lockName=StringFormat("AXFDX_RISK_LOCK_%I64d_%I64d",login,serverHash);

      // GlobalVariableTemp creates the zero-valued mutex once. If it already
      // exists, it leaves the active value untouched. Never reset a live lock.
      ResetLastError();
      if(!GlobalVariableTemp(m_lockName))
        {
         PrintFormat("FLIPDEMON COORDINATION ERROR: mutex initialization failed name=%s error=%d",
                     m_lockName,GetLastError());
         return(false);
        }

      // Preserve the complete signed chart identity. MathAbs() would map
      // distinct positive and negative chart IDs to the same owner token.
      long chart=ChartID();
      m_ownerToken=(double)chart;
      if(!MathIsValidNumber(m_ownerToken) || m_ownerToken==0.0)
         return(false);

      m_initialized=true;
      return(true);
     }

   bool              TryAcquire(void)
     {
      if(!m_initialized || m_owned)
         return(false);

      // Atomic compare-and-set: only one EA instance in this terminal can
      // transition the shared account mutex from 0 (free) to its chart token.
      ResetLastError();
      if(!GlobalVariableSetOnCondition(m_lockName,m_ownerToken,0.0))
        {
         if(GetLastError()!=0)
            PrintFormat("FLIPDEMON COORDINATION: account mutex unavailable or busy name=%s error=%d",
                        m_lockName,GetLastError());
         return(false);
        }
      m_owned=true;
      return(true);
     }

   bool              Release(void)
     {
      if(!m_owned)
         return(true);

      // Never clear a mutex that no longer carries this instance's ownership token.
      ResetLastError();
      if(!GlobalVariableSetOnCondition(m_lockName,0.0,m_ownerToken))
        {
         PrintFormat("FLIPDEMON COORDINATION ERROR: mutex ownership changed; refusing unsafe release name=%s error=%d",
                     m_lockName,GetLastError());
         return(false);
        }
      m_owned=false;
      return(true);
     }

   bool              IsOwned(void) const { return(m_owned); }
  };

#endif // AX_ACCOUNTRISKCALCULATOR_MQH
