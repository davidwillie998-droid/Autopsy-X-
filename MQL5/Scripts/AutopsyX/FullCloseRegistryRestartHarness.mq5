//+------------------------------------------------------------------+
//| FullCloseRegistryRestartHarness.mq5                              |
//| Native MT5 script for durable registry restart/replay checks.    |
//| Run on a demo/test account from MetaEditor. No orders are sent.   |
//+------------------------------------------------------------------+
#property strict
#property script_show_inputs

#include <AutopsyX/Defs.mqh>
#include <AutopsyX/RestartRecovery.mqh>
#include <AutopsyX/PositionStateRegistry.mqh>
#include <AutopsyX/VirtualExitRegistry.mqh>
#include <AutopsyX/HedgingFullCloseLedger.mqh>

#define AX_HARNESS_MAGIC 987654321

#define AX_HARNESS_REQUIRE(condition,message) if(!(condition)) { Print("AX RECOVERY HARNESS FAIL: ",message); return; }

void AxHarnessDeleteFiles(const string eaName,const string symbol,
                          const ulong accountLogin,const ulong magic)
  {
   FileDelete(StringFormat("%s_%s_%I64u_%s_OpenSetups_v3.csv",
                           eaName,symbol,accountLogin,IntegerToString((long)magic)));
   FileDelete(StringFormat("%s_%s_%s_OpenSetups_v2.csv",
                           eaName,symbol,IntegerToString((long)magic)));
   FileDelete(StringFormat("%s_%s_%s_OpenSetups_v2.csv.legacy_unscoped",
                           eaName,symbol,IntegerToString((long)magic)));
   FileDelete(StringFormat("%s_%s_%I64u_%I64u_PositionState_v1.csv",
                           eaName,symbol,accountLogin,magic));
   FileDelete(StringFormat("%s_%s_%I64u_%I64u_VirtualExits_v1.csv",
                           eaName,symbol,accountLogin,magic));
   FileDelete(StringFormat("%s_%s_%I64d_%I64u_HedgingFullCloses_v1.csv",
                           eaName,symbol,(long)accountLogin,magic));
   FileDelete(StringFormat("%s_%s_%I64u_%s_OpenSetups_v3.csv.tmp",
                           eaName,symbol,accountLogin,IntegerToString((long)magic)));
   FileDelete(StringFormat("%s_%s_%I64u_%I64u_PositionState_v1.csv.tmp",
                           eaName,symbol,accountLogin,magic));
   FileDelete(StringFormat("%s_%s_%I64u_%I64u_VirtualExits_v1.csv.tmp",
                           eaName,symbol,accountLogin,magic));
   FileDelete(StringFormat("%s_%s_%I64d_%I64u_HedgingFullCloses_v1.csv.tmp",
                           eaName,symbol,(long)accountLogin,magic));
  }

void AxHarnessBuildPositionState(const ulong ticket,const double price,
                                 SAxPositionState &state)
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
   state.setupId="HARNESS_SETUP";
   state.entryModel="HARNESS_MODEL";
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

void AxHarnessBuildVirtualExit(const ulong ticket,const ulong positionId,
                               const double price,SAxVirtualExitRecord &record)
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

