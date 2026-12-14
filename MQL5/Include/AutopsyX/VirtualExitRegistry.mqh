//+------------------------------------------------------------------+
//|                                           VirtualExitRegistry.mqh |
//| Persistent virtual SL/TP state, keyed by broker POSITION_IDENTIFIER|
//+------------------------------------------------------------------+
#property strict
#ifndef AX_VIRTUALEXITREGISTRY_MQH
#define AX_VIRTUALEXITREGISTRY_MQH
#include "Defs.mqh"

#define AX_VIRTUAL_EXIT_LEGACY_FIELD_COUNT 12
#define AX_VIRTUAL_EXIT_FIELD_COUNT 20

struct SAxVirtualExitRecord
  {
   ulong       ticket;
   ulong       positionIdentifier;
   string      symbol;
   ENUM_AX_DIR dir;
   double      initialSlPrice;
   double      emergencySlPrice;
   double      virtualSlPrice;
   double      virtualTpPrice;
   double      originalRiskDistance;
   bool        breakEvenDone;
   bool        trailingActive;
   double      trailingStopPrice;
   int         partialCloseCount;
   double      partialClosedVolume;
   ulong       partialLastDealTicket;
   bool        actionLocked;
   int         actionCode;
   datetime    actionStartedAt;
   double      actionBaselineVolume;
   datetime    entryTime;
   datetime    updatedAt;
   double      entryPrice;       // broker-confirmed original POSITION_PRICE_OPEN
   double      entryVolume;      // original broker volume, not current remaining volume
  };

