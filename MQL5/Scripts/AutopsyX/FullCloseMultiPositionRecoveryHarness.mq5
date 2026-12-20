//+------------------------------------------------------------------+
//| FullCloseMultiPositionRecoveryHarness.mq5                        |
//| Native MT5 persistence harness for independent campaigns.        |
//| Uses production registries only. No broker orders are submitted. |
//+------------------------------------------------------------------+
#property strict
#property script_show_inputs

#include <AutopsyX/Defs.mqh>
#include <AutopsyX/RestartRecovery.mqh>
#include <AutopsyX/PositionStateRegistry.mqh>
#include <AutopsyX/VirtualExitRegistry.mqh>
#include <AutopsyX/HedgingFullCloseLedger.mqh>

#define AX_MULTI_HARNESS_MAGIC 987654322
#define AX_MULTI_REQUIRE(condition,message) if(!(condition)) { Print("AX MULTI RECOVERY HARNESS FAIL: ",message); return; }

void AxMultiBuildPositionState(const ulong ticket,const double price,SAxPositionState &state)
  {
   state.ticket=ticket;
   state.entryTime=TimeCurrent();
   state.entryPrice=price;
   state.dir=AX_DIR_BUY;
   state.lots=0.01;
   state.initialSlPrice=price*0.99;
   state.initialTpPrice=price*1.02;
   state.originalSlPrice=price*0.99;
   state.breakEvenDone=false;
   state.bestFavorablePrice=price;
   state.mfeCurrency=0.0;
   state.maeCurrency=0.0;
   state.entryBuyScore=0.0;
   state.entrySellScore=0.0;
   state.entryConfidence=0.0;
   state.vwapPullbackBullBonus=0.0;
   state.vwapPullbackBearBonus=0.0;
   state.overnightBiasBullBonus=0.0;
   state.overnightBiasBearBonus=0.0;
   state.twinContinuationBullBonus=0.0;
   state.twinContinuationBearBonus=0.0;
   state.entryRegime=(ENUM_AX_REGIME)0;
   state.entryReason="";
   state.setupId="MULTI_HARNESS";
   state.entryModel="MULTI_HARNESS";
   state.entryDealId=0;
   state.vwapStateAtEntry="";
   state.vpMacdStateAtEntry="";
   state.orderFlowStateAtEntry="";
   state.structureStateAtEntry="";
   state.liquidityStateAtEntry="";
   state.newsStateAtEntry="";
   state.sessionAtEntry="";
   state.entrySpreadPts=0.0;
   state.entrySlippagePts=0.0;
   state.flipSeq=0;
   state.active=true;
   state.modifyFailCount=0;
   state.partialTaken=false;
   state.lastAccountedDealTicket=0;
   state.afeCapitalState=(ENUM_AX_CAPITAL_STATE)0;
   state.afeRiskOfRuinPct=0.0;
   state.afeExpectedValueR=0.0;
   state.afeWinProbability=0.0;
   state.afeRiskMultiplier=0.0;
   state.impactCostPct=0.0;
   state.vwapAlignedAtEntry=false;
  }

void AxMultiBuildVirtualExit(const ulong ticket,const ulong positionId,const double price,
                             SAxVirtualExitRecord &record)
  {
   record.ticket=ticket;
   record.positionIdentifier=positionId;
   record.symbol=_Symbol;
   record.dir=AX_DIR_BUY;
   record.initialSlPrice=price*0.99;
   record.emergencySlPrice=price*0.985;
   record.virtualSlPrice=price*0.99;
   record.virtualTpPrice=price*1.02;
   record.originalRiskDistance=price*0.01;
   record.breakEvenDone=false;
   record.trailingActive=false;
   record.trailingStopPrice=0.0;
   record.partialCloseCount=0;
   record.partialClosedVolume=0.0;
   record.partialLastDealTicket=0;
   record.actionLocked=true;
   record.actionCode=4;
   record.actionStartedAt=TimeCurrent();
   record.actionBaselineVolume=0.01;
   record.entryTime=TimeCurrent();
   record.updatedAt=TimeCurrent();
   record.entryPrice=price;
   record.entryVolume=0.01;
  }

