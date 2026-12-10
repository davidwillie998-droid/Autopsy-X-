//+------------------------------------------------------------------+
//|                                                RestartRecovery.mqh|
//|  Restart Recovery (FLIPDEMON EXTREME upgrade, spec section 28)    |
//|                                                                    |
//|  On a fresh EA start, in-memory state (which SetupID a currently- |
//|  open position belongs to, adaptive statistics, etc.) is gone -   |
//|  but the broker's own open positions/pending orders are not, and  |
//|  this EA's own journal file is not. This class bridges the two:   |
//|  it keeps a small persistent registry (a plain text file,         |
//|  <EAName>_<Symbol>_<Magic>_OpenSetups.csv - keyed by magic too, so |
//|  two differently-configured instances on the same symbol never    |
//|  share one file) mapping ticket -> SetupID, written at entry and  |
//|  cleared at exit, and on restart reconciles that registry against |
//|  what the broker ACTUALLY has open right now.                     |
//|                                                                    |
//|  Each record is written as ONE line, fields joined by "|" - read  |
//|  back a full line at a time (FileReadString in non-CSV text mode  |
//|  reads to the next line break) and split explicitly, rather than  |
//|  reading field-by-field from a comma/newline token stream. A      |
//|  malformed or short row is detected (wrong field count) and       |
//|  skipped on its own line instead of silently bleeding into the    |
//|  next row's fields.                                                |
//|                                                                    |
//|  Three explicit outcomes per broker position found, matching spec |
//|  section 28's "do not duplicate orders, do not fabricate           |
//|  historical signal states":                                        |
//|   - MATCHED: a registry entry exists for this ticket - its         |
//|     SetupID is restored, real data, nothing invented.               |
//|   - UNTRACKED: a real open position exists with NO matching        |
//|     registry entry (opened before this registry existed, or the    |
//|     registry file was lost). This class does NOT invent an entry   |
//|     reason, score, or regime for it - the main EA decides how to   |
//|     treat an untracked position (typically: manage it defensively).|
//|   - STALE: a registry entry exists for a ticket that is NO LONGER  |
//|     an open position (closed while the EA was offline) - removed  |
//|     from the registry; its outcome is not fabricated here either, |
//|     since this class has no way to know the real close price/time |
//|     without a full deal-history reconciliation, a separate,       |
//|     heavier feature than restart recovery itself.                  |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_RESTARTRECOVERY_MQH
#define AX_RESTARTRECOVERY_MQH
#include "Defs.mqh"

#define AX_RECOVERY_MAX_ENTRIES 2048 // Supports large hedging campaigns; broker and EA risk limits remain authoritative
// Fourteen-field rows append campaignId; six-, twelve- and thirteen-field rows migrate safely.
#define AX_RECOVERY_FIELD_COUNT 14

struct SAxOpenSetupRecord
  {
   ulong       ticket;
   ulong       positionIdentifier; // stable across broker ticket changes
   string      setupId;
   string      campaignId;
   string      entryModel;
   string      symbol;
   ENUM_AX_DIR dir;
   datetime    entryTime;
   double      vwapPullbackBullBonus;
   double      vwapPullbackBearBonus;
   double      overnightBiasBullBonus;
   double      overnightBiasBearBonus;
   double      twinContinuationBullBonus;
   double      twinContinuationBearBonus;
  };