class CVirtualExitRegistry
  {
private:
   string                 m_fileName;
   string                 m_legacyFileName;
   string                 m_symbol;
   SAxVirtualExitRecord   m_records[];
   int                    m_count;
   bool                   m_persistOk;

   string Number(const double value) const
     {
      return(DoubleToString(value,16));
     }

   bool RewriteFile(void)
     {
      string tempName=m_fileName+".tmp";
      int handle=FileOpen(tempName,FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(handle==INVALID_HANDLE)
        {
         m_persistOk=false;
         PrintFormat("FLIPDEMON VIRTUAL EXIT ERROR: cannot open temporary state file %s (error=%d).",
                     tempName,GetLastError());
         return(false);
        }

      bool writeOk=true;
      for(int i=0;i<m_count;i++)
        {
         SAxVirtualExitRecord r=m_records[i];
         string line=StringFormat("%I64u|%I64u|%s|%d|%s|%s|%s|%s|%s|%d|%s|%I64u|%d|%d|%s|%s|%s|%s|%s|%s",
                        r.ticket,r.positionIdentifier,r.symbol,(int)r.dir,
                        Number(r.initialSlPrice),Number(r.emergencySlPrice),
                        Number(r.virtualSlPrice),Number(r.virtualTpPrice),
                        Number(r.originalRiskDistance),r.partialCloseCount,
                        Number(r.partialClosedVolume),r.partialLastDealTicket,
                        r.actionLocked?1:0,r.actionCode,
                        TimeToString(r.actionStartedAt,TIME_DATE|TIME_SECONDS),
                        Number(r.actionBaselineVolume),
                        TimeToString(r.entryTime,TIME_DATE|TIME_SECONDS),
                        TimeToString(r.updatedAt,TIME_DATE|TIME_SECONDS),
                        Number(r.entryPrice),Number(r.entryVolume));
         string payload=line+"\r\n";
         uint expected=(uint)StringLen(payload);
         uint written=FileWriteString(handle,payload);
         if(written!=expected)
           {
            writeOk=false;
            PrintFormat("FLIPDEMON VIRTUAL EXIT ERROR: short write at row %d (expected=%u written=%u).",
                        i,expected,written);
            break;
           }
        }
      FileFlush(handle);
      FileClose(handle);
      if(!writeOk)
        {
         m_persistOk=false;
         return(false);
        }

      ResetLastError();
      if(!FileMove(tempName,0,m_fileName,FILE_REWRITE))
        {
         m_persistOk=false;
         PrintFormat("FLIPDEMON VIRTUAL EXIT ERROR: atomic replacement failed for %s (error=%d).",
                     m_fileName,GetLastError());
         return(false);
        }
      m_persistOk=true;
      return(true);
     }

   int FindIndex(const ulong positionIdentifier) const
     {
      for(int i=0;i<m_count;i++)
         if(m_records[i].positionIdentifier==positionIdentifier) return(i);
      return(-1);
     }

public:
   CVirtualExitRegistry(void) { m_count=0; m_persistOk=false; m_symbol=""; }

   bool Init(const string eaName,const string symbol,const ulong magic)
     {
      long accountLogin=AccountInfoInteger(ACCOUNT_LOGIN);
      if(StringLen(eaName)==0 || StringLen(symbol)==0 || magic==0 || accountLogin<=0)
        {
         m_persistOk=false;
         Print("FLIPDEMON VIRTUAL EXIT ERROR: invalid registry identity.");
         return(false);
        }
      m_symbol=symbol;
      m_fileName=StringFormat("%s_%s_%I64u_%I64u_VirtualExits_v2.csv",eaName,symbol,(ulong)accountLogin,magic);
      m_legacyFileName=StringFormat("%s_%s_%I64u_%I64u_VirtualExits_v1.csv",eaName,symbol,(ulong)accountLogin,magic);
      m_count=0;
      if(ArrayResize(m_records,0)!=0)
        {
         m_persistOk=false;
         Print("FLIPDEMON VIRTUAL EXIT ERROR: registry dynamic storage initialization failed.");
         return(false);
        }
      bool migratingLegacy=(!FileIsExist(m_fileName) && FileIsExist(m_legacyFileName));
      string sourceName=migratingLegacy ? m_legacyFileName : m_fileName;
      int handle=FileOpen(sourceName,FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(handle==INVALID_HANDLE)
        {
         if(FileIsExist(sourceName))
           {
            m_persistOk=false;
            PrintFormat("FLIPDEMON VIRTUAL EXIT ERROR: state file exists but cannot be read (%s, error=%d).",
                        sourceName,GetLastError());
            return(false);
           }
         return(RewriteFile());
        }

      bool valid=true;
      while(!FileIsEnding(handle))
        {
         string line=FileReadString(handle);
         if(StringLen(line)==0) continue;

         string f[];
         int fieldCount=StringSplit(line,'|',f);
         bool legacyFormat=(fieldCount==AX_VIRTUAL_EXIT_LEGACY_FIELD_COUNT);
         if(migratingLegacy)
           {
            if(fieldCount!=AX_VIRTUAL_EXIT_LEGACY_FIELD_COUNT && fieldCount!=20 && fieldCount!=21 && fieldCount!=23)
              { valid=false; Print("FLIPDEMON VIRTUAL EXIT ERROR: malformed v1 row; migration refused."); break; }
           }
         else if(fieldCount!=AX_VIRTUAL_EXIT_FIELD_COUNT)
           { valid=false; Print("FLIPDEMON VIRTUAL EXIT ERROR: malformed v2 row; recovery refused."); break; }
         long ticket=StringToInteger(f[0]);
         long positionId=StringToInteger(f[1]);
         long dir=StringToInteger(f[3]);
         long be=0;
         int trailing=0;
         double trailingStop=0.0;
         int partialCount=0;
         double partialVolume=0.0;
         long partialDeal=0;
         int actionLock=0;
         int actionCode=0;
         datetime actionStarted=0;
         double actionBaseline=0.0;
         int entryIndex=0;
         int updatedIndex=0;
         double persistedEntryPrice=0.0;
         double persistedEntryVolume=0.0;
         if(migratingLegacy)
           {
            be=StringToInteger(f[9]);
            trailing=legacyFormat ? 0 : (int)StringToInteger(f[10]);
            trailingStop=legacyFormat ? 0.0 : StringToDouble(f[11]);
            partialCount=legacyFormat ? 0 : (int)StringToInteger(f[12]);
            partialVolume=legacyFormat ? 0.0 : StringToDouble(f[13]);
            partialDeal=legacyFormat ? 0 : StringToInteger(f[14]);
            actionLock=legacyFormat ? 0 : (int)StringToInteger(f[15]);
            actionCode=legacyFormat ? 0 : (int)StringToInteger(f[16]);
            actionStarted=legacyFormat ? 0 : StringToTime(f[17]);
            bool baselineFormat=(fieldCount==21 || fieldCount==23);
            actionBaseline=baselineFormat ? StringToDouble(f[18]) : 0.0;
            entryIndex=legacyFormat ? 10 : (baselineFormat ? 19 : 18);
            updatedIndex=legacyFormat ? 11 : (baselineFormat ? 20 : 19);
            if(fieldCount==23) { persistedEntryPrice=StringToDouble(f[21]); persistedEntryVolume=StringToDouble(f[22]); }
           }
         else
           {
            partialCount=(int)StringToInteger(f[9]);
            partialVolume=StringToDouble(f[10]);
            partialDeal=StringToInteger(f[11]);
            actionLock=(int)StringToInteger(f[12]);
            actionCode=(int)StringToInteger(f[13]);
            actionStarted=StringToTime(f[14]);
            actionBaseline=StringToDouble(f[15]);
            entryIndex=16;
            updatedIndex=17;
            persistedEntryPrice=StringToDouble(f[18]);
            persistedEntryVolume=StringToDouble(f[19]);
           }
         datetime entry=StringToTime(f[entryIndex]);
         datetime updated=StringToTime(f[updatedIndex]);
         double initialSl=StringToDouble(f[4]);
         double emergencySl=StringToDouble(f[5]);
         double virtualSl=StringToDouble(f[6]);
         double virtualTp=StringToDouble(f[7]);
         double riskDistance=StringToDouble(f[8]);
         if(ticket<=0 || positionId<=0 || StringLen(f[2])==0 || f[2]!=m_symbol ||
            (dir!=(long)AX_DIR_BUY && dir!=(long)AX_DIR_SELL) ||
            (be!=0 && be!=1) || (trailing!=0 && trailing!=1) ||
            (actionLock!=0 && actionLock!=1) || partialCount<0 || partialVolume<0.0 ||
            partialDeal<0 || actionCode<0 || trailingStop<0.0 ||
            (trailing==1 && trailingStop<=0.0) ||
            (actionLock==0 && (actionCode!=0 || actionStarted>0)) ||
            (actionLock==1 && (actionCode<=0 || actionStarted<=0)) ||
            actionBaseline<0.0 ||
            persistedEntryPrice<0.0 || persistedEntryVolume<0.0 ||
            !MathIsValidNumber(persistedEntryPrice) || !MathIsValidNumber(persistedEntryVolume) ||
            (actionLock==0 && actionBaseline>0.0) ||
            entry<=0 || updated<=0 || initialSl<=0 || emergencySl<=0 ||
            virtualSl<=0 || riskDistance<=0 || virtualTp<0)
           {
            valid=false;
            Print("FLIPDEMON VIRTUAL EXIT ERROR: invalid persisted levels; recovery refused.");
            break;
           }
         if(FindIndex((ulong)positionId)>=0)
           {
            valid=false;
            Print("FLIPDEMON VIRTUAL EXIT ERROR: duplicate position identifier; recovery refused.");
            break;
           }
         int nextCount=m_count+1;
         if(ArrayResize(m_records,nextCount)!=nextCount)
           {
            valid=false;
            Print("FLIPDEMON VIRTUAL EXIT ERROR: registry memory allocation failed; recovery refused.");
            break;
           }

         SAxVirtualExitRecord r;
         r.ticket=(ulong)ticket;
         r.positionIdentifier=(ulong)positionId;
         r.symbol=f[2];
         r.dir=(ENUM_AX_DIR)dir;
         r.initialSlPrice=initialSl;
         r.emergencySlPrice=emergencySl;
         r.virtualSlPrice=virtualSl;
         r.virtualTpPrice=virtualTp;
         r.originalRiskDistance=riskDistance;
         r.breakEvenDone=(be==1);
         r.trailingActive=(trailing==1);
         r.trailingStopPrice=trailingStop;
         r.partialCloseCount=partialCount;
         r.partialClosedVolume=partialVolume;
         r.partialLastDealTicket=(ulong)partialDeal;
         r.actionLocked=(actionLock==1);
         r.actionCode=actionCode;
         r.actionStartedAt=actionStarted;
         r.actionBaselineVolume=actionBaseline;
         r.entryTime=entry;
         r.updatedAt=updated;
         r.entryPrice=persistedEntryPrice;
         r.entryVolume=persistedEntryVolume;
         m_records[m_count]=r;
         m_count++;
        }
      FileClose(handle);
      if(!valid)
        {
         m_count=0;
         ArrayResize(m_records,0);
         m_persistOk=false;
         return(false);
        }
      m_persistOk=true;
      return(true);
       if(migratingLegacy)
         {
          if(!RewriteFile())
            { Print("FLIPDEMON VIRTUAL EXIT ERROR: v1 journal retained; v2 migration failed and new entries remain blocked."); return(false); }
          Print("FLIPDEMON VIRTUAL EXIT: v1 journal migrated to v2; original retained.");
         }
     }

   bool Save(const SAxVirtualExitRecord &record)
     {
      if(record.ticket==0 || record.positionIdentifier==0 ||
         StringLen(record.symbol)==0 || record.symbol!=m_symbol ||
         (record.dir!=AX_DIR_BUY && record.dir!=AX_DIR_SELL) ||
         record.initialSlPrice<=0 || record.emergencySlPrice<=0 ||
         record.virtualSlPrice<=0 || record.originalRiskDistance<=0 ||
         record.virtualTpPrice<0 ||
         record.partialCloseCount<0 || record.partialClosedVolume<0 ||
         (record.actionLocked && (record.actionCode<=0 || record.actionStartedAt<=0)) ||
         (!record.actionLocked && (record.actionCode!=0 || record.actionStartedAt>0 ||
                                   record.actionBaselineVolume>0.0)) ||
         record.actionBaselineVolume<0.0 || record.entryTime<=0 ||
          record.entryPrice<0.0 || record.entryVolume<0.0 ||
          !MathIsValidNumber(record.entryPrice) || !MathIsValidNumber(record.entryVolume))
        {
         Print("FLIPDEMON VIRTUAL EXIT ERROR: invalid record rejected.");
         return(false);
        }

      int index=FindIndex(record.positionIdentifier);
      int previousCount=m_count;
      if(index<0)
        {
         int nextCount=m_count+1;
         if(ArrayResize(m_records,nextCount)!=nextCount)
           {
            m_persistOk=false;
            Print("FLIPDEMON VIRTUAL EXIT ERROR: registry memory allocation failed; new position state rejected.");
            return(false);
           }
        }


      SAxVirtualExitRecord previous;
      if(index>=0) previous=m_records[index];
      SAxVirtualExitRecord next=record;
      next.updatedAt=TimeCurrent();
      if(index<0)
        {
         index=m_count;
         m_count++;
        }
      m_records[index]=next;
      if(RewriteFile()) return(true);

      if(index<previousCount) m_records[index]=previous;
      else m_count=previousCount;
      return(false);
     }

   bool Find(const ulong positionIdentifier,SAxVirtualExitRecord &out) const
     {
      int index=FindIndex(positionIdentifier);
      if(index<0) return(false);
      out=m_records[index];
      return(true);
     }

   // Indexed access supports deterministic reconciliation of every persisted position.
   bool GetAt(const int index,SAxVirtualExitRecord &out) const
     {
      if(index<0 || index>=m_count) return(false);
      out=m_records[index];
      return(true);
     }

   bool Remove(const ulong positionIdentifier)
     {
      int index=FindIndex(positionIdentifier);
      if(index<0) return(true);
      SAxVirtualExitRecord removed=m_records[index];
      for(int i=index;i<m_count-1;i++) m_records[i]=m_records[i+1];
      m_count--;
      if(RewriteFile()) return(true);
      for(int i=m_count;i>index;i--) m_records[i]=m_records[i-1];
      m_records[index]=removed;
      m_count++;
      return(false);
     }

   bool Clear(void)
     {
      // The record array is left untouched until the empty snapshot is durable.
      // If persistence fails, restoring the count restores the in-memory view.
      int previousCount=m_count;
      m_count=0;
      if(RewriteFile()) return(true);
      m_count=previousCount;
      return(false);
     }

   // Persist an action lock before any broker-side lifecycle request is sent.
   // A pre-existing lock is never overwritten by a second action.
   bool BeginAction(const ulong positionIdentifier,const int actionCode)
     {
      if(positionIdentifier==0 || actionCode<=0) return(false);
      SAxVirtualExitRecord record;
      if(!Find(positionIdentifier,record) || record.actionLocked) return(false);
      record.actionLocked=true;
      record.actionCode=actionCode;
      record.actionStartedAt=TimeCurrent();
      record.actionBaselineVolume=0.0;
      return(Save(record) && IsPersisting());
     }

   // Clear only the exact action that owns the lock. An old callback cannot
   // release a newer action's lock.
   bool ResolveAction(const ulong positionIdentifier,const int expectedActionCode)
     {
      if(positionIdentifier==0 || expectedActionCode<=0) return(false);
      SAxVirtualExitRecord record;
      if(!Find(positionIdentifier,record) || !record.actionLocked ||
         record.actionCode!=expectedActionCode) return(false);
      record.actionLocked=false;
      record.actionCode=0;
      record.actionStartedAt=0;
      record.actionBaselineVolume=0.0;
      return(Save(record) && IsPersisting());
     }

   // Partial closes persist the pre-request broker volume. This is the
   // restart-recovery anchor used to distinguish a partial from a full close.
   bool BeginPartialCloseAction(const ulong positionIdentifier,const double baselineVolume)
     {
      if(positionIdentifier==0 || baselineVolume<=0.0 || !MathIsValidNumber(baselineVolume))
         return(false);
      SAxVirtualExitRecord record;
      if(!Find(positionIdentifier,record) || record.actionLocked) return(false);
      record.actionLocked=true;
      record.actionCode=3;
      record.actionStartedAt=TimeCurrent();
      record.actionBaselineVolume=baselineVolume;
      return(Save(record) && IsPersisting());
     }

   // Full liquidation uses a distinct durable action code. The original
   // broker volume is persisted before the exact-ticket close request.
   bool BeginFullCloseAction(const ulong positionIdentifier,const double baselineVolume)
     {
      if(positionIdentifier==0 || baselineVolume<=0.0 ||
         !MathIsValidNumber(baselineVolume)) return(false);
      SAxVirtualExitRecord record;
      if(!Find(positionIdentifier,record) || record.actionLocked) return(false);
      record.actionLocked=true;
      record.actionCode=4;
      record.actionStartedAt=TimeCurrent();
      record.actionBaselineVolume=baselineVolume;
      return(Save(record) && IsPersisting());
     }

   // Called only after broker deal history and the resulting live volume have
   // been reconciled. Repeated delivery of the same final deal is idempotent.
   bool RecordPartialClose(const ulong positionIdentifier,const double volumeClosed,
                           const ulong dealTicket)
     {
      if(positionIdentifier==0 || volumeClosed<=0.0 || dealTicket==0) return(false);
      SAxVirtualExitRecord record;
      if(!Find(positionIdentifier,record)) return(false);
      if(record.partialLastDealTicket==dealTicket) return(true);
      // History replay must be strictly forward-moving. An older deal arriving
      // after a newer one is not a new partial and must never be counted twice.
      if(record.partialLastDealTicket>0 && dealTicket<record.partialLastDealTicket)
         return(false);
      record.partialCloseCount++;
      record.partialClosedVolume+=volumeClosed;
      record.partialLastDealTicket=dealTicket;
      return(Save(record) && IsPersisting());
     }

   // Migrate an interrupted legacy stop action using the exact broker-confirmed
   // protective level. This records existing protection only; it cannot create
   // or advance a trailing-stop state.
   bool RecordRecoveredProtectionStop(const ulong positionIdentifier,const double confirmedStop)
     {
      if(positionIdentifier==0 || confirmedStop<=0.0 ||
         !MathIsValidNumber(confirmedStop)) return(false);
      SAxVirtualExitRecord record;
      if(!Find(positionIdentifier,record)) return(false);
      if(record.dir==AX_DIR_BUY)
        {
         if(confirmedStop<record.initialSlPrice ||
            confirmedStop<record.emergencySlPrice) return(false);
        }
      else if(record.dir==AX_DIR_SELL)
        {
         if(confirmedStop>record.initialSlPrice ||
            confirmedStop>record.emergencySlPrice) return(false);
        }
      else
         return(false);
      record.emergencySlPrice=confirmedStop;
      record.virtualSlPrice=confirmedStop;
      return(Save(record) && IsPersisting());
     }

   int Count(void) const { return(m_count); }
   bool IsPersisting(void) const { return(m_persistOk); }
  };
#endif // AX_VIRTUALEXITREGISTRY_MQH
