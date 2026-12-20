//+------------------------------------------------------------------+
//| AccountFlipCapitalLedgerV2.mqh                                   |
//| Strict v2 record schema and read-only validation primitives.     |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_ACCOUNTFLIPCAPITALLEDGERV2_MQH
#define AX_ACCOUNTFLIPCAPITALLEDGERV2_MQH

enum ENUM_AX_CAPITAL_EVENT_V2
  {
   AX_CAPITAL_V2_TRADE=1,
   AX_CAPITAL_V2_EXTERNAL_FLOW=2,
   AX_CAPITAL_V2_STANDALONE_COST=3
  };

enum ENUM_AX_COST_ATTRIBUTION
  {
   AX_COST_ATTR_LEGACY_UNASSESSED=0,
   AX_COST_ATTR_CONFIRMED_EA_OWNED=1,
   AX_COST_ATTR_UNALLOCATED=2,
   AX_COST_ATTR_AMBIGUOUS=3
  };

struct SAxCapitalLedgerRecordV2
  {
   long sequence;
   ulong dealTicket;
   long timeMsc;
   ulong magic;
   ulong positionIdentifier;
   string symbol;
   ENUM_AX_CAPITAL_EVENT_V2 eventType;
   long dealType;
   ENUM_AX_COST_ATTRIBUTION attributionStatus;
   double profit;
   double swap;
   double commission;
   double fee;
   double externalFlow;
  };

