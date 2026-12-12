//+------------------------------------------------------------------+
//|                                      HedgingCampaignLifecycle.mqh |
//| Ticket-by-ticket campaign invariant audit.                       |
//| Observation only: this module cannot submit or modify orders.    |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_HEDGINGCAMPAIGNLIFECYCLE_MQH
#define AX_HEDGINGCAMPAIGNLIFECYCLE_MQH

#include <AutopsyX/HedgingPositionManager.mqh>
#include <AutopsyX/MultiSymbolVirtualExitRegistry.mqh>
#include <AutopsyX/MultiSymbolPyramidCampaignRegistry.mqh>
#include <AutopsyX/MultiSymbolPositionStateRegistry.mqh>

struct SAxHedgingCampaignSnapshot
  {
   int         positionCount;
   int         protectedCount;
   int         virtualExitCount;
   int         campaignCount;
   double      grossLots;
   ENUM_AX_DIR direction;
   bool        sameDirection;
   bool        allProtected;
   bool        allVirtualExitsReady;
   bool        allCampaignsReady;
   bool        noUnresolvedActions;
   bool        multiLeg;
   bool        valid;
   string      failureReason;
  };


struct SAxHedgingCampaignGroup
  {
   string      campaignId;
   string      symbol;
   ulong       magic;
   ENUM_AX_DIR direction;
   int         legCount;
   int         tierCount;
   double      grossLots;
   double      floatingPnl;
   double      baseTierLots;
   datetime    campaignStartTime;
   ulong       basePositionIdentifier;
   ulong       latestTierDealTicket;
   double      lastTierFillPrice;
   double      lastTierFilledLots;
   ulong       parentTicket;
   ulong       parentPositionIdentifier;
  };