class CRestartRecovery
  {
private:
   string             m_fileName;
   string             m_symbol;
   ulong              m_magic;
   SAxOpenSetupRecord m_records[AX_RECOVERY_MAX_ENTRIES];
   int                m_count;
   bool               m_persistOk; // false if the last write attempt failed - exposed so the caller
                                    // can know the registry is not actually being saved right now,
                                    // rather than silently believing it is (code-review finding)

   //--- Write a complete temporary registry first, flush it, then replace the active file.
   //--- This prevents ordinary write/open failures from truncating the last known-good registry.
   //--- The MQL5 file API does not promise power-loss atomicity; callers still fail closed on errors.
   bool               RewriteFile(void)
     {
      string tempName=m_fileName+".tmp";
      int handle=FileOpen(tempName,FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(handle==INVALID_HANDLE)
        {
         m_persistOk=false;
         PrintFormat("FLIPDEMON RECOVERY ERROR: cannot open temporary registry %s (error=%d).",
                     tempName,GetLastError());
         return(false);
        }

      bool writeOk=true;
      for(int i=0;i<m_count;i++)
        {
         string line = StringFormat("%s|%s|%s|%s|%s|%d|%s|%.6f|%.6f|%.6f|%.6f|%.6f|%.6f",
                        IntegerToString((long)m_records[i].ticket),
                        IntegerToString((long)m_records[i].positionIdentifier),
                        m_records[i].setupId,
                        m_records[i].entryModel,
                        m_records[i].symbol,
                        (int)m_records[i].dir,
                        TimeToString(m_records[i].entryTime,TIME_DATE|TIME_SECONDS),
                        m_records[i].vwapPullbackBullBonus,m_records[i].vwapPullbackBearBonus,
                        m_records[i].overnightBiasBullBonus,m_records[i].overnightBiasBearBonus,
                        m_records[i].twinContinuationBullBonus,m_records[i].twinContinuationBearBonus);
         line += StringFormat("|%s",m_records[i].campaignId);
         string payload=line+"\r\n";
         uint expected=(uint)StringLen(payload);
         uint written=FileWriteString(handle,payload);
         if(written!=expected)
           {
            writeOk=false;
            PrintFormat("FLIPDEMON RECOVERY ERROR: short registry write at record %d (expected=%u written=%u).",
                        i,expected,written);
            break;
           }
        }

      FileFlush(handle);
      FileClose(handle);
      if(!writeOk)
        {
         m_persistOk=false;
         PrintFormat("FLIPDEMON RECOVERY ERROR: temporary registry write failed (%s); previous registry retained.",
                     tempName);
         return(false);
        }

      ResetLastError();
      if(!FileMove(tempName,0,m_fileName,FILE_REWRITE))
        {
         int moveError=GetLastError();
         m_persistOk=false;
         PrintFormat("FLIPDEMON RECOVERY ERROR: could not replace registry %s from %s (error=%d); entries remain blocked.",
                     m_fileName,tempName,moveError);
         return(false);
        }

      m_persistOk=true;
      return(true);
     }

public:
                      CRestartRecovery(void) { m_count=0; m_persistOk=false; m_symbol=""; m_magic=0; }

   bool               Init(const string eaName,const string symbol,const ulong magic)
     {
      if(StringLen(eaName)==0 || StringLen(symbol)==0 || magic==0 || AccountInfoInteger(ACCOUNT_LOGIN)<=0)
        {
         m_persistOk=false;
         return(false);
        }
      m_symbol=symbol;
      m_magic=magic;
      // Open-setup recovery must use the same account boundary as the other
      // durable lifecycle registries. The previous v2 filename omitted login.
      // Keep this namespace aligned with PositionStateRegistry and VirtualExitRegistry.
      ulong accountLogin=(ulong)AccountInfoInteger(ACCOUNT_LOGIN);
      string legacyFileName=StringFormat("%s_%s_%s_OpenSetups_v2.csv",
                                         eaName,symbol,IntegerToString((long)magic));
      string legacyQuarantineName=legacyFileName+".legacy_unscoped";
      m_fileName=StringFormat("%s_%s_%I64u_%s_OpenSetups_v3.csv",
                              eaName,symbol,accountLogin,IntegerToString((long)magic));
      m_count=0;

      // Never import unscoped rows: the old file may contain records written by
      // another account using the same symbol and magic. Preserve it for manual
      // inspection, but recover this account with an empty, isolated registry.
      if(!FileIsExist(m_fileName) && FileIsExist(legacyFileName))
        {
         if(FileIsExist(legacyQuarantineName))
           {
            m_persistOk=false;
            PrintFormat("FLIPDEMON RECOVERY ERROR: both legacy registry and quarantine exist (%s); refusing ambiguous migration.",
                        legacyFileName);
            return(false);
           }
         ResetLastError();
         if(!FileMove(legacyFileName,0,legacyQuarantineName,0))
           {
            m_persistOk=false;
            PrintFormat("FLIPDEMON RECOVERY ERROR: could not quarantine unscoped legacy registry %s (error=%d); account recovery blocked.",
                        legacyFileName,GetLastError());
            return(false);
           }
         PrintFormat("FLIPDEMON RECOVERY WARNING: unscoped legacy registry quarantined as %s; no cross-account records imported.",
                     legacyQuarantineName);
        }

      // Fail closed on an existing registry that cannot be read. The previous implementation
      // treated every FileOpen failure as "no registry" and immediately rewrote an empty file,
      // which could destroy the only saved SetupID mapping after a transient access/format error.
      int readHandle = FileOpen(m_fileName,FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(readHandle==INVALID_HANDLE)
        {
         if(FileIsExist(m_fileName))
           {
            PrintFormat("FLIPDEMON RECOVERY ERROR: registry exists but cannot be read (%s, error=%d); refusing to overwrite it.",
                        m_fileName,GetLastError());
            m_persistOk=false;
            return(false);
           }

         // A genuinely new registry is safe to create. Do not confuse this with an unreadable file.
         m_count=0;
         return(RewriteFile());
        }

      bool registryValid=true;
      while(!FileIsEnding(readHandle))
        {
         string line = FileReadString(readHandle);
         if(StringLen(line)==0) continue;

         if(m_count>=AX_RECOVERY_MAX_ENTRIES)
           {
            PrintFormat("FLIPDEMON RECOVERY ERROR: registry exceeds capacity (%d); refusing to truncate or overwrite it.",
                        AX_RECOVERY_MAX_ENTRIES);
            registryValid=false;
            break;
           }

         string fields[];
         int n = StringSplit(line,'|',fields);
         if(n!=6 && n!=12 && n!=13 && n!=AX_RECOVERY_FIELD_COUNT)
           {
            PrintFormat("FLIPDEMON RECOVERY ERROR: malformed registry row; refusing to rewrite %s.",m_fileName);
            registryValid=false;
            break;
           }

         int offset=(n>=13)?1:0;
         long ticketLong = StringToInteger(fields[0]);
         long positionIdLong = StringToInteger(fields[1]);
         long dirLong = StringToInteger(fields[4+offset]);
         datetime entryTime = StringToTime(fields[5+offset]);
         if(ticketLong<=0 || positionIdLong<=0 || StringLen(fields[2])==0 || StringLen(fields[3+offset])==0 || fields[3+offset]!=m_symbol ||
            (dirLong!=(long)AX_DIR_BUY && dirLong!=(long)AX_DIR_SELL) || entryTime<=0)
           {
            PrintFormat("FLIPDEMON RECOVERY ERROR: invalid registry record; refusing to rewrite %s.",m_fileName);
            registryValid=false;
            break;
           }

         // Duplicate tickets make the recovered state ambiguous; never silently pick one.
         for(int i=0;i<m_count;i++)
           {
            if(m_records[i].ticket==(ulong)ticketLong || m_records[i].positionIdentifier==(ulong)positionIdLong)
              {
               PrintFormat("FLIPDEMON RECOVERY ERROR: duplicate ticket %I64d; refusing to rewrite %s.",
                           ticketLong,m_fileName);
               registryValid=false;
               break;
              }
           }
         if(!registryValid) break;

         m_records[m_count].ticket    = (ulong)ticketLong;
         m_records[m_count].positionIdentifier = (ulong)positionIdLong;
         m_records[m_count].setupId   = fields[2];
         m_records[m_count].entryModel=(n>=13 && fields[3]!="")?fields[3]:"UNKNOWN";
         m_records[m_count].campaignId=(n>=14 && fields[13]!="")?fields[13]:fields[2];
         if(m_records[m_count].campaignId=="")
            m_records[m_count].campaignId=StringFormat("LEGACY_POSITION_%I64d",positionIdLong);
         m_records[m_count].symbol    = fields[3+offset];
         m_records[m_count].dir       = (ENUM_AX_DIR)dirLong;
         m_records[m_count].entryTime = entryTime;
         m_records[m_count].vwapPullbackBullBonus=(n>=12)?StringToDouble(fields[6+offset]):0.0;
         m_records[m_count].vwapPullbackBearBonus=(n>=12)?StringToDouble(fields[7+offset]):0.0;
         m_records[m_count].overnightBiasBullBonus=(n>=12)?StringToDouble(fields[8+offset]):0.0;
         m_records[m_count].overnightBiasBearBonus=(n>=12)?StringToDouble(fields[9+offset]):0.0;
         m_records[m_count].twinContinuationBullBonus=(n>=12)?StringToDouble(fields[10+offset]):0.0;
         m_records[m_count].twinContinuationBearBonus=(n>=12)?StringToDouble(fields[11+offset]):0.0;
         if(!MathIsValidNumber(m_records[m_count].vwapPullbackBullBonus) ||
            !MathIsValidNumber(m_records[m_count].vwapPullbackBearBonus) ||
            !MathIsValidNumber(m_records[m_count].overnightBiasBullBonus) ||
            !MathIsValidNumber(m_records[m_count].overnightBiasBearBonus) ||
            !MathIsValidNumber(m_records[m_count].twinContinuationBullBonus) ||
            !MathIsValidNumber(m_records[m_count].twinContinuationBearBonus) ||
            m_records[m_count].vwapPullbackBullBonus<0.0 || m_records[m_count].vwapPullbackBullBonus>8.0 ||
            m_records[m_count].vwapPullbackBearBonus<0.0 || m_records[m_count].vwapPullbackBearBonus>8.0 ||
            m_records[m_count].overnightBiasBullBonus<0.0 || m_records[m_count].overnightBiasBullBonus>5.0 ||
            m_records[m_count].overnightBiasBearBonus<0.0 || m_records[m_count].overnightBiasBearBonus>5.0 ||
            m_records[m_count].twinContinuationBullBonus<0.0 || m_records[m_count].twinContinuationBullBonus>8.0 ||
            m_records[m_count].twinContinuationBearBonus<0.0 || m_records[m_count].twinContinuationBearBonus>8.0)
           {
            PrintFormat("FLIPDEMON RECOVERY ERROR: invalid continuation attribution in %s; refusing registry rewrite.",m_fileName);
            registryValid=false;
            break;
           }
         m_count++;
        }
      FileClose(readHandle);

      if(!registryValid)
        {
         m_count=0;
         m_persistOk=false;
         return(false);
        }

      return(RewriteFile());
     }

   //--- no explicit file handle is held open between calls (each write opens/closes its own handle),---
   //--- so there is nothing to release here - kept for symmetry with the rest of the codebase's      ---
   //--- Init()/Deinit() pattern and as a place a future caller-visible flush could go. ---
   void               Deinit(void) {}

   bool               IsPersisting(void) const { return(m_persistOk); }

   // Returns true only when the registry update is durable. Callers must block new
   // entries if this returns false; in-memory state is rolled back on a failed write.
   bool               RecordOpenSetup(const ulong ticket,const ulong positionIdentifier,const string setupId,const string campaignId,const string symbol,
                                       const ENUM_AX_DIR dir,const datetime entryTime,
                                       const double vwapBull,const double vwapBear,
                                       const double overnightBull,const double overnightBear,
                                       const double twinBull,const double twinBear,const string entryModel)
     {
      if(ticket==0 || positionIdentifier==0 || StringLen(setupId)==0 || StringLen(campaignId)==0 || StringLen(symbol)==0 || symbol!=m_symbol || entryTime<=0 ||
         (dir!=AX_DIR_BUY && dir!=AX_DIR_SELL) ||
         !MathIsValidNumber(vwapBull) || !MathIsValidNumber(vwapBear) ||
         !MathIsValidNumber(overnightBull) || !MathIsValidNumber(overnightBear) ||
         !MathIsValidNumber(twinBull) || !MathIsValidNumber(twinBear) ||
         vwapBull<0.0 || vwapBull>8.0 || vwapBear<0.0 || vwapBear>8.0 ||
         overnightBull<0.0 || overnightBull>5.0 || overnightBear<0.0 || overnightBear>5.0 ||
         twinBull<0.0 || twinBull>8.0 || twinBear<0.0 || twinBear>8.0)
        {
         Print("FLIPDEMON RECOVERY ERROR: invalid open-setup record rejected.");
         return(false);
        }

      for(int i=0;i<m_count;i++)
         if(m_records[i].positionIdentifier==positionIdentifier)
           {
            if(m_records[i].symbol!=symbol || m_records[i].dir!=dir ||
               m_records[i].setupId!=setupId || m_records[i].campaignId!=campaignId)
              {
               Print("FLIPDEMON RECOVERY ERROR: position identifier collision with conflicting metadata.");
               m_persistOk=false;
               return(false);
              }

            string normalizedModel=(entryModel=="")?"UNKNOWN":entryModel;
            if(m_records[i].entryModel==normalizedModel) return(true);

            // Legacy registry rows have no model identifier. Upgrade UNKNOWN only
            // when the stable position identity and setup ID match exactly.
            if(m_records[i].entryModel!="UNKNOWN" || normalizedModel=="UNKNOWN")
              {
               Print("FLIPDEMON RECOVERY ERROR: conflicting entry-model attribution for an existing position.");
               m_persistOk=false;
               return(false);
              }

            string previousModel=m_records[i].entryModel;
            m_records[i].entryModel=normalizedModel;
            if(RewriteFile()) return(true);
            m_records[i].entryModel=previousModel;
            Print("FLIPDEMON RECOVERY ERROR: legacy entry-model upgrade could not be persisted.");
            return(false);
           }

      if(m_count>=AX_RECOVERY_MAX_ENTRIES)
        {
         PrintFormat("FLIPDEMON RECOVERY ERROR: registry capacity %d reached; refusing new record.",
                     AX_RECOVERY_MAX_ENTRIES);
         m_persistOk=false;
         return(false);
        }

      int previousCount=m_count;
      m_records[m_count].ticket=ticket; m_records[m_count].positionIdentifier=positionIdentifier; m_records[m_count].setupId=setupId;
      m_records[m_count].campaignId=campaignId;
      m_records[m_count].entryModel=(entryModel=="")?"UNKNOWN":entryModel;
      m_records[m_count].symbol=symbol; m_records[m_count].dir=dir; m_records[m_count].entryTime=entryTime;
      m_records[m_count].vwapPullbackBullBonus=vwapBull; m_records[m_count].vwapPullbackBearBonus=vwapBear;
      m_records[m_count].overnightBiasBullBonus=overnightBull; m_records[m_count].overnightBiasBearBonus=overnightBear;
      m_records[m_count].twinContinuationBullBonus=twinBull; m_records[m_count].twinContinuationBearBonus=twinBear;
      m_count++;

      if(RewriteFile()) return(true);

      // Disk persistence failed. Restore the in-memory count so RAM does not claim a
      // record was saved when it was not. The caller receives false and must fail closed.
      m_count=previousCount;
      PrintFormat("FLIPDEMON RECOVERY ERROR: could not persist open setup ticket %I64u.",ticket);
      return(false);
     }

   bool               RemoveOpenSetup(const ulong ticket)
     {
      int found=-1;
      for(int i=0;i<m_count;i++)
         if(m_records[i].ticket==ticket) { found=i; break; }
      if(found<0) return(true); // already absent is an idempotent success

      SAxOpenSetupRecord removed=m_records[found];
      for(int i=found;i<m_count-1;i++) m_records[i]=m_records[i+1];
      m_count--;

      if(RewriteFile()) return(true);

      // Preserve the in-memory record if the disk update failed. This may leave a stale
      // record on disk, but it is safer than pretending removal was persisted.
      for(int i=m_count;i>found;i--) m_records[i]=m_records[i-1];
      m_records[found]=removed;
      m_count++;
      PrintFormat("FLIPDEMON RECOVERY ERROR: could not persist removal of ticket %I64u.",ticket);
      return(false);
     }

   bool               FindByPositionIdentifier(const ulong positionIdentifier,SAxOpenSetupRecord &out) const
     {
      for(int i=0;i<m_count;i++)
         if(m_records[i].positionIdentifier==positionIdentifier) { out=m_records[i]; return(true); }
      return(false);
     }

   // Stable-identity removal is required when a broker has refreshed POSITION_TICKET
   // while the position was open. A recovered final close must not depend on the old ticket.
   bool               RemoveOpenSetupByPositionIdentifier(const ulong positionIdentifier)
     {
      if(positionIdentifier==0) return(false);
      int found=-1;
      for(int i=0;i<m_count;i++)
         if(m_records[i].positionIdentifier==positionIdentifier) { found=i; break; }
      if(found<0) return(true);
      ulong ticket=m_records[found].ticket;
      return(RemoveOpenSetup(ticket));
     }

   int                RegistryCount(void) const { return(m_count); }
   bool               GetRecord(const int i,SAxOpenSetupRecord &out) const
     {
      if(i<0 || i>=m_count) return(false);
      out=m_records[i];
      return(true);
     }

   //--- reconciliation pass: compares the loaded registry against REAL broker state right now.      ---
   //--- matchedOut/untrackedOut/staleRemovedOut are simple counters for the caller to log/report.    ---
   //--- Stale entries are removed from memory during the scan and the file is rewritten ONCE at the  ---
   //--- end, not once per removal - a registry with many stale entries no longer costs one full file ---
   //--- rewrite per entry (code-review finding). ---
   void               Reconcile(const string symbol,const ulong magic,
                                 int &matchedOut,int &untrackedOut,int &staleRemovedOut,
                                 const bool removeStaleRecords=true)
     {
      matchedOut=0; untrackedOut=0; staleRemovedOut=0;
      if(symbol!=m_symbol || magic!=m_magic)
        {
         m_persistOk=false;
         Print("FLIPDEMON RECOVERY ERROR: reconciliation identity does not match this symbol ledger.");
         return;
        }

      //--- pass 1: every REAL open position under this symbol/magic - matched or untracked ---
      int posTotal = PositionsTotal();
      for(int i=0;i<posTotal;i++)
        {
         ulong ticket = PositionGetTicket(i);
         if(ticket==0) continue;
         if(PositionGetString(POSITION_SYMBOL)!=symbol) continue;
         if((ulong)PositionGetInteger(POSITION_MAGIC)!=magic) continue;

         SAxOpenSetupRecord rec;
         ulong livePositionId=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
         if(FindByPositionIdentifier(livePositionId,rec))
           {
            // A ticket match alone is not sufficient: validate the persisted identity against
            // the broker's actual symbol, magic and direction before trusting its setup mapping.
            long liveType=PositionGetInteger(POSITION_TYPE);
            ENUM_AX_DIR liveDir=(liveType==POSITION_TYPE_BUY)?AX_DIR_BUY:AX_DIR_SELL;
            if(rec.symbol==symbol && rec.dir==liveDir)
               matchedOut++;
            else
              {
               untrackedOut++;
               PrintFormat("FLIPDEMON RECOVERY ERROR: ticket %I64u metadata does not match broker state; new entries must remain blocked.",
                           ticket);
              }
           }
         else
            untrackedOut++; // real position, no history - never fabricate its thesis
        }

      // Stale records may represent positions closed while the EA was offline.
      // Defer their deletion when a second durable ledger still needs the entry identity
      // to reconstruct the final trade from broker deals.
      if(removeStaleRecords)
        {
         int previousCount=m_count;
         SAxOpenSetupRecord snapshot[];
         if(ArrayResize(snapshot,previousCount)!=previousCount)
           {
            m_persistOk=false;
            Print("FLIPDEMON RECOVERY ERROR: could not allocate rollback snapshot; stale cleanup deferred and new entries remain blocked.");
            return;
           }
         for(int i=0;i<previousCount;i++) snapshot[i]=m_records[i];

         bool anyRemoved=false;
         for(int i=m_count-1;i>=0;i--)
           {
            bool recordStillValid=false;
            bool selectedById=false;
            for(int p=0;p<PositionsTotal();p++)
              {
               ulong liveTicket=PositionGetTicket(p);
               if(liveTicket>0 && (ulong)PositionGetInteger(POSITION_IDENTIFIER)==m_records[i].positionIdentifier)
                 {
                  selectedById=true;
                  break;
                 }
              }
            if(selectedById)
              {
               string liveSymbol=PositionGetString(POSITION_SYMBOL);
               ulong liveMagic=(ulong)PositionGetInteger(POSITION_MAGIC);
               long liveType=PositionGetInteger(POSITION_TYPE);
               ENUM_AX_DIR liveDir=(liveType==POSITION_TYPE_BUY)?AX_DIR_BUY:AX_DIR_SELL;
               recordStillValid=(liveSymbol==symbol && liveMagic==magic &&
                                 (ulong)PositionGetInteger(POSITION_IDENTIFIER)==m_records[i].positionIdentifier &&
                                 m_records[i].symbol==symbol && m_records[i].dir==liveDir);
              }

            if(!recordStillValid)
              {
               if(RemoveFromMemory(m_records[i].ticket))
                 {
                  staleRemovedOut++;
                  anyRemoved=true;
                 }
              }
           }

         if(anyRemoved && !RewriteFile())
           {
            m_count=previousCount;
            for(int i=0;i<previousCount;i++) m_records[i]=snapshot[i];
            m_persistOk=false;
            staleRemovedOut=0;
            Print("FLIPDEMON RECOVERY ERROR: stale-record cleanup was not persisted; original registry restored in memory.");
           }
        }
      else
         Print("FLIPDEMON RECOVERY: stale setup cleanup deferred until closed-position deal accounting completes.");
     }

private:
   //--- shifts the array in memory only - does NOT touch the file. Returns false if the ticket   ---
   //--- wasn't found (nothing to remove). Callers that need the file updated call RewriteFile()   ---
   //--- themselves, once, after all memory-side removals for that operation are done. ---
   bool               RemoveFromMemory(const ulong ticket)
     {
      int idx=-1;
      for(int i=0;i<m_count;i++) if(m_records[i].ticket==ticket) { idx=i; break; }
      if(idx<0) return(false);
      for(int i=idx;i<m_count-1;i++) m_records[i]=m_records[i+1];
      m_count--;
      return(true);
     }
  };
//+------------------------------------------------------------------+
#endif // AX_RESTARTRECOVERY_MQH
