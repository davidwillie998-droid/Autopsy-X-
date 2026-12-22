//+------------------------------------------------------------------+
//| ExecutionStressEstimator.mqh                                     |
//| Converts observed adverse entry/exit slippage into deposit money. |
//| Candidate-level cost estimate only; no order or budget authority.  |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_EXECUTIONSTRESSESTIMATOR_MQH
#define AX_EXECUTIONSTRESSESTIMATOR_MQH

#include "SpreadCostIntelligence.mqh"

struct SAxExecutionStressEstimate
  {
   bool     valid;
   string   accountCurrency;
   double   entrySlippageP95Points;
   double   exitSlippageP95Points;
   int      entrySamples;
   int      exitSamples;
   datetime entrySampleTime;
   datetime exitSampleTime;
   double   entryStressMoney;
   double   exitStressMoney;
   double   totalStressMoney;
   string   rejectionReason;
  };

class CExecutionStressEstimator
  {
private:
   void Reject(SAxExecutionStressEstimate &out,const string reason) const
     {
      out.valid=false;
      out.accountCurrency="";
      out.entrySlippageP95Points=0.0;
      out.exitSlippageP95Points=0.0;
      out.entrySamples=0;
      out.exitSamples=0;
      out.entrySampleTime=0;
      out.exitSampleTime=0;
      out.entryStressMoney=0.0;
      out.exitStressMoney=0.0;
      out.totalStressMoney=0.0;
      out.rejectionReason=reason;
     }

   bool ValidPrice(const double price) const
     {
      return(MathIsValidNumber(price) && price>0.0);
     }

public:
                     CExecutionStressEstimator(void) {}

   // Estimate additional adverse execution cost for one proposed volume.
   // Entry/exit samples are independent, broker-confirmed, absolute adverse
   // slippage observations. OrderCalcProfit performs deposit-currency conversion.
   // This result is a cost estimate, NOT a survival-capacity limit.
   bool EstimateCandidate(const string symbol,const ENUM_ORDER_TYPE orderType,
                          const double volume,const int minimumSamples,
                          const int maximumSampleAgeSeconds,
                          const CSpreadCostIntelligence &spreadCost,
                          SAxExecutionStressEstimate &out) const
     {
      Reject(out,"UNSET");
      if(symbol=="" || (orderType!=ORDER_TYPE_BUY && orderType!=ORDER_TYPE_SELL) ||
         !MathIsValidNumber(volume) || volume<=0.0 ||
         minimumSamples<1 || maximumSampleAgeSeconds<=0)
        {
         out.rejectionReason="INVALID_CANDIDATE_OR_SAMPLE_POLICY";
         return(false);
        }
      // Prevent chart-symbol calibration from leaking into an off-chart
      // candidate. The caller must supply a stream explicitly bound to symbol.
      if(spreadCost.BoundSymbol()!=symbol)
        {
         out.rejectionReason="EXECUTION_OBSERVATION_SYMBOL_MISMATCH_OR_UNBOUND";
         return(false);
        }

      datetime now=TimeCurrent();
      datetime entryAt=spreadCost.LastEntrySlippageAt();
      datetime exitAt=spreadCost.LastExitSlippageAt();
      if(now<=0 || entryAt<=0 || exitAt<=0 ||
         entryAt>now || exitAt>now)
        {
         out.rejectionReason="EXECUTION_SLIPPAGE_SAMPLES_STALE_OR_CLOCK_INVALID";
         return(false);
        }

      datetime sampleCutoff=now-maximumSampleAgeSeconds;
      double entryP95=0.0,exitP95=0.0;
      int entryCount=0,exitCount=0;
      bool recentEntry=spreadCost.RecentFillSlippagePercentile(
         0.95,sampleCutoff,now,entryP95,entryCount);
      bool recentExit=spreadCost.RecentExitSlippagePercentile(
         0.95,sampleCutoff,now,exitP95,exitCount);
      if(!recentEntry || !recentExit ||
         entryCount<minimumSamples || exitCount<minimumSamples)
        {
         out.rejectionReason="INSUFFICIENT_FRESH_CONFIRMED_ENTRY_OR_EXIT_SLIPPAGE_SAMPLES";
         return(false);
        }
      if(!MathIsValidNumber(entryP95) || !MathIsValidNumber(exitP95) ||
         entryP95<0.0 || exitP95<0.0)
        {
         out.rejectionReason="EMPIRICAL_SLIPPAGE_PERCENTILE_UNAVAILABLE";
         return(false);
        }

      MqlTick quote;
      if(!SymbolInfoTick(symbol,quote) || !ValidPrice(quote.bid) ||
         !ValidPrice(quote.ask) || quote.ask<quote.bid)
        {
         out.rejectionReason="CURRENT_BROKER_QUOTE_INVALID";
         return(false);
        }
      double point=SymbolInfoDouble(symbol,SYMBOL_POINT);
      if(!MathIsValidNumber(point) || point<=0.0)
        {
         out.rejectionReason="BROKER_POINT_METADATA_INVALID";
         return(false);
        }

      double baseEntry=(orderType==ORDER_TYPE_BUY)?quote.ask:quote.bid;
      double baseExit=(orderType==ORDER_TYPE_BUY)?quote.bid:quote.ask;
      double adverseEntry=(orderType==ORDER_TYPE_BUY)
                          ?baseEntry+entryP95*point
                          :baseEntry-entryP95*point;
      double adverseExit=(orderType==ORDER_TYPE_BUY)
                         ?baseExit-exitP95*point
                         :baseExit+exitP95*point;
      if(!ValidPrice(baseEntry) || !ValidPrice(baseExit) ||
         !ValidPrice(adverseEntry) || !ValidPrice(adverseExit))
        {
         out.rejectionReason="ADVERSE_EXECUTION_PRICE_INVALID";
         return(false);
        }

      double entryProfit=0.0,exitProfit=0.0;
      ResetLastError();
      if(!OrderCalcProfit(orderType,symbol,volume,adverseEntry,baseEntry,entryProfit))
        {
         out.rejectionReason=StringFormat("ENTRY_STRESS_CONVERSION_FAILED_%d",GetLastError());
         return(false);
        }
      ResetLastError();
      if(!OrderCalcProfit(orderType,symbol,volume,baseEntry,adverseExit,exitProfit))
        {
         out.rejectionReason=StringFormat("EXIT_STRESS_CONVERSION_FAILED_%d",GetLastError());
         return(false);
        }

      if(!MathIsValidNumber(entryProfit) || !MathIsValidNumber(exitProfit))
        {
         out.rejectionReason="EXECUTION_STRESS_CONVERSION_NONFINITE";
         return(false);
        }
      double entryCost=MathMax(0.0,-entryProfit);
      double exitCost=MathMax(0.0,-exitProfit);
      double total=entryCost+exitCost;
      if(!MathIsValidNumber(entryProfit) || !MathIsValidNumber(exitProfit) ||
         !MathIsValidNumber(entryCost) || !MathIsValidNumber(exitCost) ||
         !MathIsValidNumber(total) || total<0.0)
        {
         out.rejectionReason="EXECUTION_STRESS_MONEY_INVALID";
         return(false);
        }

      string accountCurrency=AccountInfoString(ACCOUNT_CURRENCY);
      if(accountCurrency=="")
        {
         out.rejectionReason="ACCOUNT_CURRENCY_UNAVAILABLE";
         return(false);
        }
      out.valid=true;
      out.accountCurrency=accountCurrency;
      out.entrySlippageP95Points=entryP95;
      out.exitSlippageP95Points=exitP95;
      out.entrySamples=entryCount;
      out.exitSamples=exitCount;
      out.entrySampleTime=entryAt;
      out.exitSampleTime=exitAt;
      out.entryStressMoney=entryCost;
      out.exitStressMoney=exitCost;
      out.totalStressMoney=total;
      out.rejectionReason="";
      return(true);
     }

   // Existing positions have no new entry leg. Estimate only the remaining
   // adverse liquidation cost, using fresh broker-confirmed exit samples.
   bool EstimateOpenPositionExit(const string symbol,const ENUM_ORDER_TYPE positionType,
                                 const double volume,const int minimumSamples,
                                 const int maximumSampleAgeSeconds,
                                 const CSpreadCostIntelligence &spreadCost,
                                 SAxExecutionStressEstimate &out) const
     {
      Reject(out,"UNSET");
      if(symbol=="" ||
         (positionType!=ORDER_TYPE_BUY && positionType!=ORDER_TYPE_SELL) ||
         !MathIsValidNumber(volume) || volume<=0.0 ||
         minimumSamples<1 || maximumSampleAgeSeconds<=0)
        {
         out.rejectionReason="INVALID_OPEN_POSITION_OR_EXIT_SAMPLE_POLICY";
         return(false);
        }
      if(spreadCost.BoundSymbol()!=symbol)
        {
         out.rejectionReason="EXECUTION_OBSERVATION_SYMBOL_MISMATCH_OR_UNBOUND";
         return(false);
        }
      datetime now=TimeCurrent();
      datetime exitAt=spreadCost.LastExitSlippageAt();
      if(now<=0 || exitAt<=0 || exitAt>now)
        {
         out.rejectionReason="EXECUTION_EXIT_SLIPPAGE_SAMPLES_STALE_OR_CLOCK_INVALID";
         return(false);
        }
      datetime sampleCutoff=now-maximumSampleAgeSeconds;
      double exitP95=0.0;
      int exitCount=0;
      if(!spreadCost.RecentExitSlippagePercentile(
            0.95,sampleCutoff,now,exitP95,exitCount) ||
         exitCount<minimumSamples)
        {
         out.rejectionReason="INSUFFICIENT_FRESH_CONFIRMED_EXIT_SLIPPAGE_SAMPLES";
         return(false);
        }
      if(!MathIsValidNumber(exitP95) || exitP95<0.0)
        {
         out.rejectionReason="EMPIRICAL_EXIT_SLIPPAGE_PERCENTILE_UNAVAILABLE";
         return(false);
        }
      MqlTick quote;
      if(!SymbolInfoTick(symbol,quote) || !ValidPrice(quote.bid) ||
         !ValidPrice(quote.ask) || quote.ask<quote.bid)
        {
         out.rejectionReason="CURRENT_BROKER_QUOTE_INVALID";
         return(false);
        }
      double point=SymbolInfoDouble(symbol,SYMBOL_POINT);
      if(!MathIsValidNumber(point) || point<=0.0)
        {
         out.rejectionReason="BROKER_POINT_METADATA_INVALID";
         return(false);
        }
      double baseEntry=(positionType==ORDER_TYPE_BUY)?quote.ask:quote.bid;
      double baseExit=(positionType==ORDER_TYPE_BUY)?quote.bid:quote.ask;
      double adverseExit=(positionType==ORDER_TYPE_BUY)
                         ?baseExit-exitP95*point
                         :baseExit+exitP95*point;
      if(!ValidPrice(baseEntry) || !ValidPrice(baseExit) ||
         !ValidPrice(adverseExit))
        {
         out.rejectionReason="ADVERSE_EXECUTION_PRICE_INVALID";
         return(false);
        }
      double exitProfit=0.0;
      ResetLastError();
      if(!OrderCalcProfit(positionType,symbol,volume,baseEntry,
                          adverseExit,exitProfit))
        {
         out.rejectionReason=StringFormat("EXIT_STRESS_CONVERSION_FAILED_%d",GetLastError());
         return(false);
        }
      if(!MathIsValidNumber(exitProfit))
        {
         out.rejectionReason="EXECUTION_STRESS_CONVERSION_NONFINITE";
         return(false);
        }
      double exitCost=MathMax(0.0,-exitProfit);
      if(!MathIsValidNumber(exitCost))
        {
         out.rejectionReason="EXECUTION_STRESS_MONEY_INVALID";
         return(false);
        }
      string accountCurrency=AccountInfoString(ACCOUNT_CURRENCY);
      if(accountCurrency=="")
        {
         out.rejectionReason="ACCOUNT_CURRENCY_UNAVAILABLE";
         return(false);
        }
      out.valid=true;
      out.accountCurrency=accountCurrency;
      out.entrySlippageP95Points=0.0;
      out.exitSlippageP95Points=exitP95;
      out.entrySamples=0;
      out.exitSamples=exitCount;
      out.entrySampleTime=0;
      out.exitSampleTime=exitAt;
      out.entryStressMoney=0.0;
      out.exitStressMoney=exitCost;
      out.totalStressMoney=exitCost;
      out.rejectionReason="";
      return(true);
     }

  };

#endif // AX_EXECUTIONSTRESSESTIMATOR_MQH
