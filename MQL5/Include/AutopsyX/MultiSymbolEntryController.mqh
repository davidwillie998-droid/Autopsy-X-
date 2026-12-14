//+------------------------------------------------------------------+
//| MultiSymbolEntryController.mqh                                   |
//| Single-shot, journal-first portfolio entry transaction.         |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MULTISYMBOL_ENTRY_CONTROLLER_MQH
#define AX_MULTISYMBOL_ENTRY_CONTROLLER_MQH

#include "MultiSymbolCampaignIntentRegistry.mqh"
#include "MultiSymbolExecutionRouter.mqh"

enum ENUM_AX_PORTFOLIO_ENTRY_STATE
  {
   AX_PORTFOLIO_ENTRY_NOT_STARTED=0,
   AX_PORTFOLIO_ENTRY_REJECTED,
   AX_PORTFOLIO_ENTRY_UNCERTAIN,
   AX_PORTFOLIO_ENTRY_CONFIRMED
  };

struct SAxPortfolioEntryResult
  {
   ENUM_AX_PORTFOLIO_ENTRY_STATE state;
   string symbol;
   string intentId;
   ulong orderTicket;
   ulong positionTicket;
   double fillPrice;
   double actualLots;
   int latencyMs;
   string reason;
  };

class CMultiSymbolEntryController
  {
private:
   bool m_ready;
   string m_failureReason;

public:
                     CMultiSymbolEntryController(void)
     {
      m_ready=true;
      m_failureReason="";
     }

   bool Execute(CMultiSymbolCampaignIntentRegistry &journal,
                CMultiSymbolExecutionRouter &router,
                const SAxCampaignIntent &intent,
                const ENUM_AX_DIR direction,
                const double lots,const double stopLoss,const double takeProfit,
                CAxIQ200Telemetry &telemetry,const string decisionId,
                SAxPortfolioEntryResult &result,
                const bool intentAlreadyPrepared=false)
     {
      ZeroMemory(result);
      result.state=AX_PORTFOLIO_ENTRY_NOT_STARTED;
      result.symbol=intent.symbol;
      result.intentId=intent.intentId;
      if(!m_ready || !journal.IsReady() || !router.IsReady())
        {
         result.state=AX_PORTFOLIO_ENTRY_REJECTED;
         result.reason="PORTFOLIO_ENTRY_DEPENDENCY_NOT_READY";
         m_failureReason=result.reason;
         return(false);
        }
      if(intent.status!="PREPARED" || intent.symbol=="" ||
         intent.intentId=="" || intent.campaignId=="" ||
         intent.direction!=((direction==AX_DIR_BUY)?"BUY":"SELL") ||
         intent.requestedVolume<=0.0 ||
         MathAbs(intent.requestedVolume-lots)>0.00000001 ||
         intent.intendedStop<=0.0 ||
         MathAbs(intent.intendedStop-stopLoss)>0.00000001 ||
         intent.riskBudgetMoney<=0.0 || intent.createdAt<=0 ||
         intent.orderTicket!=0 || lots<=0.0 ||
         !MathIsValidNumber(lots) || !MathIsValidNumber(stopLoss) ||
         !MathIsValidNumber(takeProfit) ||
         (direction!=AX_DIR_BUY && direction!=AX_DIR_SELL) ||
         !router.Contains(intent.symbol))
        {
         result.state=AX_PORTFOLIO_ENTRY_REJECTED;
         result.reason="PORTFOLIO_ENTRY_INTENT_OR_SYMBOL_VALIDATION_FAILED";
         m_failureReason=result.reason;
         return(false);
        }
      // Persist PREPARED before the distributed reservation is requested.
      // This ordering leaves a durable local intent if the reservation call or
      // terminal is interrupted. The already-prepared path is used only after
      // the caller has acquired the account mutex and checked for older intents.
      if(intentAlreadyPrepared)
        {
         SAxCampaignIntent persistedIntent;
         if(!journal.FindByIntentId(intent.symbol,intent.intentId,persistedIntent) ||
            persistedIntent.status!="PREPARED" || persistedIntent.orderTicket!=0 ||
            persistedIntent.symbol!=intent.symbol ||
            persistedIntent.campaignId!=intent.campaignId ||
            persistedIntent.direction!=intent.direction ||
            persistedIntent.signalKey!=intent.signalKey ||
            persistedIntent.createdAt!=intent.createdAt ||
            MathAbs(persistedIntent.requestedVolume-intent.requestedVolume)>0.00000001 ||
            MathAbs(persistedIntent.intendedStop-intent.intendedStop)>0.00000001 ||
            MathAbs(persistedIntent.riskBudgetMoney-intent.riskBudgetMoney)>0.01)
           {
            result.state=AX_PORTFOLIO_ENTRY_REJECTED;
            result.reason="PREPARED_INTENT_NOT_FOUND_OR_IDENTITY_MISMATCH";
            m_failureReason=result.reason;
            return(false);
           }
        }
      else
        {
         // Serialize broker submission, not open positions. Existing campaigns
         // remain independently managed; unresolved sends alone block new sends.
         if(journal.HasUnresolvedIntent())
           {
            result.state=AX_PORTFOLIO_ENTRY_REJECTED;
            result.reason="UNRESOLVED_BROKER_INTENT_BLOCKS_NEW_SUBMISSION";
            m_failureReason=result.reason;
            return(false);
           }
         if(!journal.CreateIntent(intent))
           {
            result.state=AX_PORTFOLIO_ENTRY_REJECTED;
            result.reason="DURABLE_PREPARE_WRITE_FAILED:"+journal.FailureReason();
            m_failureReason=result.reason;
            return(false);
           }
        }
      string brokerComment=journal.BuildBrokerComment(intent.symbol,intent.intentId,false);
      if(brokerComment=="")
        {
         if(!journal.RejectIntent(intent.symbol,intent.intentId))
           {
            result.state=AX_PORTFOLIO_ENTRY_UNCERTAIN;
            result.reason="BROKER_COMMENT_INVALID_AND_PREPARE_REJECTION_NOT_PERSISTED";
           }
         else
           {
            result.state=AX_PORTFOLIO_ENTRY_REJECTED;
            result.reason="BROKER_INTENT_COMMENT_COULD_NOT_BE_BUILT";
           }
         m_failureReason=result.reason;
         return(false);
        }

      bool outcomeUncertain=false;
      string executionReason="";
      bool confirmed=router.OpenMarketWithOrderTicket(
         intent.symbol,direction,lots,stopLoss,takeProfit,brokerComment,
         result.orderTicket,result.positionTicket,result.fillPrice,
         executionReason,result.latencyMs,result.actualLots,outcomeUncertain,
         telemetry,decisionId);
      if(!confirmed)
        {
         if(outcomeUncertain)
           {
            result.state=AX_PORTFOLIO_ENTRY_UNCERTAIN;
            result.reason="BROKER_OUTCOME_REQUIRES_RECONCILIATION:"+executionReason;
           }
         else if(!journal.RejectIntent(intent.symbol,intent.intentId))
           {
            result.state=AX_PORTFOLIO_ENTRY_UNCERTAIN;
            result.reason="DEFINITIVE_REJECTION_BUT_JOURNAL_REJECTION_WRITE_FAILED:"+executionReason;
           }
         else
           {
            result.state=AX_PORTFOLIO_ENTRY_REJECTED;
            result.reason=executionReason;
           }
         m_failureReason=result.reason;
         return(false);
        }
      if(result.orderTicket==0 || result.positionTicket==0 ||
         result.actualLots<=0.0 || result.fillPrice<=0.0)
        {
         result.state=AX_PORTFOLIO_ENTRY_UNCERTAIN;
         result.reason="BROKER_CONFIRMED_ENTRY_RETURNED_INCOMPLETE_IDENTIFIERS";
         m_failureReason=result.reason;
         return(false);
        }
      if(!journal.BindOrder(intent.symbol,intent.intentId,result.orderTicket))
        {
         result.state=AX_PORTFOLIO_ENTRY_UNCERTAIN;
         result.reason="FILL_CONFIRMED_BUT_DURABLE_ORDER_BIND_FAILED:"+journal.FailureReason();
         m_failureReason=result.reason;
         return(false);
        }
      result.state=AX_PORTFOLIO_ENTRY_CONFIRMED;
      result.reason="BROKER_FILL_AND_DURABLE_ORDER_BIND_CONFIRMED";
      m_failureReason="";
      return(true);
     }

   // Queue an asynchronous market request for an already journaled portfolio intent.
   // The result is deliberately UNCERTAIN until OnTradeTransaction and broker history
   // prove the exact order, every entry deal, the stable position and retained protection.
   bool ExecuteAsync(CMultiSymbolCampaignIntentRegistry &journal,
                     CMultiSymbolExecutionRouter &router,
                     const SAxCampaignIntent &intent,
                     const ENUM_AX_DIR direction,
                     const double lots,const double stopLoss,const double takeProfit,
                     const string decisionId,
                     SAxPortfolioEntryResult &result,
                     const bool intentAlreadyPrepared=true,
                     const bool requireReservation=false)
     {
      ZeroMemory(result);
      result.state=AX_PORTFOLIO_ENTRY_NOT_STARTED;
      result.symbol=intent.symbol;
      result.intentId=intent.intentId;
      if(!m_ready || !journal.IsReady() || !router.IsReady() ||
         !intentAlreadyPrepared)
        {
         result.state=AX_PORTFOLIO_ENTRY_REJECTED;
         result.reason="ASYNC_PORTFOLIO_REQUIRES_READY_DEPENDENCIES_AND_PREPARED_INTENT";
         m_failureReason=result.reason;
         return(false);
        }
      if(intent.status!="PREPARED" || intent.symbol=="" ||
         intent.intentId=="" || intent.intentId!=decisionId || intent.campaignId=="" ||
         intent.direction!=((direction==AX_DIR_BUY)?"BUY":"SELL") ||
         intent.requestedVolume<=0.0 ||
         MathAbs(intent.requestedVolume-lots)>0.00000001 ||
         intent.intendedStop<=0.0 ||
         MathAbs(intent.intendedStop-stopLoss)>0.00000001 ||
         intent.riskBudgetMoney<=0.0 || intent.createdAt<=0 ||
         intent.orderTicket!=0 || intent.requestId!=0 ||
         lots<=0.0 || !MathIsValidNumber(lots) ||
         !MathIsValidNumber(stopLoss) || !MathIsValidNumber(takeProfit) ||
         (direction!=AX_DIR_BUY && direction!=AX_DIR_SELL) ||
         !router.Contains(intent.symbol))
        {
         result.state=AX_PORTFOLIO_ENTRY_REJECTED;
         result.reason="ASYNC_PORTFOLIO_INTENT_OR_SYMBOL_VALIDATION_FAILED";
         m_failureReason=result.reason;
         return(false);
        }

      SAxCampaignIntent persisted;
      if(!journal.FindByIntentId(intent.symbol,intent.intentId,persisted) ||
         persisted.status!="PREPARED" || persisted.orderTicket!=0 ||
         persisted.requestId!=0 ||
         (requireReservation && persisted.reservationId=="") ||
         persisted.symbol!=intent.symbol ||
         persisted.campaignId!=intent.campaignId ||
         persisted.direction!=intent.direction ||
         persisted.signalKey!=intent.signalKey ||
         persisted.createdAt!=intent.createdAt ||
         MathAbs(persisted.requestedVolume-intent.requestedVolume)>0.00000001 ||
         MathAbs(persisted.intendedStop-intent.intendedStop)>0.00000001 ||
         MathAbs(persisted.riskBudgetMoney-intent.riskBudgetMoney)>0.01)
        {
         result.state=AX_PORTFOLIO_ENTRY_REJECTED;
         result.reason="ASYNC_PREPARED_INTENT_NOT_FOUND_OR_IDENTITY_MISMATCH";
         m_failureReason=result.reason;
         return(false);
        }

      string brokerComment=journal.BuildBrokerComment(intent.symbol,intent.intentId,false);
      if(brokerComment=="")
        {
         result.state=AX_PORTFOLIO_ENTRY_REJECTED;
         result.reason="ASYNC_BROKER_INTENT_COMMENT_COULD_NOT_BE_BUILT";
         m_failureReason=result.reason;
         return(false);
        }

      uint requestId=0;
      bool outcomeUncertain=false;
      string executionReason="";
      uint start=GetTickCount();
      bool queued=router.SubmitMarketAsync(
         intent.symbol,direction,lots,stopLoss,takeProfit,brokerComment,
         intent.intentId,journal,requestId,outcomeUncertain,executionReason);
      result.latencyMs=(int)(GetTickCount()-start);
      if(!queued)
        {
         if(outcomeUncertain)
           {
            result.state=AX_PORTFOLIO_ENTRY_UNCERTAIN;
            result.reason="ASYNC_REQUEST_SENT_REQUIRES_RECOVERY:"+executionReason;
           }
         else if(!journal.RejectIntent(intent.symbol,intent.intentId))
           {
            result.state=AX_PORTFOLIO_ENTRY_UNCERTAIN;
            result.reason="ASYNC_NOT_SENT_BUT_INTENT_REJECTION_PERSISTENCE_FAILED:"+executionReason;
           }
         else
           {
            result.state=AX_PORTFOLIO_ENTRY_REJECTED;
            result.reason=executionReason;
           }
         m_failureReason=result.reason;
         return(false);
        }

      result.state=AX_PORTFOLIO_ENTRY_UNCERTAIN;
      result.reason=StringFormat("ASYNC_REQUEST_QUEUED request_id=%u; WAITING_FOR_BROKER_ORDER_DEALS_POSITION_AND_PROTECTION",
                                 requestId);
      m_failureReason=result.reason;
      return(false);
     }

   string FailureReason(void) const { return(m_failureReason); }
  };

#endif // AX_MULTISYMBOL_ENTRY_CONTROLLER_MQH
