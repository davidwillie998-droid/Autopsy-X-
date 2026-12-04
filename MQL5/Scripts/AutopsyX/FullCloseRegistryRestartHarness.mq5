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

void AxHarnessRequire(const bool condition,const string message)
  {
   if(!condition)
     {
      Print("AX RECOVERY HARNESS FAIL: ",message);
      ExpertRemove();
     }
  }

void AxHarnessDeleteFiles(const string eaName,const string symbol,
                          const ulong accountLogin,const ulong magic)
  {
   string accountText=StringFormat("%I64u",accountLogin);
   string magicText=StringFormat("%I64u",magic);
   FileDelete(StringFormat("%s_%s_%I64u_%s_OpenSetups_v3.csv",
                           eaName,symbol,accountLogin,IntegerToString((long)magic)));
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
   state.bestFavorablePrice=price;
   state.active=true;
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
   record.magic=AX_HARNESS_MAGIC;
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
   AxHarnessRequire(login>0,"A logged-in MT5 account is required.");
   AxHarnessRequire(price>0.0 && MathIsValidNumber(price),"A valid chart-symbol bid is required.");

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
   AxHarnessRequire(setupRegistry.Init(eaName,_Symbol,magic),"Setup registry init failed.");
   AxHarnessRequire(positionRegistry.Init(eaName,_Symbol,magic),"Position-state registry init failed.");
   AxHarnessRequire(virtualRegistry.Init(eaName,_Symbol,magic),"Virtual-exit registry init failed.");
   AxHarnessRequire(closeLedger.Init(eaName,_Symbol,magic),"Full-close ledger init failed.");

   AxHarnessRequire(setupRegistry.RecordOpenSetup(ticket,positionId,"HARNESS_SETUP",
                       _Symbol,AX_DIR_BUY,TimeCurrent(),0.0,0.0,0.0,0.0,0.0,0.0,
                       "HARNESS_MODEL"),"Could not persist open-setup record.");

   SAxPositionState positionState;
   AxHarnessBuildPositionState(ticket,price,positionState);
   AxHarnessRequire(positionRegistry.Upsert(positionId,ticket,_Symbol,magic,positionState),
                    "Could not persist position-state record.");

   SAxVirtualExitRecord virtualRecord;
   AxHarnessBuildVirtualExit(ticket,positionId,price,virtualRecord);
   AxHarnessRequire(virtualRegistry.Save(virtualRecord),"Could not persist locked virtual-exit record.");

   SAxFullCloseLedgerRecord finalRecord;
   AxHarnessBuildFullClose(positionId,dealTicket,price,finalRecord);
   AxHarnessRequire(closeLedger.Record(finalRecord),"Could not persist immutable close journal.");

   // Boot 2: new objects reload persisted files, as a restarted EA would.
   CRestartRecovery setupAfterJournal;
   CPositionStateRegistry positionAfterJournal;
   CVirtualExitRegistry virtualAfterJournal;
   CHedgingFullCloseLedger ledgerAfterJournal;
   AxHarnessRequire(setupAfterJournal.Init(eaName,_Symbol,magic),"Setup restart load failed.");
   AxHarnessRequire(positionAfterJournal.Init(eaName,_Symbol,magic),"Position-state restart load failed.");
   AxHarnessRequire(virtualAfterJournal.Init(eaName,_Symbol,magic),"Virtual-exit restart load failed.");
   AxHarnessRequire(ledgerAfterJournal.Init(eaName,_Symbol,magic),"Close-journal restart load failed.");
   SAxFullCloseLedgerRecord loadedRecord;
   SAxVirtualExitRecord loadedVirtual;
   AxHarnessRequire(ledgerAfterJournal.Find(positionId,loadedRecord),"Journal row missing after restart.");
   AxHarnessRequire(virtualAfterJournal.Find(positionId,loadedVirtual) &&
                    loadedVirtual.actionLocked && loadedVirtual.actionCode==4,
                    "Full-close action lock missing after restart.");

   // Resume cleanup in the same order used by the EA finalizer.
   AxHarnessRequire(setupAfterJournal.RemoveOpenSetupByPositionIdentifier(positionId),
                    "Open-setup cleanup failed.");
   CRestartRecovery setupAfterCleanup;
   AxHarnessRequire(setupAfterCleanup.Init(eaName,_Symbol,magic),"Setup cleanup restart failed.");
   SAxOpenSetupRecord missingSetup;
   AxHarnessRequire(!setupAfterCleanup.FindByPositionIdentifier(positionId,missingSetup),
                    "Open-setup row survived its committed removal.");

   AxHarnessRequire(positionAfterJournal.Remove(positionId),"Position-state cleanup failed.");
   CPositionStateRegistry positionAfterCleanup;
   AxHarnessRequire(positionAfterCleanup.Init(eaName,_Symbol,magic),"Position cleanup restart failed.");
   SAxPositionLifecycleRecord missingPosition;
   AxHarnessRequire(!positionAfterCleanup.FindByIdentifier(positionId,missingPosition),
                    "Position-state row survived its committed removal.");

   AxHarnessRequire(virtualAfterJournal.Remove(positionId),"Virtual-exit cleanup failed.");
   CVirtualExitRegistry virtualAfterCleanup;
   CHedgingFullCloseLedger ledgerAfterCleanup;
   AxHarnessRequire(virtualAfterCleanup.Init(eaName,_Symbol,magic),"Virtual cleanup restart failed.");
   AxHarnessRequire(ledgerAfterCleanup.Init(eaName,_Symbol,magic),"Final journal restart failed.");
   AxHarnessRequire(!virtualAfterCleanup.Find(positionId,loadedVirtual),
                    "Virtual-exit row survived its committed removal.");
   AxHarnessRequire(ledgerAfterCleanup.Count()==1 &&
                    ledgerAfterCleanup.Find(positionId,loadedRecord),
                    "Final journal was lost during lifecycle cleanup.");

   // Exact replay must be accepted without a duplicate row; conflicting replay rejected.
   AxHarnessRequire(ledgerAfterCleanup.Record(finalRecord),"Identical journal replay was rejected.");
   AxHarnessRequire(ledgerAfterCleanup.Count()==1,"Identical replay duplicated the journal row.");
   finalRecord.netProfit+=0.01;
   AxHarnessRequire(!ledgerAfterCleanup.Record(finalRecord),
                    "Conflicting replay overwrote an immutable journal row.");

   Print("AX RECOVERY HARNESS PASS: production registries survived restart, ordered cleanup, and immutable journal replay. No orders were sent.");
   AxHarnessDeleteFiles(eaName,_Symbol,(ulong)login,magic);
  }
//+------------------------------------------------------------------+