void AxMultiBuildClose(const ulong positionId,const ulong dealTicket,const double price,
                       const ulong magic,SAxFullCloseLedgerRecord &record)
  {
   record.positionIdentifier=positionId;
   record.finalDealTicket=dealTicket;
   record.lastExitDealTicket=dealTicket;
   record.symbol=_Symbol;
   record.magic=magic;
   record.direction=AX_DIR_BUY;
   record.entryTime=TimeCurrent()-60;
   record.entryPrice=price;
   record.entryVolume=0.01;
   record.closeTime=TimeCurrent();
   record.weightedClosePrice=price*1.01;
   record.totalClosedVolume=0.01;
   record.exitDealCount=1;
   record.grossProfit=1.0;
   record.commission=0.0;
   record.swap=0.0;
   record.fees=0.0;
   record.netProfit=1.0;
   record.partialClosedVolume=0.0;
  }

void AxMultiDeleteFiles(const string eaName,const string symbol,const ulong login,const ulong magic)
  {
   FileDelete(StringFormat("%s_%s_%I64u_%s_OpenSetups_v3.csv",eaName,symbol,login,IntegerToString((long)magic)));
   FileDelete(StringFormat("%s_%s_%I64u_%I64u_PositionState_v1.csv",eaName,symbol,login,magic));
   FileDelete(StringFormat("%s_%s_%I64u_%I64u_VirtualExits_v1.csv",eaName,symbol,login,magic));
   FileDelete(StringFormat("%s_%s_%I64d_%I64u_HedgingFullCloses_v1.csv",eaName,symbol,(long)login,magic));
   FileDelete(StringFormat("%s_%s_%I64u_%s_OpenSetups_v3.csv.tmp",eaName,symbol,login,IntegerToString((long)magic)));
   FileDelete(StringFormat("%s_%s_%I64u_%I64u_PositionState_v1.csv.tmp",eaName,symbol,login,magic));
   FileDelete(StringFormat("%s_%s_%I64u_%I64u_VirtualExits_v1.csv.tmp",eaName,symbol,login,magic));
   FileDelete(StringFormat("%s_%s_%I64d_%I64u_HedgingFullCloses_v1.csv.tmp",eaName,symbol,(long)login,magic));
  }

