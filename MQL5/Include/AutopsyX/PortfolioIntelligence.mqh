//+------------------------------------------------------------------+
//|                                      PortfolioIntelligence.mqh   |
//|  Currency-factor exposure observer for the account portfolio.   |
//|  Reports net and gross FX currency exposure across positions,    |
//|  pending orders and a proposed entry. It imposes no lot, count,   |
//|  direction or percentage ceiling.                                |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_PORTFOLIOINTELLIGENCE_MQH
#define AX_PORTFOLIOINTELLIGENCE_MQH

#define AX_PORTFOLIO_MAX_CURRENCIES 32

struct SAxPortfolioExposureSnapshot
  {
   int    positionCount;
   int    pendingOrderCount;
   int    instrumentsIncluded;
   int    unsupportedInstruments;
   int    invalidInstruments;
   int    currencyCount;
   bool   enumerationComplete;
   bool   factorCoverageComplete;
   string failureReason;
   string currency[AX_PORTFOLIO_MAX_CURRENCIES];
   double netUnits[AX_PORTFOLIO_MAX_CURRENCIES];
   double grossUnits[AX_PORTFOLIO_MAX_CURRENCIES];
   int    contributorCount[AX_PORTFOLIO_MAX_CURRENCIES];
  };

class CPortfolioIntelligence
  {
private:
   int CurrencyIndex(SAxPortfolioExposureSnapshot &snapshot,const string code) const
     {
      if(StringLen(code)!=3)
         return(-1);

      for(int i=0;i<snapshot.currencyCount;i++)
         if(snapshot.currency[i]==code)
            return(i);

      if(snapshot.currencyCount>=AX_PORTFOLIO_MAX_CURRENCIES)
         return(-1);

      int index=snapshot.currencyCount;
      snapshot.currency[index]=code;
      snapshot.netUnits[index]=0.0;
      snapshot.grossUnits[index]=0.0;
      snapshot.contributorCount[index]=0;
      snapshot.currencyCount++;
      return(index);
     }

   bool AddInstrument(const string symbol,const bool isBuy,const double volume,
                      const double price,SAxPortfolioExposureSnapshot &snapshot) const
     {
      string baseCurrency=SymbolInfoString(symbol,SYMBOL_CURRENCY_BASE);
      string quoteCurrency=SymbolInfoString(symbol,SYMBOL_CURRENCY_PROFIT);
      double contractSize=SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE);

      if(StringLen(baseCurrency)!=3 || StringLen(quoteCurrency)!=3 ||
         !MathIsValidNumber(contractSize) || contractSize<=0.0)
        {
         snapshot.unsupportedInstruments++;
         snapshot.factorCoverageComplete=false;
         return(true); // Unsupported non-FX instruments are reported, not vetoed.
        }

      if(!MathIsValidNumber(volume) || volume<=0.0 ||
         !MathIsValidNumber(price) || price<=0.0)
        {
         snapshot.invalidInstruments++;
         snapshot.factorCoverageComplete=false;
         return(true); // Keep the scan visible; never fabricate zero exposure.
        }

      int baseIndex=CurrencyIndex(snapshot,baseCurrency);
      int quoteIndex=CurrencyIndex(snapshot,quoteCurrency);
      if(baseIndex<0 || quoteIndex<0)
        {
         snapshot.failureReason="CURRENCY_REGISTRY_CAPACITY_EXCEEDED";
         return(false);
        }

      double baseUnits=volume*contractSize;
      double quoteUnits=baseUnits*price;
      if(!MathIsValidNumber(baseUnits) || !MathIsValidNumber(quoteUnits) ||
         baseUnits<=0.0 || quoteUnits<=0.0)
        {
         snapshot.invalidInstruments++;
         snapshot.factorCoverageComplete=false;
         return(true);
        }

      double sign=isBuy?1.0:-1.0;
      snapshot.netUnits[baseIndex]+=sign*baseUnits;
      snapshot.netUnits[quoteIndex]-=sign*quoteUnits;
      snapshot.grossUnits[baseIndex]+=baseUnits;
      snapshot.grossUnits[quoteIndex]+=quoteUnits;
      snapshot.contributorCount[baseIndex]++;
      snapshot.contributorCount[quoteIndex]++;
      snapshot.instrumentsIncluded++;
      return(true);
     }

   bool PendingOrderIsBuy(const ENUM_ORDER_TYPE type,bool &isBuy) const
     {
      if(type==ORDER_TYPE_BUY_LIMIT || type==ORDER_TYPE_BUY_STOP ||
         type==ORDER_TYPE_BUY_STOP_LIMIT)
        {
         isBuy=true;
         return(true);
        }
      if(type==ORDER_TYPE_SELL_LIMIT || type==ORDER_TYPE_SELL_STOP ||
         type==ORDER_TYPE_SELL_STOP_LIMIT)
        {
         isBuy=false;
         return(true);
        }
      return(false);
     }

