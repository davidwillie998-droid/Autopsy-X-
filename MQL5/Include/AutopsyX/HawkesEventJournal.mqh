//+------------------------------------------------------------------+
//|                                      HawkesEventJournal.mqh       |
//| Per-symbol/session Hawkes diagnostics. Research-only persistence. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_HAWKES_EVENT_JOURNAL_MQH
#define AX_HAWKES_EVENT_JOURNAL_MQH
#include "HawkesEventIntensity.mqh"

class CHawkesEventJournal
  {
private:
   int    m_file;
   bool   m_ready;
   string m_symbol;
   string m_fileName;
   ulong  m_rows;
   string m_lastError;

   bool WriteHeader(void)
     {
      uint written=FileWrite(m_file,"schema_version","symbol","time_msc",
         "event_count","buy_intensity_per_second","sell_intensity_per_second",
         "intensity_imbalance","clustering","acceleration",
         "sample_confidence","status","valid");
      return(written>0 && GetLastError()==0);
     }

public:
                     CHawkesEventJournal(void)
     {
      m_file=INVALID_HANDLE;
      m_ready=false;
      m_rows=0;
      m_lastError="";
     }

   bool Init(const string symbol,const bool enabled=true)
     {
      if(!enabled) return(true);
      if(StringLen(symbol)==0) return(false);
      m_symbol=symbol;
      string stamp=TimeToString(TimeTradeServer(),TIME_DATE|TIME_SECONDS);
      if(StringLen(stamp)==0) stamp=TimeToString(TimeCurrent(),TIME_DATE|TIME_SECONDS);
      StringReplace(stamp,".","_");
      StringReplace(stamp,":","_");
      StringReplace(stamp," ","_");
      m_fileName=StringFormat("AutopsyX_Hawkes_%s_%s.csv",symbol,stamp);
      ResetLastError();
      m_file=FileOpen(m_fileName,FILE_READ|FILE_WRITE|FILE_CSV|FILE_SHARE_READ|FILE_ANSI,',');
      if(m_file==INVALID_HANDLE)
        {
         m_lastError=StringFormat("FILE_OPEN_FAILED_%d",GetLastError());
         return(false);
        }
      ResetLastError();
      ulong size=FileSize(m_file);
      if(GetLastError()!=0)
        {
         m_lastError=StringFormat("FILE_SIZE_FAILED_%d",GetLastError());
         FileClose(m_file);
         m_file=INVALID_HANDLE;
         return(false);
        }
      if(size==0)
        {
         ResetLastError();
         if(!WriteHeader())
           {
            m_lastError=StringFormat("HEADER_WRITE_FAILED_%d",GetLastError());
            FileClose(m_file);
            m_file=INVALID_HANDLE;
            return(false);
           }
        }
      ResetLastError();
      if(!FileSeek(m_file,0,SEEK_END) || GetLastError()!=0)
        {
         m_lastError=StringFormat("FILE_SEEK_FAILED_%d",GetLastError());
         FileClose(m_file);
         m_file=INVALID_HANDLE;
         return(false);
        }
      m_ready=true;
      return(true);
     }

   bool Record(const SAxHawkesSnapshot &snapshot)
     {
      if(!m_ready || m_file==INVALID_HANDLE || snapshot.timeMsc<=0)
         return(false);
      ResetLastError();
      uint written=FileWrite(m_file,1,m_symbol,snapshot.timeMsc,
         snapshot.eventCount,snapshot.buyIntensity,snapshot.sellIntensity,
         snapshot.imbalance,snapshot.clustering,snapshot.acceleration,
         snapshot.confidence,(int)snapshot.status,(int)snapshot.valid);
      int writeError=GetLastError();
      if(written==0 || writeError!=0)
        {
         m_lastError=StringFormat("ROW_WRITE_FAILED_%d",writeError);
         return(false);
        }
      m_rows++;
      // Bound disk flush overhead while retaining recent observations on shutdown.
      if((m_rows%64)==0)
        {
         ResetLastError();
         FileFlush(m_file);
         if(GetLastError()!=0)
           {
            m_lastError=StringFormat("FILE_FLUSH_FAILED_%d",GetLastError());
            return(false);
           }
        }
      return(true);
     }

   void Deinit(void)
     {
      if(m_file!=INVALID_HANDLE)
        {
         ResetLastError();
         FileFlush(m_file);
         FileClose(m_file);
         m_file=INVALID_HANDLE;
        }
      m_ready=false;
     }

   string LastError(void) const { return(m_lastError); }
   ulong RowsWritten(void) const { return(m_rows); }
  };
#endif // AX_HAWKES_EVENT_JOURNAL_MQH
