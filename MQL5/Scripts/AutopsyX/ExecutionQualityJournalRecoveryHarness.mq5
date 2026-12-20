//+------------------------------------------------------------------+
//| ExecutionQualityJournalRecoveryHarness.mq5                       |
//| Native MT5 persistence/recovery test for execution observations. |
//| Uses an isolated synthetic symbol+magic file. No orders submitted.|
//+------------------------------------------------------------------+
#property strict
#property script_show_inputs

#include <AutopsyX/ExecutionQualityJournal.mqh>

#define AX_JOURNAL_TEST_HEADER "timestamp,symbol,magic,event,direction,bid,ask,spread_points,atr_points,regime,volatility_state,adverse_slippage_points,latency_ms"

bool WriteFixture(const string fileName,const string payload)
  {
   int handle=FileOpen(fileName,FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
   if(handle==INVALID_HANDLE)
     {
      PrintFormat("AX JOURNAL HARNESS FAIL: fixture open failed (error=%d).",GetLastError());
      return(false);
     }
   uint expected=(uint)StringLen(payload);
   uint written=FileWriteString(handle,payload);
   FileFlush(handle);
   FileClose(handle);
   return(written==expected);
  }

void OnStart()
  {
   string testSymbol="AXJOURNALTEST";
   ulong testMagic=900000000+(ulong)(TimeLocal()%90000000);
   string fileName=StringFormat("AX_ExecutionQuality_%s_%I64u.csv",testSymbol,testMagic);
   if(FileIsExist(fileName))
     {
      PrintFormat("AX JOURNAL HARNESS ABORT: isolated fixture already exists (%s). No file changed.",fileName);
      return;
     }

   datetime now=TimeLocal();
   if(now<=0)
     {
      Print("AX JOURNAL HARNESS FAIL: local clock unavailable.");
      return;
     }
   string fixture=AX_JOURNAL_TEST_HEADER+"\r\n"+
                  StringFormat("%I64d,%s,%I64u,ENTRY,1,2000.0000000000,2000.2000000000,20.000,100.000,1,1,1.000,20\r\n",
                               (long)(now-30),testSymbol,testMagic)+
                  StringFormat("%I64d,%s,%I64u,ENTRY,broken,nan\r\n",
                               (long)(now-25),testSymbol,testMagic)+
                  StringFormat("%I64d,%s,%I64u,EXIT,-1,2000.0000000000,2000.2000000000,20.000,100.000,1,1,3.000,30\r\n",
                               (long)(now-20),testSymbol,testMagic)+
                  StringFormat("%I64d,%s,%I64u,ENTRY,1,2000.0000000000,2000.2000000000,20.000,100.000,1,1,2.000,25",
                               (long)(now-10),testSymbol,testMagic);
   if(!WriteFixture(fileName,fixture))
     {
      FileDelete(fileName);
      Print("AX JOURNAL HARNESS FAIL: fixture write/length verification failed.");
      return;
     }

   CExecutionQualityJournal journal;
   if(!journal.Init(testSymbol,testMagic))
     {
      FileDelete(fileName);
      Print("AX JOURNAL HARNESS FAIL: production journal Init rejected fixture.");
      return;
     }

   CSpreadCostIntelligence restored;
   int entryCount=0,exitCount=0;
   if(!journal.RestoreRecentSamples(restored,now,3600,entryCount,exitCount) ||
      entryCount!=2 || exitCount!=1 ||
      restored.FillSlippageSampleCount()!=2 ||
      restored.ExitSlippageSampleCount()!=1)
     {
      journal.Deinit();
      FileDelete(fileName);
      PrintFormat("AX JOURNAL HARNESS FAIL: corrupt-row replay mismatch entry=%d exit=%d.",
                  entryCount,exitCount);
      return;
     }

   if(!journal.Record(now,"ENTRY",1,2000.000,2000.200,0.010,
                      100.0,1,1,2.5,25))
     {
      journal.Deinit();
      FileDelete(fileName);
      Print("AX JOURNAL HARNESS FAIL: append after damaged tail was rejected.");
      return;
     }
   journal.Deinit();

   CExecutionQualityJournal restarted;
   if(!restarted.Init(testSymbol,testMagic))
     {
      FileDelete(fileName);
      Print("AX JOURNAL HARNESS FAIL: restart recovery rejected appended journal.");
      return;
     }
   CSpreadCostIntelligence replayed;
   entryCount=0;
   exitCount=0;
   bool replayOk=restarted.RestoreRecentSamples(replayed,now,3600,
                                                  entryCount,exitCount);
   bool countsOk=(entryCount==3 && exitCount==1 &&
                  replayed.FillSlippageSampleCount()==3 &&
                  replayed.ExitSlippageSampleCount()==1);
   restarted.Deinit();
   bool deleted=FileDelete(fileName);

   if(!replayOk || !countsOk || !deleted)
     {
      PrintFormat("AX JOURNAL HARNESS FAIL: restart replay entry=%d exit=%d cleanup=%s.",
                  entryCount,exitCount,deleted?"ok":"failed");
      return;
     }

   Print("AX JOURNAL HARNESS PASS: malformed middle row skipped; valid final row without line terminator preserved; next append separated; restart restored 3 ENTRY and 1 EXIT samples. No broker orders submitted.");
  }
//+------------------------------------------------------------------+
