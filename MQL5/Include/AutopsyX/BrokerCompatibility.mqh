//+------------------------------------------------------------------+
//|                                         BrokerCompatibility.mqh  |
//|  Runtime broker/account capability snapshot for AUTOPSY X       |
//|  Metadata-driven: never guesses broker account labels or scaling. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_BROKERCOMPATIBILITY_MQH
#define AX_BROKERCOMPATIBILITY_MQH

enum ENUM_AX_ACCOUNT_MODEL
  {
   AX_ACCOUNT_MODEL_UNKNOWN = 0,
   AX_ACCOUNT_MODEL_NETTING,
   AX_ACCOUNT_MODEL_EXCHANGE,
   AX_ACCOUNT_MODEL_HEDGING
  };

enum ENUM_AX_ACCOUNT_ENVIRONMENT
  {
   AX_ACCOUNT_ENV_UNKNOWN = 0,
   AX_ACCOUNT_ENV_DEMO,
   AX_ACCOUNT_ENV_REAL,
   AX_ACCOUNT_ENV_CONTEST
  };

enum ENUM_AX_CAPABILITY_STATE
  {
   AX_CAPABILITY_UNKNOWN = 0,
   AX_CAPABILITY_SUPPORTED,
   AX_CAPABILITY_UNSUPPORTED
  };

enum ENUM_AX_MARKET_CLASS
  {
   AX_MARKET_CLASS_UNKNOWN = 0,
   AX_MARKET_CLASS_FOREX,
   AX_MARKET_CLASS_METALS,
   AX_MARKET_CLASS_CRYPTO,
   AX_MARKET_CLASS_STOCK_INDEX,
   AX_MARKET_CLASS_SYNTHETIC_INDEX
  };

struct SAxBrokerCompatibilitySnapshot
  {
   string brokerCompany;
   string tradeServer;
   string accountCurrency;
   string symbol;
   ENUM_AX_MARKET_CLASS marketClass;
   string marketClassReason;
   string accountProfile;
   ENUM_AX_ACCOUNT_MODEL accountModel;
   ENUM_AX_ACCOUNT_ENVIRONMENT accountEnvironment;
   ENUM_AX_CAPABILITY_STATE marketOrderCapability;
   ENUM_AX_CAPABILITY_STATE positionManagementCapability;
   string positionManagementReason;
   long accountLeverage;
   long marginStopoutMode;
   double marginStopoutCall;
   double marginStopoutLevel;
   bool accountTradeAllowed;
   bool expertTradeAllowed;
   bool symbolSelected;
   bool symbolMetadataValid;
   bool quoteAvailable;
   long symbolTradeMode;
   long symbolExecutionMode;
   long symbolFillingFlags;
   long symbolOrderFlags;
   long symbolSwapMode;
   long symbolCalculationMode;
   long symbolStopsLevelPoints;
   long symbolFreezeLevelPoints;
   string symbolPath;
   string symbolDescription;
   string baseCurrency;
   string profitCurrency;
   string marginCurrency;
   double initialMarginPerLot;
   double maintenanceMarginPerLot;
   double point;
   double tickSize;
   double tickValue;
   double tickValueProfit;
   double tickValueLoss;
   double contractSize;
   double volumeMinimum;
   double volumeMaximum;
   double volumeStep;
   double volumeLimit;
   double bid;
   double ask;
   double spreadPoints;
   string accountProfileReason;
   string validationReason;
  };

