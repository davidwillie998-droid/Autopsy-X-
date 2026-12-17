//+------------------------------------------------------------------+
//|                                                ExecutionEngine.mqh|
//|  Execution Engine (spec section 13)                              |
//|  Never assumes an order filled - always confirms actual state.    |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_EXECUTIONENGINE_MQH
#define AX_EXECUTIONENGINE_MQH
#include <Trade/Trade.mqh>
#include "Defs.mqh"
#include "MarketData.mqh"

struct SAxPendingAsyncRequest
  {
   ulong       requestId;
   ulong       orderTicket;
   string      symbol;
   string      comment;
   ENUM_AX_DIR direction;
   double      requestedVolume;
   datetime    submittedAt;
   bool        requestResultReceived;
   uint        retcode;
  };

class CExecutionEngine
  {
private:
   CTrade            m_trade;
   string            m_symbol;
   int               m_maxRetries;
   int               m_retryDelayMs;
   ulong             m_magic;
   int               m_deviationPts;
   SAxPendingAsyncRequest m_asyncRequests[];
   bool              m_asyncLedgerHealthy;

   bool              RetryableRetcode(const uint code) const
     {
      return(code==TRADE_RETCODE_REQUOTE ||
             code==TRADE_RETCODE_PRICE_CHANGED ||
             code==TRADE_RETCODE_TIMEOUT ||
             code==TRADE_RETCODE_CONNECTION ||
             code==TRADE_RETCODE_PRICE_OFF ||
             code==TRADE_RETCODE_REJECT);
     }

   //--- brokers differ on supported order-filling modes (spec section 14) - never hard-code one ---
   ENUM_ORDER_TYPE_FILLING DetectFillingMode(const string symbol) const
     {
      int filling = (int)SymbolInfoInteger(symbol,SYMBOL_FILLING_MODE);
      if((filling & SYMBOL_FILLING_FOK)!=0) return(ORDER_FILLING_FOK);
      if((filling & SYMBOL_FILLING_IOC)!=0) return(ORDER_FILLING_IOC);
      return(ORDER_FILLING_RETURN);
     }

public:
                     CExecutionEngine(void) { m_maxRetries=2; m_retryDelayMs=200; m_magic=0; m_deviationPts=0; m_asyncLedgerHealthy=true; }

   void              Init(const string symbol,const ulong magic,const int deviationPts,const int maxRetries=2)
     {
      m_symbol = symbol;
      m_magic = magic;
      m_trade.SetExpertMagicNumber(magic);
      m_trade.SetDeviationInPoints(deviationPts);
      m_deviationPts=deviationPts;
      m_trade.SetTypeFilling(DetectFillingMode(symbol));
      m_trade.SetAsyncMode(false);
      m_maxRetries = maxRetries;
     }

   //--- live spread can widen well beyond what a demo feed ever shows; a fixed deviation either
   //--- rejects good fills during normal spread widening or lets slippage run unchecked during
   //--- a real spike. Called with a spread-scaled value right before sending an order. ---
   void              SetDeviationPoints(const int deviationPts)
     {
      m_trade.SetDeviationInPoints(deviationPts);
      m_deviationPts=deviationPts;
     }

   // Submit a market request through MT5's asynchronous trade API. A true return
   // means only that the terminal accepted the request for dispatch. It is NOT a
   // fill confirmation. The caller must persist the campaign intent first, retain
   // requestIdOut, and wait for OnTradeTransaction plus broker-position reconciliation.
   // No automatic retry is permitted here: a timeout or lost callback must be resolved
   // against the durable intent and broker history before another order can be sent.
   bool              SubmitMarketAsync(const string symbol,const ENUM_AX_DIR dir,const double lots,
                                       const double slPrice,const double tpPrice,const string comment,
                                       ulong &requestIdOut,ulong &orderTicketOut,uint &retcodeOut,
                                       string &errorReason)
     {
      requestIdOut=0;
      orderTicketOut=0;
      retcodeOut=0;
      errorReason="";
      if(!m_asyncLedgerHealthy)
        {
         errorReason="ASYNC_REQUEST_LEDGER_UNHEALTHY";
         return(false);
        }
      if(symbol=="" || dir==AX_DIR_NONE || !MathIsValidNumber(lots) || lots<=0.0)
        {
         errorReason="ASYNC_INVALID_SYMBOL_DIRECTION_OR_VOLUME";
         return(false);
        }
      if(!SymbolSelect(symbol,true))
        {
         errorReason=StringFormat("ASYNC_SYMBOL_SELECTION_FAILED: %s",symbol);
         return(false);
        }
      double bid=SymbolInfoDouble(symbol,SYMBOL_BID);
      double ask=SymbolInfoDouble(symbol,SYMBOL_ASK);
      if(!MathIsValidNumber(bid) || !MathIsValidNumber(ask) || bid<=0.0 || ask<=0.0 || ask<bid)
        {
         errorReason="ASYNC_MARKET_QUOTE_UNAVAILABLE";
         return(false);
        }

      MqlTradeRequest request={};
      MqlTradeResult result={};
      request.action=TRADE_ACTION_DEAL;
      request.magic=m_magic;
      request.symbol=symbol;
      request.volume=lots;
      request.type=(dir==AX_DIR_BUY)?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
      request.price=(dir==AX_DIR_BUY)?ask:bid;
      request.sl=slPrice;
      request.tp=tpPrice;
      request.deviation=(ulong)MathMax(0,m_deviationPts);
      request.type_filling=DetectFillingMode(symbol);
      request.type_time=ORDER_TIME_GTC;
      request.comment=comment;

      ResetLastError();
      bool dispatched=OrderSendAsync(request,result);
      retcodeOut=result.retcode;
      orderTicketOut=result.order;
      requestIdOut=result.request_id;
      if(!dispatched)
        {
         errorReason=StringFormat("ASYNC_DISPATCH_FAILED: terminal_error=%d retcode=%u",
                                  GetLastError(),result.retcode);
         return(false);
        }
      if(requestIdOut==0)
        {
         // The terminal reported dispatch but supplied no correlation key. Treat this
         // as ambiguous, not rejected. The pre-order intent must remain unresolved.
         errorReason=StringFormat("ASYNC_DISPATCH_AMBIGUOUS_NO_REQUEST_ID: retcode=%u order=%I64u",
                                  result.retcode,result.order);
         return(false);
        }

      int count=ArraySize(m_asyncRequests);
      if(ArrayResize(m_asyncRequests,count+1)!=count+1)
        {
         // The broker request is already dispatched. Preserve its identifiers in the
         // caller's durable intent and lock this in-memory ledger against further sends.
         m_asyncLedgerHealthy=false;
         errorReason="ASYNC_REQUEST_DISPATCHED_BUT_LEDGER_ALLOCATION_FAILED";
         return(false);
        }
      m_asyncRequests[count].requestId=requestIdOut;
      m_asyncRequests[count].orderTicket=orderTicketOut;
      m_asyncRequests[count].symbol=symbol;
      m_asyncRequests[count].comment=comment;
      m_asyncRequests[count].direction=dir;
      m_asyncRequests[count].requestedVolume=lots;
      m_asyncRequests[count].submittedAt=TimeCurrent();
      m_asyncRequests[count].requestResultReceived=false;
      m_asyncRequests[count].retcode=0;
      return(true);
     }

   bool              HasAsyncRequest(const ulong requestId) const
     {
      if(requestId==0) return(false);
      for(int i=0;i<ArraySize(m_asyncRequests);i++)
         if(m_asyncRequests[i].requestId==requestId) return(true);
      return(false);
     }

   // Correlate TRADE_TRANSACTION_REQUEST with the exact terminal request ID.
   // Repeated identical callbacks are idempotent; conflicting amendments fail closed.
   bool              ReconcileAsyncRequest(const ulong requestId,const ulong orderTicket,
                                           const uint retcode)
     {
      if(requestId==0) return(false);
      for(int i=0;i<ArraySize(m_asyncRequests);i++)
        {
         if(m_asyncRequests[i].requestId!=requestId) continue;
         if(m_asyncRequests[i].requestResultReceived)
            return(m_asyncRequests[i].orderTicket==orderTicket &&
                   m_asyncRequests[i].retcode==retcode);
         if(m_asyncRequests[i].orderTicket>0 && orderTicket>0 &&
            m_asyncRequests[i].orderTicket!=orderTicket)
            return(false);
         m_asyncRequests[i].orderTicket=orderTicket;
         m_asyncRequests[i].retcode=retcode;
         m_asyncRequests[i].requestResultReceived=true;
         return(true);
        }
      return(false);
     }

   bool              FindAsyncRequestByOrder(const ulong orderTicket,
                                             SAxPendingAsyncRequest &record) const
     {
      if(orderTicket==0) return(false);
      for(int i=0;i<ArraySize(m_asyncRequests);i++)
         if(m_asyncRequests[i].orderTicket==orderTicket)
           {
            record=m_asyncRequests[i];
            return(true);
           }
      return(false);
     }

   int               PendingAsyncRequestCount(void) const
     {
      return(ArraySize(m_asyncRequests));
     }

   //--- confirm actual open position matches expectation; never trust the send() return alone ---
   bool              ConfirmPosition(const string symbol,ENUM_AX_DIR expectedDir,const double expectedLots,
                                      ulong &ticketOut,double &fillPriceOut,double &actualLotsOut) const
     {
      actualLotsOut=0.0;
      if(!PositionSelect(symbol)) return(expectedDir==AX_DIR_NONE);
      // A symbol match is not proof of ownership. In netting mode another
      // EA or a manual deal can change the single symbol position. Never
      // adopt that position into this execution engine's campaign state.
      if((ulong)PositionGetInteger(POSITION_MAGIC)!=m_magic) return(false);
      if(PositionGetString(POSITION_SYMBOL)!=symbol) return(false);
      long type = PositionGetInteger(POSITION_TYPE);
      ENUM_AX_DIR actualDir = (type==POSITION_TYPE_BUY) ? AX_DIR_BUY : AX_DIR_SELL;
      if(actualDir!=expectedDir) return(false);
      double vol = PositionGetDouble(POSITION_VOLUME);
      // A market deal may be partially filled. A smaller confirmed position is safe to
      // manage and must not be treated as a failed entry. An overfill is never accepted.
      if(vol<=0.0 || vol>expectedLots+0.0000001) return(false);
      actualLotsOut = vol;
      ticketOut    = (ulong)PositionGetInteger(POSITION_TICKET);
      fillPriceOut = PositionGetDouble(POSITION_PRICE_OPEN);
      return(true);
     }

   bool              HasOpenPosition(const string symbol) const
     {
      if(!PositionSelect(symbol)) return(false);
      return((ulong)PositionGetInteger(POSITION_MAGIC)==m_magic &&
             PositionGetString(POSITION_SYMBOL)==symbol);
     }

   ENUM_AX_DIR       CurrentPositionDir(const string symbol) const
     {
      if(!PositionSelect(symbol)) return(AX_DIR_NONE);
      if((ulong)PositionGetInteger(POSITION_MAGIC)!=m_magic ||
         PositionGetString(POSITION_SYMBOL)!=symbol)
         return(AX_DIR_NONE);
      long type = PositionGetInteger(POSITION_TYPE);
      return((type==POSITION_TYPE_BUY) ? AX_DIR_BUY : AX_DIR_SELL);
     }

   //--- market entry with confirmation + limited retry on transient broker errors. latencyMsOut  ---
   //--- measures total wall time in this call - on a live account under load (slow server round ---
   //--- trip, repeated requotes) this rises well above what a demo feed ever shows, and the      ---
   //--- caller uses it as a live-execution-quality signal alongside slippage. ---
   bool              OpenMarket(const string symbol,const ENUM_AX_DIR dir,const double lots,
                                 const double slPrice,const double tpPrice,const string comment,
                                 ulong &ticketOut,double &fillPriceOut,string &errorReason,
                                 int &latencyMsOut,double &actualLotsOut,ulong &orderTicketOut,uint &retcodeOut)
     {
      uint startTick = GetTickCount();
      latencyMsOut = 0;
      actualLotsOut = 0.0;
      orderTicketOut = 0;
      retcodeOut = 0;
      if(dir==AX_DIR_NONE || lots<=0) { errorReason="Invalid direction/lots"; return(false); }

      bool ok=false;
      for(int attempt=0; attempt<=m_maxRetries; attempt++)
        {
         if(attempt>0) Sleep(m_retryDelayMs);

         double freshBid = SymbolInfoDouble(symbol,SYMBOL_BID);
         double freshAsk = SymbolInfoDouble(symbol,SYMBOL_ASK);
         if(freshBid<=0 || freshAsk<=0) { errorReason="Invalid quote on retry"; continue; }

         if(dir==AX_DIR_BUY)
            ok = m_trade.Buy(lots,symbol,0.0,slPrice,tpPrice,comment);
         else
            ok = m_trade.Sell(lots,symbol,0.0,slPrice,tpPrice,comment);

         // Capture broker identity even when the client call reports an ambiguous failure.
         // A timeout/connection loss must never trigger an automatic second market order.
         orderTicketOut=m_trade.ResultOrder();
         retcodeOut=m_trade.ResultRetcode();
         if(ok)
           {
            latencyMsOut = (int)(GetTickCount()-startTick);
            if(ConfirmPosition(symbol,dir,lots,ticketOut,fillPriceOut,actualLotsOut))
              {
               errorReason="";
               return(true);
              }
            errorReason="Send reported success but position state did not confirm";
            return(false);
           }

         uint retcode = retcodeOut;
         errorReason = StringFormat("OrderSend failed: %u %s",retcode,m_trade.ResultRetcodeDescription());
         if(retcode==TRADE_RETCODE_TIMEOUT || retcode==TRADE_RETCODE_CONNECTION ||
            !RetryableRetcode(retcode))
           {
            latencyMsOut=(int)(GetTickCount()-startTick);
            return(false);
           }
        }
      latencyMsOut = (int)(GetTickCount()-startTick);
      return(false);
     }

   //--- close whatever is open on symbol, confirm flat afterward ---
   bool              ClosePosition(const string symbol,string &errorReason)
     {
      if(!PositionSelect(symbol)) { errorReason=""; return(true); } // already flat
      if((ulong)PositionGetInteger(POSITION_MAGIC)!=m_magic)
        {
         errorReason="Refusing to close a position not owned by this EA magic number";
         return(false);
        }

      bool ok=false;
      for(int attempt=0; attempt<=m_maxRetries; attempt++)
        {
         if(attempt>0) Sleep(m_retryDelayMs);
         if(!PositionSelect(symbol)) { errorReason=""; return(true); }
         if((ulong)PositionGetInteger(POSITION_MAGIC)!=m_magic)
           {
            errorReason="Position ownership changed before close; refusing foreign position";
            return(false);
           }
         // Close the exact position ticket we just ownership-checked.
         // The symbol overload is ambiguous on hedging accounts and can
         // select a different ticket if account mode or ownership changes.
         ulong positionTicket=(ulong)PositionGetInteger(POSITION_TICKET);
         if(positionTicket==0)
           {
            errorReason="Position ticket is unavailable; refusing symbol-level close";
            return(false);
           }
         ok = m_trade.PositionClose(positionTicket);
         if(ok)
           {
            if(!PositionSelectByTicket(positionTicket)) { errorReason=""; return(true); }
            errorReason="Close reported success but owned position ticket remains open";
           }
         else
           {
            uint retcode = m_trade.ResultRetcode();
            errorReason = StringFormat("Close failed: %u %s",retcode,m_trade.ResultRetcodeDescription());
            if(!RetryableRetcode(retcode)) return(false);
            continue;
           }
        }
      return(!PositionSelect(symbol));
     }

   //--- flip = close, confirm flat, then open opposite direction ---
   bool              Flip(const string symbol,const ENUM_AX_DIR newDir,const double lots,
                           const double slPrice,const double tpPrice,const string comment,
                           ulong &ticketOut,double &fillPriceOut,string &errorReason)
     {
      if(!ClosePosition(symbol,errorReason)) return(false);
      int latencyMs;
      double actualLots;
      ulong orderTicket;
      uint retcode;
      return(OpenMarket(symbol,newDir,lots,slPrice,tpPrice,comment,ticketOut,fillPriceOut,errorReason,latencyMs,actualLots,orderTicket,retcode));
     }

   //--- pending stop entry (spec section 19: "OPTIONAL BUY STOP / OPTIONAL SELL STOP"). Confirms   ---
   //--- the order genuinely exists in the terminal's order list afterward via OrderSelect - a       ---
   //--- successful CTrade send() result alone is never trusted, same discipline as OpenMarket. ---
   bool              OpenPendingStop(const string symbol,const ENUM_AX_DIR dir,const double lots,
                                      const double triggerPrice,const double slPrice,const double tpPrice,
                                      const string comment,ulong &ticketOut,string &errorReason)
     {
      if(dir==AX_DIR_NONE || lots<=0 || triggerPrice<=0)
        { errorReason="Invalid direction/lots/trigger price"; return(false); }

      bool ok=false;
      for(int attempt=0; attempt<=m_maxRetries; attempt++)
        {
         if(attempt>0) Sleep(m_retryDelayMs);

         if(dir==AX_DIR_BUY)
            ok = m_trade.BuyStop(lots,triggerPrice,symbol,slPrice,tpPrice,ORDER_TIME_GTC,0,comment);
         else
            ok = m_trade.SellStop(lots,triggerPrice,symbol,slPrice,tpPrice,ORDER_TIME_GTC,0,comment);

         if(ok)
           {
            ulong ticket = m_trade.ResultOrder();
            //--- write ticketOut even on the unconfirmed branch below - the broker may well have   ---
            //--- accepted the order (ticket>0) while the terminal's local order cache just hasn't   ---
            //--- synced yet; leaving ticketOut unset would strand the caller with no handle to later ---
            //--- verify or cancel an order that could actually be live (code-review finding). ---
            if(ticket>0) ticketOut=ticket;
            if(ticket>0 && OrderSelect(ticket))
              {
               errorReason=""; return(true);
              }
            errorReason="Pending order send reported success but order did not confirm in the order list";
            return(false);
           }

         uint retcode = m_trade.ResultRetcode();
         errorReason = StringFormat("Pending order send failed: %u %s",retcode,m_trade.ResultRetcodeDescription());
         if(!RetryableRetcode(retcode)) return(false);
        }
      return(false);
     }

   //--- cancels a pending order; treats an already-gone order (triggered, expired, manually removed) ---
   //--- as a successful outcome rather than an error - the caller's INTENT (no pending order should ---
   //--- remain) is satisfied either way. ---
   bool              CancelPendingOrder(const ulong ticket,string &errorReason)
     {
      bool ok=false;
      for(int attempt=0; attempt<=m_maxRetries; attempt++)
        {
         if(attempt>0) Sleep(m_retryDelayMs);
         if(!OrderSelect(ticket)) { errorReason=""; return(true); } // already gone - intent satisfied

         ok = m_trade.OrderDelete(ticket);
         if(ok) { errorReason=""; return(true); }

         uint retcode = m_trade.ResultRetcode();
         errorReason = StringFormat("Pending order delete failed: %u %s",retcode,m_trade.ResultRetcodeDescription());
         if(!RetryableRetcode(retcode)) return(false);
        }
      return(false);
     }

   CTrade*           TradeObject(void) { return(GetPointer(m_trade)); }
  };
//+------------------------------------------------------------------+
#endif // AX_EXECUTIONENGINE_MQH