void OnStart()
  {
   const long login=AccountInfoInteger(ACCOUNT_LOGIN);
   const double price=SymbolInfoDouble(_Symbol,SYMBOL_BID);
   AX_MULTI_REQUIRE(login>0,"A logged-in MT5 account is required.");
   AX_MULTI_REQUIRE(price>0.0 && MathIsValidNumber(price),"A valid chart-symbol bid is required.");

   const string eaName="AX_MULTI_RECOVERY_NATIVE_TEST";
   const ulong magic=(ulong)AX_MULTI_HARNESS_MAGIC;
   const ulong baseId=(ulong)login*1000000+987650;
   const ulong idA=baseId+1;
   const ulong idB=baseId+2;
   const ulong idC=baseId+3;
   const ulong ticketA=idA+100;
   const ulong ticketB=idB+100;
   const ulong ticketC=idC+100;
   const ulong dealA=idA+200;
   const ulong dealB=idB+200;
   AxMultiDeleteFiles(eaName,_Symbol,(ulong)login,magic);

   // Scope: registry persistence and per-position cleanup only. This does not
   // simulate broker deal history or invoke the EA's production recovery routine.
   // Boot 1: persist three independent locked campaigns. A and B have
   // verified close journals; C deliberately has no journal and stays unresolved.
   CRestartRecovery setup;
   CPositionStateRegistry positions;
   CVirtualExitRegistry exits;
   CHedgingFullCloseLedger ledger;
   AX_MULTI_REQUIRE(setup.Init(eaName,_Symbol,magic),"Setup registry init failed.");
   AX_MULTI_REQUIRE(positions.Init(eaName,_Symbol,magic),"Position registry init failed.");
   AX_MULTI_REQUIRE(exits.Init(eaName,_Symbol,magic),"Virtual-exit registry init failed.");
   AX_MULTI_REQUIRE(ledger.Init(eaName,_Symbol,magic),"Close ledger init failed.");

   AX_MULTI_REQUIRE(setup.RecordOpenSetup(ticketA,idA,"SETUP_A",_Symbol,AX_DIR_BUY,TimeCurrent(),0,0,0,0,0,0,"MODEL_A"),"Setup A persist failed.");
   AX_MULTI_REQUIRE(setup.RecordOpenSetup(ticketB,idB,"SETUP_B",_Symbol,AX_DIR_BUY,TimeCurrent(),0,0,0,0,0,0,"MODEL_B"),"Setup B persist failed.");
   AX_MULTI_REQUIRE(setup.RecordOpenSetup(ticketC,idC,"SETUP_C",_Symbol,AX_DIR_BUY,TimeCurrent(),0,0,0,0,0,0,"MODEL_C"),"Setup C persist failed.");

   SAxPositionState stateA,stateB,stateC;
   AxMultiBuildPositionState(ticketA,price,stateA);
   AxMultiBuildPositionState(ticketB,price,stateB);
   AxMultiBuildPositionState(ticketC,price,stateC);
   AX_MULTI_REQUIRE(positions.Upsert(idA,ticketA,_Symbol,magic,stateA),"Position A persist failed.");
   AX_MULTI_REQUIRE(positions.Upsert(idB,ticketB,_Symbol,magic,stateB),"Position B persist failed.");
   AX_MULTI_REQUIRE(positions.Upsert(idC,ticketC,_Symbol,magic,stateC),"Position C persist failed.");

   SAxVirtualExitRecord exitA,exitB,exitC;
   AxMultiBuildVirtualExit(ticketA,idA,price,exitA);
   AxMultiBuildVirtualExit(ticketB,idB,price,exitB);
   AxMultiBuildVirtualExit(ticketC,idC,price,exitC);
   AX_MULTI_REQUIRE(exits.Save(exitA),"Virtual exit A persist failed.");
   AX_MULTI_REQUIRE(exits.Save(exitB),"Virtual exit B persist failed.");
   AX_MULTI_REQUIRE(exits.Save(exitC),"Virtual exit C persist failed.");

   SAxFullCloseLedgerRecord closeA,closeB;
   AxMultiBuildClose(idA,dealA,price,magic,closeA);
   AxMultiBuildClose(idB,dealB,price,magic,closeB);
   AX_MULTI_REQUIRE(ledger.Record(closeA),"Close journal A persist failed.");
   AX_MULTI_REQUIRE(ledger.Record(closeB),"Close journal B persist failed.");

   // Boot 2: fresh objects reload all four production registry files.
   CRestartRecovery setupBoot2;
   CPositionStateRegistry positionsBoot2;
   CVirtualExitRegistry exitsBoot2;
   CHedgingFullCloseLedger ledgerBoot2;
   AX_MULTI_REQUIRE(setupBoot2.Init(eaName,_Symbol,magic),"Setup reload failed.");
   AX_MULTI_REQUIRE(positionsBoot2.Init(eaName,_Symbol,magic),"Position reload failed.");
   AX_MULTI_REQUIRE(exitsBoot2.Init(eaName,_Symbol,magic),"Exit reload failed.");
   AX_MULTI_REQUIRE(ledgerBoot2.Init(eaName,_Symbol,magic),"Ledger reload failed.");
   AX_MULTI_REQUIRE(ledgerBoot2.Count()==2,"Expected exactly two verified close journals.");
   SAxFullCloseLedgerRecord loadedClose;
   AX_MULTI_REQUIRE(ledgerBoot2.Find(idA,loadedClose) && ledgerBoot2.Find(idB,loadedClose),"A/B journal missing after restart.");
   AX_MULTI_REQUIRE(!ledgerBoot2.Find(idC,loadedClose),"Unresolved C must not have a fabricated close journal.");

   SAxVirtualExitRecord loadedExit;
   AX_MULTI_REQUIRE(exitsBoot2.Find(idA,loadedExit) && loadedExit.actionLocked,"A action lock missing after restart.");
   AX_MULTI_REQUIRE(exitsBoot2.Find(idB,loadedExit) && loadedExit.actionLocked,"B action lock missing after restart.");
   AX_MULTI_REQUIRE(exitsBoot2.Find(idC,loadedExit) && loadedExit.actionLocked,"C unresolved action lock missing after restart.");

   // Resume finalization independently for A and B. C is intentionally untouched.
   AX_MULTI_REQUIRE(setupBoot2.RemoveOpenSetupByPositionIdentifier(idA),"Setup A cleanup failed.");
   AX_MULTI_REQUIRE(positionsBoot2.Remove(idA),"Position A cleanup failed.");
   AX_MULTI_REQUIRE(exitsBoot2.Remove(idA),"Exit A cleanup failed.");
   AX_MULTI_REQUIRE(setupBoot2.RemoveOpenSetupByPositionIdentifier(idB),"Setup B cleanup failed.");
   AX_MULTI_REQUIRE(positionsBoot2.Remove(idB),"Position B cleanup failed.");
   AX_MULTI_REQUIRE(exitsBoot2.Remove(idB),"Exit B cleanup failed.");

   // Boot 3: prove A/B cleanup persisted while C remains fully recoverable.
   CRestartRecovery setupBoot3;
   CPositionStateRegistry positionsBoot3;
   CVirtualExitRegistry exitsBoot3;
   CHedgingFullCloseLedger ledgerBoot3;
   AX_MULTI_REQUIRE(setupBoot3.Init(eaName,_Symbol,magic),"Final setup reload failed.");
   AX_MULTI_REQUIRE(positionsBoot3.Init(eaName,_Symbol,magic),"Final position reload failed.");
   AX_MULTI_REQUIRE(exitsBoot3.Init(eaName,_Symbol,magic),"Final exit reload failed.");
   AX_MULTI_REQUIRE(ledgerBoot3.Init(eaName,_Symbol,magic),"Final ledger reload failed.");

   SAxOpenSetupRecord setupRecord;
   SAxPositionLifecycleRecord positionRecord;
   AX_MULTI_REQUIRE(!setupBoot3.FindByPositionIdentifier(idA,setupRecord) &&
                    !setupBoot3.FindByPositionIdentifier(idB,setupRecord),"A/B setup rows survived cleanup.");
   AX_MULTI_REQUIRE(positionsBoot3.Count()==1 && positionsBoot3.FindByIdentifier(idC,positionRecord),
                    "C position state was lost or A/B state remained.");
   AX_MULTI_REQUIRE(exitsBoot3.Count()==1 && exitsBoot3.Find(idC,loadedExit) &&
                    loadedExit.actionLocked && loadedExit.actionCode==4,
                    "C virtual-exit lock was lost or A/B exit rows remained.");
   AX_MULTI_REQUIRE(ledgerBoot3.Count()==2,"Immutable A/B close journals were not retained.");

   // Identical journal replay is idempotent. Conflicting replay is rejected.
   AX_MULTI_REQUIRE(ledgerBoot3.Record(closeA) && ledgerBoot3.Record(closeB),
                    "Identical A/B journal replay was rejected.");
   AX_MULTI_REQUIRE(ledgerBoot3.Count()==2,"Journal replay duplicated a completed campaign.");
   closeA.netProfit+=0.01;
   AX_MULTI_REQUIRE(!ledgerBoot3.Record(closeA),"Conflicting A replay was accepted.");

   Print("AX MULTI RECOVERY HARNESS PASS: A/B finalized independently, C remained locked and recoverable, and journal replay stayed immutable. No orders were sent.");
   AxMultiDeleteFiles(eaName,_Symbol,(ulong)login,magic);
  }
//+------------------------------------------------------------------+