class CBrokerCompatibility
  {
private:
   void ResetSnapshot(SAxBrokerCompatibilitySnapshot &out) const
     {
      out.brokerCompany="";
      out.tradeServer="";
      out.accountCurrency="";
      out.symbol="";
      out.marketClass=AX_MARKET_CLASS_UNKNOWN;
      out.marketClassReason="NOT_CLASSIFIED";
      out.accountProfile="UNKNOWN_BROKER_DEFINED";
      out.accountModel=AX_ACCOUNT_MODEL_UNKNOWN;
      out.accountEnvironment=AX_ACCOUNT_ENV_UNKNOWN;
      out.marketOrderCapability=AX_CAPABILITY_UNKNOWN;
      out.positionManagementCapability=AX_CAPABILITY_UNKNOWN;
      out.positionManagementReason="ACCOUNT_MARGIN_MODEL_NOT_VERIFIED";
      out.accountLeverage=0;
      out.marginStopoutMode=0;
      out.marginStopoutCall=0.0;
      out.marginStopoutLevel=0.0;
      out.accountTradeAllowed=false;
      out.expertTradeAllowed=false;
      out.symbolSelected=false;
      out.symbolMetadataValid=false;
      out.quoteAvailable=false;
      out.symbolTradeMode=-1;
      out.symbolExecutionMode=-1;
      out.symbolFillingFlags=0;
      out.symbolOrderFlags=0;
      out.symbolSwapMode=-1;
      out.symbolCalculationMode=-1;
      out.symbolStopsLevelPoints=0;
      out.symbolFreezeLevelPoints=0;
      out.symbolPath="";
      out.symbolDescription="";
      out.baseCurrency="";
      out.profitCurrency="";
      out.marginCurrency="";
      out.initialMarginPerLot=0.0;
      out.maintenanceMarginPerLot=0.0;
      out.point=0.0;
      out.tickSize=0.0;
      out.tickValue=0.0;
      out.tickValueProfit=0.0;
      out.tickValueLoss=0.0;
      out.contractSize=0.0;
      out.volumeMinimum=0.0;
      out.volumeMaximum=0.0;
      out.volumeStep=0.0;
      out.volumeLimit=0.0;
      out.bid=0.0;
      out.ask=0.0;
      out.spreadPoints=0.0;
      out.accountProfileReason="MT5 does not expose a reliable universal Pro/ECN/Raw/Cent account-type field";
      out.validationReason="";
     }

   void CaptureAccount(SAxBrokerCompatibilitySnapshot &out) const
     {
      out.brokerCompany=AccountInfoString(ACCOUNT_COMPANY);
      out.tradeServer=AccountInfoString(ACCOUNT_SERVER);
      out.accountCurrency=AccountInfoString(ACCOUNT_CURRENCY);
      out.accountLeverage=AccountInfoInteger(ACCOUNT_LEVERAGE);
      out.marginStopoutMode=AccountInfoInteger(ACCOUNT_MARGIN_SO_MODE);
      out.marginStopoutCall=AccountInfoDouble(ACCOUNT_MARGIN_SO_CALL);
      out.marginStopoutLevel=AccountInfoDouble(ACCOUNT_MARGIN_SO_SO);
      out.accountTradeAllowed=(AccountInfoInteger(ACCOUNT_TRADE_ALLOWED)!=0);
      out.expertTradeAllowed=(AccountInfoInteger(ACCOUNT_TRADE_EXPERT)!=0);

      long marginMode=AccountInfoInteger(ACCOUNT_MARGIN_MODE);
      if(marginMode==ACCOUNT_MARGIN_MODE_RETAIL_NETTING)
        {
         out.accountModel=AX_ACCOUNT_MODEL_NETTING;
         out.positionManagementCapability=AX_CAPABILITY_SUPPORTED;
         out.positionManagementReason="NETTING_LIFECYCLE_SUPPORTED";
        }
      else if(marginMode==ACCOUNT_MARGIN_MODE_EXCHANGE)
        {
         out.accountModel=AX_ACCOUNT_MODEL_EXCHANGE;
         out.positionManagementCapability=AX_CAPABILITY_UNSUPPORTED;
         out.positionManagementReason="EXCHANGE_POSITION_LIFECYCLE_NOT_YET_VALIDATED";
        }
      else if(marginMode==ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
        {
         // The EA now owns hedging tickets by POSITION_IDENTIFIER, persists
         // symbol-partitioned campaign and full-close state, and manages every
         // ticket from the portfolio timer. Broker preflight still validates
         // each symbol before any order is sent.
         out.accountModel=AX_ACCOUNT_MODEL_HEDGING;
         out.positionManagementCapability=AX_CAPABILITY_SUPPORTED;
         out.positionManagementReason="HEDGING_TICKET_LIFECYCLE_ACTIVE";
        }

      long tradeMode=AccountInfoInteger(ACCOUNT_TRADE_MODE);
      if(tradeMode==ACCOUNT_TRADE_MODE_DEMO)
         out.accountEnvironment=AX_ACCOUNT_ENV_DEMO;
      else if(tradeMode==ACCOUNT_TRADE_MODE_REAL)
         out.accountEnvironment=AX_ACCOUNT_ENV_REAL;
      else if(tradeMode==ACCOUNT_TRADE_MODE_CONTEST)
         out.accountEnvironment=AX_ACCOUNT_ENV_CONTEST;
     }

   bool HasMarketToken(const string identity,const string token) const
     {
      return(StringFind(identity,token)>=0);
     }

   void ClassifyMarket(const string symbol,SAxBrokerCompatibilitySnapshot &out) const
     {
      string identity=out.symbolPath+" "+out.symbolDescription+" "+symbol+" "+
                      out.baseCurrency+" "+out.profitCurrency;
      StringToLower(identity);

      // Synthetic products are identified before generic index/CFD rules.
      if(HasMarketToken(identity,"volatility") ||
         HasMarketToken(identity,"boom") ||
         HasMarketToken(identity,"crash") ||
         HasMarketToken(identity,"step index") ||
         HasMarketToken(identity,"jump") ||
         HasMarketToken(identity,"range break") ||
         HasMarketToken(identity,"drift switch"))
        {
         out.marketClass=AX_MARKET_CLASS_SYNTHETIC_INDEX;
         out.marketClassReason="BROKER_SYMBOL_PATH_OR_DESCRIPTION_SYNTHETIC_KEYWORD";
         return;
        }

      // Prefer explicit base-currency metadata. Ticker checks are anchored
      // to the start of the broker symbol to avoid matching ordinary words.
      string symbolIdentity=symbol;
      string baseIdentity=out.baseCurrency;
      StringToUpper(symbolIdentity);
      StringToUpper(baseIdentity);
      bool cryptoBase=(baseIdentity=="BTC" || baseIdentity=="ETH" ||
                       baseIdentity=="XRP" || baseIdentity=="SOL" ||
                       baseIdentity=="BNB" || baseIdentity=="ADA" ||
                       baseIdentity=="DOGE" || baseIdentity=="LTC" ||
                       baseIdentity=="DOT" || baseIdentity=="AVAX" ||
                       baseIdentity=="LINK" || baseIdentity=="BCH" ||
                       baseIdentity=="XLM" || baseIdentity=="TRX" ||
                       baseIdentity=="TON");
      bool cryptoName=(HasMarketToken(identity,"bitcoin") ||
                       HasMarketToken(identity,"ethereum") ||
                       HasMarketToken(identity,"solana") ||
                       HasMarketToken(identity,"ripple") ||
                       HasMarketToken(identity,"dogecoin") ||
                       HasMarketToken(identity,"litecoin") ||
                       HasMarketToken(identity,"cryptocurrency"));
      bool cryptoTicker=(StringFind(symbolIdentity,"BTC")==0 ||
                         StringFind(symbolIdentity,"ETH")==0 ||
                         StringFind(symbolIdentity,"XRP")==0 ||
                         StringFind(symbolIdentity,"SOL")==0 ||
                         StringFind(symbolIdentity,"BNB")==0 ||
                         StringFind(symbolIdentity,"ADA")==0 ||
                         StringFind(symbolIdentity,"DOGE")==0 ||
                         StringFind(symbolIdentity,"LTC")==0 ||
                         StringFind(symbolIdentity,"DOT")==0 ||
                         StringFind(symbolIdentity,"AVAX")==0 ||
                         StringFind(symbolIdentity,"LINK")==0 ||
                         StringFind(symbolIdentity,"BCH")==0 ||
                         StringFind(symbolIdentity,"XLM")==0 ||
                         StringFind(symbolIdentity,"TRX")==0 ||
                         StringFind(symbolIdentity,"TON")==0);
      if(cryptoBase || cryptoName || cryptoTicker)
        {
         out.marketClass=AX_MARKET_CLASS_CRYPTO;
         out.marketClassReason="CRYPTO_BASE_CURRENCY_SYMBOL_PREFIX_OR_DESCRIPTION";
         return;
        }

      if(out.baseCurrency=="XAU" || out.baseCurrency=="XAG" ||
         out.baseCurrency=="XPT" || out.baseCurrency=="XPD" ||
         HasMarketToken(identity,"gold") || HasMarketToken(identity,"silver") ||
         HasMarketToken(identity,"platinum") || HasMarketToken(identity,"palladium"))
        {
         out.marketClass=AX_MARKET_CLASS_METALS;
         out.marketClassReason="METAL_BASE_CURRENCY_OR_SYMBOL_DESCRIPTION";
         return;
        }

      if(HasMarketToken(identity,"nas100") || HasMarketToken(identity,"ustec") ||
         HasMarketToken(identity,"us100") || HasMarketToken(identity,"spx500") ||
         HasMarketToken(identity,"us500") || HasMarketToken(identity,"us30") ||
         HasMarketToken(identity,"dj30") || HasMarketToken(identity,"dow") ||
         HasMarketToken(identity,"ger40") || HasMarketToken(identity,"de40") ||
         HasMarketToken(identity,"dax") || HasMarketToken(identity,"uk100") ||
         HasMarketToken(identity,"ftse") || HasMarketToken(identity,"jp225") ||
         HasMarketToken(identity,"nikkei") || HasMarketToken(identity,"aus200") ||
         HasMarketToken(identity,"hk50") || HasMarketToken(identity,"china50") ||
         HasMarketToken(identity,"eu50") || HasMarketToken(identity,"stoxx50") ||
         HasMarketToken(identity,"fra40") || HasMarketToken(identity,"cac40") ||
         out.symbolCalculationMode==SYMBOL_CALC_MODE_CFDINDEX)
        {
         out.marketClass=AX_MARKET_CLASS_STOCK_INDEX;
         out.marketClassReason="INDEX_SYMBOL_METADATA_OR_CFD_INDEX_CALCULATION_MODE";
         return;
        }

      if(out.symbolCalculationMode==SYMBOL_CALC_MODE_FOREX ||
         out.symbolCalculationMode==SYMBOL_CALC_MODE_FOREX_NO_LEVERAGE)
        {
         out.marketClass=AX_MARKET_CLASS_FOREX;
         out.marketClassReason="BROKER_FOREX_CALCULATION_MODE";
         return;
        }

      out.marketClass=AX_MARKET_CLASS_UNKNOWN;
      out.marketClassReason="INSUFFICIENT_METADATA_FOR_SAFE_ASSET_CLASSIFICATION";
     }

   bool CaptureSymbol(const string symbol,SAxBrokerCompatibilitySnapshot &out) const
     {
      out.symbol=symbol;
      out.symbolSelected=SymbolSelect(symbol,true);
      if(!out.symbolSelected)
        {
         out.validationReason="SYMBOL_SELECT_FAILED";
         return(false);
        }

      out.symbolTradeMode=SymbolInfoInteger(symbol,SYMBOL_TRADE_MODE);
      out.symbolExecutionMode=SymbolInfoInteger(symbol,SYMBOL_TRADE_EXEMODE);
      out.symbolFillingFlags=SymbolInfoInteger(symbol,SYMBOL_FILLING_MODE);
      out.symbolOrderFlags=SymbolInfoInteger(symbol,SYMBOL_ORDER_MODE);
      out.symbolSwapMode=SymbolInfoInteger(symbol,SYMBOL_SWAP_MODE);
      out.symbolCalculationMode=SymbolInfoInteger(symbol,SYMBOL_TRADE_CALC_MODE);
      out.symbolStopsLevelPoints=SymbolInfoInteger(symbol,SYMBOL_TRADE_STOPS_LEVEL);
      out.symbolFreezeLevelPoints=SymbolInfoInteger(symbol,SYMBOL_TRADE_FREEZE_LEVEL);
      out.symbolPath=SymbolInfoString(symbol,SYMBOL_PATH);
      out.symbolDescription=SymbolInfoString(symbol,SYMBOL_DESCRIPTION);
      out.baseCurrency=SymbolInfoString(symbol,SYMBOL_CURRENCY_BASE);
      out.profitCurrency=SymbolInfoString(symbol,SYMBOL_CURRENCY_PROFIT);
      out.marginCurrency=SymbolInfoString(symbol,SYMBOL_CURRENCY_MARGIN);
      out.initialMarginPerLot=SymbolInfoDouble(symbol,SYMBOL_MARGIN_INITIAL);
      out.maintenanceMarginPerLot=SymbolInfoDouble(symbol,SYMBOL_MARGIN_MAINTENANCE);
      out.point=SymbolInfoDouble(symbol,SYMBOL_POINT);
      out.tickSize=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
      out.tickValue=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_VALUE);
      out.tickValueProfit=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_VALUE_PROFIT);
      out.tickValueLoss=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_VALUE_LOSS);
      out.contractSize=SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE);
      out.volumeMinimum=SymbolInfoDouble(symbol,SYMBOL_VOLUME_MIN);
      out.volumeMaximum=SymbolInfoDouble(symbol,SYMBOL_VOLUME_MAX);
      out.volumeStep=SymbolInfoDouble(symbol,SYMBOL_VOLUME_STEP);
      out.volumeLimit=SymbolInfoDouble(symbol,SYMBOL_VOLUME_LIMIT);

      MqlTick quote;
      if(SymbolInfoTick(symbol,quote) && quote.bid>0.0 && quote.ask>=quote.bid)
        {
         out.quoteAvailable=true;
         out.bid=quote.bid;
         out.ask=quote.ask;
         if(out.point>0.0)
            out.spreadPoints=(quote.ask-quote.bid)/out.point;
        }

      if(out.symbolTradeMode==SYMBOL_TRADE_MODE_DISABLED ||
         out.symbolTradeMode==SYMBOL_TRADE_MODE_CLOSEONLY ||
         (out.symbolOrderFlags & SYMBOL_ORDER_MARKET)==0)
         out.marketOrderCapability=AX_CAPABILITY_UNSUPPORTED;
      else
         out.marketOrderCapability=AX_CAPABILITY_SUPPORTED;

      bool coreValid=
         MathIsValidNumber(out.point) && out.point>0.0 &&
         MathIsValidNumber(out.tickSize) && out.tickSize>0.0 &&
         MathIsValidNumber(out.contractSize) && out.contractSize>0.0 &&
         MathIsValidNumber(out.volumeMinimum) && out.volumeMinimum>0.0 &&
         MathIsValidNumber(out.volumeMaximum) && out.volumeMaximum>=out.volumeMinimum &&
         MathIsValidNumber(out.volumeStep) && out.volumeStep>0.0 &&
         MathIsValidNumber(out.volumeLimit) && out.volumeLimit>=0.0;
      ClassifyMarket(symbol,out);
      out.symbolMetadataValid=coreValid;
      if(!coreValid)
        {
         out.validationReason="INVALID_OR_INCOMPLETE_SYMBOL_CONTRACT_METADATA";
         return(false);
        }
      return(true);
     }

