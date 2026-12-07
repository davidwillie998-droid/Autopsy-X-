//+------------------------------------------------------------------+
//|                                      ExecutionMarkout.mqh         |
//| Broker-confirmed fill markouts at 1s, 5s and 15s. Observational.  |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_EXECUTION_MARKOUT_MQH
#define AX_EXECUTION_MARKOUT_MQH

#define AX_MARKOUT_PENDING_CAPACITY 512
#define AX_MARKOUT_HORIZONS          3

struct SAxMarkoutFill
  {
   ulong  dealTicket;
   ulong  positionIdentifier;
   long   fillTimeMsc;
   int    direction;          // +1 BUY, -1 SELL
   double fillPrice;
   double volume;
   double fillBid;
   double fillAsk;
   double fillSpreadPoints;
   bool   resolved[AX_MARKOUT_HORIZONS];
  };

class CExecutionMarkout
  {
private:
   int             m_file;
   string          m_fileName;
   string          m_symbol;
   ulong           m_magic;
   bool            m_ready;
   SAxMarkoutFill  m_pending[AX_MARKOUT_PENDING_CAPACITY];
   int             m_count;
   ulong           m_dropped;
   ulong           m_rowsWritten;
   int             m_horizons[AX_MARKOUT_HORIZONS];

   bool WriteHeader(void)
     {
      string header="timestamp_msc,symbol,magic,deal_ticket,position_id,direction,fill_price,fill_volume,fill_bid,fill_ask,fill_spread_points,horizon_seconds,markout_mid,markout_points,signed_markout_points\r\n";
      uint expected=(uint)StringLen(header);
      uint written=FileWriteString(m_file,header);
      return(written==expected && FileSize(m_file)==written);
     }

   bool WriteObservation(const SAxMarkoutFill &fill,const long tickTimeMsc,
                        const double mid,const double point,const int horizonIndex)
     {
      if(m_file==INVALID_HANDLE || !MathIsValidNumber(mid) ||
         !MathIsValidNumber(point) || point<=0.0)
         return(false);
      double rawPoints=(mid-fill.fillPrice)/point;
      double signedPoints=rawPoints*(double)fill.direction;
      if(!MathIsValidNumber(rawPoints) || !MathIsValidNumber(signedPoints))
         return(false);
      string payload=StringFormat("%I64d,%s,%I64u,%I64u,%I64u,%d,%.10f,%.4f,%.10f,%.10f,%.3f,%d,%.10f,%.3f,%.3f\r\n",
         tickTimeMsc,m_symbol,m_magic,fill.dealTicket,fill.positionIdentifier,
         fill.direction,fill.fillPrice,fill.volume,fill.fillBid,fill.fillAsk,
         fill.fillSpreadPoints,m_horizons[horizonIndex],mid,rawPoints,signedPoints);
      if(!FileSeek(m_file,0,SEEK_END)) return(false);
      ulong before=FileSize(m_file);
      uint expected=(uint)StringLen(payload);
      uint written=FileWriteString(m_file,payload);
      FileFlush(m_file);
      return(written==expected && FileSize(m_file)>before);
     }

   void RemoveAt(const int index)
     {
      if(index<0 || index>=m_count) return;
      for(int i=index;i<m_count-1;i++)
         m_pending[i]=m_pending[i+1];
      m_count--;
     }

public:
                     CExecutionMarkout(void)
     {
      m_horizons[0]=1;
      m_horizons[1]=5;
      m_horizons[2]=15;
      m_file=INVALID_HANDLE;
      m_fileName="";
      m_symbol="";
      m_magic=0;
      m_ready=false;
      m_count=0;
      m_dropped=0;
      m_rowsWritten=0;
     }

   bool Init(const string symbol,const ulong magic)
     {
      Deinit();
      if(StringLen(symbol)==0 || magic==0) return(false);
      m_symbol=symbol;
      m_magic=magic;
      m_fileName=StringFormat("AX_ExecutionMarkout_%s_%I64u.csv",symbol,magic);
      m_file=FileOpen(m_fileName,FILE_READ|FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(m_file==INVALID_HANDLE) return(false);
      if(FileSize(m_file)==0 && !WriteHeader())
        {
         FileClose(m_file);
         m_file=INVALID_HANDLE;
         return(false);
        }
      if(!FileSeek(m_file,0,SEEK_END))
        {
         FileClose(m_file);
         m_file=INVALID_HANDLE;
         return(false);
        }
      m_ready=true;
      return(true);
     }

   // Called only for a history-confirmed DEAL_ENTRY_IN fill.
   // No disk I/O or trade action occurs in OnTradeTransaction.
   bool ObserveConfirmedFill(const ulong dealTicket,const ulong positionIdentifier,
                             const long fillTimeMsc,const int direction,
                             const double fillPrice,const double volume,
                             const double fillBid,const double fillAsk,
                             const double point)
     {
      if(!m_ready || dealTicket==0 || fillTimeMsc<=0 ||
         positionIdentifier==0 || (direction!=1 && direction!=-1) ||
         !MathIsValidNumber(fillPrice) || !MathIsValidNumber(volume) ||
         !MathIsValidNumber(fillBid) || !MathIsValidNumber(fillAsk) ||
         !MathIsValidNumber(point) || fillPrice<=0.0 || volume<=0.0 ||
         fillBid<=0.0 || fillAsk<fillBid || point<=0.0)
         return(false);

      for(int i=0;i<m_count;i++)
         if(m_pending[i].dealTicket==dealTicket)
            return(true); // duplicate transaction callback

      if(m_count>=AX_MARKOUT_PENDING_CAPACITY)
        {
         m_dropped++;
         PrintFormat("AUTOPSY X MARKOUT: pending telemetry buffer full; confirmed fill %I64u not sampled. Trading and risk decisions are unchanged.",dealTicket);
         return(false);
        }

      int slot=m_count++;
      ZeroMemory(m_pending[slot]);
      m_pending[slot].dealTicket=dealTicket;
      m_pending[slot].positionIdentifier=positionIdentifier;
      m_pending[slot].fillTimeMsc=fillTimeMsc;
      m_pending[slot].direction=direction;
      m_pending[slot].fillPrice=fillPrice;
      m_pending[slot].volume=volume;
      m_pending[slot].fillBid=fillBid;
      m_pending[slot].fillAsk=fillAsk;
      m_pending[slot].fillSpreadPoints=(fillAsk-fillBid)/point;
      return(true);
     }

   // Call once per accepted market tick. Markout is signed mid-price movement
   // from broker fill, in points. It includes spread paid and is not pure alpha.
   int Update(const long tickTimeMsc,const double bid,const double ask,const double point)
     {
      if(!m_ready || tickTimeMsc<=0 || !MathIsValidNumber(bid) ||
         !MathIsValidNumber(ask) || !MathIsValidNumber(point) ||
         bid<=0.0 || ask<bid || point<=0.0)
         return(0);
      double mid=(bid+ask)/2.0;
      int writtenNow=0;
      for(int i=m_count-1;i>=0;i--)
        {
         bool failed=false;
         for(int h=0;h<AX_MARKOUT_HORIZONS;h++)
           {
            if(m_pending[i].resolved[h]) continue;
            long elapsed=tickTimeMsc-m_pending[i].fillTimeMsc;
            if(elapsed<(long)m_horizons[h]*1000) continue;
            if(!WriteObservation(m_pending[i],tickTimeMsc,mid,point,h))
              {
               failed=true;
               PrintFormat("AUTOPSY X MARKOUT: persistence failure for deal %I64u horizon=%d; observation retained for retry.",m_pending[i].dealTicket,m_horizons[h]);
               break;
              }
            m_pending[i].resolved[h]=true;
            m_rowsWritten++;
            writtenNow++;
           }
         if(!failed && m_pending[i].resolved[0] &&
            m_pending[i].resolved[1] && m_pending[i].resolved[2])
            RemoveAt(i);
        }
      return(writtenNow);
     }

   int PendingCount(void) const { return(m_count); }
   ulong DroppedCount(void) const { return(m_dropped); }
   ulong RowsWritten(void) const { return(m_rowsWritten); }
   bool IsReady(void) const { return(m_ready); }
   string FileName(void) const { return(m_fileName); }

   void Deinit(void)
     {
      if(m_file!=INVALID_HANDLE)
        {
         FileFlush(m_file);
         FileClose(m_file);
        }
      m_file=INVALID_HANDLE;
      m_ready=false;
     }
  };

#endif // AX_EXECUTION_MARKOUT_MQH
