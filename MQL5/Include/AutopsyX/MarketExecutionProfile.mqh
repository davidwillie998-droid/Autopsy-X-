//+------------------------------------------------------------------+
//| MarketExecutionProfile.mqh                                       |
//| Market-aware pre-trade execution profile for FlipDemon Extreme.  |
//| Uses broker metadata and explicit per-class policy inputs.       |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MARKETEXECUTIONPROFILE_MQH
#define AX_MARKETEXECUTIONPROFILE_MQH

#include <AutopsyX/BrokerCompatibility.mqh>
#include <AutopsyX/Defs.mqh>

struct SAxMarketExecutionPolicy
  {
   double forexMaxSpreadToAtr;
   double metalsMaxSpreadToAtr;
   double cryptoMaxSpreadToAtr;
   double stockIndexMaxSpreadToAtr;
   double syntheticIndexMaxSpreadToAtr;
  };

struct SAxMarketExecutionProfile
  {
   bool              approved;
   ENUM_AX_MARKET_CLASS marketClass;
   double            spreadPrice;
   double            spreadToAtr;
   double            maximumSpreadToAtr;
   bool              brokerSessionConfirmed;
   bool              brokerSessionConfirmationRequired;
   bool              continuousUnderlyingMarket;
   long              executionMode;
   long              fillingFlags;
   long              orderFlags;
   long              stopsLevelPoints;
   long              freezeLevelPoints;
   double            volumeMinimum;
   double            volumeMaximum;
   double            volumeStep;
   double            volumeLimit;
   string            rejectionReason;
  };