public:
   bool Scan(const string proposedSymbol,const ENUM_AX_DIR proposedDirection,
             const double proposedVolume,SAxPortfolioExposureSnapshot &snapshot) const
     {
      snapshot.positionCount=0;
      snapshot.pendingOrderCount=0;
      snapshot.instrumentsIncluded=0;
      snapshot.unsupportedInstruments=0;
      snapshot.invalidInstruments=0;
      snapshot.currencyCount=0;
      snapshot.enumerationComplete=false;
      snapshot.factorCoverageComplete=true;
      snapshot.failureReason="";

      for(int c=0;c<AX_PORTFOLIO_MAX_CURRENCIES;c++)
        {
         snapshot.currency[c]="";
         snapshot.netUnits[c]=0.0;
         snapshot.grossUnits[c]=0.0;
         snapshot.contributorCount[c]=0;
        }

      // Broker positions are the authority for filled exposure. Each hedging
      // ticket is counted separately; a netting account contributes its one
      // broker-confirmed net position.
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
         long type=PositionGetInteger(POSITION_TYPE);
         double volume=PositionGetDouble(POSITION_VOLUME);
         double price=PositionGetDouble(POSITION_PRICE_CURRENT);
         if(type!=POSITION_TYPE_BUY && type!=POSITION_TYPE_SELL)
           {
            snapshot.failureReason=StringFormat("UNKNOWN_POSITION_TYPE ticket=%I64u",ticket);
            return(false);
           }
         if(price<=0.0)
           {
            MqlTick tick;
            if(!SymbolInfoTick(symbol,tick) || tick.bid<=0.0 || tick.ask<=0.0)
              {
               snapshot.invalidInstruments++;
               snapshot.factorCoverageComplete=false;
               continue;
              }
            price=(type==POSITION_TYPE_BUY)?tick.bid:tick.ask;
           }

         if(!AddInstrument(symbol,type==POSITION_TYPE_BUY,volume,price,snapshot))
            return(false);
         snapshot.positionCount++;
        }

      // Include only the unfilled remainder of pending orders. Unsupported
      // order types are not silently assigned a direction.
      int orders=OrdersTotal();
      for(int i=0;i<orders;i++)
        {
         ulong ticket=OrderGetTicket(i);
         if(ticket==0)
           {
            snapshot.failureReason=StringFormat("PENDING_ORDER_ENUMERATION_FAILED index=%d",i);
            return(false);
           }

         ENUM_ORDER_TYPE type=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
         bool isBuy=false;
         if(!PendingOrderIsBuy(type,isBuy))
            continue;

         string symbol=OrderGetString(ORDER_SYMBOL);
         double volume=OrderGetDouble(ORDER_VOLUME_CURRENT);
         double price=OrderGetDouble(ORDER_PRICE_OPEN);
         if(!AddInstrument(symbol,isBuy,volume,price,snapshot))
            return(false);
         snapshot.pendingOrderCount++;
        }

      // Add the candidate after the broker snapshot. This is an observation
      // of the proposed portfolio, not a second position-count or risk cap.
      if(proposedDirection!=AX_DIR_BUY && proposedDirection!=AX_DIR_SELL)
        {
         snapshot.failureReason="INVALID_PROPOSED_DIRECTION";
         return(false);
        }
      MqlTick proposedTick;
      if(!SymbolInfoTick(proposedSymbol,proposedTick) ||
         proposedTick.bid<=0.0 || proposedTick.ask<=0.0 ||
         proposedTick.ask<proposedTick.bid)
        {
         snapshot.failureReason=StringFormat("PROPOSED_SYMBOL_QUOTE_UNAVAILABLE symbol=%s",proposedSymbol);
         return(false);
        }
      double proposedPrice=(proposedDirection==AX_DIR_BUY)?proposedTick.ask:proposedTick.bid;
      if(!AddInstrument(proposedSymbol,proposedDirection==AX_DIR_BUY,
                        proposedVolume,proposedPrice,snapshot))
         return(false);

      snapshot.enumerationComplete=true;
      return(true);
     }
  };

#endif // AX_PORTFOLIOINTELLIGENCE_MQH
//+------------------------------------------------------------------+
