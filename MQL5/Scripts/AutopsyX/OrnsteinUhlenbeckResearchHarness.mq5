//+------------------------------------------------------------------+
//|                       OrnsteinUhlenbeckResearchHarness.mq5        |
//| Native MetaTrader harness for the observational OU estimator.     |
//+------------------------------------------------------------------+
#property strict
#include <AutopsyX/OrnsteinUhlenbeckResearch.mqh>

void OnStart(void)
  {
   COrnsteinUhlenbeckResearch estimator;
   SAxOUResult result;
   double stationary[];
   ArrayResize(stationary,128);
   stationary[0]=0.0;
   for(int i=1;i<ArraySize(stationary);i++)
      stationary[i]=0.25+0.90*stationary[i-1]+0.01*MathSin((double)i*1.7);

   if(!estimator.Evaluate(stationary,60.0,result) ||
      result.state!=AX_OU_MEAN_REVERTING)
     {
      Print("FAIL: stationary OU fixture rejected. State=",result.state,
            " reason=",result.reason," beta=",result.autoregressiveCoefficient,
            " R2=",result.rSquared);
      return;
     }

   double trending[];
   ArrayResize(trending,64);
   for(int j=0;j<ArraySize(trending);j++)
      trending[j]=0.1*(double)j;

   if(!estimator.Evaluate(trending,60.0,result) ||
      result.state!=AX_OU_NOT_MEAN_REVERTING)
     {
      Print("FAIL: deterministic trend was not rejected. State=",result.state,
            " reason=",result.reason," beta=",result.autoregressiveCoefficient);
      return;
     }

   double insufficient[];
   ArrayResize(insufficient,10);
   for(int k=0;k<ArraySize(insufficient);k++)
      insufficient[k]=(double)k;

   if(estimator.Evaluate(insufficient,60.0,result))
     {
      Print("FAIL: insufficient sample was accepted.");
      return;
     }

   Print("PASS: stationary fixture, non-stationary trend rejection, and insufficient-data guard.");
  }
