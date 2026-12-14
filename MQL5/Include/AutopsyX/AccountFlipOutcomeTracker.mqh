//+------------------------------------------------------------------+
//| AccountFlipOutcomeTracker.mqh                                    |
//| Empirical account-target outcomes, never inferred from signals.  |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_ACCOUNTFLOUTCOMETRACKER_MQH
#define AX_ACCOUNTFLOUTCOMETRACKER_MQH

struct SAxAccountFlipOutcome
  {
   string episodeId;
   int targetMultipleBucket;
   int qualityBand;
   int horizonDays;
   bool success;
   int durationSeconds;
  };

class CAccountFlipOutcomeTracker
  {
private:
   string m_fileName;
   long m_login;
   ulong m_magic;
   uint m_serverHash;
   int m_handle;
   bool m_ready;
   long m_sequence;
   bool m_active;
   string m_activeId;
   datetime m_activeStart;
   double m_activeBaseline;
   double m_activeTarget;
   double m_activeQuality;
   int m_activeMinDays;
   int m_activeMaxDays;
   SAxAccountFlipOutcome m_outcomes[];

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

   string Header(void) const
     {
      return(StringFormat("AXFO|1|%I64d|%I64u|%u",m_login,m_magic,m_serverHash));
     }

   bool ValidEpisode(const string id,const datetime started,const double baseline,
                     const double target,const double quality,const int minDays,
                     const int maxDays) const
     {
      return(id!="" && StringFind(id,"|")<0 && started>0 &&
             MathIsValidNumber(baseline) && baseline>0.0 &&
             MathIsValidNumber(target) && target>baseline &&
             MathIsValidNumber(quality) && quality>=0.0 && quality<=100.0 &&
             minDays>=2 && maxDays<=14 && minDays<=maxDays);
     }

   int MultipleBucket(const double target,const double baseline) const
     {
      if(baseline<=0.0 || target<=baseline) return(0);
      return((int)MathRound((target/baseline)*10.0));
     }

   int QualityBand(const double quality) const
     {
      if(quality>=85.0) return(2);
      if(quality>=70.0) return(1);
      return(0);
     }

   bool Append(const string payload)
     {
      if(!IsReady()) return(false);
      string line=payload+"|"+IntegerToString((long)HashText(payload))+"\r\n";
      if(!FileSeek(m_handle,0,SEEK_END)) return(false);
      uint expected=(uint)StringLen(line);
      uint written=FileWriteString(m_handle,line);
      FileFlush(m_handle);
      if(written!=expected) { m_ready=false; return(false); }
      m_sequence++;
      return(true);
     }

   bool ReplayLine(const string line,long &previous)
     {
      string f[];
      int count=StringSplit(line,'|',f);
      if(count<9 || f[0]!="AXFO" || f[1]!="1") return(false);
      int delimiter=-1;
      for(int i=StringLen(line)-1;i>=0;i--)
         if(StringGetCharacter(line,i)=='|') { delimiter=i; break; }
      if(delimiter<0 ||
         (uint)StringToInteger(f[count-1])!=HashText(StringSubstr(line,0,delimiter)))
         return(false);
      long sequence=StringToInteger(f[3]);
      if(sequence!=previous+1) return(false);
      if(f[2]=="EP")
        {
         if(count!=12 || m_active) return(false);
         datetime started=(datetime)StringToInteger(f[5]);
         double baseline=StringToDouble(f[6]);
         double target=StringToDouble(f[7]);
         double quality=StringToDouble(f[8]);
         int minDays=(int)StringToInteger(f[9]);
         int maxDays=(int)StringToInteger(f[10]);
         if(!ValidEpisode(f[4],started,baseline,target,quality,minDays,maxDays))
            return(false);
         m_active=true;
         m_activeId=f[4];
         m_activeStart=started;
         m_activeBaseline=baseline;
         m_activeTarget=target;
         m_activeQuality=quality;
         m_activeMinDays=minDays;
         m_activeMaxDays=maxDays;
        }
      else if(f[2]=="OUT")
        {
         if(count!=9 || !m_active || f[4]!=m_activeId) return(false);
         int success=(int)StringToInteger(f[5]);
         datetime ended=(datetime)StringToInteger(f[6]);
         double finalBalance=StringToDouble(f[7]);
         if((success!=0 && success!=1) || ended<m_activeStart ||
            !MathIsValidNumber(finalBalance) || finalBalance<=0.0)
            return(false);
         int size=ArraySize(m_outcomes);
         if(ArrayResize(m_outcomes,size+1)!=size+1) return(false);
         m_outcomes[size].episodeId=m_activeId;
         m_outcomes[size].targetMultipleBucket=MultipleBucket(m_activeTarget,m_activeBaseline);
         m_outcomes[size].qualityBand=QualityBand(m_activeQuality);
         m_outcomes[size].horizonDays=m_activeMaxDays;
         m_outcomes[size].success=(success==1);
         m_outcomes[size].durationSeconds=(int)(ended-m_activeStart);
         m_active=false;
         m_activeId="";
         m_activeStart=0;
         m_activeBaseline=0.0;
         m_activeTarget=0.0;
         m_activeQuality=0.0;
         m_activeMinDays=0;
         m_activeMaxDays=0;
        }
      else return(false);
      previous=sequence;
      return(true);
     }

   bool Finish(const bool success,const datetime ended,const double finalBalance)
     {
      if(!m_active || ended<m_activeStart || !MathIsValidNumber(finalBalance) ||
         finalBalance<=0.0) return(false);
      string payload=StringFormat("AXFO|1|OUT|%I64d|%s|%d|%I64d|%.8f",
                                  m_sequence+1,m_activeId,success?1:0,
                                  (long)ended,finalBalance);
      if(!Append(payload)) return(false);
      int size=ArraySize(m_outcomes);
      if(ArrayResize(m_outcomes,size+1)!=size+1) { m_ready=false; return(false); }
      m_outcomes[size].episodeId=m_activeId;
      m_outcomes[size].targetMultipleBucket=MultipleBucket(m_activeTarget,m_activeBaseline);
      m_outcomes[size].qualityBand=QualityBand(m_activeQuality);
      m_outcomes[size].horizonDays=m_activeMaxDays;
      m_outcomes[size].success=success;
      m_outcomes[size].durationSeconds=(int)(ended-m_activeStart);
      m_active=false;
      m_activeId="";
      m_activeStart=0;
      m_activeBaseline=0.0;
      m_activeTarget=0.0;
      m_activeQuality=0.0;
      m_activeMinDays=0;
      m_activeMaxDays=0;
      return(true);
     }

public:
                     CAccountFlipOutcomeTracker(void)
     {
      m_fileName="";
      m_login=0;
      m_magic=0;
      m_serverHash=0;
      m_handle=INVALID_HANDLE;
      m_ready=false;
      m_sequence=0;
      m_active=false;
      m_activeId="";
      m_activeStart=0;
      m_activeBaseline=0.0;
      m_activeTarget=0.0;
      m_activeQuality=0.0;
      m_activeMinDays=0;
      m_activeMaxDays=0;
      ArrayResize(m_outcomes,0);
     }

   bool Init(const ulong magic)
     {
      Deinit();
      if(magic==0) return(false);
      m_login=AccountInfoInteger(ACCOUNT_LOGIN);
      string server=AccountInfoString(ACCOUNT_SERVER);
      if(m_login<=0 || server=="") return(false);
      m_magic=magic;
      m_serverHash=HashText(server);
      m_fileName=StringFormat("FlipDemon_AccountFlipOutcomes_%I64d_%I64u_%u.log",
                              m_login,m_magic,m_serverHash);
      if(!FileIsExist(m_fileName))
        {
         int create=FileOpen(m_fileName,FILE_WRITE|FILE_TXT|FILE_ANSI);
         if(create==INVALID_HANDLE) return(false);
         string header=Header()+"\r\n";
         uint expected=(uint)StringLen(header);
         uint written=FileWriteString(create,header);
         FileFlush(create);
         FileClose(create);
         if(written!=expected) return(false);
        }
      m_handle=FileOpen(m_fileName,FILE_READ|FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ);
      if(m_handle==INVALID_HANDLE) return(false);
      if(FileIsEnding(m_handle) || FileReadString(m_handle)!=Header())
         { Deinit(); return(false); }
      long previous=0;
      while(!FileIsEnding(m_handle))
        {
         string line=FileReadString(m_handle);
         if(line=="") continue;
         if(!ReplayLine(line,previous)) { Deinit(); return(false); }
        }
      m_sequence=previous;
      m_ready=true;
      return(true);
     }

   bool IsReady(void) const { return(m_ready && m_handle!=INVALID_HANDLE); }
   bool HasActiveEpisode(void) const { return(m_active); }
   double ActiveTarget(void) const { return(m_activeTarget); }
   double ActiveBaseline(void) const { return(m_activeBaseline); }
   double ActiveQuality(void) const { return(m_activeQuality); }

   bool StartEpisode(const double target,const double quality,
                     const int minDays,const int maxDays)
     {
      if(!IsReady()) return(false);
      if(m_active) return(true);
      double baseline=AccountInfoDouble(ACCOUNT_BALANCE);
      datetime started=TimeCurrent();
      if(!MathIsValidNumber(baseline) || baseline<=0.0 ||
         !ValidEpisode(StringFormat("%I64d_%I64d",(long)started,m_sequence+1),
                       started,baseline,target,quality,minDays,maxDays))
         return(false);
      m_activeId=StringFormat("%I64d_%I64d",(long)started,m_sequence+1);
      string payload=StringFormat("AXFO|1|EP|%I64d|%s|%I64d|%.8f|%.8f|%.4f|%d|%d",
                                  m_sequence+1,m_activeId,(long)started,baseline,target,
                                  quality,minDays,maxDays);
      if(!Append(payload)) return(false);
      m_active=true;
      m_activeStart=started;
      m_activeBaseline=baseline;
      m_activeTarget=target;
      m_activeQuality=quality;
      m_activeMinDays=minDays;
      m_activeMaxDays=maxDays;
      return(true);
     }

   bool Observe(void)
     {
      if(!IsReady()) return(false);
      if(!m_active) return(true);
      double balance=AccountInfoDouble(ACCOUNT_BALANCE);
      datetime now=TimeCurrent();
      if(!MathIsValidNumber(balance) || balance<=0.0 || now<m_activeStart)
         return(false);
      if(balance>=m_activeTarget)
         return(Finish(true,now,balance));
      if((now-m_activeStart)>=(long)m_activeMaxDays*86400)
         return(Finish(false,now,balance));
      return(true);
     }

   bool EmpiricalRate(const double target,const double baseline,const double quality,
                      const int horizonDays,double &rate,int &samples) const
     {
      rate=0.0;
      samples=0;
      if(!IsReady() || baseline<=0.0 || target<=baseline ||
         !MathIsValidNumber(quality) || horizonDays<2 || horizonDays>14) return(false);
      int bucket=MultipleBucket(target,baseline);
      int band=QualityBand(quality);
      int wins=0;
      for(int i=0;i<ArraySize(m_outcomes);i++)
         if(m_outcomes[i].targetMultipleBucket==bucket &&
            m_outcomes[i].qualityBand==band &&
            m_outcomes[i].horizonDays==horizonDays)
           {
            samples++;
            if(m_outcomes[i].success) wins++;
           }
      if(samples<30) return(false);
      rate=(double)wins/(double)samples;
      return(MathIsValidNumber(rate));
     }

   int OutcomeCount(void) const { return(ArraySize(m_outcomes)); }

   void Deinit(void)
     {
      if(m_handle!=INVALID_HANDLE) FileClose(m_handle);
      m_handle=INVALID_HANDLE;
      m_ready=false;
      m_sequence=0;
      m_active=false;
      m_activeId="";
      m_activeStart=0;
      m_activeBaseline=0.0;
      m_activeTarget=0.0;
      m_activeQuality=0.0;
      m_activeMinDays=0;
      m_activeMaxDays=0;
      ArrayResize(m_outcomes,0);
     }
  };
#endif // AX_ACCOUNTFLOUTCOMETRACKER_MQH
