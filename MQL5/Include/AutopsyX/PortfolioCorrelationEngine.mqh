//+------------------------------------------------------------------+
//|                                  PortfolioCorrelationEngine.mqh  |
//|  Closed-bar, timestamp-aligned rolling portfolio correlations.   |
//|  Observation only: this module does not assign monetary limits. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_PORTFOLIOCORRELATIONENGINE_MQH
#define AX_PORTFOLIOCORRELATIONENGINE_MQH

struct SAxPortfolioCorrelationSnapshot
  {
   int      symbolCount;
   int      minimumSamples;
   int      lookbackBars;
   datetime latestCommonBar;
   bool     valid;
   string   reason;
  };

class CPortfolioCorrelationEngine
  {
private:
   bool ValidNumber(const double value) const
     {
      return(MathIsValidNumber(value));
     }

   bool PairCorrelation(const string leftSymbol,const string rightSymbol,
                        const ENUM_TIMEFRAMES timeframe,const int lookbackBars,
                        const int minimumSamples,double &correlation,
                        int &sampleCount,datetime &latestCommonBar,
                        string &reason) const
     {
      correlation=0.0;
      sampleCount=0;
      latestCommonBar=0;
      reason="UNSET";

      if(StringLen(leftSymbol)==0 || StringLen(rightSymbol)==0 ||
         leftSymbol==rightSymbol || lookbackBars<minimumSamples+1 ||
         minimumSamples<3)
        {
         reason="INVALID_PAIR_OR_SAMPLE_CONFIGURATION";
         return(false);
        }

      MqlRates leftRates[];
      MqlRates rightRates[];
      ArraySetAsSeries(leftRates,false);
      ArraySetAsSeries(rightRates,false);
      ResetLastError();
      int leftCopied=CopyRates(leftSymbol,timeframe,1,lookbackBars+1,leftRates);
      if(leftCopied<minimumSamples+1)
        {
         reason=StringFormat("LEFT_HISTORY_INSUFFICIENT symbol=%s copied=%d error=%d",
                             leftSymbol,leftCopied,GetLastError());
         return(false);
        }

      ResetLastError();
      int rightCopied=CopyRates(rightSymbol,timeframe,1,lookbackBars+1,rightRates);
      if(rightCopied<minimumSamples+1)
        {
         reason=StringFormat("RIGHT_HISTORY_INSUFFICIENT symbol=%s copied=%d error=%d",
                             rightSymbol,rightCopied,GetLastError());
         return(false);
        }

      datetime commonTimes[];
      double leftCloses[];
      double rightCloses[];
      int commonCount=0;
      for(int i=0;i<leftCopied;i++)
        {
         if(leftRates[i].time<=0 || leftRates[i].close<=0.0 ||
            !ValidNumber(leftRates[i].close))
           {
            reason=StringFormat("LEFT_HISTORY_INVALID symbol=%s index=%d",leftSymbol,i);
            return(false);
           }

         for(int j=0;j<rightCopied;j++)
           {
            if(leftRates[i].time!=rightRates[j].time)
               continue;
            if(rightRates[j].close<=0.0 || !ValidNumber(rightRates[j].close))
              {
               reason=StringFormat("RIGHT_HISTORY_INVALID symbol=%s index=%d",rightSymbol,j);
               return(false);
              }
            if(commonCount>0 && leftRates[i].time<=commonTimes[commonCount-1])
              {
               reason="DUPLICATE_OR_NONCHRONOLOGICAL_COMMON_TIMESTAMP";
               return(false);
              }
            if(ArrayResize(commonTimes,commonCount+1)!=commonCount+1 ||
               ArrayResize(leftCloses,commonCount+1)!=commonCount+1 ||
               ArrayResize(rightCloses,commonCount+1)!=commonCount+1)
              {
               reason="COMMON_HISTORY_ALLOCATION_FAILED";
               return(false);
              }
            commonTimes[commonCount]=leftRates[i].time;
            leftCloses[commonCount]=leftRates[i].close;
            rightCloses[commonCount]=rightRates[j].close;
            commonCount++;
            break;
           }
        }

      if(commonCount>0)
         latestCommonBar=commonTimes[commonCount-1];

      int periodSeconds=PeriodSeconds(timeframe);
      if(periodSeconds<=0)
        {
         reason="TIMEFRAME_PERIOD_UNAVAILABLE";
         return(false);
        }

      double sumX=0.0;
      double sumY=0.0;
      double sumXX=0.0;
      double sumYY=0.0;
      double sumXY=0.0;
      for(int k=1;k<commonCount;k++)
        {
         // Do not compare returns spanning missing bars or asynchronous gaps.
         if((long)(commonTimes[k]-commonTimes[k-1])!=(long)periodSeconds)
            continue;
         double x=MathLog(leftCloses[k]/leftCloses[k-1]);
         double y=MathLog(rightCloses[k]/rightCloses[k-1]);
         if(!ValidNumber(x) || !ValidNumber(y))
           {
            reason="NONFINITE_LOG_RETURN";
            return(false);
           }
         sumX+=x;
         sumY+=y;
         sumXX+=x*x;
         sumYY+=y*y;
         sumXY+=x*y;
         sampleCount++;
        }

      if(sampleCount<minimumSamples)
        {
         reason=StringFormat("ALIGNED_RETURN_SAMPLE_SHORTFALL required=%d actual=%d",
                             minimumSamples,sampleCount);
         return(false);
        }

      double n=(double)sampleCount;
      double varianceX=n*sumXX-sumX*sumX;
      double varianceY=n*sumYY-sumY*sumY;
      double covariance=n*sumXY-sumX*sumY;
      if(!ValidNumber(varianceX) || !ValidNumber(varianceY) ||
         !ValidNumber(covariance) || varianceX<=0.0 || varianceY<=0.0)
        {
         reason="ZERO_OR_INVALID_RETURN_VARIANCE";
         return(false);
        }

      double denominator=MathSqrt(varianceX*varianceY);
      if(!ValidNumber(denominator) || denominator<=0.0)
        {
         reason="CORRELATION_DENOMINATOR_INVALID";
         return(false);
        }
      correlation=covariance/denominator;
      if(!ValidNumber(correlation))
        {
         reason="CORRELATION_RESULT_NONFINITE";
         return(false);
        }
      correlation=MathMax(-1.0,MathMin(1.0,correlation));
      reason="";
      return(true);
     }

public:
   bool Evaluate(const string &symbols[],const ENUM_TIMEFRAMES timeframe,
                 const int lookbackBars,const int minimumSamples,
                 double &correlationMatrix[],
                 SAxPortfolioCorrelationSnapshot &snapshot) const
     {
      snapshot.symbolCount=ArraySize(symbols);
      snapshot.minimumSamples=minimumSamples;
      snapshot.lookbackBars=lookbackBars;
      snapshot.latestCommonBar=0;
      snapshot.valid=false;
      snapshot.reason="UNSET";
      ArrayResize(correlationMatrix,0);

      int symbolCount=ArraySize(symbols);
      if(symbolCount<1 || lookbackBars<minimumSamples+1 ||
         minimumSamples<3 || PeriodSeconds(timeframe)<=0)
        {
         snapshot.reason="INVALID_PORTFOLIO_CORRELATION_CONFIGURATION";
         return(false);
        }

      for(int i=0;i<symbolCount;i++)
        {
         if(StringLen(symbols[i])==0)
           {
            snapshot.reason=StringFormat("EMPTY_SYMBOL_AT_INDEX_%d",i);
            return(false);
           }
         for(int j=0;j<i;j++)
            if(symbols[i]==symbols[j])
              {
               snapshot.reason=StringFormat("DUPLICATE_SYMBOL=%s",symbols[i]);
               return(false);
              }
        }

      int matrixSize=symbolCount*symbolCount;
      if(matrixSize<symbolCount ||
         ArrayResize(correlationMatrix,matrixSize)!=matrixSize)
        {
         snapshot.reason="CORRELATION_MATRIX_ALLOCATION_FAILED";
         return(false);
        }
      ArrayInitialize(correlationMatrix,0.0);

      for(int i=0;i<symbolCount;i++)
        {
         correlationMatrix[i*symbolCount+i]=1.0;
         for(int j=i+1;j<symbolCount;j++)
           {
            double value=0.0;
            int samples=0;
            datetime pairLatestCommonBar=0;
            string pairReason="";
            if(!PairCorrelation(symbols[i],symbols[j],timeframe,
                                lookbackBars,minimumSamples,
                                value,samples,pairLatestCommonBar,pairReason))
              {
               snapshot.reason=StringFormat("PAIR_REJECTED %s/%s: %s",
                                            symbols[i],symbols[j],pairReason);
               ArrayResize(correlationMatrix,0);
               return(false);
              }
            if(pairLatestCommonBar<=0)
              {
               snapshot.reason="PAIR_COMMON_BAR_TIMESTAMP_UNKNOWN";
               ArrayResize(correlationMatrix,0);
               return(false);
              }
            if(snapshot.latestCommonBar==0 || pairLatestCommonBar<snapshot.latestCommonBar)
               snapshot.latestCommonBar=pairLatestCommonBar;
            correlationMatrix[i*symbolCount+j]=value;
            correlationMatrix[j*symbolCount+i]=value;
           }
        }

      snapshot.valid=true;
      snapshot.reason="";
      return(true);
     }
  };

#endif // AX_PORTFOLIOCORRELATIONENGINE_MQH
