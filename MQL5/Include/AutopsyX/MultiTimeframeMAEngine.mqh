//+------------------------------------------------------------------+
//| MultiTimeframeMAEngine.mqh                                       |
//| Ten-method, closed-bar multi-timeframe moving-average consensus. |
//| Evidence only. Does not place orders or alter protective stops.  |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_MULTITIMEFRAME_MA_ENGINE_MQH
#define AX_MULTITIMEFRAME_MA_ENGINE_MQH
#include "Defs.mqh"

struct SAxMultiTimeframeMARead
  {
   bool available;
   datetime barTime;
   double buyScore;
   double sellScore;
   int bullishVotes;
   int bearishVotes;
   int methodsEvaluated;
   ENUM_AX_DIR reversalDirection;
   string state;
  };

class CMultiTimeframeMAEngine
  {
private:
   string m_symbol;
   ENUM_TIMEFRAMES m_executionTf;
   ENUM_TIMEFRAMES m_confirmationTf;
   ENUM_TIMEFRAMES m_macroTf;
   int m_period;
   int m_historyBars;
   SAxMultiTimeframeMARead m_read;
   ENUM_AX_DIR m_previousConsensus;
   datetime m_lastExecutionBar;

   void Reset(void)
     {
      m_read.available=false;
      m_read.barTime=0;
      m_read.buyScore=0.0;
      m_read.sellScore=0.0;
      m_read.bullishVotes=0;
      m_read.bearishVotes=0;
      m_read.methodsEvaluated=0;
      m_read.reversalDirection=AX_DIR_NONE;
      m_read.state="UNAVAILABLE";
     }

   bool BuildEMA(const double &source[],const int count,const int period,double &out[]) const
     {
      if(count<period || period<2 || ArrayResize(out,count)!=count) return(false);
      double alpha=2.0/((double)period+1.0);
      out[0]=source[0];
      for(int i=1;i<count;i++)
         out[i]=alpha*source[i]+(1.0-alpha)*out[i-1];
      return(true);
     }

   bool BuildWMA(const double &source[],const int count,const int period,double &out[]) const
     {
      if(count<period || period<2 || ArrayResize(out,count)!=count) return(false);
      ArrayInitialize(out,EMPTY_VALUE);
      double denominator=(double)period*(period+1)/2.0;
      for(int i=period-1;i<count;i++)
        {
         double sum=0.0;
         for(int j=0;j<period;j++)
            sum+=source[i-period+1+j]*(j+1);
         out[i]=sum/denominator;
        }
      return(true);
     }

   // Method index: 0=SMA, 1=EMA, 2=DEMA, 3=TEMA, 4=WMA,
   // 5=VWMA, 6=HMA, 7=LSMA, 8=ALMA, 9=T3.
   bool BuildMA(const int method,const MqlRates &rates[],const int count,
                const int period,double &out[]) const
     {
      if(count<period+2 || period<2 || ArrayResize(out,count)!=count) return(false);
      double source[];
      if(ArrayResize(source,count)!=count) return(false);
      for(int i=0;i<count;i++)
         source[i]=(rates[i].high+rates[i].low+rates[i].close)/3.0;

      if(method==1) return(BuildEMA(source,count,period,out));
      if(method==0 || method==4 || method==5)
        {
         ArrayInitialize(out,EMPTY_VALUE);
         for(int i=period-1;i<count;i++)
           {
            double sum=0.0,volume=0.0,weighted=0.0;
            for(int j=0;j<period;j++)
              {
               int k=i-period+1+j;
               if(method==0) sum+=source[k];
               else if(method==4) sum+=source[k]*(j+1);
               else
                 {
                  double v=(double)rates[k].tick_volume;
                  weighted+=source[k]*v;
                  volume+=v;
                 }
              }
            if(method==0) out[i]=sum/(double)period;
            else if(method==4) out[i]=sum/((double)period*(period+1)/2.0);
            else if(volume>0.0) out[i]=weighted/volume;
           }
         return(true);
        }
      if(method==2 || method==3)
        {
         double e1[],e2[],e3[];
         if(!BuildEMA(source,count,period,e1) ||
            !BuildEMA(e1,count,period,e2)) return(false);
         if(method==2)
           {
            for(int i=0;i<count;i++) out[i]=2.0*e1[i]-e2[i];
            return(true);
           }
         if(!BuildEMA(e2,count,period,e3)) return(false);
         for(int i=0;i<count;i++) out[i]=3.0*e1[i]-3.0*e2[i]+e3[i];
         return(true);
        }
      if(method==6)
        {
         int half=MathMax(2,period/2),root=MathMax(2,(int)MathSqrt((double)period));
         double fast[],slow[],difference[];
         if(!BuildWMA(source,count,half,fast) ||
            !BuildWMA(source,count,period,slow) ||
            ArrayResize(difference,count)!=count) return(false);
         for(int i=0;i<count;i++)
            difference[i]=(fast[i]==EMPTY_VALUE || slow[i]==EMPTY_VALUE)
                          ?0.0:2.0*fast[i]-slow[i];
         return(BuildWMA(difference,count,root,out));
        }
      if(method==7)
        {
         ArrayInitialize(out,EMPTY_VALUE);
         double n=(double)period;
         double denominator=n*(n*n-1.0)/12.0;
         for(int i=period-1;i<count;i++)
           {
            double mean=0.0;
            for(int j=0;j<period;j++) mean+=source[i-period+1+j];
            mean/=n;
            double slopeNumerator=0.0;
            for(int j=0;j<period;j++)
               slopeNumerator+=((double)j-(n-1.0)/2.0)*(source[i-period+1+j]-mean);
            double slope=(denominator>0.0)?slopeNumerator/denominator:0.0;
            out[i]=mean+slope*(n-1.0)/2.0;
           }
         return(true);
        }
      if(method==8)
        {
         ArrayInitialize(out,EMPTY_VALUE);
         double offset=0.85*(period-1);
         double sigma=(double)period/6.0;
         for(int i=period-1;i<count;i++)
           {
            double sum=0.0,weights=0.0;
            for(int j=0;j<period;j++)
              {
               double z=((double)j-offset)/sigma;
               double w=MathExp(-0.5*z*z);
               sum+=source[i-period+1+j]*w;
               weights+=w;
              }
            if(weights>0.0) out[i]=sum/weights;
           }
         return(true);
        }
      if(method==9)
        {
         double e1[],e2[],e3[],e4[],e5[],e6[];
         if(!BuildEMA(source,count,period,e1) ||
            !BuildEMA(e1,count,period,e2) ||
            !BuildEMA(e2,count,period,e3) ||
            !BuildEMA(e3,count,period,e4) ||
            !BuildEMA(e4,count,period,e5) ||
            !BuildEMA(e5,count,period,e6)) return(false);
         double v=0.70,v2=v*v,v3=v2*v;
         double c1=-v3,c2=3.0*v2+3.0*v3;
         double c3=-6.0*v2-3.0*v-3.0*v3;
         double c4=1.0+3.0*v+3.0*v2+v3;
         for(int i=0;i<count;i++)
            out[i]=c1*e6[i]+c2*e5[i]+c3*e4[i]+c4*e3[i];
         return(true);
        }
      return(false);
     }

   bool EvaluateTimeframe(const ENUM_TIMEFRAMES tf,const double weight,
                          double &buy,double &sell,int &bull,int &bear,
                          int &evaluated,datetime &barTime) const
     {
      MqlRates rates[];
      ArraySetAsSeries(rates,false);
      int copied=CopyRates(m_symbol,tf,1,m_historyBars,rates);
      if(copied<m_period+3) return(false);
      barTime=rates[copied-1].time;
      for(int method=0;method<10;method++)
        {
         double values[];
         if(!BuildMA(method,rates,copied,m_period,values)) continue;
         int last=copied-1,prior=copied-2;
         if(values[last]==EMPTY_VALUE || values[prior]==EMPTY_VALUE ||
            !MathIsValidNumber(values[last]) || !MathIsValidNumber(values[prior]))
            continue;
         double close=rates[last].close;
         if(close>values[last] && values[last]>=values[prior])
           { buy+=weight; bull++; evaluated++; }
         else if(close<values[last] && values[last]<=values[prior])
           { sell+=weight; bear++; evaluated++; }
        }
      return(true);
     }

public:
   CMultiTimeframeMAEngine(void)
     {
      m_period=20;
      m_historyBars=160;
      m_previousConsensus=AX_DIR_NONE;
      m_lastExecutionBar=0;
      Reset();
     }

   bool Configure(const string symbol,const ENUM_TIMEFRAMES executionTf,
                  const ENUM_TIMEFRAMES confirmationTf,const ENUM_TIMEFRAMES macroTf,
                  const int period=20,const int historyBars=160)
     {
      if(StringLen(symbol)<1 || executionTf<=0 || confirmationTf<=0 ||
         macroTf<=0 || period<2 || historyBars<period+3) return(false);
      m_symbol=symbol;
      m_executionTf=executionTf;
      m_confirmationTf=confirmationTf;
      m_macroTf=macroTf;
      m_period=period;
      m_historyBars=historyBars;
      m_previousConsensus=AX_DIR_NONE;
      m_lastExecutionBar=0;
      Reset();
      return(true);
     }

   bool Update(void)
     {
      datetime executionBar=iTime(m_symbol,m_executionTf,1);
      if(executionBar<=0) return(false);
      if(executionBar==m_lastExecutionBar)
         return(m_read.available);

      Reset();
      double buy=0.0,sell=0.0;
      int bull=0,bear=0,evaluated=0;
      datetime t1=0,t2=0,t3=0;
      bool a=EvaluateTimeframe(m_executionTf,1.0,buy,sell,bull,bear,evaluated,t1);
      bool b=EvaluateTimeframe(m_confirmationTf,1.5,buy,sell,bull,bear,evaluated,t2);
      bool c=EvaluateTimeframe(m_macroTf,2.0,buy,sell,bull,bear,evaluated,t3);
      if(!a || !b || !c || evaluated<=0) return(false);
      double total=buy+sell;
      if(total<=0.0) return(false);
      m_read.available=true;
      m_read.barTime=executionBar;
      m_read.buyScore=100.0*buy/total;
      m_read.sellScore=100.0*sell/total;
      m_read.bullishVotes=bull;
      m_read.bearishVotes=bear;
      m_read.methodsEvaluated=evaluated;
      m_read.state=(m_read.buyScore>m_read.sellScore)?"BULLISH":
                   (m_read.sellScore>m_read.buyScore)?"BEARISH":"MIXED";
      ENUM_AX_DIR consensus=(m_read.buyScore>m_read.sellScore)?AX_DIR_BUY:
                            (m_read.sellScore>m_read.buyScore)?AX_DIR_SELL:AX_DIR_NONE;
      if(m_previousConsensus!=AX_DIR_NONE && consensus!=AX_DIR_NONE &&
         consensus!=m_previousConsensus)
         m_read.reversalDirection=consensus;
      if(consensus!=AX_DIR_NONE) m_previousConsensus=consensus;
      m_lastExecutionBar=executionBar;
      return(true);
     }

   SAxMultiTimeframeMARead Read(void) const { return(m_read); }
  };

#endif // AX_MULTITIMEFRAME_MA_ENGINE_MQH
