//+------------------------------------------------------------------+
//| MultiSymbolBrokerPreflight.mqh                                   |
//| Deterministic, symbol-owned broker checks before portfolio send. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MULTISYMBOL_BROKER_PREFLIGHT_MQH
#define AX_MULTISYMBOL_BROKER_PREFLIGHT_MQH

class CMultiSymbolBrokerPreflight
  {
private:
   bool Fail(const string code,const string detail,string &reason) const
     {
      reason=code+":"+detail;
      return(false);
     }

   bool IsAlignedToStep(const double value,const double step) const
     {
      if(step<=0.0 || value<=0.0) return(false);
      double units=value/step;
      return(MathAbs(units-MathRound(units))<=0.000001);
     }

public:
   bool ValidateMarketEntry(const string symbol,const ENUM_AX_DIR direction,
                            const double volume,const double stopLoss,
                            const double takeProfit,const int deviationPoints,
                            const int maxQuoteAgeSeconds,string &reason) const
     {
      reason="";
      if(symbol=="" || (direction!=AX_DIR_BUY && direction!=AX_DIR_SELL) ||
         !MathIsValidNumber(volume) || volume<=0.0 ||
         !MathIsValidNumber(stopLoss) || stopLoss<=0.0 ||
         !MathIsValidNumber(takeProfit) || takeProfit<=0.0 ||
         deviationPoints<0 || maxQuoteAgeSeconds<=0)
         return(Fail("INVALID_PREFLIGHT_INPUT",symbol,reason));

      if(!TerminalInfoInteger(TERMINAL_CONNECTED) ||
         !TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) ||
         !MQLInfoInteger(MQL_TRADE_ALLOWED) ||
         !AccountInfoInteger(ACCOUNT_TRADE_ALLOWED))
         return(Fail("TRADING_PERMISSION_UNAVAILABLE",symbol,reason));

      if(!SymbolSelect(symbol,true))
         return(Fail("SYMBOL_SELECT_FAILED",symbol,reason));

      long tradeMode=SymbolInfoInteger(symbol,SYMBOL_TRADE_MODE);
      if(tradeMode==SYMBOL_TRADE_MODE_DISABLED ||
         tradeMode==SYMBOL_TRADE_MODE_CLOSEONLY ||
         (tradeMode==SYMBOL_TRADE_MODE_LONGONLY && direction!=AX_DIR_BUY) ||
         (tradeMode==SYMBOL_TRADE_MODE_SHORTONLY && direction!=AX_DIR_SELL))
         return(Fail("SYMBOL_DIRECTION_NOT_TRADABLE",symbol,reason));

      MqlTick tick;
      if(!SymbolInfoTick(symbol,tick) || tick.bid<=0.0 || tick.ask<=0.0 ||
         tick.ask<tick.bid || tick.time<=0)
         return(Fail("SYMBOL_QUOTE_MISSING_OR_INVALID",symbol,reason));
      datetime quoteClock=TimeTradeServer();
      if(quoteClock<=0) quoteClock=TimeCurrent();
      if(quoteClock<=0 || tick.time>quoteClock ||
         (quoteClock-tick.time)>maxQuoteAgeSeconds)
         return(Fail("SYMBOL_QUOTE_STALE_OR_FUTURE_DATED",symbol,reason));

      double point=SymbolInfoDouble(symbol,SYMBOL_POINT);
      double tickSize=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
      double volumeMin=SymbolInfoDouble(symbol,SYMBOL_VOLUME_MIN);
      double volumeMax=SymbolInfoDouble(symbol,SYMBOL_VOLUME_MAX);
      double volumeStep=SymbolInfoDouble(symbol,SYMBOL_VOLUME_STEP);
      if(point<=0.0 || tickSize<=0.0 || volumeMin<=0.0 ||
         volumeMax<volumeMin || volumeStep<=0.0)
         return(Fail("BROKER_SYMBOL_SPECIFICATION_INVALID",symbol,reason));

      if(volume<volumeMin-0.00000001 || volume>volumeMax+0.00000001 ||
         !IsAlignedToStep(volume,volumeStep))
         return(Fail("VOLUME_OUTSIDE_BROKER_RULES",symbol,reason));

      double entry=(direction==AX_DIR_BUY)?tick.ask:tick.bid;
      double stopDistance=(double)SymbolInfoInteger(symbol,SYMBOL_TRADE_STOPS_LEVEL)*point;
      double tolerance=tickSize*0.25;
      if(MathAbs(stopLoss/tickSize-MathRound(stopLoss/tickSize))*tickSize>tolerance ||
         MathAbs(takeProfit/tickSize-MathRound(takeProfit/tickSize))*tickSize>tolerance)
         return(Fail("PROTECTIVE_PRICE_NOT_TICK_ALIGNED",symbol,reason));

      if(direction==AX_DIR_BUY)
        {
         if(stopLoss>=tick.bid || takeProfit<=tick.ask ||
            tick.bid-stopLoss+ tolerance<stopDistance ||
            takeProfit-tick.ask+ tolerance<stopDistance)
            return(Fail("BUY_PROTECTIVE_LEVEL_GEOMETRY_INVALID",symbol,reason));
        }
      else
        {
         if(stopLoss<=tick.ask || takeProfit>=tick.bid ||
            stopLoss-tick.ask+ tolerance<stopDistance ||
            tick.bid-takeProfit+ tolerance<stopDistance)
            return(Fail("SELL_PROTECTIVE_LEVEL_GEOMETRY_INVALID",symbol,reason));
        }

      double requiredMargin=0.0;
      ENUM_ORDER_TYPE orderType=(direction==AX_DIR_BUY)?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
      if(!OrderCalcMargin(orderType,symbol,volume,entry,requiredMargin) ||
         !MathIsValidNumber(requiredMargin) || requiredMargin<0.0)
         return(Fail("ORDER_MARGIN_CALCULATION_FAILED",symbol,reason));
      double freeMargin=AccountInfoDouble(ACCOUNT_MARGIN_FREE);
      if(!MathIsValidNumber(freeMargin) || freeMargin<0.0 ||
         requiredMargin>freeMargin+0.00000001)
         return(Fail("INSUFFICIENT_FREE_MARGIN",symbol,reason));

      reason="BROKER_PREFLIGHT_PASSED";
      return(true);
     }
  };

#endif // AX_MULTISYMBOL_BROKER_PREFLIGHT_MQH
