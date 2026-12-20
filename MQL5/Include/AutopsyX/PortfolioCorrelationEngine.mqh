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
   int      jointScenarioCount;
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
      // A valid pair must include the same newest completed bar on both
      // instruments. Otherwise one leg is stale and the matrix is not current.
      if(leftRates[leftCopied-1].time<=0 ||
         rightRates[rightCopied-1].time<=0 ||
         leftRates[leftCopied-1].time!=rightRates[rightCopied-1].time)
        {
         reason="LATEST_CLOSED_BAR_TIMESTAMP_MISMATCH";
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
   // One row per synchronized closed-bar interval across every portfolio
   // symbol. Pairwise correlations cannot substitute for joint loss scenarios.
   bool BuildJointReturns(const string &symbols[],const ENUM_TIMEFRAMES timeframe,
                          const int lookbackBars,const int minimumSamples,
                          datetime &scenarioTimes[],double &jointReturns[],
                          SAxPortfolioCorrelationSnapshot &snapshot) const
     {
      int symbolCount=ArraySize(symbols);
      snapshot.symbolCount=symbolCount;
      snapshot.minimumSamples=minimumSamples;
      snapshot.lookbackBars=lookbackBars;
      snapshot.latestCommonBar=0;
      snapshot.jointScenarioCount=0;
      snapshot.valid=false;
      snapshot.reason="UNSET";
      ArrayResize(scenarioTimes,0);
      ArrayResize(jointReturns,0);
      if(symbolCount<1 || lookbackBars<minimumSamples+1 ||
         minimumSamples<3 || PeriodSeconds(timeframe)<=0)
        {
         snapshot.reason="INVALID_JOINT_RETURN_CONFIGURATION";
         return(false);
        }
      for(int i=0;i<symbolCount;i++)
        {
         if(StringLen(symbols[i])==0)
           {
            snapshot.reason=StringFormat("EMPTY_JOINT_RETURN_SYMBOL index=%d",i);
            return(false);
           }
         for(int j=0;j<i;j++)
            if(symbols[i]==symbols[j])
              {
               snapshot.reason=StringFormat("DUPLICATE_JOINT_RETURN_SYMBOL=%s",symbols[i]);
               return(false);
              }
        }

      MqlRates anchorRates[];
      ArraySetAsSeries(anchorRates,false);
      ResetLastError();
      int anchorCopied=CopyRates(symbols[0],timeframe,1,lookbackBars+1,anchorRates);
      if(anchorCopied<minimumSamples+1)
        {
         snapshot.reason=StringFormat("JOINT_ANCHOR_HISTORY_INSUFFICIENT symbol=%s copied=%d error=%d",
                                      symbols[0],anchorCopied,GetLastError());
         return(false);
        }

      int requestedBars=lookbackBars+1;
      if(symbolCount>0 && requestedBars>2147483647/symbolCount)
        {
         snapshot.reason="JOINT_HISTORY_DIMENSION_OVERFLOW";
         return(false);
        }
      int totalCells=symbolCount*requestedBars;
      datetime sourceTimes[];
      double sourceCloses[];
      int copiedCounts[];
      if(ArrayResize(sourceTimes,totalCells)!=totalCells ||
         ArrayResize(sourceCloses,totalCells)!=totalCells ||
         ArrayResize(copiedCounts,symbolCount)!=symbolCount)
        {
         snapshot.reason="JOINT_SOURCE_PANEL_ALLOCATION_FAILED";
         return(false);
        }
      for(int symbolIndex=0;symbolIndex<symbolCount;symbolIndex++)
        {
         MqlRates rates[];
         ArraySetAsSeries(rates,false);
         ResetLastError();
         int copied=CopyRates(symbols[symbolIndex],timeframe,1,requestedBars,rates);
         if(copied<minimumSamples+1)
           {
            snapshot.reason=StringFormat("JOINT_SYMBOL_HISTORY_INSUFFICIENT symbol=%s copied=%d error=%d",
                                         symbols[symbolIndex],copied,GetLastError());
            return(false);
           }
         copiedCounts[symbolIndex]=copied;
         if(rates[copied-1].time<=0 ||
            rates[copied-1].time!=anchorRates[anchorCopied-1].time)
           {
            snapshot.reason=StringFormat("JOINT_LATEST_CLOSED_BAR_TIMESTAMP_MISMATCH symbol=%s",
                                          symbols[symbolIndex]);
            return(false);
           }
         for(int bar=0;bar<copied;bar++)
           {
            if(rates[bar].time<=0 || rates[bar].close<=0.0 ||
               !ValidNumber(rates[bar].close) ||
               (bar>0 && rates[bar].time<=rates[bar-1].time))
              {
               snapshot.reason=StringFormat("JOINT_SYMBOL_HISTORY_INVALID symbol=%s",
                                            symbols[symbolIndex]);
               return(false);
              }
            int offset=symbolIndex*requestedBars+bar;
            sourceTimes[offset]=rates[bar].time;
            sourceCloses[offset]=rates[bar].close;
           }
        }

      // Align each symbol to the anchor timestamps without guessing missing bars.
      datetime alignedTimes[];
      double alignedCloses[];
      for(int i=0;i<anchorCopied;i++)
        {
         if(anchorRates[i].time<=0 || anchorRates[i].close<=0.0 ||
            !ValidNumber(anchorRates[i].close) ||
            (i>0 && anchorRates[i].time<=anchorRates[i-1].time))
           {
            snapshot.reason="JOINT_ANCHOR_HISTORY_INVALID_OR_NONCHRONOLOGICAL";
            return(false);
           }
         double rowCloses[];
         if(ArrayResize(rowCloses,symbolCount)!=symbolCount)
           {
            snapshot.reason="JOINT_ROW_ALLOCATION_FAILED";
            return(false);
           }
         rowCloses[0]=anchorRates[i].close;
         bool complete=true;
         for(int symbolIndex=1;symbolIndex<symbolCount;symbolIndex++)
           {
            bool found=false;
            int offset=symbolIndex*requestedBars;
            for(int rateIndex=0;rateIndex<copiedCounts[symbolIndex];rateIndex++)
               if(sourceTimes[offset+rateIndex]==anchorRates[i].time)
                 {
                  rowCloses[symbolIndex]=sourceCloses[offset+rateIndex];
                  found=true;
                  break;
                 }
            if(!found)
              {
               complete=false;
               break;
              }
           }
         if(!complete) continue;
         int alignedCount=ArraySize(alignedTimes);
         if(ArrayResize(alignedTimes,alignedCount+1)!=alignedCount+1 ||
            ArrayResize(alignedCloses,(alignedCount+1)*symbolCount)!=(alignedCount+1)*symbolCount)
           {
            snapshot.reason="JOINT_PANEL_ALLOCATION_FAILED";
            return(false);
           }
         alignedTimes[alignedCount]=anchorRates[i].time;
         for(int column=0;column<symbolCount;column++)
            alignedCloses[alignedCount*symbolCount+column]=rowCloses[column];
        }

      int periodSeconds=PeriodSeconds(timeframe);
      for(int row=1;row<ArraySize(alignedTimes);row++)
        {
         if((long)(alignedTimes[row]-alignedTimes[row-1])!=(long)periodSeconds)
            continue;
         int scenario=snapshot.jointScenarioCount;
         if(ArrayResize(scenarioTimes,scenario+1)!=scenario+1 ||
            ArrayResize(jointReturns,(scenario+1)*symbolCount)!=(scenario+1)*symbolCount)
           {
            snapshot.reason="JOINT_RETURN_PANEL_ALLOCATION_FAILED";
            ArrayResize(scenarioTimes,0);
            ArrayResize(jointReturns,0);
            return(false);
           }
         scenarioTimes[scenario]=alignedTimes[row];
         for(int column=0;column<symbolCount;column++)
           {
            double previousClose=alignedCloses[(row-1)*symbolCount+column];
            double currentClose=alignedCloses[row*symbolCount+column];
            if(previousClose<=0.0 || currentClose<=0.0)
              {
               snapshot.reason="JOINT_RETURN_PRICE_INVALID";
               ArrayResize(scenarioTimes,0);
               ArrayResize(jointReturns,0);
               return(false);
              }
            double value=MathLog(currentClose/previousClose);
            if(!ValidNumber(value))
              {
               snapshot.reason="JOINT_RETURN_NONFINITE";
               ArrayResize(scenarioTimes,0);
               ArrayResize(jointReturns,0);
               return(false);
              }
            jointReturns[scenario*symbolCount+column]=value;
           }
         snapshot.jointScenarioCount++;
        }
      if(snapshot.jointScenarioCount<minimumSamples)
        {
         snapshot.reason=StringFormat("JOINT_SCENARIO_SAMPLE_SHORTFALL required=%d actual=%d",
                                      minimumSamples,snapshot.jointScenarioCount);
         ArrayResize(scenarioTimes,0);
         ArrayResize(jointReturns,0);
         return(false);
        }
      snapshot.latestCommonBar=scenarioTimes[snapshot.jointScenarioCount-1];
      snapshot.valid=true;
      snapshot.reason="";
      return(true);
     }

   // Converts synchronized historical joint returns into account-currency
   // portfolio loss observations. signedExposureMoney is the account-currency
   // P/L sensitivity to a +1.0 log return for each symbol, net of direction.
   // The caller must include every open position, pending-order remainder and
   // unresolved reservation exactly once. This method refuses incomplete
   // pending coverage rather than treating unmodelled orders as zero exposure.
   bool EvaluateMonetaryJointLosses(const string &symbols[],
                                    const datetime &scenarioTimes[],
                                    const double &jointReturns[],
                                    const double &signedExposureMoney[],
                                    const bool pendingExposureIncluded,
                                    const int minimumSamples,
                                    double &worstHistoricalLossMoney,
                                    double &p95HistoricalLossMoney,
                                    int &sampleCount,
                                    string &reason) const
     {
      worstHistoricalLossMoney=0.0;
      p95HistoricalLossMoney=0.0;
      sampleCount=0;
      reason="UNSET";
      int symbolCount=ArraySize(symbols);
      int scenarios=ArraySize(scenarioTimes);
      if(symbolCount<1 || scenarios<minimumSamples || minimumSamples<3 ||
         symbolCount>2147483647/scenarios ||
         ArraySize(signedExposureMoney)!=symbolCount ||
         ArraySize(jointReturns)!=scenarios*symbolCount)
        {
         reason="JOINT_MONETARY_LOSS_DIMENSIONS_OR_SAMPLE_COUNT_INVALID";
         return(false);
        }
      if(!pendingExposureIncluded)
        {
         reason="PENDING_ORDER_AND_UNRESOLVED_EXPOSURE_COVERAGE_REQUIRED";
         return(false);
        }
      for(int i=0;i<symbolCount;i++)
        {
         if(StringLen(symbols[i])==0 || !ValidNumber(signedExposureMoney[i]))
           {
            reason=StringFormat("JOINT_MONETARY_EXPOSURE_INVALID index=%d",i);
            return(false);
           }
         for(int j=0;j<i;j++)
            if(symbols[i]==symbols[j])
              {
               reason=StringFormat("JOINT_MONETARY_DUPLICATE_SYMBOL=%s",symbols[i]);
               return(false);
              }
        }
      double losses[];
      if(ArrayResize(losses,scenarios)!=scenarios)
        {
         reason="JOINT_MONETARY_LOSS_WORKSPACE_ALLOCATION_FAILED";
         return(false);
        }
      for(int scenario=0;scenario<scenarios;scenario++)
        {
         if(scenarioTimes[scenario]<=0 ||
            (scenario>0 && scenarioTimes[scenario]<=scenarioTimes[scenario-1]))
           {
            reason="JOINT_MONETARY_SCENARIO_TIMESTAMPS_INVALID";
            return(false);
           }
         double portfolioPnl=0.0;
         for(int symbolIndex=0;symbolIndex<symbolCount;symbolIndex++)
           {
            double value=jointReturns[scenario*symbolCount+symbolIndex];
            if(!ValidNumber(value))
              {
               reason=StringFormat("JOINT_MONETARY_RETURN_NONFINITE scenario=%d symbol=%s",
                                   scenario,symbols[symbolIndex]);
               return(false);
              }
            portfolioPnl+=signedExposureMoney[symbolIndex]*value;
            if(!ValidNumber(portfolioPnl))
              {
               reason="JOINT_MONETARY_PORTFOLIO_PNL_OVERFLOW";
               return(false);
              }
           }
         losses[scenario]=MathMax(0.0,-portfolioPnl);
         if(!ValidNumber(losses[scenario]))
           {
            reason="JOINT_MONETARY_LOSS_NONFINITE";
            return(false);
           }
         worstHistoricalLossMoney=MathMax(worstHistoricalLossMoney,losses[scenario]);
        }
      // Sort ascending, then select the nearest-rank 95th percentile.
      for(int i=1;i<scenarios;i++)
        {
         double key=losses[i];
         int j=i-1;
         while(j>=0 && losses[j]>key)
           {
            losses[j+1]=losses[j];
            j--;
           }
         losses[j+1]=key;
        }
      int p95Index=(int)MathCeil(0.95*(double)scenarios)-1;
      p95Index=(int)MathMax(0,MathMin(scenarios-1,p95Index));
      p95HistoricalLossMoney=losses[p95Index];
      sampleCount=scenarios;
      reason="";
      return(MathIsValidNumber(worstHistoricalLossMoney) &&
             MathIsValidNumber(p95HistoricalLossMoney));
     }

   bool Evaluate(const string &symbols[],const ENUM_TIMEFRAMES timeframe,
                 const int lookbackBars,const int minimumSamples,
                 double &correlationMatrix[],
                 SAxPortfolioCorrelationSnapshot &snapshot) const
     {
      snapshot.symbolCount=ArraySize(symbols);
      snapshot.minimumSamples=minimumSamples;
      snapshot.lookbackBars=lookbackBars;
      snapshot.latestCommonBar=0;
      snapshot.jointScenarioCount=0;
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