class CAccountFlipCapitalLedgerV2
  {
private:
   long m_login;
   ulong m_magic;
   uint m_serverHash;
   int m_migrationLockHandle;
   int m_activeHandle;
   bool m_activeReady;
   string m_activeFileName;
   string m_activeIdentity;
   long m_activeSequence;
   int m_activeBaseCount;
   double m_activeStrategyNet;
   double m_activeExternalFlows;
   double m_activeStandaloneCosts;
   SAxCapitalLedgerRecordV2 m_activeRecords[];

   uint HashText(const string value) const
     {
      uint hash=2166136261;
      for(int i=0;i<StringLen(value);i++)
        {
         hash^=(uint)StringGetCharacter(value,i);
         hash*=16777619;
        }
      return(hash);
     }

   string SerializeLegacyV1(const long sequence,const ulong ticket,
                             const long timeMsc,const ulong magic,
                             const string symbol,const int eventType,
                             const long dealType,const double profit,
                             const double swap,const double commission,
                             const double fee,const double externalFlow) const
     {
      string payload=StringFormat(
         "AXCL|1|%I64d|%I64u|%I64d|%I64u|%s|%d|%d|%s|%s|%s|%s|%s",
         sequence,ticket,timeMsc,magic,symbol,eventType,(int)dealType,
         StringFormat("%.17g",profit),StringFormat("%.17g",swap),
         StringFormat("%.17g",commission),StringFormat("%.17g",fee),
         StringFormat("%.17g",externalFlow));
      return(payload+"|"+IntegerToString((long)HashText(payload)));
     }

   void HashJournalCharacter(const ushort value,uint &hashA,uint &hashB) const
     {
      hashA^=(uint)value;
      hashA*=16777619;
      hashB^=(uint)value;
      hashB*=2246822519;
      hashB^=(hashB>>13);
     }

   bool CalculateRawFileFingerprint(const string fileName,
                                     uint &hashA,uint &hashB,
                                     long &fileSize,long &modifyDate) const
     {
      hashA=2166136261;
      hashB=5381;
      fileSize=0;
      modifyDate=0;
      int handle=FileOpen(fileName,FILE_READ|FILE_BIN|FILE_SHARE_READ);
      if(handle==INVALID_HANDLE)
         return(false);
      fileSize=FileGetInteger(handle,FILE_SIZE);
      modifyDate=FileGetInteger(handle,FILE_MODIFY_DATE);
      if(fileSize<=0)
        {
         FileClose(handle);
         return(false);
        }

      uchar buffer[4096];
      long remaining=fileSize;
      uchar previousByte=0;
      bool hasPrevious=false;
      bool lastPairWasCRLF=false;
      long byteOffset=0;
      while(remaining>0)
        {
         int requested=(int)MathMin(remaining,4096);
         uint received=FileReadArray(handle,buffer,0,requested);
         if(received!=(uint)requested)
           {
            FileClose(handle);
            return(false);
           }
         for(int i=0;i<requested;i++)
           {
            uchar currentByte=buffer[i];
            // V1 writes ANSI text with CRLF record delimiters. Reject UTF-16
            // BOMs, NUL bytes, lone CR and lone LF before text-mode decoding.
            if((byteOffset==0 && currentByte==0xFF) ||
               currentByte==0x00 ||
               (hasPrevious && previousByte==13 && currentByte!=10) ||
               (currentByte==10 && (!hasPrevious || previousByte!=13)))
              {
               FileClose(handle);
               return(false);
              }
            lastPairWasCRLF=(hasPrevious && previousByte==13 && currentByte==10);
            hashA^=(uint)currentByte;
            hashA*=16777619;
            hashB^=(uint)currentByte;
            hashB*=2246822519;
            hashB^=(hashB>>13);
            previousByte=currentByte;
            hasPrevious=true;
            byteOffset++;
           }
         remaining-=requested;
        }
      if(!lastPairWasCRLF)
        {
         FileClose(handle);
         return(false);
        }
      long finalPosition=FileTell(handle);
      long finalSize=FileGetInteger(handle,FILE_SIZE);
      long finalModify=FileGetInteger(handle,FILE_MODIFY_DATE);
      FileClose(handle);
      return(finalPosition==fileSize && finalSize==fileSize &&
             finalModify==modifyDate);
     }

   bool IsTradeDeal(const long type) const
     {
      return(type==DEAL_TYPE_BUY || type==DEAL_TYPE_SELL);
     }

   bool IsExternalAdjustment(const long type) const
     {
      return(type==DEAL_TYPE_BALANCE || type==DEAL_TYPE_CREDIT ||
             type==DEAL_TYPE_CHARGE || type==DEAL_TYPE_BONUS ||
             type==DEAL_TYPE_CORRECTION || type==DEAL_TYPE_INTEREST ||
             type==DEAL_TYPE_TAX);
     }

   bool IsAttributionValid(const ENUM_AX_CAPITAL_EVENT_V2 eventType,
                           const ENUM_AX_COST_ATTRIBUTION status) const
     {
      if(eventType==AX_CAPITAL_V2_TRADE ||
         eventType==AX_CAPITAL_V2_EXTERNAL_FLOW)
         return(status==AX_COST_ATTR_LEGACY_UNASSESSED);
      if(eventType==AX_CAPITAL_V2_STANDALONE_COST)
         return(status==AX_COST_ATTR_CONFIRMED_EA_OWNED ||
                status==AX_COST_ATTR_UNALLOCATED ||
                status==AX_COST_ATTR_AMBIGUOUS);
      return(false);
     }

   bool IsCommissionDeal(const long type) const
     {
      return(type==DEAL_TYPE_COMMISSION ||
             type==DEAL_TYPE_COMMISSION_DAILY ||
             type==DEAL_TYPE_COMMISSION_MONTHLY ||
             type==DEAL_TYPE_COMMISSION_AGENT_DAILY ||
             type==DEAL_TYPE_COMMISSION_AGENT_MONTHLY);
     }

   // Only exclusive EA position histories qualify a standalone charge as
   // EA-owned. Mixed/manual/netting histories remain ambiguous.
   ENUM_AX_COST_ATTRIBUTION ClassifyPositionCost(const ulong positionIdentifier,
                                                  string &symbol) const
     {
      if(positionIdentifier==0 ||
         positionIdentifier>9223372036854775807)
         return(AX_COST_ATTR_UNALLOCATED);
      if(!HistorySelectByPosition((long)positionIdentifier))
         return(AX_COST_ATTR_AMBIGUOUS);
      bool foundEA=false;
      bool foundOther=false;
      int total=HistoryDealsTotal();
      for(int i=0;i<total;i++)
        {
         ulong historyTicket=HistoryDealGetTicket(i);
         if(historyTicket==0)
            return(AX_COST_ATTR_AMBIGUOUS);
         long historyType=HistoryDealGetInteger(historyTicket,DEAL_TYPE);
         if(!IsTradeDeal(historyType))
            continue;
         ulong historyMagic=(ulong)HistoryDealGetInteger(historyTicket,DEAL_MAGIC);
         if(historyMagic==m_magic)
           {
            foundEA=true;
            if(symbol=="")
               symbol=HistoryDealGetString(historyTicket,DEAL_SYMBOL);
           }
         else
            foundOther=true;
        }
      if(foundEA && !foundOther)
         return(AX_COST_ATTR_CONFIRMED_EA_OWNED);
      if(foundEA && foundOther)
         return(AX_COST_ATTR_AMBIGUOUS);
      return(AX_COST_ATTR_UNALLOCATED);
     }

public:
                     CAccountFlipCapitalLedgerV2(void)
     {
      m_login=0;
      m_magic=0;
      m_serverHash=0;
      m_migrationLockHandle=INVALID_HANDLE;
      m_activeHandle=INVALID_HANDLE;
      m_activeReady=false;
      m_activeFileName="";
      m_activeIdentity="";
      m_activeSequence=0;
      m_activeBaseCount=0;
      m_activeStrategyNet=0.0;
      m_activeExternalFlows=0.0;
      m_activeStandaloneCosts=0.0;
      ArrayResize(m_activeRecords,0);
     }

                    ~CAccountFlipCapitalLedgerV2(void)
     {
      CloseActiveJournal();
      ReleaseMigrationLock();
     }

   bool Configure(const long login,const ulong magic,const string server)
     {
      if(m_migrationLockHandle!=INVALID_HANDLE ||
         login<=0 || magic==0 || server=="")
         return(false);
      m_login=login;
      m_magic=magic;
      m_serverHash=HashText(server);
      return(true);
     }

   bool IsConfigured(void) const
     {
      return(m_login>0 && m_magic>0);
     }

   // A persistent zero-content file acts as a named mutex. The exclusive
   // MQL file handle is the lock; the file itself is intentionally retained
   // so a process crash cannot leave a stale logical lock behind.
   string MigrationLockFileName(void) const
     {
      if(!IsConfigured())
         return("");
      return(StringFormat("FlipDemon_CapitalV2_Migration_%I64d_%I64u_%u.lock",
                          m_login,m_magic,m_serverHash));
     }

   bool AcquireMigrationLock(void)
     {
      if(!IsConfigured())
         return(false);
      if(m_migrationLockHandle!=INVALID_HANDLE)
         return(true);

      string lockFile=MigrationLockFileName();
      if(lockFile=="")
         return(false);

      ResetLastError();
      // No FILE_SHARE_READ or FILE_SHARE_WRITE: another migration process
      // cannot acquire the same lock while this handle remains open.
      int handle=FileOpen(lockFile,FILE_READ|FILE_WRITE|FILE_BIN);
      if(handle==INVALID_HANDLE)
         return(false);

      // READ|WRITE must preserve an existing file. Reject unexpected content
      // instead of truncating or silently repurposing an artifact.
      if(FileSize(handle)!=0)
        {
         FileClose(handle);
         return(false);
        }
      m_migrationLockHandle=handle;
      return(true);
     }

   void ReleaseMigrationLock(void)
     {
      if(m_migrationLockHandle!=INVALID_HANDLE)
         FileClose(m_migrationLockHandle);
      m_migrationLockHandle=INVALID_HANDLE;
     }

   bool HasMigrationLock(void) const
     {
      return(m_migrationLockHandle!=INVALID_HANDLE);
     }

   bool BuildMigrationArtifactNames(const string migrationIdentity,
                                    string &stageFileName,
                                    string &markerFileName) const
     {
      stageFileName="";
      markerFileName="";
      if(!IsConfigured() || migrationIdentity=="" ||
         StringFind(migrationIdentity,"|")>=0 ||
         StringFind(migrationIdentity,"/")>=0 ||
         StringFind(migrationIdentity,"\\")>=0)
         return(false);
      string prefix=StringFormat("FlipDemon_CapitalV2_%I64d_%I64u_%u_%s",
                                 m_login,m_magic,m_serverHash,migrationIdentity);
      stageFileName=prefix+".stage";
      markerFileName=prefix+".complete";
      return(true);
     }

   // The migrated stage is immutable. Live accounting starts in a separate
   // journal whose header binds it to the exact verified migration snapshot.
   bool BuildActiveJournalFileName(const string migrationIdentity,
                                   string &activeFileName) const
     {
      activeFileName="";
      if(!IsConfigured() || migrationIdentity=="" ||
         StringFind(migrationIdentity,"|")>=0 ||
         StringFind(migrationIdentity,"/")>=0 ||
         StringFind(migrationIdentity,"\\")>=0)
         return(false);
      string prefix=StringFormat("FlipDemon_CapitalV2_%I64d_%I64u_%u_%s",
                                 m_login,m_magic,m_serverHash,migrationIdentity);
      activeFileName=prefix+".active";
      return(true);
     }

   // Carry V2-only standalone costs forward when the V1 snapshot changes.
   // Every prior generation is read and validated in full. Only standalone
   // cost events are imported because V1 already supplies trade and external
   // flow records for the current snapshot. Conflicting duplicate tickets
   // quarantine startup instead of silently dropping or double-counting costs.
   bool CarryForwardStandaloneCosts(const string migrationIdentity,
                                    SAxCapitalLedgerRecordV2 &records[],
                                    double &strategyNet,
                                    double &externalFlows,
                                    double &standaloneCosts)
     {
      if(!IsConfigured() || !HasMigrationLock() || migrationIdentity=="" ||
         !MathIsValidNumber(strategyNet) ||
         !MathIsValidNumber(externalFlows) ||
         !MathIsValidNumber(standaloneCosts))
         return(false);

      string currentActiveName="";
      if(!BuildActiveJournalFileName(migrationIdentity,currentActiveName))
         return(false);
      string pattern=StringFormat("FlipDemon_CapitalV2_%I64d_%I64u_%u_*.active",
                                  m_login,m_magic,m_serverHash);
      string foundName="";
      long search=FileFindFirst(pattern,foundName);
      if(search==INVALID_HANDLE)
         return(true); // No earlier active generation exists.

      bool valid=true;
      do
        {
         if(foundName==currentActiveName)
            continue;

         uint firstHashA=0,firstHashB=0,finalHashA=0,finalHashB=0;
         long firstSize=0,firstModify=0,finalSize=0,finalModify=0;
         if(!CalculateRawFileFingerprint(foundName,firstHashA,firstHashB,
                                         firstSize,firstModify))
           {
            valid=false;
            break;
           }

         int handle=FileOpen(foundName,FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
         if(handle==INVALID_HANDLE)
           {
            valid=false;
            break;
           }
         bool fileValid=true;
         if(FileIsEnding(handle))
            fileValid=false;
         string header="";
         if(fileValid)
           {
            header=FileReadString(handle);
            fileValid=(FileIsLineEnding(handle));
           }
         string fields[];
         if(fileValid && StringSplit(header,'|',fields)!=10)
            fileValid=false;
         if(fileValid)
           {
            fileValid=(fields[0]=="AXCL" && fields[1]=="2ACTIVE" &&
                       StringToInteger(fields[2])==m_login &&
                       (ulong)StringToInteger(fields[3])==m_magic &&
                       (uint)StringToInteger(fields[4])==m_serverHash &&
                       fields[5]!="" &&
                       StringFind(fields[5],"|")<0 &&
                       StringFind(fields[5],"/")<0 &&
                       StringFind(fields[5],"\\")<0);
           }

         long baseSequence=0;
         double strategy=0.0,external=0.0,costs=0.0;
         if(fileValid)
           {
            baseSequence=StringToInteger(fields[6]);
            strategy=StringToDouble(fields[7]);
            external=StringToDouble(fields[8]);
            costs=StringToDouble(fields[9]);
            fileValid=(baseSequence>=0 &&
                       MathIsValidNumber(strategy) &&
                       MathIsValidNumber(external) &&
                       MathIsValidNumber(costs) &&
                       ValidateActiveJournalHeader(header,fields[5],
                                                    baseSequence,strategy,
                                                    external,costs));
           }
         if(baseSequence==9223372036854775807)
            fileValid=false;

         long expectedSequence=baseSequence+1;
         ulong seenTickets[];
         while(fileValid && !FileIsEnding(handle))
           {
            string line=FileReadString(handle);
            SAxCapitalLedgerRecordV2 record;
            if(line=="" || !FileIsLineEnding(handle) ||
               !Parse(line,record) || record.sequence!=expectedSequence)
              {
               fileValid=false;
               break;
              }
            for(int prior=0;prior<ArraySize(seenTickets);prior++)
               if(seenTickets[prior]==record.dealTicket)
                 {
                  fileValid=false;
                  break;
                 }
            if(!fileValid)
               break;
            int seenCount=ArraySize(seenTickets);
            if(ArrayResize(seenTickets,seenCount+1)!=seenCount+1)
              {
               fileValid=false;
               break;
              }
            seenTickets[seenCount]=record.dealTicket;
            if(!AdvanceTotals(record,strategy,external,costs))
              {
               fileValid=false;
               break;
              }

            if(record.eventType==AX_CAPITAL_V2_STANDALONE_COST)
              {
               int existing=-1;
               for(int i=0;i<ArraySize(records);i++)
                  if(records[i].dealTicket==record.dealTicket)
                    {
                     existing=i;
                     break;
                    }
               if(existing>=0)
                 {
                  if(!SameDealPayload(records[existing],record))
                     fileValid=false;
                 }
               else
                 {
                  int count=ArraySize(records);
                  if(count==2147483647 ||
                     ArrayResize(records,count+1)!=count+1)
                    {
                     fileValid=false;
                     break;
                    }
                  record.sequence=(long)count+1;
                  if(!ValidateRecord(record) ||
                     !AdvanceTotals(record,strategyNet,externalFlows,
                                    standaloneCosts))
                    {
                     ArrayResize(records,count);
                     fileValid=false;
                     break;
                    }
                  records[count]=record;
                 }
              }
            if(expectedSequence==9223372036854775807)
               fileValid=false;
            else
               expectedSequence++;
           }

         long readPosition=FileTell(handle);
         long readSize=FileGetInteger(handle,FILE_SIZE);
         FileClose(handle);
         bool stable=CalculateRawFileFingerprint(foundName,finalHashA,finalHashB,
                                                  finalSize,finalModify);
         if(!fileValid || readPosition!=readSize || !stable ||
            firstHashA!=finalHashA || firstHashB!=finalHashB ||
            firstSize!=finalSize || firstModify!=finalModify)
           {
            valid=false;
            break;
           }
        }
      while(FileFindNext(search,foundName));
      FileFindClose(search);
      return(valid);
     }

   // baseSequence and totals are copied from the fully verified migration
   // snapshot. New active-journal records must continue at baseSequence + 1.
   string ActiveJournalHeader(const string migrationIdentity,
                              const long baseSequence,
                              const double baseStrategyNet,
                              const double baseExternalFlows,
                              const double baseStandaloneCosts) const
     {
      if(!IsConfigured() || migrationIdentity=="" || baseSequence<0 ||
         StringFind(migrationIdentity,"|")>=0 ||
         StringFind(migrationIdentity,"/")>=0 ||
         StringFind(migrationIdentity,"\\")>=0 ||
         !MathIsValidNumber(baseStrategyNet) ||
         !MathIsValidNumber(baseExternalFlows) ||
         !MathIsValidNumber(baseStandaloneCosts))
         return("");
      return(StringFormat("AXCL|2ACTIVE|%I64d|%I64u|%u|%s|%I64d|%s|%s|%s",
                          m_login,m_magic,m_serverHash,migrationIdentity,
                          baseSequence,StringFormat("%.17g",baseStrategyNet),
                          StringFormat("%.17g",baseExternalFlows),
                          StringFormat("%.17g",baseStandaloneCosts)));
     }

   bool ValidateActiveJournalHeader(const string header,
                                    const string migrationIdentity,
                                    const long baseSequence,
                                    const double baseStrategyNet,
                                    const double baseExternalFlows,
                                    const double baseStandaloneCosts) const
     {
      string expected=ActiveJournalHeader(migrationIdentity,baseSequence,
                                          baseStrategyNet,baseExternalFlows,
                                          baseStandaloneCosts);
      return(expected!="" && header==expected);
     }

   bool SameDealPayload(const SAxCapitalLedgerRecordV2 &left,
                        const SAxCapitalLedgerRecordV2 &right) const
     {
      return(left.dealTicket==right.dealTicket &&
             left.timeMsc==right.timeMsc && left.magic==right.magic &&
             left.positionIdentifier==right.positionIdentifier &&
             left.symbol==right.symbol && left.eventType==right.eventType &&
             left.dealType==right.dealType &&
             left.attributionStatus==right.attributionStatus &&
             left.profit==right.profit && left.swap==right.swap &&
             left.commission==right.commission && left.fee==right.fee &&
             left.externalFlow==right.externalFlow);
     }

   void CloseActiveJournal(void)
     {
      if(m_activeHandle!=INVALID_HANDLE)
         FileClose(m_activeHandle);
      m_activeHandle=INVALID_HANDLE;
      m_activeReady=false;
     }

   // Load the immutable migration snapshot as the sequence and ticket base.
   // Existing active records are replayed and validated before append access
   // is granted. No partial record is truncated or repaired.
   bool InitializeActiveJournal(const string migrationIdentity,
                                const SAxCapitalLedgerRecordV2 &baseRecords[],
                                const double baseStrategyNet,
                                const double baseExternalFlows,
                                const double baseStandaloneCosts)
     {
      CloseActiveJournal();
      ArrayResize(m_activeRecords,0);
      m_activeFileName="";
      m_activeIdentity="";
      m_activeSequence=0;
      m_activeBaseCount=0;
      m_activeStrategyNet=0.0;
      m_activeExternalFlows=0.0;
      m_activeStandaloneCosts=0.0;
      if(!IsConfigured() || !HasMigrationLock() ||
         !MathIsValidNumber(baseStrategyNet) ||
         !MathIsValidNumber(baseExternalFlows) ||
         !MathIsValidNumber(baseStandaloneCosts))
         return(false);

      int baseCount=ArraySize(baseRecords);
      if(ArrayResize(m_activeRecords,baseCount)!=baseCount)
         return(false);
      double strategy=0.0,external=0.0,costs=0.0;
      ulong tickets[];
      if(ArrayResize(tickets,baseCount)!=baseCount)
        {
         ArrayResize(m_activeRecords,0);
         return(false);
        }
      for(int i=0;i<baseCount;i++)
        {
         if(baseRecords[i].sequence!=(long)i+1 ||
            !ValidateRecord(baseRecords[i]))
           {
            ArrayResize(m_activeRecords,0);
            return(false);
           }
         for(int prior=0;prior<i;prior++)
            if(tickets[prior]==baseRecords[i].dealTicket)
              {
               ArrayResize(m_activeRecords,0);
               return(false);
              }
         tickets[i]=baseRecords[i].dealTicket;
         m_activeRecords[i]=baseRecords[i];
         if(!AdvanceTotals(baseRecords[i],strategy,external,costs))
           {
            ArrayResize(m_activeRecords,0);
            return(false);
           }
        }
      if(strategy!=baseStrategyNet || external!=baseExternalFlows ||
         costs!=baseStandaloneCosts)
        {
         ArrayResize(m_activeRecords,0);
         return(false);
        }

      string activeName="";
      if(!BuildActiveJournalFileName(migrationIdentity,activeName))
        {
         ArrayResize(m_activeRecords,0);
         return(false);
        }
      string expectedHeader=ActiveJournalHeader(migrationIdentity,baseCount,
                                                strategy,external,costs);
      if(expectedHeader=="")
        {
         ArrayResize(m_activeRecords,0);
         return(false);
        }

      bool exists=FileIsExist(activeName);
      if(!exists)
        {
         int create=FileOpen(activeName,FILE_WRITE|FILE_TXT|FILE_ANSI);
         if(create==INVALID_HANDLE)
           {
            ArrayResize(m_activeRecords,0);
            return(false);
           }
         string headerLine=expectedHeader+"\r\n";
         uint expected=(uint)StringLen(headerLine);
         uint written=FileWriteString(create,headerLine);
         FileFlush(create);
         bool created=(written==expected && FileSize(create)==(long)expected);
         FileClose(create);
         if(!created)
           {
            ArrayResize(m_activeRecords,0);
            return(false);
           }
        }

      uint initialHashA=0,initialHashB=0;
      long initialSize=0,initialModify=0;
      if(!CalculateRawFileFingerprint(activeName,initialHashA,initialHashB,
                                      initialSize,initialModify))
        {
         ArrayResize(m_activeRecords,0);
         return(false);
        }
      int inspect=FileOpen(activeName,FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(inspect==INVALID_HANDLE)
        {
         ArrayResize(m_activeRecords,0);
         return(false);
        }
      bool valid=(!FileIsEnding(inspect) &&
                  FileReadString(inspect)==expectedHeader &&
                  FileIsLineEnding(inspect));
      while(valid && !FileIsEnding(inspect))
        {
         string line=FileReadString(inspect);
         SAxCapitalLedgerRecordV2 record;
         if(line=="" || !FileIsLineEnding(inspect) ||
            !Parse(line,record) ||
            record.sequence!=(long)ArraySize(m_activeRecords)+1)
           {
            valid=false;
            break;
           }
         for(int prior=0;prior<ArraySize(m_activeRecords);prior++)
            if(m_activeRecords[prior].dealTicket==record.dealTicket)
              {
               valid=false;
               break;
              }
         if(!valid)
            break;
         int count=ArraySize(m_activeRecords);
         if(ArrayResize(m_activeRecords,count+1)!=count+1)
           {
            valid=false;
            break;
           }
         m_activeRecords[count]=record;
         if(!AdvanceTotals(record,strategy,external,costs))
           {
            valid=false;
            break;
           }
        }
      long inspectPosition=FileTell(inspect);
      long inspectSize=FileGetInteger(inspect,FILE_SIZE);
      FileClose(inspect);
      uint finalHashA=0,finalHashB=0;
      long finalSize=0,finalModify=0;
      bool stable=CalculateRawFileFingerprint(activeName,finalHashA,finalHashB,
                                               finalSize,finalModify);
      if(!valid || inspectPosition!=inspectSize || !stable ||
         initialHashA!=finalHashA || initialHashB!=finalHashB ||
         initialSize!=finalSize || initialModify!=finalModify)
        {
         ArrayResize(m_activeRecords,0);
         return(false);
        }

      int append=FileOpen(activeName,FILE_READ|FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ|FILE_SHARE_WRITE);
      if(append==INVALID_HANDLE ||
         !FileSeek(append,0,SEEK_END))
        {
         if(append!=INVALID_HANDLE)
            FileClose(append);
         ArrayResize(m_activeRecords,0);
         return(false);
        }
      m_activeHandle=append;
      m_activeFileName=activeName;
      m_activeIdentity=migrationIdentity;
      m_activeSequence=(long)ArraySize(m_activeRecords);
      m_activeBaseCount=baseCount;
      m_activeStrategyNet=strategy;
      m_activeExternalFlows=external;
      m_activeStandaloneCosts=costs;
      m_activeReady=true;
      return(true);
     }

   bool AppendActiveRecord(const SAxCapitalLedgerRecordV2 &candidate)
     {
      if(!m_activeReady || m_activeHandle==INVALID_HANDLE ||
         !HasMigrationLock())
         return(false);
      if(candidate.dealTicket==0)
         return(false);
      for(int i=0;i<ArraySize(m_activeRecords);i++)
        {
         if(m_activeRecords[i].dealTicket!=candidate.dealTicket)
            continue;
         return(SameDealPayload(m_activeRecords[i],candidate));
        }

      SAxCapitalLedgerRecordV2 record=candidate;
      if(m_activeSequence==9223372036854775807)
         return(false);
      record.sequence=m_activeSequence+1;
      if(!ValidateRecord(record))
         return(false);
      double nextStrategy=m_activeStrategyNet;
      double nextExternal=m_activeExternalFlows;
      double nextCosts=m_activeStandaloneCosts;
      if(!AdvanceTotals(record,nextStrategy,nextExternal,nextCosts))
         return(false);
      int count=ArraySize(m_activeRecords);
      if(ArrayResize(m_activeRecords,count+1)!=count+1)
         return(false);
      string serialized=Serialize(record);
      if(serialized=="")
        {
         ArrayResize(m_activeRecords,count);
         return(false);
        }
      string line=serialized+"\r\n";
      uint expected=(uint)StringLen(line);
      uint written=FileWriteString(m_activeHandle,line);
      FileFlush(m_activeHandle);
      if(written!=expected)
        {
         m_activeReady=false;
         return(false);
        }
      m_activeRecords[count]=record;
      m_activeSequence=record.sequence;
      m_activeStrategyNet=nextStrategy;
      m_activeExternalFlows=nextExternal;
      m_activeStandaloneCosts=nextCosts;
      return(true);
     }

   // Multiple EA instances can share one account/magic journal. The mutex
   // serializes writes, but each instance has its own memory. Re-read the active
   // file under the lock before every live append so sequence and ticket state
   // include records written by other charts.
   bool RefreshActiveJournalUnderLock(void)
     {
      if(!IsActiveJournalReady() || m_activeIdentity=="" ||
         m_activeBaseCount<0 || m_activeBaseCount>ArraySize(m_activeRecords))
         return(false);
      SAxCapitalLedgerRecordV2 baseRecords[];
      if(ArrayResize(baseRecords,m_activeBaseCount)!=m_activeBaseCount)
         return(false);
      double baseStrategy=0.0,baseExternal=0.0,baseCosts=0.0;
      for(int i=0;i<m_activeBaseCount;i++)
        {
         baseRecords[i]=m_activeRecords[i];
         if(!AdvanceTotals(baseRecords[i],baseStrategy,baseExternal,baseCosts))
            return(false);
        }
      string identity=m_activeIdentity;
      return(InitializeActiveJournal(identity,baseRecords,
                                      baseStrategy,baseExternal,baseCosts));
     }

   // Normalize one broker deal into the active V2 accounting schema.
   // Deal tickets are idempotency keys; standalone commissions are attributed
   // only when linked position history proves exclusive EA ownership.
   bool ObserveBrokerDeal(const ulong ticket)
     {
      if(!IsActiveJournalReady() || ticket==0 || !HistoryDealSelect(ticket))
         return(false);
      long dealType=HistoryDealGetInteger(ticket,DEAL_TYPE);
      long timeMsc=HistoryDealGetInteger(ticket,DEAL_TIME_MSC);
      ulong dealMagic=(ulong)HistoryDealGetInteger(ticket,DEAL_MAGIC);
      ulong positionId=(ulong)HistoryDealGetInteger(ticket,DEAL_POSITION_ID);
      string symbol=HistoryDealGetString(ticket,DEAL_SYMBOL);
      if(timeMsc<=0)
         return(false);

      SAxCapitalLedgerRecordV2 record;
      record.dealTicket=ticket;
      record.timeMsc=timeMsc;
      record.magic=dealMagic;
      record.positionIdentifier=positionId;
      record.symbol=symbol;
      record.dealType=dealType;
      record.profit=0.0;
      record.swap=0.0;
      record.commission=0.0;
      record.fee=0.0;
      record.externalFlow=0.0;
      record.attributionStatus=AX_COST_ATTR_LEGACY_UNASSESSED;

      if(IsExternalAdjustment(dealType))
        {
         record.eventType=AX_CAPITAL_V2_EXTERNAL_FLOW;
         record.externalFlow=HistoryDealGetDouble(ticket,DEAL_PROFIT);
         if(HistoryDealGetDouble(ticket,DEAL_COMMISSION)!=0.0 ||
            HistoryDealGetDouble(ticket,DEAL_FEE)!=0.0)
            return(false);
         record.positionIdentifier=0;
         return(AppendActiveRecord(record));
        }
      if(IsTradeDeal(dealType))
        {
         if(dealMagic!=m_magic)
            return(true);
         record.eventType=AX_CAPITAL_V2_TRADE;
         record.profit=HistoryDealGetDouble(ticket,DEAL_PROFIT);
         record.swap=HistoryDealGetDouble(ticket,DEAL_SWAP);
         record.commission=HistoryDealGetDouble(ticket,DEAL_COMMISSION);
         record.fee=HistoryDealGetDouble(ticket,DEAL_FEE);
         return(AppendActiveRecord(record));
        }
      if(!IsCommissionDeal(dealType))
         return(true);

      double commission=HistoryDealGetDouble(ticket,DEAL_PROFIT)+
                        HistoryDealGetDouble(ticket,DEAL_COMMISSION);
      double fee=HistoryDealGetDouble(ticket,DEAL_FEE);
      if(!MathIsValidNumber(commission) || !MathIsValidNumber(fee))
         return(false);
      if(commission==0.0 && fee==0.0)
         return(true);
      record.eventType=AX_CAPITAL_V2_STANDALONE_COST;
      record.commission=commission;
      record.fee=fee;
      record.attributionStatus=ClassifyPositionCost(positionId,symbol);
      record.symbol=symbol;
      return(AppendActiveRecord(record));
     }

   int FindActiveRecordIndex(const ulong ticket) const
     {
      if(ticket==0)
         return(-1);
      for(int i=0;i<ArraySize(m_activeRecords);i++)
         if(m_activeRecords[i].dealTicket==ticket)
            return(i);
      return(-1);
     }

   bool VerifyActiveRecordAgainstBroker(const SAxCapitalLedgerRecordV2 &record) const
     {
      if(record.dealTicket==0 || !HistoryDealSelect(record.dealTicket))
         return(false);
      long brokerTime=HistoryDealGetInteger(record.dealTicket,DEAL_TIME_MSC);
      ulong brokerMagic=(ulong)HistoryDealGetInteger(record.dealTicket,DEAL_MAGIC);
      ulong brokerPosition=(ulong)HistoryDealGetInteger(record.dealTicket,DEAL_POSITION_ID);
      long brokerType=HistoryDealGetInteger(record.dealTicket,DEAL_TYPE);
      string brokerSymbol=HistoryDealGetString(record.dealTicket,DEAL_SYMBOL);
      if(brokerTime!=record.timeMsc || brokerMagic!=record.magic ||
         brokerType!=record.dealType || brokerSymbol!=record.symbol)
         return(false);
      if(record.positionIdentifier!=0 &&
         brokerPosition!=record.positionIdentifier)
         return(false);

      double brokerProfit=HistoryDealGetDouble(record.dealTicket,DEAL_PROFIT);
      double brokerSwap=HistoryDealGetDouble(record.dealTicket,DEAL_SWAP);
      double brokerCommission=HistoryDealGetDouble(record.dealTicket,DEAL_COMMISSION);
      double brokerFee=HistoryDealGetDouble(record.dealTicket,DEAL_FEE);
      if(record.eventType==AX_CAPITAL_V2_TRADE)
         return(record.profit==brokerProfit && record.swap==brokerSwap &&
                record.commission==brokerCommission && record.fee==brokerFee &&
                record.externalFlow==0.0);
      if(record.eventType==AX_CAPITAL_V2_EXTERNAL_FLOW)
         return(record.externalFlow==brokerProfit && record.profit==0.0 &&
                record.swap==0.0 && record.commission==0.0 &&
                record.fee==0.0);
      if(record.eventType==AX_CAPITAL_V2_STANDALONE_COST)
         return(record.profit==0.0 && record.swap==0.0 &&
                record.commission==brokerProfit+brokerCommission &&
                record.fee==brokerFee && record.externalFlow==0.0);
      return(false);
     }

   // Reconcile the complete broker history snapshot against every durable
   // active record, then ingest eligible missing deals from the same snapshot.
   // Any missing or changed journaled deal quarantines reconciliation.
   bool ReconcileActiveHistory(const datetime fromTime=0)
     {
      if(!IsActiveJournalReady() || fromTime<0 ||
         !HistorySelect(fromTime,TimeCurrent()))
         return(false);

      int brokerCount=HistoryDealsTotal();
      ulong brokerTickets[];
      if(ArrayResize(brokerTickets,brokerCount)!=brokerCount)
         return(false);
      for(int i=0;i<brokerCount;i++)
        {
         brokerTickets[i]=HistoryDealGetTicket(i);
         if(brokerTickets[i]==0)
            return(false);
        }

      int journalCount=ArraySize(m_activeRecords);
      for(int j=0;j<journalCount;j++)
         if(!VerifyActiveRecordAgainstBroker(m_activeRecords[j]))
            return(false);

      // HistoryDealSelect and HistorySelectByPosition change the terminal's
      // current history selection. The ticket snapshot above remains stable.
      for(int k=0;k<brokerCount;k++)
        {
         // Existing migrated V1 records intentionally carry position ID zero
         // and legacy attribution. Verify them above, but do not reinterpret
         // their historical schema through the live V2 classifier.
         if(FindActiveRecordIndex(brokerTickets[k])>=0)
            continue;
         if(!ObserveBrokerDeal(brokerTickets[k]))
            return(false);
        }

      return(IsActiveJournalReady());
     }

   // Loaded-state checks support read-only consumers between broker callbacks.
   // Mutating operations still require the exclusive migration mutex.
   bool IsActiveJournalLoaded(void) const
     {
      return(m_activeReady && m_activeHandle!=INVALID_HANDLE);
     }

   bool IsActiveJournalReady(void) const
     {
      return(IsActiveJournalLoaded() && HasMigrationLock());
     }

   long ActiveJournalSequence(void) const
     {
      return(IsActiveJournalLoaded()?m_activeSequence:0);
     }

   double ActiveStrategyNet(void) const
     {
      return(IsActiveJournalLoaded()?m_activeStrategyNet:0.0);
     }

   double ActiveExternalFlows(void) const
     {
      return(IsActiveJournalLoaded()?m_activeExternalFlows:0.0);
     }

   double ActiveStandaloneCosts(void) const
     {
      return(IsActiveJournalLoaded()?m_activeStandaloneCosts:0.0);
     }

   // Return a complete EA-attributed realized result. Unallocated or ambiguous
   // standalone costs block this value rather than being silently assigned.
   bool ActiveAccountedRealizedNet(double &realizedNet) const
     {
      realizedNet=0.0;
      if(!IsActiveJournalLoaded())
         return(false);
      double total=m_activeStrategyNet;
      for(int i=0;i<ArraySize(m_activeRecords);i++)
        {
         const SAxCapitalLedgerRecordV2 record=m_activeRecords[i];
         if(record.eventType!=AX_CAPITAL_V2_STANDALONE_COST)
            continue;
         if(record.attributionStatus!=AX_COST_ATTR_CONFIRMED_EA_OWNED)
            return(false);
         total+=record.commission+record.fee;
         if(!MathIsValidNumber(total))
            return(false);
        }
      realizedNet=total;
      return(true);
     }

   // Only BALANCE events represent deposits and withdrawals for period
   // normalization. Credits, bonuses, charges, corrections, interest and tax
   // remain separate account adjustments.
   bool NetBalanceCashFlowsSince(const datetime periodStart,double &netFlows) const
     {
      netFlows=0.0;
      if(!IsActiveJournalLoaded() || periodStart<=0)
         return(false);
      long startMsc=(long)periodStart*1000;
      for(int i=0;i<ArraySize(m_activeRecords);i++)
        {
         const SAxCapitalLedgerRecordV2 record=m_activeRecords[i];
         if(record.eventType!=AX_CAPITAL_V2_EXTERNAL_FLOW ||
            record.dealType!=DEAL_TYPE_BALANCE ||
            record.timeMsc<startMsc)
            continue;
         if(!MathIsValidNumber(record.externalFlow))
           {
            netFlows=0.0;
            return(false);
           }
         netFlows+=record.externalFlow;
         if(!MathIsValidNumber(netFlows))
           {
            netFlows=0.0;
            return(false);
           }
        }
      return(true);
     }

   string Header(const string migrationIdentity) const
     {
      if(!IsConfigured() || migrationIdentity=="")
         return("");
      return(StringFormat("AXCL|2|%I64d|%I64u|%u|%s",
                          m_login,m_magic,m_serverHash,migrationIdentity));
     }

   string Serialize(const SAxCapitalLedgerRecordV2 &r) const
     {
      if(!IsConfigured())
         return("");
      string payload=StringFormat(
         "AXCL|2|%I64d|%I64u|%I64d|%I64u|%I64u|%s|%d|%d|%d|%s|%s|%s|%s|%s",
         r.sequence,r.dealTicket,r.timeMsc,r.magic,r.positionIdentifier,
         r.symbol,(int)r.eventType,r.dealType,(int)r.attributionStatus,
         StringFormat("%.17g",r.profit),StringFormat("%.17g",r.swap),
         StringFormat("%.17g",r.commission),StringFormat("%.17g",r.fee),
         StringFormat("%.17g",r.externalFlow));
      return(payload+"|"+IntegerToString((long)HashText(payload)));
     }

   bool ValidateRecord(const SAxCapitalLedgerRecordV2 &r) const
     {
      if(!IsConfigured() || r.sequence<=0 || r.dealTicket==0 ||
         r.timeMsc<=0 || StringFind(r.symbol,"|")>=0)
         return(false);
      if(!MathIsValidNumber(r.profit) || !MathIsValidNumber(r.swap) ||
         !MathIsValidNumber(r.commission) || !MathIsValidNumber(r.fee) ||
         !MathIsValidNumber(r.externalFlow))
         return(false);
      if(!IsAttributionValid(r.eventType,r.attributionStatus))
         return(false);

      if(r.eventType==AX_CAPITAL_V2_TRADE)
         return(r.magic==m_magic && IsTradeDeal(r.dealType) &&
                r.symbol!="" && r.externalFlow==0.0);
      if(r.eventType==AX_CAPITAL_V2_EXTERNAL_FLOW)
         return(IsExternalAdjustment(r.dealType) && r.profit==0.0 &&
                r.swap==0.0 && r.commission==0.0 && r.fee==0.0 &&
                r.positionIdentifier==0);
      if(r.eventType==AX_CAPITAL_V2_STANDALONE_COST)
         return(r.profit==0.0 && r.swap==0.0 && r.externalFlow==0.0 &&
                (r.commission!=0.0 || r.fee!=0.0));
      return(false);
     }

   bool Parse(const string line,SAxCapitalLedgerRecordV2 &r) const
     {
      string f[];
      if(!IsConfigured() || StringSplit(line,'|',f)!=17 ||
         f[0]!="AXCL" || f[1]!="2")
         return(false);
      int delimiter=StringLen(line)-1;
      while(delimiter>=0 && StringGetCharacter(line,delimiter)!='|')
         delimiter--;
      if(delimiter<0 ||
         (uint)StringToInteger(f[16])!=HashText(StringSubstr(line,0,delimiter)))
         return(false);

      r.sequence=StringToInteger(f[2]);
      r.dealTicket=(ulong)StringToInteger(f[3]);
      r.timeMsc=StringToInteger(f[4]);
      r.magic=(ulong)StringToInteger(f[5]);
      r.positionIdentifier=(ulong)StringToInteger(f[6]);
      r.symbol=f[7];
      r.eventType=(ENUM_AX_CAPITAL_EVENT_V2)StringToInteger(f[8]);
      r.dealType=StringToInteger(f[9]);
      r.attributionStatus=(ENUM_AX_COST_ATTRIBUTION)StringToInteger(f[10]);
      r.profit=StringToDouble(f[11]);
      r.swap=StringToDouble(f[12]);
      r.commission=StringToDouble(f[13]);
      r.fee=StringToDouble(f[14]);
      r.externalFlow=StringToDouble(f[15]);

      if(!ValidateRecord(r))
         return(false);
      return(Serialize(r)==line);
     }

   // Validate the exact v1 identity header without opening or modifying files.
   bool ValidateLegacyV1Header(const string header) const
     {
      if(!IsConfigured())
         return(false);
      string expected=StringFormat("AXCL|1|%I64d|%I64u|%u",
                                   m_login,m_magic,m_serverHash);
      return(header==expected);
     }

   // Read-only v1 record decoder. The checksum, event semantics and canonical
   // byte representation are checked before a legacy record is accepted.
   bool ParseLegacyV1(const string line,SAxCapitalLedgerRecordV2 &converted) const
     {
      string f[];
      if(!IsConfigured() || StringSplit(line,'|',f)!=15 ||
         f[0]!="AXCL" || f[1]!="1")
         return(false);
      int delimiter=StringLen(line)-1;
      while(delimiter>=0 && StringGetCharacter(line,delimiter)!='|')
         delimiter--;
      if(delimiter<0 ||
         (uint)StringToInteger(f[14])!=HashText(StringSubstr(line,0,delimiter)))
         return(false);

      long sequence=StringToInteger(f[2]);
      ulong ticket=(ulong)StringToInteger(f[3]);
      long timeMsc=StringToInteger(f[4]);
      ulong recordMagic=(ulong)StringToInteger(f[5]);
      string symbol=f[6];
      int legacyEvent=(int)StringToInteger(f[7]);
      long dealType=StringToInteger(f[8]);
      double profit=StringToDouble(f[9]);
      double swap=StringToDouble(f[10]);
      double commission=StringToDouble(f[11]);
      double fee=StringToDouble(f[12]);
      double externalFlow=StringToDouble(f[13]);

      if(sequence<=0 || ticket==0 || timeMsc<=0 ||
         !MathIsValidNumber(profit) || !MathIsValidNumber(swap) ||
         !MathIsValidNumber(commission) || !MathIsValidNumber(fee) ||
         !MathIsValidNumber(externalFlow) || StringFind(symbol,"|")>=0)
         return(false);

      bool tradeValid=(legacyEvent==1 && recordMagic==m_magic &&
                       IsTradeDeal(dealType) && symbol!="" &&
                       externalFlow==0.0);
      bool flowValid=(legacyEvent==2 && IsExternalAdjustment(dealType) &&
                      profit==0.0 && swap==0.0 && commission==0.0 &&
                      fee==0.0);
      if(!tradeValid && !flowValid)
         return(false);

      if(SerializeLegacyV1(sequence,ticket,timeMsc,recordMagic,symbol,
                           legacyEvent,dealType,profit,swap,commission,
                           fee,externalFlow)!=line)
         return(false);

      converted.sequence=sequence;
      converted.dealTicket=ticket;
      converted.timeMsc=timeMsc;
      converted.magic=recordMagic;
      converted.positionIdentifier=0;
      converted.symbol=symbol;
      converted.eventType=(legacyEvent==1 ? AX_CAPITAL_V2_TRADE :
                                            AX_CAPITAL_V2_EXTERNAL_FLOW);
      converted.dealType=dealType;
      converted.attributionStatus=AX_COST_ATTR_LEGACY_UNASSESSED;
      converted.profit=profit;
      converted.swap=swap;
      converted.commission=commission;
      converted.fee=fee;
      converted.externalFlow=externalFlow;
      return(ValidateRecord(converted));
     }

   // Derive a deterministic migration identity from the exact logical V1
   // snapshot. The caller supplies lines with terminators removed; CRLF is
   // reintroduced into the digest so record boundaries are part of the input.
   // This dual 32-bit checksum detects accidental changes; it is not a
   // cryptographic authenticity or tamper-resistance guarantee.
   bool BuildLegacyV1MigrationIdentity(const string &lines[],
                                       string &migrationIdentity) const
     {
      migrationIdentity="";
      int lineCount=ArraySize(lines);
      if(!IsConfigured() || lineCount<1 ||
         !ValidateLegacyV1Header(lines[0]))
         return(false);

      uint hashA=2166136261;
      uint hashB=5381;
      for(int lineIndex=0;lineIndex<lineCount;lineIndex++)
        {
         if(lineIndex>0 && lines[lineIndex]=="")
            return(false);
         string value=lines[lineIndex];
         for(int i=0;i<StringLen(value);i++)
            HashJournalCharacter((ushort)StringGetCharacter(value,i),hashA,hashB);
         HashJournalCharacter(13,hashA,hashB);
         HashJournalCharacter(10,hashA,hashB);
        }

      migrationIdentity=StringFormat("AXM1-%I64d-%I64u-%u-%d-%u-%u",
                                     m_login,m_magic,m_serverHash,
                                     lineCount-1,hashA,hashB);
      return(migrationIdentity!="");
     }

   // Validate an entire in-memory V1 journal snapshot. lines[0] is the
   // header; subsequent elements are complete CRLF-terminated records with
   // terminators removed by the caller. This routine performs no file I/O.
   bool ValidateLegacyV1Journal(const string &lines[],
                                SAxCapitalLedgerRecordV2 &converted[],
                                double &strategyNet,
                                double &externalFlows) const
     {
      strategyNet=0.0;
      externalFlows=0.0;
      ArrayResize(converted,0);
      int lineCount=ArraySize(lines);
      if(!IsConfigured() || lineCount<1 ||
         !ValidateLegacyV1Header(lines[0]))
         return(false);

      int recordCount=lineCount-1;
      if(ArrayResize(converted,recordCount)!=recordCount)
         return(false);
      ulong tickets[];
      if(ArrayResize(tickets,recordCount)!=recordCount)
         return(false);

      double nextStrategy=0.0;
      double nextExternal=0.0;
      double standaloneCosts=0.0;
      double legacyStrategyNet=0.0;
      double legacyExternalFlows=0.0;
      long expectedSequence=1;
      for(int i=0;i<recordCount;i++)
        {
         if(lines[i+1]=="")
           {
            ArrayResize(converted,0);
            return(false);
           }
         SAxCapitalLedgerRecordV2 record;
         if(!ParseLegacyV1(lines[i+1],record) ||
            record.sequence!=expectedSequence)
           {
            ArrayResize(converted,0);
            return(false);
           }
         if(!AdvanceTotals(record,nextStrategy,nextExternal,standaloneCosts))
           {
            ArrayResize(converted,0);
            return(false);
           }

         // Independently recompute V1-domain totals from the decoded legacy
         // fields, then compare them with the V2 accounting accumulator.
         if(record.eventType==AX_CAPITAL_V2_TRADE)
            legacyStrategyNet+=record.profit+record.swap+record.commission+record.fee;
         else if(record.eventType==AX_CAPITAL_V2_EXTERNAL_FLOW)
            legacyExternalFlows+=record.externalFlow;
         else
           {
            ArrayResize(converted,0);
            return(false);
           }
         if(!MathIsValidNumber(legacyStrategyNet) ||
            !MathIsValidNumber(legacyExternalFlows))
           {
            ArrayResize(converted,0);
            return(false);
           }
         converted[i]=record;
         tickets[i]=record.dealTicket;
         if(expectedSequence==9223372036854775807)
           {
            if(i+1<recordCount)
              {
               ArrayResize(converted,0);
               return(false);
              }
           }
         else
            expectedSequence++;
        }

      // Ticket uniqueness is checked independently of sequence ordering.
      if(recordCount>1)
        {
         if(!ArraySort(tickets))
           {
            ArrayResize(converted,0);
            return(false);
           }
         for(int i=1;i<recordCount;i++)
           {
            if(tickets[i]==tickets[i-1])
              {
               ArrayResize(converted,0);
               return(false);
              }
           }
        }
      if(legacyStrategyNet!=nextStrategy ||
         legacyExternalFlows!=nextExternal || standaloneCosts!=0.0)
        {
         ArrayResize(converted,0);
         return(false);
        }
      strategyNet=legacyStrategyNet;
      externalFlows=legacyExternalFlows;
      return(true);
     }

   // Load and validate the V1 journal through a read-only file handle.
   // The V1 source is never opened with write access and remains the recovery
   // authority until a separately validated V2 publication is complete.
   bool LoadLegacyV1JournalReadOnly(const string fileName,
                                    string &migrationIdentity,
                                    SAxCapitalLedgerRecordV2 &converted[],
                                    double &strategyNet,
                                    double &externalFlows) const
     {
      migrationIdentity="";
      strategyNet=0.0;
      externalFlows=0.0;
      ArrayResize(converted,0);
      if(!IsConfigured() || fileName=="" ||
         m_migrationLockHandle==INVALID_HANDLE)
         return(false);

      uint initialHashA=0,initialHashB=0;
      long initialSize=0,initialModify=0;
      if(!CalculateRawFileFingerprint(fileName,initialHashA,initialHashB,
                                      initialSize,initialModify))
         return(false);

      int handle=FileOpen(fileName,FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(handle==INVALID_HANDLE)
         return(false);
      if(FileIsEnding(handle))
        {
         FileClose(handle);
         return(false);
        }

      string lines[];
      string header=FileReadString(handle);
      if(header=="" || !FileIsLineEnding(handle) ||
         ArrayResize(lines,1)!=1)
        {
         FileClose(handle);
         return(false);
        }
      lines[0]=header;

      bool readValid=true;
      while(!FileIsEnding(handle))
        {
         string line=FileReadString(handle);
         if(line=="" || !FileIsLineEnding(handle))
           {
            readValid=false;
            break;
           }
         int count=ArraySize(lines);
         if(count==2147483647 || ArrayResize(lines,count+1)!=count+1)
           {
            readValid=false;
            break;
           }
         lines[count]=line;
        }

      long finalPosition=FileTell(handle);
      long finalSize=FileGetInteger(handle,FILE_SIZE);
      long finalModify=FileGetInteger(handle,FILE_MODIFY_DATE);
      FileClose(handle);
      if(!readValid || finalPosition!=initialSize ||
         finalSize!=initialSize || finalModify!=initialModify)
         return(false);

      uint finalHashA=0,finalHashB=0;
      long verifiedSize=0,verifiedModify=0;
      if(!CalculateRawFileFingerprint(fileName,finalHashA,finalHashB,
                                      verifiedSize,verifiedModify) ||
         verifiedSize!=initialSize || verifiedModify!=initialModify ||
         finalHashA!=initialHashA || finalHashB!=initialHashB)
         return(false);

      string identity="";
      if(!BuildLegacyV1MigrationIdentity(lines,identity))
         return(false);
      identity=StringFormat("%s-RAW-%u-%u",identity,initialHashA,initialHashB);

      if(!ValidateLegacyV1Journal(lines,converted,strategyNet,externalFlows))
        {
         ArrayResize(converted,0);
         strategyNet=0.0;
         externalFlows=0.0;
         return(false);
        }

      migrationIdentity=identity;
      return(true);
     }

   // Create a new V2 staging journal without ever opening an existing
   // artifact in a truncating mode. A failed or interrupted write is left
   // untouched for explicit recovery; this method never deletes or replaces it.
   // Create or resume a V2 staging journal under the migration mutex.
   // Recovery is limited to a fully terminated, byte-for-byte matching prefix.
   // An incomplete line or conflicting record is never repaired or overwritten.
   bool WriteLegacyV2StageExclusive(const string stageFileName,
                                    const string migrationIdentity,
                                    const SAxCapitalLedgerRecordV2 &records[],
                                    const double expectedStrategyNet,
                                    const double expectedExternalFlows)
     {
      if(!IsConfigured() || !HasMigrationLock() || stageFileName=="" ||
         migrationIdentity=="" || !MathIsValidNumber(expectedStrategyNet) ||
         !MathIsValidNumber(expectedExternalFlows))
         return(false);

      string header=Header(migrationIdentity);
      if(header=="")
         return(false);

      double expectedStrategy=0.0;
      double expectedExternal=0.0;
      double expectedCosts=0.0;
      long expectedSequence=1;
      string payload=header+"\r\n";
      for(int i=0;i<ArraySize(records);i++)
        {
         SAxCapitalLedgerRecordV2 record=records[i];
         if(record.sequence!=expectedSequence ||
            !AdvanceTotals(record,expectedStrategy,expectedExternal,expectedCosts))
            return(false);
         for(int prior=0;prior<i;prior++)
            if(records[prior].dealTicket==record.dealTicket)
               return(false);
         string serialized=Serialize(record);
         if(serialized=="")
            return(false);
         payload+=serialized+"\r\n";
         if(expectedSequence==9223372036854775807)
           {
            if(i+1<ArraySize(records))
               return(false);
           }
         else
            expectedSequence++;
        }
      if(expectedCosts!=0.0 || expectedStrategy!=expectedStrategyNet ||
         expectedExternal!=expectedExternalFlows)
         return(false);

      // If a stage already exists, accept only an exact complete-record prefix.
      // The file is opened read-only for inspection; malformed tails are
      // quarantined by returning false without changing a byte.
      int prefixCount=0;
      long prefixSize=0;
      bool stageExists=FileIsExist(stageFileName);
      if(stageExists)
        {
         int inspect=FileOpen(stageFileName,
                              FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
         if(inspect==INVALID_HANDLE)
            return(false);
         bool prefixValid=true;
         if(FileIsEnding(inspect) || FileReadString(inspect)!=header ||
            !FileIsLineEnding(inspect))
            prefixValid=false;
         double prefixStrategy=0.0;
         double prefixExternal=0.0;
         double prefixCosts=0.0;
         while(prefixValid && !FileIsEnding(inspect))
           {
            string line=FileReadString(inspect);
            if(line=="" || !FileIsLineEnding(inspect) ||
               prefixCount>=ArraySize(records))
              {
               prefixValid=false;
               break;
              }
            SAxCapitalLedgerRecordV2 decoded;
            if(!Parse(line,decoded) ||
               Serialize(decoded)!=Serialize(records[prefixCount]) ||
               decoded.sequence!=(long)prefixCount+1 ||
               !AdvanceTotals(decoded,prefixStrategy,prefixExternal,prefixCosts))
              {
               prefixValid=false;
               break;
              }
            prefixCount++;
           }
         prefixSize=FileTell(inspect);
         long inspectedSize=FileGetInteger(inspect,FILE_SIZE);
         FileClose(inspect);
         if(!prefixValid || prefixSize!=inspectedSize ||
            prefixCosts!=0.0)
            return(false);

         // A complete matching stage is already recovered. Do not reopen it
         // with write access, even to perform a no-op.
         if(prefixCount==ArraySize(records))
           {
            return(prefixStrategy==expectedStrategyNet &&
                   prefixExternal==expectedExternalFlows);
           }
        }

      int handle=INVALID_HANDLE;
      if(stageExists)
        {
         handle=FileOpen(stageFileName,
                         FILE_READ|FILE_WRITE|FILE_TXT|FILE_ANSI);
         if(handle==INVALID_HANDLE)
            return(false);
         if(FileSize(handle)!=prefixSize ||
            !FileSeek(handle,0,SEEK_END) || FileTell(handle)!=prefixSize)
           {
            FileClose(handle);
            return(false);
           }
        }
      else
        {
         handle=FileOpen(stageFileName,
                         FILE_READ|FILE_WRITE|FILE_TXT|FILE_ANSI);
         if(handle==INVALID_HANDLE)
            return(false);
         if(FileSize(handle)!=0)
           {
            FileClose(handle);
            return(false);
           }
         if(!FileSeek(handle,0,SEEK_END))
           {
            FileClose(handle);
            return(false);
           }
        }

      uint expectedBytes=0;
      string suffix="";
      for(int i=prefixCount;i<ArraySize(records);i++)
         suffix+=Serialize(records[i])+"\r\n";
      expectedBytes=(uint)StringLen(suffix);
      uint written=0;
      if(suffix!="")
         written=FileWriteString(handle,suffix);
      FileFlush(handle);
      long persistedSize=FileSize(handle);
      long finalPosition=FileTell(handle);
      FileClose(handle);
      if(written!=expectedBytes ||
         persistedSize!=(long)(StringLen(payload)) ||
         finalPosition!=persistedSize)
         return(false);

      // Reopen read-only and independently validate the complete persisted
      // journal, including header, exact record order, framing and totals.
      int verify=FileOpen(stageFileName,
                          FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(verify==INVALID_HANDLE)
         return(false);
      bool verified=true;
      if(FileIsEnding(verify) || FileReadString(verify)!=header ||
         !FileIsLineEnding(verify))
         verified=false;
      double verifiedStrategy=0.0;
      double verifiedExternal=0.0;
      double verifiedCosts=0.0;
      int recordIndex=0;
      while(verified && !FileIsEnding(verify))
        {
         string line=FileReadString(verify);
         if(line=="" || !FileIsLineEnding(verify) ||
            recordIndex>=ArraySize(records))
           {
            verified=false;
            break;
           }
         SAxCapitalLedgerRecordV2 decoded;
         if(!Parse(line,decoded) ||
            Serialize(decoded)!=Serialize(records[recordIndex]) ||
            decoded.sequence!=(long)recordIndex+1 ||
            !AdvanceTotals(decoded,verifiedStrategy,verifiedExternal,
                           verifiedCosts))
           {
            verified=false;
            break;
           }
         recordIndex++;
        }
      long verifyPosition=FileTell(verify);
      long verifySize=FileGetInteger(verify,FILE_SIZE);
      FileClose(verify);

      return(verified && recordIndex==ArraySize(records) &&
             verifyPosition==persistedSize && verifySize==persistedSize &&
             verifiedStrategy==expectedStrategyNet &&
             verifiedExternal==expectedExternalFlows && verifiedCosts==0.0);
     }

   // Publish a durable completion marker only after the existing stage has
   // passed the full read-only comparison again. Existing matching markers are
   // idempotent; partial or conflicting markers are left untouched.
   bool PublishLegacyV2MigrationMarker(const string stageFileName,
                                       const string markerFileName,
                                       const string migrationIdentity,
                                       const SAxCapitalLedgerRecordV2 &records[],
                                       const double expectedStrategyNet,
                                       const double expectedExternalFlows)
     {
      if(!IsConfigured() || !HasMigrationLock() || stageFileName=="" ||
         markerFileName=="" || migrationIdentity=="" ||
         StringFind(stageFileName,"|")>=0 ||
         !MathIsValidNumber(expectedStrategyNet) ||
         !MathIsValidNumber(expectedExternalFlows) ||
         !FileIsExist(stageFileName))
         return(false);

      // The writer's complete-stage path performs a fresh read-only parse,
      // exact record comparison, sequence check and independent total check.
      if(!WriteLegacyV2StageExclusive(stageFileName,migrationIdentity,records,
                                       expectedStrategyNet,expectedExternalFlows))
         return(false);

      string payload=StringFormat("AXMIG|2|%s|%s|%d|%s|%s",
                                  migrationIdentity,stageFileName,
                                  ArraySize(records),
                                  StringFormat("%.17g",expectedStrategyNet),
                                  StringFormat("%.17g",expectedExternalFlows));
      string marker=payload+"|"+IntegerToString((long)HashText(payload));
      string persisted=marker+"\r\n";

      if(FileIsExist(markerFileName))
        {
         int existing=FileOpen(markerFileName,
                               FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
         if(existing==INVALID_HANDLE)
            return(false);
         bool valid=(!FileIsEnding(existing) &&
                     FileReadString(existing)==marker &&
                     FileIsLineEnding(existing));
         long position=FileTell(existing);
         long size=FileGetInteger(existing,FILE_SIZE);
         FileClose(existing);
         return(valid && position==size);
        }

      int handle=FileOpen(markerFileName,
                          FILE_READ|FILE_WRITE|FILE_TXT|FILE_ANSI);
      if(handle==INVALID_HANDLE)
         return(false);
      if(FileSize(handle)!=0 || !FileSeek(handle,0,SEEK_END))
        {
         FileClose(handle);
         return(false);
        }
      uint expectedBytes=(uint)StringLen(persisted);
      uint written=FileWriteString(handle,persisted);
      FileFlush(handle);
      long persistedSize=FileSize(handle);
      long finalPosition=FileTell(handle);
      FileClose(handle);
      if(written!=expectedBytes || persistedSize!=(long)expectedBytes ||
         finalPosition!=persistedSize)
         return(false);

      int verify=FileOpen(markerFileName,
                          FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(verify==INVALID_HANDLE)
         return(false);
      bool verified=(!FileIsEnding(verify) &&
                     FileReadString(verify)==marker &&
                     FileIsLineEnding(verify));
      long verifyPosition=FileTell(verify);
      long verifySize=FileGetInteger(verify,FILE_SIZE);
      FileClose(verify);
      return(verified && verifyPosition==persistedSize &&
             verifySize==persistedSize);
     }

   // Startup gate: verify the durable publication marker and the complete
   // staged journal using read-only handles. This method never repairs files.
   bool VerifyLegacyV2MigrationPublicationReadOnly(
                                       const string stageFileName,
                                       const string markerFileName,
                                       const string migrationIdentity,
                                       const SAxCapitalLedgerRecordV2 &records[],
                                       const double expectedStrategyNet,
                                       const double expectedExternalFlows) const
     {
      if(!IsConfigured() || !HasMigrationLock() || stageFileName=="" ||
         markerFileName=="" || migrationIdentity=="" ||
         StringFind(stageFileName,"|")>=0 ||
         StringFind(markerFileName,"|")>=0 ||
         !MathIsValidNumber(expectedStrategyNet) ||
         !MathIsValidNumber(expectedExternalFlows) ||
         !FileIsExist(stageFileName) || !FileIsExist(markerFileName))
         return(false);

      string payload=StringFormat("AXMIG|2|%s|%s|%d|%s|%s",
                                  migrationIdentity,stageFileName,
                                  ArraySize(records),
                                  StringFormat("%.17g",expectedStrategyNet),
                                  StringFormat("%.17g",expectedExternalFlows));
      string expectedMarker=payload+"|"+
                            IntegerToString((long)HashText(payload));

      int markerHandle=FileOpen(markerFileName,
                                FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(markerHandle==INVALID_HANDLE)
         return(false);
      bool markerValid=(!FileIsEnding(markerHandle) &&
                        FileReadString(markerHandle)==expectedMarker &&
                        FileIsLineEnding(markerHandle));
      long markerPosition=FileTell(markerHandle);
      long markerSize=FileGetInteger(markerHandle,FILE_SIZE);
      FileClose(markerHandle);
      if(!markerValid || markerPosition!=markerSize)
         return(false);

      int stageHandle=FileOpen(stageFileName,
                               FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(stageHandle==INVALID_HANDLE)
         return(false);
      string expectedHeader=Header(migrationIdentity);
      bool stageValid=(!FileIsEnding(stageHandle) &&
                       FileReadString(stageHandle)==expectedHeader &&
                       FileIsLineEnding(stageHandle));
      double strategy=0.0;
      double external=0.0;
      double costs=0.0;
      int index=0;
      while(stageValid && !FileIsEnding(stageHandle))
        {
         string line=FileReadString(stageHandle);
         if(line=="" || !FileIsLineEnding(stageHandle) ||
            index>=ArraySize(records))
           {
            stageValid=false;
            break;
           }
         SAxCapitalLedgerRecordV2 decoded;
         if(!Parse(line,decoded) ||
            Serialize(decoded)!=Serialize(records[index]) ||
            decoded.sequence!=(long)index+1 ||
            !AdvanceTotals(decoded,strategy,external,costs))
           {
            stageValid=false;
            break;
           }
         index++;
        }
      long stagePosition=FileTell(stageHandle);
      long stageSize=FileGetInteger(stageHandle,FILE_SIZE);
      FileClose(stageHandle);

      return(stageValid && index==ArraySize(records) &&
             stagePosition==stageSize &&
             strategy==expectedStrategyNet &&
             external==expectedExternalFlows && costs==0.0);
     }

   // Restart gate: reload the current V1 journal under the migration
   // mutex, derive its present identity, then verify only the matching V2
   // publication. A changed V1 journal therefore cannot reuse an older marker.
   bool VerifyCurrentV1MigrationReadOnly(
                              const string legacyFileName,
                              string &migrationIdentity,
                              string &stageFileName,
                              string &markerFileName,
                              SAxCapitalLedgerRecordV2 &records[],
                              double &strategyNet,
                              double &externalFlows) const
     {
      migrationIdentity="";
      stageFileName="";
      markerFileName="";
      strategyNet=0.0;
      externalFlows=0.0;
      ArrayResize(records,0);
      if(!IsConfigured() || !HasMigrationLock() || legacyFileName=="")
         return(false);

      bool valid=LoadLegacyV1JournalReadOnly(
                    legacyFileName,migrationIdentity,records,
                    strategyNet,externalFlows);
      if(valid)
         valid=BuildMigrationArtifactNames(migrationIdentity,stageFileName,
                                           markerFileName);
      if(valid)
         valid=VerifyLegacyV2MigrationPublicationReadOnly(
                  stageFileName,markerFileName,migrationIdentity,records,
                  strategyNet,externalFlows);
      if(!valid)
        {
         ArrayResize(records,0);
         migrationIdentity="";
         stageFileName="";
         markerFileName="";
         strategyNet=0.0;
         externalFlows=0.0;
         return(false);
        }
      return(true);
     }

   bool AdvanceTotals(const SAxCapitalLedgerRecordV2 &r,
                      double &strategyNet,double &externalFlows,
                      double &standaloneCosts) const
     {
      if(!ValidateRecord(r) || !MathIsValidNumber(strategyNet) ||
         !MathIsValidNumber(externalFlows) ||
         !MathIsValidNumber(standaloneCosts))
         return(false);
      double nextStrategy=strategyNet;
      double nextExternal=externalFlows;
      double nextCosts=standaloneCosts;
      if(r.eventType==AX_CAPITAL_V2_TRADE)
         nextStrategy+=r.profit+r.swap+r.commission+r.fee;
      else if(r.eventType==AX_CAPITAL_V2_EXTERNAL_FLOW)
         nextExternal+=r.externalFlow;
      else if(r.eventType==AX_CAPITAL_V2_STANDALONE_COST)
         nextCosts+=r.commission+r.fee;
      else
         return(false);
      if(!MathIsValidNumber(nextStrategy) ||
         !MathIsValidNumber(nextExternal) ||
         !MathIsValidNumber(nextCosts))
         return(false);
      strategyNet=nextStrategy;
      externalFlows=nextExternal;
      standaloneCosts=nextCosts;
      return(true);
     }
  };
#endif // AX_ACCOUNTFLIPCAPITALLEDGERV2_MQH