class CHedgingCampaignLifecycle
  {
public:
   CHedgingCampaignLifecycle(void) {}

   // Audits every broker-owned leg against its own durable virtual-exit and
   // pyramid records. A single missing, stale, cross-direction or action-locked
   // record invalidates the entire snapshot. This is deliberately not an
   // execution authorization and never replaces ticket-specific exit handling.
   bool Evaluate(const CHedgingPositionManager &positions,
                 const CMultiSymbolPositionStateRegistry &positionStates,
                 const CMultiSymbolVirtualExitRegistry &virtualExits,
                 const CMultiSymbolPyramidCampaignRegistry &campaigns,
                 SAxHedgingCampaignSnapshot &snapshot) const
     {
      snapshot.positionCount=0;
      snapshot.protectedCount=0;
      snapshot.virtualExitCount=0;
      snapshot.campaignCount=0;
      snapshot.grossLots=0.0;
      snapshot.direction=AX_DIR_NONE;
      snapshot.sameDirection=true;
      snapshot.allProtected=true;
      snapshot.allVirtualExitsReady=true;
      snapshot.allCampaignsReady=true;
      snapshot.noUnresolvedActions=true;
      snapshot.multiLeg=false;
      snapshot.valid=false;
      snapshot.failureReason="";

      if(!positions.IsComplete() || !positionStates.IsReady() ||
         !positionStates.IsPersisting() || !virtualExits.IsPersisting() ||
         !campaigns.IsPersisting())
        {
         snapshot.failureReason="INCOMPLETE_BROKER_OR_DURABLE_STATE";
         return(false);
        }

      snapshot.positionCount=positions.Count();
      snapshot.multiLeg=(snapshot.positionCount>1);
      if(snapshot.positionCount<=0)
        {
         snapshot.valid=true;
         return(true);
        }

      string campaignIds[];
      ENUM_AX_DIR campaignDirections[];
      string setupIds[];
      int groupCount=0;
      int setupCount=0;

      for(int i=0;i<snapshot.positionCount;i++)
        {
         SAxManagedPosition live;
         if(!positions.GetAt(i,live))
           {
            snapshot.failureReason="BROKER_POSITION_ROW_UNREADABLE";
            return(false);
           }
         if(live.ticket==0 || live.positionIdentifier==0 ||
            live.volume<=0.0 || !MathIsValidNumber(live.volume) ||
            (live.direction!=AX_DIR_BUY && live.direction!=AX_DIR_SELL))
           {
            snapshot.failureReason="INVALID_BROKER_POSITION_IDENTITY_OR_VOLUME";
            return(false);
           }

         SAxPositionLifecycleRecord stateRecord;
         if(!positionStates.FindByIdentifier(live.positionIdentifier,stateRecord) ||
            stateRecord.positionIdentifier!=live.positionIdentifier ||
            stateRecord.ticket!=live.ticket || stateRecord.state.ticket!=live.ticket ||
            stateRecord.symbol!=live.symbol || stateRecord.magic!=live.magic ||
            !stateRecord.state.active || stateRecord.state.dir!=live.direction ||
            stateRecord.state.setupId=="" || stateRecord.state.campaignId=="")
           {
            snapshot.failureReason="TICKET_SPECIFIC_POSITION_STATE_MISSING_OR_STALE";
            return(false);
           }

         for(int setupIndex=0;setupIndex<setupCount;setupIndex++)
            if(setupIds[setupIndex]==stateRecord.state.setupId)
              {
               snapshot.failureReason="DUPLICATE_HEDGING_LEG_SETUP_ID";
               return(false);
              }
         if(ArrayResize(setupIds,setupCount+1)!=setupCount+1)
           {
            snapshot.failureReason="CAMPAIGN_SETUP_ID_ALLOCATION_FAILED";
            return(false);
           }
         setupIds[setupCount++]=stateRecord.state.setupId;

         int groupIndex=-1;
         for(int campaignIndex=0;campaignIndex<groupCount;campaignIndex++)
            if(campaignIds[campaignIndex]==stateRecord.state.campaignId)
              {
               groupIndex=campaignIndex;
               break;
              }
         if(groupIndex<0)
           {
            int nextGroup=groupCount+1;
            if(ArrayResize(campaignIds,nextGroup)!=nextGroup ||
               ArrayResize(campaignDirections,nextGroup)!=nextGroup)
              {
               snapshot.failureReason="CAMPAIGN_GROUP_ALLOCATION_FAILED";
               return(false);
              }
            campaignIds[groupCount]=stateRecord.state.campaignId;
            campaignDirections[groupCount]=live.direction;
            groupCount=nextGroup;
           }
         else if(campaignDirections[groupIndex]!=live.direction)
           {
            snapshot.sameDirection=false;
            snapshot.failureReason="MIXED_DIRECTION_CAMPAIGN";
            return(false);
           }

         if(i==0) snapshot.direction=live.direction;
         snapshot.grossLots+=live.volume;
         if(live.hasValidBrokerStop) snapshot.protectedCount++;
         else snapshot.allProtected=false;

         SAxVirtualExitRecord exitRecord;
         if(!virtualExits.Find(live.positionIdentifier,exitRecord) ||
            exitRecord.positionIdentifier!=live.positionIdentifier ||
            exitRecord.ticket!=live.ticket || exitRecord.symbol!=live.symbol ||
            exitRecord.dir!=live.direction || exitRecord.initialSlPrice<=0.0 ||
            exitRecord.emergencySlPrice<=0.0 || exitRecord.virtualSlPrice<=0.0)
           {
            snapshot.allVirtualExitsReady=false;
            snapshot.failureReason="TICKET_SPECIFIC_VIRTUAL_EXIT_MISSING_OR_STALE";
            return(false);
           }
         snapshot.virtualExitCount++;
         if(exitRecord.actionLocked)
           {
            snapshot.noUnresolvedActions=false;
            snapshot.failureReason="TICKET_HAS_UNRESOLVED_EXIT_ACTION";
            return(false);
           }

         SAxPyramidCampaignRecord campaign;
         if(!campaigns.Find(live.positionIdentifier,campaign) ||
            !campaign.active || campaign.positionIdentifier!=live.positionIdentifier ||
            campaign.ticket!=live.ticket || campaign.symbol!=live.symbol ||
            campaign.dir!=live.direction || campaign.tierCount<1 ||
            campaign.lastTierDealTicket==0 || campaign.lastTierFillPrice<=0.0 ||
            campaign.lastTierFilledLots<=0.0)
           {
            snapshot.allCampaignsReady=false;
            snapshot.failureReason="TICKET_SPECIFIC_CAMPAIGN_RECORD_MISSING_OR_STALE";
            return(false);
           }
         // campaignCount counts distinct parent campaign IDs, not broker tickets.
        }

      snapshot.campaignCount=groupCount;

      if(!snapshot.allProtected)
        {
         snapshot.failureReason="ONE_OR_MORE_LEGS_LACK_VALID_BROKER_STOP";
         return(false);
        }
      if(!MathIsValidNumber(snapshot.grossLots) || snapshot.grossLots<=0.0)
        {
         snapshot.failureReason="INVALID_CAMPAIGN_GROSS_VOLUME";
         return(false);
        }

      snapshot.valid=true;
      return(true);
     }

   // Build one aggregate row per shared campaign ID. Position/tier records remain
   // keyed by POSITION_IDENTIFIER; this view is derived from the complete live
   // broker snapshot and never writes or submits orders.
   bool BuildGroups(const CHedgingPositionManager &positions,
                    const CMultiSymbolPositionStateRegistry &positionStates,
                    const CMultiSymbolVirtualExitRegistry &virtualExits,
                    const CMultiSymbolPyramidCampaignRegistry &campaigns,
                    SAxHedgingCampaignGroup &groups[],
                    int &groupCount,
                    string &failureReason) const
     {
      groupCount=0;
      failureReason="";
      if(ArrayResize(groups,0)!=0)
        {
         failureReason="CAMPAIGN_GROUP_OUTPUT_ALLOCATION_FAILED";
         return(false);
        }

      SAxHedgingCampaignSnapshot audit;
      if(!Evaluate(positions,positionStates,virtualExits,campaigns,audit) ||
         !audit.valid)
        {
         failureReason=(audit.failureReason=="")?"CAMPAIGN_GROUP_BASE_AUDIT_FAILED":
                       audit.failureReason;
         return(false);
        }

      for(int positionIndex=0;positionIndex<positions.Count();positionIndex++)
        {
         SAxManagedPosition live;
         SAxPositionLifecycleRecord stateRecord;
         SAxPyramidCampaignRecord legCampaign;
         if(!positions.GetAt(positionIndex,live) ||
            !positionStates.FindByIdentifier(live.positionIdentifier,stateRecord) ||
            !campaigns.Find(live.positionIdentifier,legCampaign))
           {
            failureReason="CAMPAIGN_GROUP_LEG_RECORD_UNAVAILABLE";
            return(false);
           }
         if(stateRecord.state.campaignId=="" ||
            stateRecord.state.dir!=live.direction ||
            legCampaign.positionIdentifier!=live.positionIdentifier ||
            legCampaign.ticket!=live.ticket || !legCampaign.active)
           {
            failureReason="CAMPAIGN_GROUP_LEG_IDENTITY_MISMATCH";
            return(false);
           }
         if(!PositionSelectByTicket(live.ticket) ||
            (ulong)PositionGetInteger(POSITION_TICKET)!=live.ticket ||
            (ulong)PositionGetInteger(POSITION_IDENTIFIER)!=live.positionIdentifier ||
            PositionGetString(POSITION_SYMBOL)!=live.symbol ||
            (ulong)PositionGetInteger(POSITION_MAGIC)!=live.magic)
           {
            failureReason="CAMPAIGN_GROUP_BROKER_TICKET_REVALIDATION_FAILED";
            return(false);
           }

         double legPnl=PositionGetDouble(POSITION_PROFIT)+
                       PositionGetDouble(POSITION_SWAP);
         if(!MathIsValidNumber(legPnl) ||
            !MathIsValidNumber(live.volume) || live.volume<=0.0)
           {
            failureReason="CAMPAIGN_GROUP_LIVE_PNL_OR_VOLUME_INVALID";
            return(false);
           }

         int groupIndex=-1;
         for(int groupSearch=0;groupSearch<groupCount;groupSearch++)
            if(groups[groupSearch].campaignId==stateRecord.state.campaignId)
              {
               groupIndex=groupSearch;
               break;
              }

         if(groupIndex<0)
           {
            int nextCount=groupCount+1;
            if(ArrayResize(groups,nextCount)!=nextCount)
              {
               failureReason="CAMPAIGN_GROUP_OUTPUT_ALLOCATION_FAILED";
               return(false);
              }
            groupIndex=groupCount;
            groupCount=nextCount;
            groups[groupIndex].campaignId=stateRecord.state.campaignId;
            groups[groupIndex].symbol=live.symbol;
            groups[groupIndex].magic=live.magic;
            groups[groupIndex].direction=live.direction;
            groups[groupIndex].legCount=0;
            groups[groupIndex].tierCount=0;
            groups[groupIndex].grossLots=0.0;
            groups[groupIndex].floatingPnl=0.0;
            groups[groupIndex].baseTierLots=0.0;
            groups[groupIndex].campaignStartTime=0;
            groups[groupIndex].basePositionIdentifier=0;
            groups[groupIndex].latestTierDealTicket=0;
            groups[groupIndex].lastTierFillPrice=0.0;
            groups[groupIndex].lastTierFilledLots=0.0;
            groups[groupIndex].parentTicket=0;
            groups[groupIndex].parentPositionIdentifier=0;
           }
         else if(groups[groupIndex].direction!=live.direction ||
                 groups[groupIndex].symbol!=live.symbol ||
                 groups[groupIndex].magic!=live.magic)
           {
            failureReason="CAMPAIGN_GROUP_CROSS_DIRECTION_OR_OWNERSHIP_CONFLICT";
            return(false);
           }

         if(legCampaign.tierCount<1 ||
            legCampaign.tierCount>2147483647-groups[groupIndex].tierCount)
           {
            failureReason="CAMPAIGN_GROUP_TIER_COUNT_INVALID_OR_OVERFLOW";
            return(false);
           }
         groups[groupIndex].legCount++;
         groups[groupIndex].tierCount+=legCampaign.tierCount;
         groups[groupIndex].grossLots+=live.volume;
         groups[groupIndex].floatingPnl+=legPnl;

         // The earliest broker campaign leg supplies the original base tier.
         // Identifier breaks same-second ties deterministically.
         bool earlierBase=(groups[groupIndex].campaignStartTime==0 ||
                           legCampaign.campaignStartTime<groups[groupIndex].campaignStartTime ||
                           (legCampaign.campaignStartTime==groups[groupIndex].campaignStartTime &&
                            live.positionIdentifier<groups[groupIndex].parentPositionIdentifier));
         if(earlierBase)
           {
            groups[groupIndex].campaignStartTime=legCampaign.campaignStartTime;
            groups[groupIndex].basePositionIdentifier=live.positionIdentifier;
            groups[groupIndex].baseTierLots=legCampaign.baseTierLots;
           }

         // The leg with the newest confirmed deal is the deterministic broker
         // parent for the next continuation request.
         if(legCampaign.lastTierDealTicket>groups[groupIndex].latestTierDealTicket)
           {
            groups[groupIndex].latestTierDealTicket=legCampaign.lastTierDealTicket;
            groups[groupIndex].lastTierFillPrice=legCampaign.lastTierFillPrice;
            groups[groupIndex].lastTierFilledLots=legCampaign.lastTierFilledLots;
            groups[groupIndex].parentTicket=live.ticket;
            groups[groupIndex].parentPositionIdentifier=live.positionIdentifier;
           }
        }

      for(int groupIndex=0;groupIndex<groupCount;groupIndex++)
        {
         if(groups[groupIndex].campaignId=="" || groups[groupIndex].legCount<1 ||
            groups[groupIndex].tierCount<1 ||
            groups[groupIndex].grossLots<=0.0 ||
            !MathIsValidNumber(groups[groupIndex].grossLots) ||
            !MathIsValidNumber(groups[groupIndex].floatingPnl) ||
            groups[groupIndex].baseTierLots<=0.0 ||
            !MathIsValidNumber(groups[groupIndex].baseTierLots) ||
            groups[groupIndex].basePositionIdentifier==0 ||
            groups[groupIndex].latestTierDealTicket==0 ||
            groups[groupIndex].parentTicket==0 ||
            groups[groupIndex].parentPositionIdentifier==0)
           {
            failureReason="CAMPAIGN_GROUP_AGGREGATE_INCOMPLETE";
            return(false);
           }
        }
      return(true);
     }

  };

#endif // AX_HEDGINGCAMPAIGNLIFECYCLE_MQH
