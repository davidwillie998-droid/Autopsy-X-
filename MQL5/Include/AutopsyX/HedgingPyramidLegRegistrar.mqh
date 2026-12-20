//+------------------------------------------------------------------+
//|                                  HedgingPyramidLegRegistrar.mqh  |
//| Registers a broker-confirmed hedging add as a managed campaign leg|
//| No order submission. Every durable record must verify before use. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_HEDGINGPYRAMIDLEGREGISTRAR_MQH
#define AX_HEDGINGPYRAMIDLEGREGISTRAR_MQH

#include <AutopsyX/Defs.mqh>
#include <AutopsyX/MultiSymbolPositionStateRegistry.mqh>
#include <AutopsyX/MultiSymbolVirtualExitRegistry.mqh>
#include <AutopsyX/MultiSymbolPyramidCampaignRegistry.mqh>
#include <AutopsyX/HedgingPositionManager.mqh>
#include <AutopsyX/HedgingCampaignLifecycle.mqh>

class CHedgingPyramidLegRegistrar
  {
private:
   bool FindFirstEntryDeal(const ulong positionIdentifier,const string symbol,
                           const ulong magic,const ENUM_AX_DIR direction,
                           ulong &dealTicket,datetime &dealTime) const
     {
      dealTicket=0;
      dealTime=0;
      if(positionIdentifier==0 || !HistorySelectByPosition((long)positionIdentifier))
         return(false);
      int total=HistoryDealsTotal();
      for(int i=0;i<total;i++)
        {
         ulong deal=HistoryDealGetTicket(i);
         if(deal==0) return(false);
         if(HistoryDealGetInteger(deal,DEAL_ENTRY)!=DEAL_ENTRY_IN ||
            HistoryDealGetString(deal,DEAL_SYMBOL)!=symbol ||
            (ulong)HistoryDealGetInteger(deal,DEAL_MAGIC)!=magic)
            continue;
         long dealType=HistoryDealGetInteger(deal,DEAL_TYPE);
         if((direction==AX_DIR_BUY && dealType!=DEAL_TYPE_BUY) ||
            (direction==AX_DIR_SELL && dealType!=DEAL_TYPE_SELL))
            return(false);
         datetime observed=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
         if(observed<=0) return(false);
         if(dealTicket==0 || deal<dealTicket)
           {
            dealTicket=deal;
            dealTime=observed;
           }
        }
      return(dealTicket>0 && dealTime>0);
     }

public:
   CHedgingPyramidLegRegistrar(void) {}

   // Call only after OpenMarket has confirmed the new hedging position ticket.
   // A failure leaves the broker position untouched and requires caller quarantine.
   bool RegisterConfirmedLeg(const ulong ticket,const string symbol,const ulong magic,
                             const SAxPositionState &stateTemplate,
                             CMultiSymbolPositionStateRegistry &positionStates,
                             CMultiSymbolVirtualExitRegistry &virtualExits,
                             CMultiSymbolPyramidCampaignRegistry &campaigns,
                             CHedgingPositionManager &positions,
                             CHedgingCampaignLifecycle &lifecycle,
                             SAxHedgingCampaignSnapshot &snapshot,
                             string &reason)
     {
      reason="";
      if(ticket==0 || symbol=="" || magic==0 ||
         !positionStates.IsReady() || !positionStates.IsPersisting() ||
         !virtualExits.IsPersisting() || !campaigns.IsPersisting())
        {
         reason="REGISTRIES_NOT_READY_OR_INVALID_REQUEST";
         return(false);
        }
      if(!PositionSelectByTicket(ticket) ||
         (ulong)PositionGetInteger(POSITION_TICKET)!=ticket ||
         PositionGetString(POSITION_SYMBOL)!=symbol ||
         (ulong)PositionGetInteger(POSITION_MAGIC)!=magic)
        {
         reason="BROKER_TICKET_IDENTITY_NOT_CONFIRMED";
         return(false);
        }

      ulong positionIdentifier=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
      long positionType=PositionGetInteger(POSITION_TYPE);
      ENUM_AX_DIR direction=(positionType==POSITION_TYPE_BUY)?AX_DIR_BUY:
                            (positionType==POSITION_TYPE_SELL)?AX_DIR_SELL:AX_DIR_NONE;
      double volume=PositionGetDouble(POSITION_VOLUME);
      double entry=PositionGetDouble(POSITION_PRICE_OPEN);
      double stop=PositionGetDouble(POSITION_SL);
      double takeProfit=PositionGetDouble(POSITION_TP);
      datetime entryTime=(datetime)PositionGetInteger(POSITION_TIME);
      double tickSize=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
      MqlTick quote;
      if(positionIdentifier==0 || direction==AX_DIR_NONE ||
         !MathIsValidNumber(volume) || volume<=0.0 ||
         !MathIsValidNumber(entry) || entry<=0.0 ||
         !MathIsValidNumber(stop) || stop<=0.0 ||
         !MathIsValidNumber(takeProfit) || takeProfit<0.0 ||
         entryTime<=0 || tickSize<=0.0 ||
         !SymbolInfoTick(symbol,quote) || quote.bid<=0.0 || quote.ask<quote.bid)
        {
         reason="BROKER_FILL_OR_PROTECTION_DATA_INVALID";
         return(false);
        }
      bool stopProtects=(direction==AX_DIR_BUY)?(stop<quote.bid):(stop>quote.ask);
      if(!stopProtects || MathAbs(entry-stop)<=tickSize*0.5)
        {
         reason="NEW_HEDGING_LEG_HAS_NO_VALID_PROTECTIVE_STOP";
         return(false);
        }
      if(stateTemplate.dir!=direction || !stateTemplate.active)
        {
         reason="POSITION_STATE_TEMPLATE_DIRECTION_OR_ACTIVITY_MISMATCH";
         return(false);
        }

      ulong firstEntryDeal=0;
      datetime firstEntryTime=0;
      if(!FindFirstEntryDeal(positionIdentifier,symbol,magic,direction,
                             firstEntryDeal,firstEntryTime))
        {
         reason="BROKER_ENTRY_DEAL_HISTORY_NOT_RECONCILED";
         return(false);
        }

      SAxPositionLifecycleRecord savedState;
      bool stateFound=positionStates.FindByIdentifier(positionIdentifier,savedState);
      SAxVirtualExitRecord exitRecord;
      bool exitFound=virtualExits.Find(positionIdentifier,exitRecord);
      if(stateFound &&
         (savedState.ticket!=ticket || savedState.symbol!=symbol ||
          savedState.magic!=magic || !savedState.state.active ||
          savedState.state.dir!=direction ||
          MathAbs(savedState.state.entryPrice-entry)>tickSize*2.0))
        {
         reason="EXISTING_POSITION_STATE_IDENTITY_CONFLICT";
         return(false);
        }
      if(exitFound &&
         (exitRecord.ticket!=ticket || exitRecord.symbol!=symbol ||
          exitRecord.dir!=direction || exitRecord.actionLocked ||
          exitRecord.initialSlPrice<=0.0 ||
          exitRecord.entryPrice<=0.0 ||
          MathAbs(exitRecord.entryPrice-entry)>tickSize*2.0 ||
          exitRecord.entryVolume<=0.0 ||
          exitRecord.entryVolume+SymbolInfoDouble(symbol,SYMBOL_VOLUME_STEP)*0.51<volume))
        {
         reason="EXISTING_VIRTUAL_EXIT_IDENTITY_OR_LIFECYCLE_CONFLICT";
         return(false);
        }

      double originalStop=stateFound?savedState.state.originalSlPrice:
                          (exitFound?exitRecord.initialSlPrice:stop);
      bool originalStopValid=(direction==AX_DIR_BUY)?
                             (originalStop<entry-tickSize*0.5):
                             (originalStop>entry+tickSize*0.5);
      if(!MathIsValidNumber(originalStop) || originalStop<=0.0 ||
         !originalStopValid)
        {
         reason="ORIGINAL_RISK_STOP_CANNOT_BE_VERIFIED";
         return(false);
        }

      // A confirmed continuation leg must retain its own unique setup identity.
      // Do not manufacture a shared placeholder that would collapse attribution
      // across separate broker positions or corrupt restart recovery.
      if(!stateFound &&
         (stateTemplate.setupId=="" ||
          stateTemplate.setupId=="PYRAMID_CONTINUATION" ||
          stateTemplate.campaignId=="" ||
          stateTemplate.setupId==stateTemplate.campaignId))
        {
         reason="NEW_HEDGING_LEG_REQUIRES_DISTINCT_SETUP_AND_PARENT_CAMPAIGN_IDS";
         return(false);
        }

      if(!stateFound)
        {
         bool parentCampaignFound=false;
         for(int parentIndex=0;parentIndex<positionStates.Count();parentIndex++)
           {
            SAxPositionLifecycleRecord parentRecord;
            if(!positionStates.GetAt(parentIndex,parentRecord)) continue;
            if(parentRecord.positionIdentifier==positionIdentifier ||
               parentRecord.symbol!=symbol || parentRecord.magic!=magic ||
               !parentRecord.state.active ||
               parentRecord.state.campaignId!=stateTemplate.campaignId ||
               parentRecord.state.dir!=direction)
               continue;
            if(!PositionSelectByTicket(parentRecord.ticket)) continue;
            if((ulong)PositionGetInteger(POSITION_IDENTIFIER)!=parentRecord.positionIdentifier ||
               (ulong)PositionGetInteger(POSITION_TICKET)!=parentRecord.ticket ||
               PositionGetString(POSITION_SYMBOL)!=symbol ||
               (ulong)PositionGetInteger(POSITION_MAGIC)!=magic)
               continue;
            long parentType=PositionGetInteger(POSITION_TYPE);
            if((direction==AX_DIR_BUY && parentType!=POSITION_TYPE_BUY) ||
               (direction==AX_DIR_SELL && parentType!=POSITION_TYPE_SELL))
               continue;
            parentCampaignFound=true;
            break;
           }
         if(!parentCampaignFound)
           {
            reason="PARENT_CAMPAIGN_NOT_FOUND_AS_LIVE_SAME_DIRECTION_POSITION";
            return(false);
           }
        }

      SAxPositionState legState=stateFound?savedState.state:stateTemplate;
      if(!stateFound)
        {
         legState.entryTime=entryTime;
         legState.entryPrice=entry;
         legState.dir=direction;
         legState.originalSlPrice=originalStop;
         legState.breakEvenDone=false;
         legState.bestFavorablePrice=entry;
         legState.mfeCurrency=0.0;
         legState.maeCurrency=0.0;
         legState.entryDealId=firstEntryDeal;
         legState.entryReason="PYRAMID_CONTINUATION";
         legState.lastAccountedDealTicket=0;
         legState.partialTaken=false;
         legState.modifyFailCount=0;
         legState.active=true;
        }
      legState.ticket=ticket;
      legState.lots=volume;
      legState.initialSlPrice=stop;
      legState.initialTpPrice=takeProfit;
      if(!positionStates.Upsert(positionIdentifier,ticket,symbol,magic,legState) ||
         !positionStates.IsPersisting())
        {
         reason="POSITION_STATE_DURABLE_REGISTRATION_FAILED";
         return(false);
        }

      if(exitFound)
        {
         // Keep the original risk anchor immutable. Only broker ticket and
         // current protection are refreshed after an exact identity match.
         exitRecord.emergencySlPrice=stop;
         exitRecord.virtualSlPrice=stop;
         exitRecord.virtualTpPrice=takeProfit;
         exitRecord.updatedAt=TimeCurrent();
         if(!virtualExits.Save(exitRecord) || !virtualExits.IsPersisting())
           {
            reason="EXISTING_VIRTUAL_EXIT_REFRESH_FAILED";
            return(false);
           }
        }
      else
        {
         exitRecord.ticket=ticket;
         exitRecord.positionIdentifier=positionIdentifier;
         exitRecord.symbol=symbol;
         exitRecord.dir=direction;
         exitRecord.initialSlPrice=originalStop;
         exitRecord.emergencySlPrice=stop;
         exitRecord.virtualSlPrice=stop;
         exitRecord.virtualTpPrice=takeProfit;
         exitRecord.originalRiskDistance=MathAbs(entry-originalStop);
         exitRecord.breakEvenDone=false;
         exitRecord.trailingActive=false;
         exitRecord.trailingStopPrice=0.0;
         exitRecord.partialCloseCount=0;
         exitRecord.partialClosedVolume=0.0;
         exitRecord.partialLastDealTicket=0;
         exitRecord.actionLocked=false;
         exitRecord.actionCode=0;
         exitRecord.actionStartedAt=0;
         exitRecord.actionBaselineVolume=0.0;
         exitRecord.entryTime=entryTime;
         exitRecord.updatedAt=TimeCurrent();
         exitRecord.entryPrice=entry;
         exitRecord.entryVolume=volume;
         if(!virtualExits.Save(exitRecord) || !virtualExits.IsPersisting())
           {
            reason="VIRTUAL_EXIT_DURABLE_REGISTRATION_FAILED";
            return(false);
           }
        }

      bool campaignReconciled=false;
      if(!campaigns.ReconcileLivePosition(ticket,campaignReconciled) ||
         !campaignReconciled || !campaigns.IsPersisting())
        {
         reason="PYRAMID_CAMPAIGN_DEAL_HISTORY_RECONSTRUCTION_FAILED";
         return(false);
        }

      if(!positions.Refresh(symbol,magic))
        {
         reason=positions.FailureReason();
         return(false);
        }
      if(!lifecycle.Evaluate(positions,positionStates,virtualExits,campaigns,snapshot) ||
         !snapshot.valid)
        {
         reason=(snapshot.failureReason=="")?"POST_REGISTRATION_CAMPAIGN_AUDIT_FAILED":
                snapshot.failureReason;
         return(false);
        }

      SAxPositionLifecycleRecord verifiedState;
      SAxVirtualExitRecord verifiedExit;
      SAxPyramidCampaignRecord verifiedCampaign;
      if(!positionStates.FindByIdentifier(positionIdentifier,verifiedState) ||
         verifiedState.ticket!=ticket || verifiedState.state.ticket!=ticket ||
         !virtualExits.Find(positionIdentifier,verifiedExit) ||
         verifiedExit.ticket!=ticket ||
         !campaigns.Find(positionIdentifier,verifiedCampaign) ||
         verifiedCampaign.ticket!=ticket)
        {
         reason="POST_REGISTRATION_TICKET_BINDING_FAILED";
         return(false);
        }
      return(true);
     }
  };

#endif // AX_HEDGINGPYRAMIDLEGREGISTRAR_MQH
