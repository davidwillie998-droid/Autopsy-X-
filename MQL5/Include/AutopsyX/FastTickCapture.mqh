//+------------------------------------------------------------------+
//| FastTickCapture.mqh                                              |
//| Per-symbol bounded tick capture. Enqueue is O(1), file I/O is timer-only. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_FASTTICKCAPTURE_MQH
#define AX_FASTTICKCAPTURE_MQH

#define AX_FAST_TICK_CAPTURE_CAPACITY 2048

struct SAxFastTickCaptureRow
  {
   ulong sequence;
   ulong observedUs;
   MqlTick tick;
   double point;
  };

class CFastTickCapture
  {
private:
   int m_file;
   bool m_enabled;
   bool m_integrity;
   string m_symbol;
   string m_fileName;
   int m_digits;
   long m_magic;
   int m_head;
   int m_count;
   ulong m_sequence;
   ulong m_written;
   ulong m_dropped;
   string m_lastError;
   SAxFastTickCaptureRow m_rows[AX_FAST_TICK_CAPTURE_CAPACITY];

public:
                     CFastTickCapture(void)
     {
      m_file=INVALID_HANDLE;
      m_enabled=false;
      m_integrity=true;
      m_symbol="";
      m_fileName="";
      m_digits=0;
      m_magic=0;
      m_head=0;
      m_count=0;
      m_sequence=0;
      m_written=0;
      m_dropped=0;
      m_lastError="";
     }

   bool Init(const string symbol,const long magic,const bool enabled)
     {
      Deinit();
      m_integrity=true;
      m_head=0;
      m_count=0;
      m_sequence=0;
      m_written=0;
      m_dropped=0;
      m_lastError="";
      m_fileName="";
      m_symbol=symbol;
      m_magic=magic;
      m_enabled=enabled;
      if(!enabled) return(true);
      long digits=0;
      if(!SymbolInfoInteger(symbol,SYMBOL_DIGITS,digits) || digits<0 ||
         digits>16)
        {
         m_enabled=false;
         m_integrity=false;
         m_lastError="SYMBOL_DIGITS_UNAVAILABLE";
         return(false);
        }
      m_digits=(int)digits;
      string stamp=TimeToString(TimeLocal(),TIME_DATE|TIME_SECONDS);
      StringReplace(stamp,".","_");
      StringReplace(stamp,":","_");
      StringReplace(stamp," ","_");
      string safeSymbol=symbol;
      StringReplace(safeSymbol,"/","_");
      StringReplace(safeSymbol,"\\","_");
      // Chart identity plus a monotonic nonce prevents same-second restarts or
      // multiple chart instances from appending into one stream and resetting
      // its sequence counter.
      long chartId=ChartID();
      ulong sessionNonce=GetMicrosecondCount();
      m_fileName=StringFormat("AutopsyX_FastTicks_%s_%I64d_%I64d_%I64u_%s.csv",
                              safeSymbol,magic,chartId,sessionNonce,stamp);
      ResetLastError();
      m_file=FileOpen(m_fileName,FILE_READ|FILE_WRITE|FILE_CSV|
                      FILE_SHARE_READ|FILE_ANSI,',');
      int openError=GetLastError();
      if(m_file==INVALID_HANDLE || openError!=0)
        {
         m_integrity=false;
         m_enabled=false;
         m_lastError=StringFormat("FILE_OPEN_FAILED_%d",openError);
         return(false);
        }
      ResetLastError();
      ulong size=FileSize(m_file);
      int sizeError=GetLastError();
      if(sizeError!=0)
        {
         m_integrity=false;
         m_enabled=false;
         m_lastError=StringFormat("FILE_SIZE_FAILED_%d",sizeError);
         FileClose(m_file);
         m_file=INVALID_HANDLE;
         return(false);
        }
      if(size==0)
        {
         ResetLastError();
         uint header=FileWrite(m_file,"record_type","schema_version","sequence",
                               "symbol","time_msc","observed_us","bid","ask",
                               "last","tick_volume","real_volume","flags",
                               "point","digits");
         int headerError=GetLastError();
         if(header==0 || headerError!=0)
           {
            m_integrity=false;
            m_enabled=false;
            m_lastError=StringFormat("HEADER_WRITE_FAILED_%d",headerError);
            FileClose(m_file);
            m_file=INVALID_HANDLE;
            return(false);
           }
        }
      // A flushed START record distinguishes a terminal-crash session
      // from a cleanly closed stream. Only SUMMARY can mark it complete.
      ResetLastError();
      uint startRecord=FileWrite(m_file,"START",2,m_symbol,
                                 sessionNonce,magic,chartId);
      int startError=GetLastError();
      if(startRecord==0 || startError!=0)
        {
         m_integrity=false;
         m_enabled=false;
         m_lastError=StringFormat("SESSION_START_WRITE_FAILED_%d",startError);
         FileClose(m_file);
         m_file=INVALID_HANDLE;
         return(false);
        }
      ResetLastError();
      FileFlush(m_file);
      int startFlushError=GetLastError();
      if(startFlushError!=0)
        {
         m_integrity=false;
         m_enabled=false;
         m_lastError=StringFormat("SESSION_START_FLUSH_FAILED_%d",startFlushError);
         FileClose(m_file);
         m_file=INVALID_HANDLE;
         return(false);
        }
      ResetLastError();
      bool seek=FileSeek(m_file,0,SEEK_END);
      int seekError=GetLastError();
      if(!seek || seekError!=0)
        {
         m_integrity=false;
         m_enabled=false;
         m_lastError=StringFormat("FILE_SEEK_FAILED_%d",seekError);
         FileClose(m_file);
         m_file=INVALID_HANDLE;
         return(false);
        }
      return(true);
     }

   // Fixed-capacity enqueue only. No allocations, loops, or disk operations.
   bool Enqueue(const MqlTick &tick,const double point,const ulong observedUs)
     {
      if(!m_enabled || m_file==INVALID_HANDLE) return(false);
      if(tick.time_msc<=0 || point<=0.0 || observedUs==0 ||
         !MathIsValidNumber(point) || tick.bid<=0.0 ||
         tick.ask<tick.bid || !MathIsValidNumber(tick.bid) ||
         !MathIsValidNumber(tick.ask))
         return(false);
      if(m_count>=AX_FAST_TICK_CAPTURE_CAPACITY)
        {
         m_dropped++;
         m_integrity=false;
         m_lastError="RING_BUFFER_OVERFLOW";
         return(false);
        }
      int tail=(m_head+m_count)%AX_FAST_TICK_CAPTURE_CAPACITY;
      m_rows[tail].sequence=m_sequence++;
      m_rows[tail].observedUs=observedUs;
      m_rows[tail].tick=tick;
      m_rows[tail].point=point;
      m_count++;
      return(true);
     }

   // Called only from the timer lane. A failed row write leaves that row queued.
   int Flush(const int maxRows=128)
     {
      if(!m_enabled || m_file==INVALID_HANDLE || maxRows<=0) return(0);
      int queuedWritten=0;
      int limit=(int)MathMin(maxRows,m_count);
      while(queuedWritten<limit)
        {
         int rowIndex=(m_head+queuedWritten)%AX_FAST_TICK_CAPTURE_CAPACITY;
         SAxFastTickCaptureRow row=m_rows[rowIndex];
         ResetLastError();
         uint result=FileWrite(m_file,"TICK",2,row.sequence,m_symbol,
                               row.tick.time_msc,row.observedUs,
                               row.tick.bid,row.tick.ask,row.tick.last,
                               row.tick.volume,row.tick.volume_real,
                               row.tick.flags,row.point,m_digits);
         int writeError=GetLastError();
         if(result==0 || writeError!=0)
           {
            m_integrity=false;
            m_enabled=false;
            m_lastError=StringFormat("ROW_WRITE_FAILED_%d",writeError);
            break;
           }
         queuedWritten++;
        }
      if(queuedWritten>0)
        {
         ResetLastError();
         FileFlush(m_file);
         int flushError=GetLastError();
         if(flushError!=0)
           {
            // Keep every uncertain row in the ring and stop capture. The footer
            // records the pending count; no automatic retry can duplicate rows.
            m_integrity=false;
            m_enabled=false;
            m_lastError=StringFormat("FILE_FLUSH_FAILED_%d",flushError);
            return(0);
           }
         m_head=(m_head+queuedWritten)%AX_FAST_TICK_CAPTURE_CAPACITY;
         m_count-=queuedWritten;
         m_written+=(ulong)queuedWritten;
        }
      return(queuedWritten);
     }

   void Deinit(void)
     {
      if(m_file!=INVALID_HANDLE)
        {
         Flush(AX_FAST_TICK_CAPTURE_CAPACITY);
         ResetLastError();
         uint footer=FileWrite(m_file,"SUMMARY",2,m_symbol,m_written,
                               m_dropped,m_count,(int)m_integrity,m_lastError);
         int footerError=GetLastError();
         if(footer==0 || footerError!=0) m_integrity=false;
         ResetLastError();
         FileFlush(m_file);
         if(GetLastError()!=0) m_integrity=false;
         FileClose(m_file);
        }
      m_file=INVALID_HANDLE;
      m_enabled=false;
      if(!m_integrity)
         PrintFormat("AUTOPSY X FAST TICK CAPTURE INCOMPLETE symbol=%s file=%s written=%I64u dropped=%I64u pending=%d reason=%s",
                     m_symbol,m_fileName,m_written,m_dropped,m_count,m_lastError);
     }

   int Pending(void) const { return(m_count); }
   ulong Dropped(void) const { return(m_dropped); }
   ulong Written(void) const { return(m_written); }
   bool Integrity(void) const { return(m_integrity && m_dropped==0 && m_count==0); }
   string LastError(void) const { return(m_lastError); }
   string FileName(void) const { return(m_fileName); }
  };

#endif // AX_FASTTICKCAPTURE_MQH