public:
   bool CaptureAccountOnly(SAxBrokerCompatibilitySnapshot &out) const
     {
      ResetSnapshot(out);
      CaptureAccount(out);
      if(out.accountCurrency=="")
        {
         out.validationReason="ACCOUNT_CURRENCY_UNAVAILABLE";
         return(false);
        }
      if(out.accountLeverage<=0 || out.accountModel==AX_ACCOUNT_MODEL_UNKNOWN)
        {
         out.validationReason="ACCOUNT_LEVERAGE_OR_MARGIN_MODEL_UNKNOWN";
         return(false);
        }
      out.validationReason="";
      return(true);
     }

   bool Capture(const string symbol,SAxBrokerCompatibilitySnapshot &out) const
     {
      ResetSnapshot(out);
      CaptureAccount(out);
      if(out.accountCurrency=="")
        {
         out.validationReason="ACCOUNT_CURRENCY_UNAVAILABLE";
         return(false);
        }
      if(out.accountLeverage<=0 || out.accountModel==AX_ACCOUNT_MODEL_UNKNOWN)
        {
         out.validationReason="ACCOUNT_LEVERAGE_OR_MARGIN_MODEL_UNKNOWN";
         return(false);
        }
      return(CaptureSymbol(symbol,out));
     }

   void Log(const SAxBrokerCompatibilitySnapshot &s) const
     {
      string model="UNKNOWN";
      if(s.accountModel==AX_ACCOUNT_MODEL_NETTING) model="NETTING";
      else if(s.accountModel==AX_ACCOUNT_MODEL_EXCHANGE) model="EXCHANGE";
      else if(s.accountModel==AX_ACCOUNT_MODEL_HEDGING) model="HEDGING";

      string environment="UNKNOWN";
      if(s.accountEnvironment==AX_ACCOUNT_ENV_DEMO) environment="DEMO";
      else if(s.accountEnvironment==AX_ACCOUNT_ENV_REAL) environment="REAL";
      else if(s.accountEnvironment==AX_ACCOUNT_ENV_CONTEST) environment="CONTEST";

      string marketOrders="UNKNOWN";
      if(s.marketOrderCapability==AX_CAPABILITY_SUPPORTED) marketOrders="SUPPORTED";
      else if(s.marketOrderCapability==AX_CAPABILITY_UNSUPPORTED) marketOrders="UNSUPPORTED";

      PrintFormat("FLIPDEMON UBCE ACCOUNT: broker='%s' server='%s' environment=%s margin_model=%s currency='%s' leverage=1:%I64d trade_allowed=%s expert_allowed=%s profile=%s",
                  s.brokerCompany,s.tradeServer,environment,model,s.accountCurrency,
                  s.accountLeverage,s.accountTradeAllowed?"true":"false",
                  s.expertTradeAllowed?"true":"false",s.accountProfile);
      PrintFormat("FLIPDEMON UBCE SYMBOL: symbol='%s' market_orders=%s execution=%I64d calc_mode=%I64d filling_flags=%I64d order_flags=%I64d point=%.10g tick_size=%.10g tick_value=%.10g tick_value_profit=%.10g tick_value_loss=%.10g contract_size=%.10g volume_min=%.8g volume_max=%.8g volume_step=%.8g volume_limit=%.8g spread_points=%.2f quote_available=%s",
                  s.symbol,marketOrders,s.symbolExecutionMode,s.symbolCalculationMode,
                  s.symbolFillingFlags,
                  s.symbolOrderFlags,s.point,s.tickSize,s.tickValue,s.tickValueProfit,
                  s.tickValueLoss,s.contractSize,s.volumeMinimum,s.volumeMaximum,
                  s.volumeStep,s.volumeLimit,s.spreadPoints,
                  s.quoteAvailable?"true":"false");
      string marketClass="UNKNOWN";
      if(s.marketClass==AX_MARKET_CLASS_FOREX) marketClass="FOREX";
      else if(s.marketClass==AX_MARKET_CLASS_METALS) marketClass="METALS";
      else if(s.marketClass==AX_MARKET_CLASS_CRYPTO) marketClass="CRYPTO";
      else if(s.marketClass==AX_MARKET_CLASS_STOCK_INDEX) marketClass="STOCK_INDEX";
      else if(s.marketClass==AX_MARKET_CLASS_SYNTHETIC_INDEX) marketClass="SYNTHETIC_INDEX";
      PrintFormat("FLIPDEMON MARKET CLASS: %s (%s).",marketClass,s.marketClassReason);
      PrintFormat("FLIPDEMON CONTRACT ECONOMICS: path='%s' description='%s' base='%s' profit='%s' margin='%s' initial_margin=%.8g maintenance_margin=%.8g stops_level=%I64d freeze_level=%I64d",
                  s.symbolPath,s.symbolDescription,s.baseCurrency,s.profitCurrency,
                  s.marginCurrency,s.initialMarginPerLot,s.maintenanceMarginPerLot,
                  s.symbolStopsLevelPoints,s.symbolFreezeLevelPoints);
      string positionLifecycle="UNKNOWN";
      if(s.positionManagementCapability==AX_CAPABILITY_SUPPORTED) positionLifecycle="SUPPORTED";
      else if(s.positionManagementCapability==AX_CAPABILITY_UNSUPPORTED) positionLifecycle="UNSUPPORTED";
      PrintFormat("FLIPDEMON UBCE POSITION LIFECYCLE: %s (%s).",
                  positionLifecycle,s.positionManagementReason);
      PrintFormat("FLIPDEMON UBCE ACCOUNT PROFILE: %s; account-label classification and cent scaling require a verified broker profile, never inference.",
                  s.accountProfileReason);
     }
  };

#endif // AX_BROKERCOMPATIBILITY_MQH
