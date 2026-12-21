//+------------------------------------------------------------------+
//|                                      MarketSnapshotRecorder.mqh  |
//|  Buffered, timestamped market/decision snapshots for MT5 replay. |
//|  Observational only: never participates in entry or risk gates.   |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MARKETSNAPSHOTRECORDER_MQH
#define AX_MARKETSNAPSHOTRECORDER_MQH
#include "Defs.mqh"

#define AX_MARKET_SNAPSHOT_CAPACITY 4096

struct SAxMarketSnapshotRow
  {
   ulong       sequence;
   ulong       observedUs;
   MqlTick     tick;
   SAxScore    score;
   bool        scoreUpdated;
   int         engineState;
   bool        pending;
   bool        hasPosition;
   int         positionDirection;
   double      equity;
   double      balance;
   double      freeMargin;
   double      marginLevel;
   ulong       droppedBefore;
   bool        regimeClassificationAvailable;
   datetime    regimeClassificationTime;
   int         regimeClass;
   double      regimeConfidence;
   bool        superTrendAvailable;
   int         superTrendDirection;
   double      superTrendValue;
   double      superTrendMultiplier;
   datetime    superTrendBarTime;
   bool        hasbrouckAvailable;
   ulong       hasbrouckSourceSequence;
   int         hasbrouckObservationCount;
   double      hasbrouckImmediateImpactPoints;
   double      hasbrouckCumulativeImpactPoints12;
  };