class CMarketExecutionProfile
  {
private:
   bool Valid(const double value) const
     {
      return(MathIsValidNumber(value));
     }

   double SpreadLimitForClass(const ENUM_AX_MARKET_CLASS marketClass,
                              const SAxMarketExecutionPolicy &policy) const
     {
      if(marketClass==AX_MARKET_CLASS_FOREX) return(policy.forexMaxSpreadToAtr);
      if(marketClass==AX_MARKET_CLASS_METALS) return(policy.metalsMaxSpreadToAtr);
      if(marketClass==AX_MARKET_CLASS_CRYPTO) return(policy.cryptoMaxSpreadToAtr);
      if(marketClass==AX_MARKET_CLASS_STOCK_INDEX) return(policy.stockIndexMaxSpreadToAtr);
      if(marketClass==AX_MARKET_CLASS_SYNTHETIC_INDEX) return(policy.syntheticIndexMaxSpreadToAtr);
      return(0.0);
     }

   bool DirectionAllowed(const long tradeMode,const ENUM_AX_DIR direction) const
     {
      if(tradeMode==SYMBOL_TRADE_MODE_FULL) return(true);
      if(tradeMode==SYMBOL_TRADE_MODE_LONGONLY) return(direction==AX_DIR_BUY);
      if(tradeMode==SYMBOL_TRADE_MODE_SHORTONLY) return(direction==AX_DIR_SELL);
      return(false);
     }

   void Reject(SAxMarketExecutionProfile &profile,const string reason) const
     {
      profile.approved=false;
      profile.rejectionReason=reason;
     }

public:
   bool Build(const SAxBrokerCompatibilitySnapshot &snapshot,
              const ENUM_AX_DIR direction,
              const double atrPrice,
              const bool brokerSessionConfirmed,
              const SAxMarketExecutionPolicy &policy,
              SAxMarketExecutionProfile &profile) const
     {
      profile.approved=false;
      profile.marketClass=snapshot.marketClass;
      profile.spreadPrice=0.0;
      profile.spreadToAtr=0.0;
      profile.maximumSpreadToAtr=0.0;
      profile.brokerSessionConfirmed=brokerSessionConfirmed;
      profile.brokerSessionConfirmationRequired=true;
      profile.continuousUnderlyingMarket=
         (snapshot.marketClass==AX_MARKET_CLASS_CRYPTO ||
          snapshot.marketClass==AX_MARKET_CLASS_SYNTHETIC_INDEX);
      profile.executionMode=snapshot.symbolExecutionMode;
      profile.fillingFlags=snapshot.symbolFillingFlags;
      profile.orderFlags=snapshot.symbolOrderFlags;
      profile.stopsLevelPoints=snapshot.symbolStopsLevelPoints;
      profile.freezeLevelPoints=snapshot.symbolFreezeLevelPoints;
      profile.volumeMinimum=snapshot.volumeMinimum;
      profile.volumeMaximum=snapshot.volumeMaximum;
      profile.volumeStep=snapshot.volumeStep;
      profile.volumeLimit=snapshot.volumeLimit;
      profile.rejectionReason="UNSET";

      if(snapshot.marketClass==AX_MARKET_CLASS_UNKNOWN)
        {
         Reject(profile,"MARKET_CLASS_UNKNOWN_REQUIRES_EXPLICIT_BROKER_MAPPING");
         return(false);
        }
      if(direction!=AX_DIR_BUY && direction!=AX_DIR_SELL)
        {
         Reject(profile,"INVALID_TRADE_DIRECTION");
         return(false);
        }
      if(!snapshot.symbolMetadataValid || !snapshot.symbolSelected)
        {
         Reject(profile,"BROKER_SYMBOL_METADATA_NOT_VALID");
         return(false);
        }
      if(!snapshot.quoteAvailable || !Valid(snapshot.bid) || !Valid(snapshot.ask) ||
         snapshot.bid<=0.0 || snapshot.ask<snapshot.bid)
        {
         Reject(profile,"LIVE_BROKER_QUOTE_UNAVAILABLE_OR_INVALID");
         return(false);
        }
      if(snapshot.marketOrderCapability!=AX_CAPABILITY_SUPPORTED ||
         (snapshot.symbolOrderFlags & SYMBOL_ORDER_MARKET)==0)
        {
         Reject(profile,"BROKER_MARKET_ORDER_CAPABILITY_NOT_CONFIRMED");
         return(false);
        }
      if(!DirectionAllowed(snapshot.symbolTradeMode,direction))
        {
         Reject(profile,"BROKER_SYMBOL_TRADE_MODE_BLOCKS_DIRECTION");
         return(false);
        }
      if(!brokerSessionConfirmed)
        {
         Reject(profile,"BROKER_TRADING_SESSION_NOT_CONFIRMED");
         return(false);
        }
      if(!Valid(atrPrice) || atrPrice<=0.0)
        {
         Reject(profile,"ATR_PRICE_UNAVAILABLE_FOR_SPREAD_NORMALIZATION");
         return(false);
        }

      profile.maximumSpreadToAtr=SpreadLimitForClass(snapshot.marketClass,policy);
      if(!Valid(profile.maximumSpreadToAtr) || profile.maximumSpreadToAtr<=0.0)
        {
         Reject(profile,"MARKET_CLASS_SPREAD_POLICY_NOT_CONFIGURED");
         return(false);
        }

      profile.spreadPrice=snapshot.ask-snapshot.bid;
      profile.spreadToAtr=profile.spreadPrice/atrPrice;
      if(!Valid(profile.spreadToAtr) || profile.spreadToAtr<0.0)
        {
         Reject(profile,"SPREAD_TO_ATR_CALCULATION_INVALID");
         return(false);
        }
      if(profile.spreadToAtr>profile.maximumSpreadToAtr)
        {
         Reject(profile,"SPREAD_TO_ATR_EXCEEDS_MARKET_CLASS_POLICY");
         return(false);
        }

      if(!Valid(profile.volumeMinimum) || !Valid(profile.volumeMaximum) ||
         !Valid(profile.volumeStep) || !Valid(profile.volumeLimit) ||
         profile.volumeMinimum<=0.0 || profile.volumeMaximum<profile.volumeMinimum ||
         profile.volumeStep<=0.0 || profile.volumeLimit<0.0)
        {
         Reject(profile,"BROKER_VOLUME_CONSTRAINTS_INVALID");
         return(false);
        }

      profile.approved=true;
      profile.rejectionReason="MARKET_EXECUTION_PROFILE_APPROVED";
      return(true);
     }
  };

#endif // AX_MARKETEXECUTIONPROFILE_MQH