void AxHarnessBuildFullClose(const ulong positionId,const ulong dealTicket,
                             const double price,SAxFullCloseLedgerRecord &record)
  {
   record.positionIdentifier=positionId;
   record.finalDealTicket=dealTicket;
   record.lastExitDealTicket=dealTicket;
   record.symbol=_Symbol;
   record.magic=(ulong)AX_HARNESS_MAGIC;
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

void OnStart()
  {
   const long login=AccountInfoInteger(ACCOUNT_LOGIN);
   const double price=SymbolInfoDouble(_Symbol,SYMBOL_BID);
   AX_HARNESS_REQUIRE(login>0,"A logged-in MT5 account is required.");
   AX_HARNESS_REQUIRE(price>0.0 && MathIsValidNumber(price),"A valid chart-symbol bid is required.");

   const string eaName="AX_RECOVERY_NATIVE_TEST";
   const ulong magic=(ulong)AX_HARNESS_MAGIC;
   const ulong positionId=(ulong)login*1000000+98765;
   const ulong ticket=positionId+100;
   const ulong dealTicket=positionId+200;
   AxHarnessDeleteFiles(eaName,_Symbol,(ulong)login,magic);

   // Boot 1: seed the actual production registries with one locked campaign.
   CRestartRecovery setupRegistry;
   CPositionStateRegistry positionRegistry;
   CVirtualExitRegistry virtualRegistry;
   CHedgingFullCloseLedger closeLedger;
   AX_HARNESS_REQUIRE(setupRegistry.Init(eaName,_Symbol,magic),"Setup registry init failed.");
   AX_HARNESS_REQUIRE(positionRegistry.Init(eaName,_Symbol,magic),"Position-state registry init failed.");
   AX_HARNESS_REQUIRE(virtualRegistry.Init(eaName,_Symbol,magic),"Virtual-exit registry init failed.");
   AX_HARNESS_REQUIRE(closeLedger.Init(eaName,_Symbol,magic),"Full-close ledger init failed.");

   AX_HARNESS_REQUIRE(setupRegistry.RecordOpenSetup(ticket,positionId,"HARNESS_SETUP",
                       _Symbol,AX_DIR_BUY,TimeCurrent(),0.0,0.0,0.0,0.0,0.0,0.0,
                       "HARNESS_MODEL"),"Could not persist open-setup record.");

   SAxPositionState positionState;
   AxHarnessBuildPositionState(ticket,price,positionState);
   AX_HARNESS_REQUIRE(positionRegistry.Upsert(positionId,ticket,_Symbol,magic,positionState),
                    "Could not persist position-state record.");

   SAxVirtualExitRecord virtualRecord;
   AxHarnessBuildVirtualExit(ticket,positionId,price,virtualRecord);
   AX_HARNESS_REQUIRE(virtualRegistry.Save(virtualRecord),"Could not persist locked virtual-exit record.");

   SAxFullCloseLedgerRecord finalRecord;
   AxHarnessBuildFullClose(positionId,dealTicket,price,finalRecord);
   AX_HARNESS_REQUIRE(closeLedger.Record(finalRecord),"Could not persist immutable close journal.");

   // Boot 2: new objects reload persisted files, as a restarted EA would.
   CRestartRecovery setupAfterJournal;
   CPositionStateRegistry positionAfterJournal;
   CVirtualExitRegistry virtualAfterJournal;
   CHedgingFullCloseLedger ledgerAfterJournal;
   AX_HARNESS_REQUIRE(setupAfterJournal.Init(eaName,_Symbol,magic),"Setup restart load failed.");
   AX_HARNESS_REQUIRE(positionAfterJournal.Init(eaName,_Symbol,magic),"Position-state restart load failed.");
   AX_HARNESS_REQUIRE(virtualAfterJournal.Init(eaName,_Symbol,magic),"Virtual-exit restart load failed.");
   AX_HARNESS_REQUIRE(ledgerAfterJournal.Init(eaName,_Symbol,magic),"Close-journal restart load failed.");
   SAxFullCloseLedgerRecord loadedRecord;
   SAxVirtualExitRecord loadedVirtual;
   AX_HARNESS_REQUIRE(ledgerAfterJournal.Find(positionId,loadedRecord),"Journal row missing after restart.");
   AX_HARNESS_REQUIRE(virtualAfterJournal.Find(positionId,loadedVirtual) &&
                    loadedVirtual.actionLocked && loadedVirtual.actionCode==4,
                    "Full-close action lock missing after restart.");

   // Resume cleanup in the same order used by the EA finalizer.
   AX_HARNESS_REQUIRE(setupAfterJournal.RemoveOpenSetupByPositionIdentifier(positionId),
                    "Open-setup cleanup failed.");
   CRestartRecovery setupAfterCleanup;
   AX_HARNESS_REQUIRE(setupAfterCleanup.Init(eaName,_Symbol,magic),"Setup cleanup restart failed.");
   SAxOpenSetupRecord missingSetup;
   AX_HARNESS_REQUIRE(!setupAfterCleanup.FindByPositionIdentifier(positionId,missingSetup),
                    "Open-setup row survived its committed removal.");

   AX_HARNESS_REQUIRE(positionAfterJournal.Remove(positionId),"Position-state cleanup failed.");
   CPositionStateRegistry positionAfterCleanup;
   AX_HARNESS_REQUIRE(positionAfterCleanup.Init(eaName,_Symbol,magic),"Position cleanup restart failed.");
   SAxPositionLifecycleRecord missingPosition;
   AX_HARNESS_REQUIRE(!positionAfterCleanup.FindByIdentifier(positionId,missingPosition),
                    "Position-state row survived its committed removal.");

   AX_HARNESS_REQUIRE(virtualAfterJournal.Remove(positionId),"Virtual-exit cleanup failed.");
   CVirtualExitRegistry virtualAfterCleanup;
   CHedgingFullCloseLedger ledgerAfterCleanup;
   AX_HARNESS_REQUIRE(virtualAfterCleanup.Init(eaName,_Symbol,magic),"Virtual cleanup restart failed.");
   AX_HARNESS_REQUIRE(ledgerAfterCleanup.Init(eaName,_Symbol,magic),"Final journal restart failed.");
   AX_HARNESS_REQUIRE(!virtualAfterCleanup.Find(positionId,loadedVirtual),
                    "Virtual-exit row survived its committed removal.");
   AX_HARNESS_REQUIRE(ledgerAfterCleanup.Count()==1 &&
                    ledgerAfterCleanup.Find(positionId,loadedRecord),
                    "Final journal was lost during lifecycle cleanup.");

   // Exact replay must be accepted without a duplicate row; conflicting replay rejected.
   AX_HARNESS_REQUIRE(ledgerAfterCleanup.Record(finalRecord),"Identical journal replay was rejected.");
   AX_HARNESS_REQUIRE(ledgerAfterCleanup.Count()==1,"Identical replay duplicated the journal row.");
   finalRecord.netProfit+=0.01;
   AX_HARNESS_REQUIRE(!ledgerAfterCleanup.Record(finalRecord),
                    "Conflicting replay overwrote an immutable journal row.");

   Print("AX RECOVERY HARNESS PASS: production registries survived restart, ordered cleanup, and immutable journal replay. No orders were sent.");
   AxHarnessDeleteFiles(eaName,_Symbol,(ulong)login,magic);
  }
//+------------------------------------------------------------------+