class CMarketSnapshotRecorder
  {
private:
   int                  m_file;
   bool                 m_enabled;
   bool                 m_ready;
   string               m_symbol;
   string               m_fileName;
   long                 m_magic;
   ulong                m_sequence;
   ulong                m_dropped;
   int                  m_head;
   int                  m_count;
   int                  m_digits;
   double               m_point;
   double               m_tickSize;
   double               m_tickValue;
   double               m_volumeMin;
   double               m_volumeMax;
   double               m_volumeStep;
   bool                 m_captureIntegrity;
   ulong                m_rowsWritten;
   string               m_lastError;
   SAxMarketSnapshotRow m_rows[AX_MARKET_SNAPSHOT_CAPACITY];

   bool WriteHeader(void)
     {
      uint written=FileWrite(m_file,
         "record_type","schema_version","sequence","symbol","magic","time_msc","observed_us",
         "bid","ask","last","tick_volume","real_volume","flags",
         "digits","point","tick_size","tick_value",
         "volume_min","volume_max","volume_step","spread_points",
         "buy_score","sell_score","confidence","score_updated","action","regime","score_time",
         "engine_state","pending_entry","has_position","position_direction",
         "equity","balance","free_margin","margin_level","dropped_before",
         "regime_classification_available","regime_classification_time","regime_class",
         "regime_confidence","supertrend_available","supertrend_direction","supertrend_value",
         "supertrend_multiplier","supertrend_bar_time","hasbrouck_available",
         "hasbrouck_source_sequence","hasbrouck_observation_count",
         "hasbrouck_immediate_impact_points","hasbrouck_cumulative_impact_points_12");
      return(written>0);
     }

public:
                     CMarketSnapshotRecorder(void)
     {
      m_file=INVALID_HANDLE;
      m_enabled=false;
      m_ready=false;
      m_magic=0;
      m_sequence=0;
      m_dropped=0;
      m_head=0;
      m_count=0;
      m_digits=0;
      m_point=0.0;
      m_tickSize=0.0;
      m_tickValue=0.0;
      m_volumeMin=0.0;
      m_volumeMax=0.0;
      m_volumeStep=0.0;
      m_captureIntegrity=true;
      m_rowsWritten=0;
      m_lastError="";
     }

   bool Init(const string symbol,const long magic,const bool enabled)
     {
      m_symbol=symbol;
      m_magic=magic;
      m_enabled=enabled;
      if(!m_enabled) return(true);

      long digitsValue=0;
      bool digitsOk=SymbolInfoInteger(symbol,SYMBOL_DIGITS,digitsValue);
      bool pointOk=SymbolInfoDouble(symbol,SYMBOL_POINT,m_point);
      bool tickSizeOk=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE,m_tickSize);
      bool tickValueOk=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_VALUE,m_tickValue);
      bool volumeMinOk=SymbolInfoDouble(symbol,SYMBOL_VOLUME_MIN,m_volumeMin);
      bool volumeMaxOk=SymbolInfoDouble(symbol,SYMBOL_VOLUME_MAX,m_volumeMax);
      bool volumeStepOk=SymbolInfoDouble(symbol,SYMBOL_VOLUME_STEP,m_volumeStep);
      if(!digitsOk || !pointOk || !tickSizeOk || !tickValueOk ||
         !volumeMinOk || !volumeMaxOk || !volumeStepOk ||
         digitsValue<0 || m_point<=0.0 || m_tickSize<=0.0 ||
         m_volumeMin<=0.0 || m_volumeMax<m_volumeMin || m_volumeStep<=0.0 ||
         !MathIsValidNumber(m_point) || !MathIsValidNumber(m_tickSize) ||
         !MathIsValidNumber(m_volumeMin) || !MathIsValidNumber(m_volumeMax) ||
         !MathIsValidNumber(m_volumeStep))
        {
         m_captureIntegrity=false;
         m_lastError="SYMBOL_METADATA_UNAVAILABLE_OR_INVALID";
         PrintFormat("AUTOPSY X SNAPSHOT: invalid symbol metadata for %s; capture disabled.",symbol);
         m_enabled=false;
         return(false);
        }
      m_digits=(int)digitsValue;
      string sessionStamp=TimeToString(TimeLocal(),TIME_DATE|TIME_SECONDS);
      StringReplace(sessionStamp,".","_");
      StringReplace(sessionStamp,":","_");
      StringReplace(sessionStamp," ","_");
      m_fileName=StringFormat("AutopsyX_MarketSnapshots_%s_%I64d_%s.csv",symbol,magic,sessionStamp);

      ResetLastError();
      m_file=FileOpen(m_fileName,FILE_READ|FILE_WRITE|FILE_CSV|FILE_SHARE_READ|FILE_ANSI,',');
      if(m_file==INVALID_HANDLE)
        {
         int fileOpenError=GetLastError();
         m_captureIntegrity=false;
         m_lastError=StringFormat("FILE_OPEN_FAILED_%d",fileOpenError);
         PrintFormat("AUTOPSY X SNAPSHOT: cannot open %s (error %d). Snapshot export disabled; trading logic unchanged.",
                     m_fileName,fileOpenError);
         m_enabled=false;
         return(false);
        }

      ResetLastError();
      ulong existingSize=FileSize(m_file);
      int fileSizeError=GetLastError();
      if(fileSizeError!=0)
        {
         m_captureIntegrity=false;
         m_lastError=StringFormat("FILE_SIZE_FAILED_%d",fileSizeError);
         FileClose(m_file);
         m_file=INVALID_HANDLE;
         m_enabled=false;
         return(false);
        }
      if(existingSize==0)
        {
         ResetLastError();
         bool headerWritten=WriteHeader();
         int headerError=GetLastError();
         if(!headerWritten || headerError!=0)
          {
         m_captureIntegrity=false;
         m_lastError=StringFormat("HEADER_WRITE_FAILED_%d",headerError);
         PrintFormat("AUTOPSY X SNAPSHOT: header write failed for %s (error %d).",m_fileName,headerError);
         FileClose(m_file);
         m_file=INVALID_HANDLE;
         m_enabled=false;
         return(false);
          }
        }
      ResetLastError();
      bool seekOk=FileSeek(m_file,0,SEEK_END);
      int seekError=GetLastError();
      if(!seekOk || seekError!=0)
        {
         m_captureIntegrity=false;
         m_lastError=StringFormat("FILE_SEEK_FAILED_%d",seekError);
         FileClose(m_file);
         m_file=INVALID_HANDLE;
         m_enabled=false;
         return(false);
        }
      m_ready=true;
      PrintFormat("AUTOPSY X SNAPSHOT: recording enabled, file=MQL5/Files/%s, capacity=%d rows.",
                  m_fileName,AX_MARKET_SNAPSHOT_CAPACITY);
      return(true);
     }

   bool Record(const MqlTick &tick,const SAxScore &score,const int engineState,
               const bool pending,const bool hasPosition,const int positionDirection,
               const double equity,const double balance,const double freeMargin,
               const double marginLevel,
               const bool regimeClassificationAvailable,const datetime regimeClassificationTime,
               const int regimeClass,const double regimeConfidence,
               const bool superTrendAvailable,const int superTrendDirection,
               const double superTrendValue,const double superTrendMultiplier,
               const datetime superTrendBarTime)
     {
      if(!m_enabled || !m_ready) return(false);
      if(m_count>=AX_MARKET_SNAPSHOT_CAPACITY)
        {
         m_captureIntegrity=false;
         m_dropped++;
         return(false);
        }

      int tail=(m_head+m_count)%AX_MARKET_SNAPSHOT_CAPACITY;
      m_rows[tail].sequence=m_sequence++;
      m_rows[tail].observedUs=GetMicrosecondCount();
      m_rows[tail].tick=tick;
      m_rows[tail].score=score;
      m_rows[tail].scoreUpdated=false;
      m_rows[tail].engineState=engineState;
      m_rows[tail].pending=pending;
      m_rows[tail].hasPosition=hasPosition;
      m_rows[tail].positionDirection=positionDirection;
      m_rows[tail].equity=equity;
      m_rows[tail].balance=balance;
      m_rows[tail].freeMargin=freeMargin;
      m_rows[tail].marginLevel=marginLevel;
      m_rows[tail].droppedBefore=m_dropped;
      m_rows[tail].regimeClassificationAvailable=regimeClassificationAvailable;
      m_rows[tail].regimeClassificationTime=regimeClassificationTime;
      m_rows[tail].regimeClass=regimeClass;
      m_rows[tail].regimeConfidence=regimeConfidence;
      m_rows[tail].superTrendAvailable=superTrendAvailable;
      m_rows[tail].superTrendDirection=superTrendDirection;
      m_rows[tail].superTrendValue=superTrendValue;
      m_rows[tail].superTrendMultiplier=superTrendMultiplier;
      m_rows[tail].superTrendBarTime=superTrendBarTime;
      m_rows[tail].hasbrouckAvailable=false;
      m_rows[tail].hasbrouckSourceSequence=0;
      m_rows[tail].hasbrouckObservationCount=0;
      m_rows[tail].hasbrouckImmediateImpactPoints=0.0;
      m_rows[tail].hasbrouckCumulativeImpactPoints12=0.0;
      m_count++;
      return(true);
     }

   // Attach the latest observational VAR result to the current tick row.
   // Source sequence lets replay measure the age of the fitted sample window.
   bool UpdateLatestHasbrouck(const bool available,const ulong sourceSequence,
                              const int observations,const double immediateImpact,
                              const double cumulativeImpact)
     {
      if(!m_enabled || !m_ready || m_count<=0 || observations<0 ||
         !MathIsValidNumber(immediateImpact) || !MathIsValidNumber(cumulativeImpact))
         return(false);
      int tail=(m_head+m_count-1)%AX_MARKET_SNAPSHOT_CAPACITY;
      m_rows[tail].hasbrouckAvailable=available;
      m_rows[tail].hasbrouckSourceSequence=sourceSequence;
      m_rows[tail].hasbrouckObservationCount=observations;
      m_rows[tail].hasbrouckImmediateImpactPoints=immediateImpact;
      m_rows[tail].hasbrouckCumulativeImpactPoints12=cumulativeImpact;
      return(true);
     }

   void UpdateLastDecision(const SAxScore &score,const int engineState,
                            const bool pending,const bool hasPosition,const int positionDirection,
                            const double equity,const double balance,const double freeMargin,
                            const double marginLevel,
                            const bool regimeClassificationAvailable,const datetime regimeClassificationTime,
                            const int regimeClass,const double regimeConfidence,
                            const bool superTrendAvailable,const int superTrendDirection,
                            const double superTrendValue,const double superTrendMultiplier,
                            const datetime superTrendBarTime)
     {
      if(!m_ready || m_count<=0) return;
      int tail=(m_head+m_count-1)%AX_MARKET_SNAPSHOT_CAPACITY;
      m_rows[tail].score=score;
      m_rows[tail].scoreUpdated=true;
      m_rows[tail].engineState=engineState;
      m_rows[tail].pending=pending;
      m_rows[tail].hasPosition=hasPosition;
      m_rows[tail].positionDirection=positionDirection;
      m_rows[tail].equity=equity;
      m_rows[tail].balance=balance;
      m_rows[tail].freeMargin=freeMargin;
      m_rows[tail].marginLevel=marginLevel;
      m_rows[tail].regimeClassificationAvailable=regimeClassificationAvailable;
      m_rows[tail].regimeClassificationTime=regimeClassificationTime;
      m_rows[tail].regimeClass=regimeClass;
      m_rows[tail].regimeConfidence=regimeConfidence;
      m_rows[tail].superTrendAvailable=superTrendAvailable;
      m_rows[tail].superTrendDirection=superTrendDirection;
      m_rows[tail].superTrendValue=superTrendValue;
      m_rows[tail].superTrendMultiplier=superTrendMultiplier;
      m_rows[tail].superTrendBarTime=superTrendBarTime;
     }

   int Flush(const int maxRows=0)
     {
      if(!m_ready || m_file==INVALID_HANDLE) return(0);
      int limit=(maxRows<=0)?m_count:MathMin(maxRows,m_count);
      int written=0;
      while(written<limit && m_count>0)
        {
         SAxMarketSnapshotRow row=m_rows[m_head];
         double spreadPts=(m_point>0.0)?(row.tick.ask-row.tick.bid)/m_point:0.0;
         ResetLastError();
         uint result=FileWrite(m_file,
            "TICK",3,row.sequence,m_symbol,m_magic,row.tick.time_msc,row.observedUs,
            row.tick.bid,row.tick.ask,row.tick.last,row.tick.volume,row.tick.volume_real,row.tick.flags,
            m_digits,m_point,m_tickSize,m_tickValue,
            m_volumeMin,m_volumeMax,m_volumeStep,spreadPts,
            row.score.buyScore,row.score.sellScore,row.score.confidence,(int)row.scoreUpdated,
            (int)row.score.action,(int)row.score.regime,(long)row.score.time,
            row.engineState,(int)row.pending,(int)row.hasPosition,row.positionDirection,
            row.equity,row.balance,row.freeMargin,row.marginLevel,row.droppedBefore,
            (int)row.regimeClassificationAvailable,(long)row.regimeClassificationTime,
            row.regimeClass,row.regimeConfidence,(int)row.superTrendAvailable,
            row.superTrendDirection,row.superTrendValue,row.superTrendMultiplier,
            (long)row.superTrendBarTime,(int)row.hasbrouckAvailable,
            row.hasbrouckSourceSequence,row.hasbrouckObservationCount,
            row.hasbrouckImmediateImpactPoints,row.hasbrouckCumulativeImpactPoints12);
         int writeError=GetLastError();
         if(result==0 || writeError!=0)
           {
            m_captureIntegrity=false;
            m_lastError=StringFormat("ROW_WRITE_FAILED_%d",writeError);
            PrintFormat("AUTOPSY X SNAPSHOT: write failed (error %d); %d buffered rows retained for retry.",
                        writeError,m_count);
            break;
           }
         m_head=(m_head+1)%AX_MARKET_SNAPSHOT_CAPACITY;
         m_count--;
         m_rowsWritten++;
         written++;
        }
      if(written>0)
        {
         ResetLastError();
         FileFlush(m_file);
         int flushError=GetLastError();
         if(flushError!=0)
           {
            m_captureIntegrity=false;
            m_lastError=StringFormat("FILE_FLUSH_FAILED_%d",flushError);
           }
        }
      return(written);
     }

   void Deinit(void)
     {
      if(m_ready && m_file!=INVALID_HANDLE)
        {
         Flush(0);
         if(m_count>0 || m_dropped>0) m_captureIntegrity=false;
         // Footer makes incomplete captures distinguishable from valid regression data.
         ResetLastError();
         uint summaryWritten=FileWrite(m_file,"SUMMARY",2,m_rowsWritten,m_dropped,m_count,
                                       (int)m_captureIntegrity,m_lastError);
         int summaryError=GetLastError();
         if(summaryWritten==0 || summaryError!=0) m_captureIntegrity=false;
         ResetLastError();
         FileFlush(m_file);
         int finalFlushError=GetLastError();
         if(finalFlushError!=0)
           {
            m_captureIntegrity=false;
            m_lastError=StringFormat("FINAL_FLUSH_FAILED_%d",finalFlushError);
           }
         ResetLastError();
         FileClose(m_file);
         int closeError=GetLastError();
         if(closeError!=0)
           {
            m_captureIntegrity=false;
            m_lastError=StringFormat("FILE_CLOSE_FAILED_%d",closeError);
           }
         if(!m_captureIntegrity)
            PrintFormat("AUTOPSY X SNAPSHOT: INCOMPLETE capture file=%s rows=%I64u dropped=%I64u buffered=%d reason=%s",
                        m_fileName,m_rowsWritten,m_dropped,m_count,m_lastError);
        }
      m_file=INVALID_HANDLE;
      m_ready=false;
     }

   ulong DroppedRows(void) const { return(m_dropped); }
   int BufferedRows(void) const { return(m_count); }
   string FileName(void) const { return(m_fileName); }
   bool CaptureIntegrity(void) const { return(m_captureIntegrity && m_dropped==0 && m_count==0); }
   string LastError(void) const { return(m_lastError); }
   ulong RowsWritten(void) const { return(m_rowsWritten); }
  };

#endif // AX_MARKETSNAPSHOTRECORDER_MQH
