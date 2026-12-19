//+------------------------------------------------------------------+
//|                                      ExecutionQualityJournal.mqh  |
//|  Durable, analysis-only execution observations. No trade authority.|
//+------------------------------------------------------------------+
#property strict
#ifndef AX_EXECUTION_QUALITY_JOURNAL_MQH
#define AX_EXECUTION_QUALITY_JOURNAL_MQH

#include "SpreadCostIntelligence.mqh"

#define AX_EXEC_QUALITY_FIELDS 14
// Hard persistence ceiling. No destructive compaction until native MQL5
// replacement semantics are validated; reaching this ceiling disables only
// further journaling and leaves in-memory observations and trading unchanged.
#define AX_EXEC_QUALITY_MAX_BYTES (8*1024*1024)

class CExecutionQualityJournal
  {
private:
   int      m_handle;
   string   m_fileName;
   string   m_symbol;
   ulong    m_magic;
   bool     m_persistenceHealthy;
   bool     m_needsLineBreak;
   ulong    m_rowsWritten;

   string SafeSymbol(const string symbol) const
     {
      string value=symbol;
      StringReplace(value,",","_");
      StringReplace(value,"/","_");
      StringReplace(value,"\\","_");
      StringReplace(value,":","_");
      StringReplace(value,"*","_");
      StringReplace(value,"?","_");
      StringReplace(value,"\"","_");
      StringReplace(value,"<","_");
      StringReplace(value,">","_");
      StringReplace(value,"|","_");
      return(value);
     }

   bool IsNumericToken(const string token,const bool allowDecimal) const
     {
      int length=StringLen(token);
      if(length<=0) return(false);
      bool digitSeen=false,dotSeen=false,exponentSeen=false;
      for(int i=0;i<length;i++)
        {
         int c=StringGetCharacter(token,i);
         if(c>=48 && c<=57)
           {
            digitSeen=true;
            continue;
           }
         if((c==43 || c==45) &&
            (i==0 || (allowDecimal && i>0 &&
             (StringGetCharacter(token,i-1)==69 ||
              StringGetCharacter(token,i-1)==101))))
            continue;
         if(allowDecimal && c==46 && !dotSeen && !exponentSeen)
           {
            dotSeen=true;
            continue;
           }
         if(allowDecimal && (c==69 || c==101) &&
            !exponentSeen && digitSeen && i<length-1)
           {
            exponentSeen=true;
            continue;
           }
         return(false);
        }
      int last=StringGetCharacter(token,length-1);
      return(digitSeen && last>=48 && last<=57);
     }

   string Header(void) const
     {
      return("timestamp,symbol,magic,event,direction,bid,ask,spread_points,atr_points,regime,volatility_state,adverse_slippage_points,latency_ms,benchmark_time_msc");
     }

   bool IsValidJournalRow(const string &fields[]) const
     {
      if(ArraySize(fields)!=AX_EXEC_QUALITY_FIELDS) return(false);
      if(!IsNumericToken(fields[0],false) ||
         !IsNumericToken(fields[2],false) ||
         !IsNumericToken(fields[4],false) ||
         !IsNumericToken(fields[5],true) ||
         !IsNumericToken(fields[6],true) ||
         !IsNumericToken(fields[7],true) ||
         !IsNumericToken(fields[8],true) ||
         !IsNumericToken(fields[11],true) ||
         !IsNumericToken(fields[12],false) ||\n          !IsNumericToken(fields[13],false))
         return(false);

      double bid=StringToDouble(fields[5]);
      double ask=StringToDouble(fields[6]);
      double spread=StringToDouble(fields[7]);
      double atr=StringToDouble(fields[8]);
      double adverse=StringToDouble(fields[11]);
      long stamp=StringToInteger(fields[0]);
      long latency=StringToInteger(fields[12]);
          long benchmarkTimeMsc=StringToInteger(fields[13]);
      int direction=(int)StringToInteger(fields[4]);
      return(stamp>0 &&
             fields[1]==SafeSymbol(m_symbol) &&
             fields[2]==StringFormat("%I64u",m_magic) &&
             (fields[3]=="ENTRY" || fields[3]=="EXIT") &&
             (direction==-1 || direction==1) &&
             MathIsValidNumber(bid) && MathIsValidNumber(ask) &&
             MathIsValidNumber(spread) && MathIsValidNumber(atr) &&
             MathIsValidNumber(adverse) &&
             bid>0.0 && ask>=bid && spread>=0.0 &&
             atr>=0.0 && adverse>=0.0 && latency>=0 &&
             benchmarkTimeMsc>0 && benchmarkTimeMsc<=stamp*1000+999);
     }

   bool RecoverTail(void)
     {
      int reader=FileOpen(m_fileName,FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ|FILE_SHARE_WRITE);
      if(reader==INVALID_HANDLE) return(false);
      bool firstLine=true;
      bool lastNonEmptyValid=true;
      while(!FileIsEnding(reader))
        {
         string line=FileReadString(reader);
         if(firstLine)
           {
            firstLine=false;
            if(line!=Header())
              {
               FileClose(reader);
               return(false);
              }
            continue;
           }
         if(StringLen(line)==0) continue;
         string fields[];
         StringSplit(line,StringGetCharacter(",",0),fields);
         lastNonEmptyValid=IsValidJournalRow(fields);
        }
      FileClose(reader);
      if(firstLine) return(false);

      // FileReadString does not expose whether the final record ended with
      // a line terminator. Inspect the final byte to prevent concatenation.
      int binaryReader=FileOpen(m_fileName,FILE_READ|FILE_BIN|FILE_SHARE_READ|FILE_SHARE_WRITE);
      if(binaryReader==INVALID_HANDLE) return(false);
      ulong fileBytes=FileSize(binaryReader);
      if(fileBytes==0 || !FileSeek(binaryReader,(long)(fileBytes-1),SEEK_SET))
        {
         FileClose(binaryReader);
         return(false);
        }
      int lastByte=FileReadInteger(binaryReader,CHAR_VALUE);
      FileClose(binaryReader);
      bool hasTrailingLineBreak=(lastByte==10);
      m_needsLineBreak=(!lastNonEmptyValid || !hasTrailingLineBreak);
      return(true);
     }

   bool WriteHeader(void)
     {
      string header=Header()+"\r\n";
      uint expected=(uint)StringLen(header);
      uint written=FileWriteString(m_handle,header);
      FileFlush(m_handle);
      return(written==expected && FileSize(m_handle)==written);
     }

public:
                     CExecutionQualityJournal(void)
     {
      m_handle=INVALID_HANDLE;
      m_fileName="";
      m_symbol="";
      m_magic=0;
      m_persistenceHealthy=false;
      m_needsLineBreak=false;
      m_rowsWritten=0;
     }

   bool Init(const string symbol,const ulong magic)
     {
      Deinit();
      m_symbol=symbol;
      m_magic=magic;
      m_persistenceHealthy=false;
      m_needsLineBreak=false;
      m_rowsWritten=0;
      if(StringLen(symbol)==0 || magic==0) return(false);
      m_fileName=StringFormat("AX_ExecutionQuality_v2_%s_%I64u.csv",SafeSymbol(symbol),magic);

      int createHandle=FileOpen(m_fileName,FILE_READ|FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(createHandle==INVALID_HANDLE) return(false);
      ulong existingBytes=FileSize(createHandle);
      if(existingBytes>AX_EXEC_QUALITY_MAX_BYTES)
        {
         FileClose(createHandle);
         PrintFormat("FLIPDEMON EXECUTION JOURNAL: %s exceeds the %I64u-byte persistence ceiling; persistence disabled without modifying the file.",m_fileName,AX_EXEC_QUALITY_MAX_BYTES);
         return(false);
        }
      if(existingBytes==0)
        {
         m_handle=createHandle;
         bool headerOk=WriteHeader();
         FileClose(m_handle);
         m_handle=INVALID_HANDLE;
         if(!headerOk) return(false);
        }
      else
         FileClose(createHandle);

      if(!RecoverTail()) return(false);
      m_handle=FileOpen(m_fileName,FILE_READ|FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(m_handle==INVALID_HANDLE) return(false);
      if(!FileSeek(m_handle,0,SEEK_END))
        {
         FileClose(m_handle);
         m_handle=INVALID_HANDLE;
         return(false);
        }
      m_persistenceHealthy=true;
      return(true);
     }

   bool Record(const datetime timestamp,const string eventType,const int direction,
               const double bid,const double ask,const double point,
               const double atrPoints,const int regime,const int volatilityState,
               const double adverseSlippagePts,const int latencyMs,
               const long benchmarkTimeMsc)
     {
      if(!m_persistenceHealthy || m_handle==INVALID_HANDLE) return(false);
      if(timestamp<=0 || (eventType!="ENTRY" && eventType!="EXIT") ||
         (direction!=-1 && direction!=1) ||
         !MathIsValidNumber(bid) || !MathIsValidNumber(ask) ||
         !MathIsValidNumber(point) || !MathIsValidNumber(atrPoints) ||
         !MathIsValidNumber(adverseSlippagePts) ||
         bid<=0.0 || ask<bid || point<=0.0 || atrPoints<0.0 ||
         adverseSlippagePts<0.0 || latencyMs<0 ||
         benchmarkTimeMsc<=0 || benchmarkTimeMsc>(long)timestamp*1000+999)
         return(false);

      double spreadPoints=(ask-bid)/point;
      if(!MathIsValidNumber(spreadPoints) || spreadPoints<0.0) return(false);
      string payload=StringFormat("%I64d,%s,%I64u,%s,%d,%.10f,%.10f,%.3f,%.3f,%d,%d,%.3f,%d,%I64d\r\n",
                                  (long)timestamp,SafeSymbol(m_symbol),m_magic,eventType,direction,
                                  bid,ask,spreadPoints,atrPoints,regime,volatilityState,
                                  adverseSlippagePts,latencyMs,benchmarkTimeMsc);
      if(m_needsLineBreak) payload="\r\n"+payload;
      if(!FileSeek(m_handle,0,SEEK_END))
        {
         m_persistenceHealthy=false;
         PrintFormat("FLIPDEMON EXECUTION JOURNAL ERROR: cannot seek append position (error=%d).",GetLastError());
         return(false);
        }
      ulong sizeBefore=FileSize(m_handle);
      uint expected=(uint)StringLen(payload);
      if(sizeBefore+(ulong)expected>AX_EXEC_QUALITY_MAX_BYTES)
        {
         m_persistenceHealthy=false;
         PrintFormat("FLIPDEMON EXECUTION JOURNAL: %s reached its %I64u-byte persistence ceiling. Further journal writes disabled; existing data preserved and trading decisions unchanged.",m_fileName,AX_EXEC_QUALITY_MAX_BYTES);
         return(false);
        }
      uint written=FileWriteString(m_handle,payload);
      FileFlush(m_handle);
      ulong sizeAfter=FileSize(m_handle);
      if(written!=expected || sizeAfter<=sizeBefore)
        {
         m_persistenceHealthy=false;
         PrintFormat("FLIPDEMON EXECUTION JOURNAL ERROR: append/flush verification failed for %s. Journal latched unhealthy; trading decisions are unchanged.",m_symbol);
         return(false);
        }
      m_needsLineBreak=false;
      m_rowsWritten++;
      return(true);
     }

   // Restore only recent, well-formed observations for this exact symbol+magic.
   // The journal is the source of truth; malformed, future-dated, stale, or
   // foreign-account rows are ignored. Restored samples remain observational.
   bool RestoreRecentSamples(CSpreadCostIntelligence &target,
                             const datetime asOf,
                             const int maximumAgeSeconds,
                             int &entryRestored,
                             int &exitRestored)
     {
      entryRestored=0;
      exitRestored=0;
      if(!m_persistenceHealthy || m_handle==INVALID_HANDLE ||
         asOf<=0 || maximumAgeSeconds<=0)
         return(false);

      double entryValues[AX_SCI_BUFFER_SIZE];
      datetime entryTimes[AX_SCI_BUFFER_SIZE];
      double exitValues[AX_SCI_BUFFER_SIZE];
      datetime exitTimes[AX_SCI_BUFFER_SIZE];
      int entryCount=0,exitCount=0,entryHead=-1,exitHead=-1;
      datetime cutoff=asOf-maximumAgeSeconds;

      if(!FileSeek(m_handle,0,SEEK_SET)) return(false);
      bool firstLine=true;
      bool headerValid=false;
      while(!FileIsEnding(m_handle))
        {
         string line=FileReadString(m_handle);
         if(firstLine)
           {
            firstLine=false;
            headerValid=(line==Header());
            if(!headerValid) break;
            continue;
           }
         if(StringLen(line)==0) continue;
         string fields[];
         int fieldCount=StringSplit(line,StringGetCharacter(",",0),fields);
         if(fieldCount!=AX_EXEC_QUALITY_FIELDS) continue;

         if(!IsNumericToken(fields[0],false) ||
            !IsNumericToken(fields[2],false) ||
            !IsNumericToken(fields[4],false) ||
            !IsNumericToken(fields[5],true) ||
            !IsNumericToken(fields[6],true) ||
            !IsNumericToken(fields[7],true) ||
            !IsNumericToken(fields[8],true) ||
            !IsNumericToken(fields[11],true) ||
            !IsNumericToken(fields[12],false) ||
             !IsNumericToken(fields[13],false))
            continue;

         long rawTime=StringToInteger(fields[0]);
         int direction=(int)StringToInteger(fields[4]);
         double bid=StringToDouble(fields[5]);
         double ask=StringToDouble(fields[6]);
         double spreadPoints=StringToDouble(fields[7]);
         double atrPoints=StringToDouble(fields[8]);
         double adversePoints=StringToDouble(fields[11]);
         long latency=StringToInteger(fields[12]);
          long benchmarkTimeMsc=StringToInteger(fields[13]);
         datetime stamp=(datetime)rawTime;

         if(rawTime<=0 || fields[2]!=StringFormat("%I64u",m_magic) ||
            fields[1]!=SafeSymbol(m_symbol) ||
            (fields[3]!="ENTRY" && fields[3]!="EXIT") ||
            (direction!=-1 && direction!=1) ||
            stamp<cutoff || stamp>asOf ||
            !MathIsValidNumber(bid) || !MathIsValidNumber(ask) ||
            !MathIsValidNumber(spreadPoints) || !MathIsValidNumber(atrPoints) ||
            !MathIsValidNumber(adversePoints) ||
            bid<=0.0 || ask<bid || spreadPoints<0.0 || atrPoints<0.0 ||
            adversePoints<0.0 || latency<0 ||
             benchmarkTimeMsc<=0 || benchmarkTimeMsc>(rawTime*1000+999))
            continue;

         if(fields[3]=="ENTRY")
           {
            entryHead=(entryHead+1)%AX_SCI_BUFFER_SIZE;
            entryValues[entryHead]=adversePoints;
            entryTimes[entryHead]=stamp;
            if(entryCount<AX_SCI_BUFFER_SIZE) entryCount++;
           }
         else
           {
            exitHead=(exitHead+1)%AX_SCI_BUFFER_SIZE;
            exitValues[exitHead]=adversePoints;
            exitTimes[exitHead]=stamp;
            if(exitCount<AX_SCI_BUFFER_SIZE) exitCount++;
           }
        }

      bool seekEnd=FileSeek(m_handle,0,SEEK_END);
      if(!headerValid || !seekEnd) return(false);

      // Ring buffers are replayed oldest-to-newest to preserve chronology.
      for(int i=0;i<entryCount;i++)
        {
         int index=entryHead-entryCount+1+i;
         while(index<0) index+=AX_SCI_BUFFER_SIZE;
         if(target.ObserveFillSlippage(entryValues[index],entryTimes[index]))
            entryRestored++;
        }
      for(int i=0;i<exitCount;i++)
        {
         int index=exitHead-exitCount+1+i;
         while(index<0) index+=AX_SCI_BUFFER_SIZE;
         if(target.ObserveExitSlippage(exitValues[index],exitTimes[index]))
            exitRestored++;
        }
      return(true);
     }

   bool IsPersisting(void) const { return(m_persistenceHealthy); }
   string FileName(void) const { return(m_fileName); }
   ulong RowsWritten(void) const { return(m_rowsWritten); }

   void Deinit(void)
     {
      if(m_handle!=INVALID_HANDLE)
        {
         FileFlush(m_handle);
         FileClose(m_handle);
        }
      m_handle=INVALID_HANDLE;
      m_persistenceHealthy=false;
     }
  };

#endif // AX_EXECUTION_QUALITY_JOURNAL_MQH
