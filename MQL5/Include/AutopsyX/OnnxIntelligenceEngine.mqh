//+------------------------------------------------------------------+
//| OnnxIntelligenceEngine.mqh                                       |
//| Embedded ONNX shadow inference. No trading or risk authority.   |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_ONNXINTELLIGENCEENGINE_MQH
#define AX_ONNXINTELLIGENCEENGINE_MQH

#define AX_ONNX_INPUT_FEATURES 12
#define AX_ONNX_OUTPUTS 2
#define AX_ONNX_MODEL_VERSION "AX-OHLC3-DUALDIR2-v3"

struct SAxOnnxPrediction
  {
   bool available;
   string symbol;
   ENUM_TIMEFRAMES timeframe;
   datetime barTime;
   string modelVersion;
   float directionUp10Probability;
   float directionUp20Probability;
   string reason;
  };

struct SAxOnnxCacheRecord
  {
   string symbol;
   ENUM_TIMEFRAMES timeframe;
   datetime barTime;
   SAxOnnxPrediction prediction;
  };

class CAxOnnxIntelligenceEngine
  {
private:
   long m_handle;
   bool m_ready;
   string m_modelVersion;
   SAxOnnxCacheRecord m_cache[];

   int FindCache(const string symbol,const ENUM_TIMEFRAMES timeframe) const
     {
      for(int i=0;i<ArraySize(m_cache);i++)
         if(m_cache[i].symbol==symbol && m_cache[i].timeframe==timeframe)
            return(i);
      return(-1);
     }

   void StoreFailedAttempt(const string symbol,const ENUM_TIMEFRAMES timeframe,
                           const datetime barTime,const string reason,
                           SAxOnnxPrediction &prediction)
     {
      prediction.available=false;
      prediction.symbol=symbol;
      prediction.timeframe=timeframe;
      prediction.barTime=barTime;
      prediction.modelVersion=m_modelVersion;
      prediction.reason=reason;
      int index=FindCache(symbol,timeframe);
      if(index<0)
        {
         int next=ArraySize(m_cache)+1;
         if(ArrayResize(m_cache,next)!=next)
            return;
         index=next-1;
        }
      m_cache[index].symbol=symbol;
      m_cache[index].timeframe=timeframe;
      m_cache[index].barTime=barTime;
      m_cache[index].prediction=prediction;
     }

   bool BuildFeatures(const string symbol,const ENUM_TIMEFRAMES timeframe,
                      matrixf &features,datetime &barTime,string &reason) const
     {
      barTime=0;
      reason="FEATURES_UNAVAILABLE";
      MqlRates rates[];
      ArraySetAsSeries(rates,true);
      ResetLastError();
      int copied=CopyRates(symbol,timeframe,1,4,rates);
      if(copied!=4)
        {
         reason=StringFormat("CLOSED_BAR_COPY_FAILED copied=%d error=%d",copied,GetLastError());
         return(false);
        }
      if(rates[0].time<=0 || rates[1].close<=0.0 ||
         rates[2].close<=0.0 || rates[3].close<=0.0)
        {
         reason="CLOSED_BAR_PRICE_INVALID";
         return(false);
        }

      if(!features.Resize(1,AX_ONNX_INPUT_FEATURES))
        {
         reason="FEATURE_TENSOR_ALLOCATION_FAILED";
         return(false);
        }

      // Exact serving schema: three most recent CLOSED bars, newest first.
      // For each bar: open, high, low, close, each divided by the preceding
      // older bar close and shifted by -1. Python training must use this order.
      int featureIndex=0;
      for(int bar=0;bar<3;bar++)
        {
         double denominator=rates[bar+1].close;
         if(denominator<=0.0 || !MathIsValidNumber(denominator))
           {
            reason="FEATURE_DENOMINATOR_INVALID";
            return(false);
           }
         double values[4];
         values[0]=rates[bar].open;
         values[1]=rates[bar].high;
         values[2]=rates[bar].low;
         values[3]=rates[bar].close;
         for(int field=0;field<4;field++)
           {
            double normalized=values[field]/denominator-1.0;
            if(!MathIsValidNumber(normalized) || MathAbs(normalized)>100.0)
              {
               reason="FEATURE_VALUE_OUT_OF_RANGE";
               return(false);
              }
            features[0][featureIndex]=(float)normalized;
            featureIndex++;
           }
        }
      barTime=rates[0].time;
      reason="";
      return(true);
     }

   bool ValidateOutputs(const vectorf &values) const
     {
      for(int i=0;i<AX_ONNX_OUTPUTS;i++)
        {
         double value=(double)values[i];
         if(!MathIsValidNumber(value) || value<0.0 || value>1.0)
            return(false);
        }
      return(true);
     }

public:
                     CAxOnnxIntelligenceEngine(void)
     {
      m_handle=INVALID_HANDLE;
      m_ready=false;
      m_modelVersion=AX_ONNX_MODEL_VERSION;
      ArrayResize(m_cache,0);
     }

   bool ValidateSession(const string modelVersion)
     {
      if(StringLen(modelVersion)==0)
        {
         Print("AUTOPSY X ONNX: model version is empty.");
         Release();
         return(false);
        }
      if(OnnxGetInputCount(m_handle)!=1 || OnnxGetOutputCount(m_handle)!=1)
        {
         Print("AUTOPSY X ONNX: rejected model, expected exactly one input and one output tensor.");
         Release();
         return(false);
        }

      OnnxTypeInfo inputInfo,outputInfo;
      if(!OnnxGetInputTypeInfo(m_handle,0,inputInfo) ||
         !OnnxGetOutputTypeInfo(m_handle,0,outputInfo))
        {
         PrintFormat("AUTOPSY X ONNX: tensor metadata inspection failed, error=%d.",GetLastError());
         Release();
         return(false);
        }
      int inputRank=ArraySize(inputInfo.tensor.dimensions);
      int outputRank=ArraySize(outputInfo.tensor.dimensions);
      if(inputInfo.type!=ONNX_TYPE_TENSOR ||
         outputInfo.type!=ONNX_TYPE_TENSOR ||
         inputInfo.tensor.data_type!=ONNX_DATA_TYPE_FLOAT ||
         outputInfo.tensor.data_type!=ONNX_DATA_TYPE_FLOAT ||
         inputRank!=2 || outputRank!=2 ||
         (inputInfo.tensor.dimensions[0]>0 && inputInfo.tensor.dimensions[0]!=1) ||
         (inputInfo.tensor.dimensions[1]>0 && inputInfo.tensor.dimensions[1]!=AX_ONNX_INPUT_FEATURES) ||
         (outputInfo.tensor.dimensions[0]>0 && outputInfo.tensor.dimensions[0]!=1) ||
         (outputInfo.tensor.dimensions[1]>0 && outputInfo.tensor.dimensions[1]!=AX_ONNX_OUTPUTS))
        {
         Print("AUTOPSY X ONNX: rejected model, expected rank-2 float tensors with compatible [1,12] input and [1,2] output.");
         Release();
         return(false);
        }

      const ulong inputShape[]={1,AX_ONNX_INPUT_FEATURES};
      const ulong outputShape[]={1,AX_ONNX_OUTPUTS};
      if(!OnnxSetInputShape(m_handle,0,inputShape) ||
         !OnnxSetOutputShape(m_handle,0,outputShape))
        {
         PrintFormat("AUTOPSY X ONNX: tensor shape configuration failed, error=%d.",GetLastError());
         Release();
         return(false);
        }

      m_modelVersion=modelVersion;
      m_ready=true;
      PrintFormat("AUTOPSY X ONNX: shadow session ready, version=%s, input=[1,%d], output=[1,%d].",
                  m_modelVersion,AX_ONNX_INPUT_FEATURES,AX_ONNX_OUTPUTS);
      return(true);
     }

   bool ValidateSession(const string modelVersion)
     {
      if(StringLen(modelVersion)==0)
        {
         Print("AUTOPSY X ONNX: model version is empty.");
         Release();
         return(false);
        }
      if(OnnxGetInputCount(m_handle)!=1 || OnnxGetOutputCount(m_handle)!=1)
        {
         Print("AUTOPSY X ONNX: rejected model, expected exactly one input and one output tensor.");
         Release();
         return(false);
        }

      OnnxTypeInfo inputInfo,outputInfo;
      if(!OnnxGetInputTypeInfo(m_handle,0,inputInfo) ||
         !OnnxGetOutputTypeInfo(m_handle,0,outputInfo))
        {
         PrintFormat("AUTOPSY X ONNX: tensor metadata inspection failed, error=%d.",GetLastError());
         Release();
         return(false);
        }
      int inputRank=ArraySize(inputInfo.tensor.dimensions);
      int outputRank=ArraySize(outputInfo.tensor.dimensions);
      if(inputInfo.type!=ONNX_TYPE_TENSOR ||
         outputInfo.type!=ONNX_TYPE_TENSOR ||
         inputInfo.tensor.data_type!=ONNX_DATA_TYPE_FLOAT ||
         outputInfo.tensor.data_type!=ONNX_DATA_TYPE_FLOAT ||
         inputRank!=2 || outputRank!=2 ||
         (inputInfo.tensor.dimensions[0]>0 && inputInfo.tensor.dimensions[0]!=1) ||
         (inputInfo.tensor.dimensions[1]>0 && inputInfo.tensor.dimensions[1]!=AX_ONNX_INPUT_FEATURES) ||
         (outputInfo.tensor.dimensions[0]>0 && outputInfo.tensor.dimensions[0]!=1) ||
         (outputInfo.tensor.dimensions[1]>0 && outputInfo.tensor.dimensions[1]!=AX_ONNX_OUTPUTS))
        {
         Print("AUTOPSY X ONNX: rejected model, expected rank-2 float tensors with compatible [1,12] input and [1,2] output.");
         Release();
         return(false);
        }

      const ulong inputShape[]={1,AX_ONNX_INPUT_FEATURES};
      const ulong outputShape[]={1,AX_ONNX_OUTPUTS};
      if(!OnnxSetInputShape(m_handle,0,inputShape) ||
         !OnnxSetOutputShape(m_handle,0,outputShape))
        {
         PrintFormat("AUTOPSY X ONNX: tensor shape configuration failed, error=%d.",GetLastError());
         Release();
         return(false);
        }

      m_modelVersion=modelVersion;
      m_ready=true;
      PrintFormat("AUTOPSY X ONNX: shadow session ready, version=%s, input=[1,%d], output=[1,%d].",
                  m_modelVersion,AX_ONNX_INPUT_FEATURES,AX_ONNX_OUTPUTS);
      return(true);
     }

   bool InitFromBuffer(const uchar &model[],const string modelVersion=AX_ONNX_MODEL_VERSION)
     {
      Release();
      if(ArraySize(model)<=0 || StringLen(modelVersion)==0)
        {
         Print("AUTOPSY X ONNX: embedded model buffer or model version is empty.");
         return(false);
        }
      ResetLastError();
      m_handle=OnnxCreateFromBuffer(model,ONNX_DEFAULT);
      if(m_handle==INVALID_HANDLE)
        {
         PrintFormat("AUTOPSY X ONNX: embedded session creation failed, error=%d.",GetLastError());
         return(false);
        }
      return(ValidateSession(modelVersion));
     }

   // Loads a trained model from MQL5\\Files. The EA does not fabricate a
   // model; an absent or incompatible file leaves shadow inference unavailable.
   bool InitFromFile(const string fileName,const string modelVersion=AX_ONNX_MODEL_VERSION)
     {
      Release();
      if(StringLen(fileName)==0 || StringFind(fileName,"..")>=0)
        {
         Print("AUTOPSY X ONNX: model file name is empty or contains an invalid parent path.");
         return(false);
        }
      ResetLastError();
      m_handle=OnnxCreate(fileName,ONNX_DEFAULT);
      if(m_handle==INVALID_HANDLE)
        {
         PrintFormat("AUTOPSY X ONNX: file session creation failed for %s, error=%d.",
                     fileName,GetLastError());
         return(false);
        }
      return(ValidateSession(modelVersion));
     }

   bool PredictClosedBar(const string symbol,const ENUM_TIMEFRAMES timeframe,
                         SAxOnnxPrediction &prediction)
     {
      ZeroMemory(prediction);
      prediction.symbol=symbol;
      prediction.timeframe=timeframe;
      prediction.modelVersion=m_modelVersion;
      prediction.reason="ONNX_NOT_READY";
      if(!m_ready || m_handle==INVALID_HANDLE || symbol=="")
         return(false);

      datetime latestClosedBar=iTime(symbol,timeframe,1);
      if(latestClosedBar<=0)
        {
         prediction.reason="CLOSED_BAR_TIME_UNAVAILABLE";
         return(false);
        }

      int cacheIndex=FindCache(symbol,timeframe);
      if(cacheIndex>=0 && m_cache[cacheIndex].barTime==latestClosedBar)
        {
         prediction=m_cache[cacheIndex].prediction;
         return(prediction.available);
        }

      matrixf features;
      datetime featureBarTime=0;
      string featureReason="";
      if(!BuildFeatures(symbol,timeframe,features,featureBarTime,featureReason) ||
         featureBarTime!=latestClosedBar)
        {
         prediction.reason=(featureReason=="" ? "CLOSED_BAR_TIMESTAMP_MISMATCH" : featureReason);
         return(false);
        }

      vectorf output(AX_ONNX_OUTPUTS);
      ResetLastError();
      if(!OnnxRun(m_handle,ONNX_NO_CONVERSION,features,output))
        {
         string failure=StringFormat("ONNX_RUN_FAILED error=%d",GetLastError());
         StoreFailedAttempt(symbol,timeframe,featureBarTime,failure,prediction);
         return(false);
        }
      if(!ValidateOutputs(output))
        {
         StoreFailedAttempt(symbol,timeframe,featureBarTime,"ONNX_OUTPUT_INVALID",prediction);
         return(false);
        }

      prediction.available=true;
      prediction.barTime=featureBarTime;
      // Output contract v3: separately supervised 10-bar and 20-bar direction.
      prediction.directionUp10Probability=output[0];
      prediction.directionUp20Probability=output[1];
      prediction.reason="SHADOW_PREDICTION_VALID";

      if(cacheIndex<0)
        {
         int next=ArraySize(m_cache)+1;
         if(ArrayResize(m_cache,next)!=next)
           {
            prediction.available=false;
            prediction.reason="PREDICTION_CACHE_ALLOCATION_FAILED";
            return(false);
           }
         cacheIndex=next-1;
        }
      m_cache[cacheIndex].symbol=symbol;
      m_cache[cacheIndex].timeframe=timeframe;
      m_cache[cacheIndex].barTime=featureBarTime;
      m_cache[cacheIndex].prediction=prediction;
      return(true);
     }

   bool IsReady(void) const { return(m_ready && m_handle!=INVALID_HANDLE); }

   bool GetLatest(const string symbol,const ENUM_TIMEFRAMES timeframe,
                  SAxOnnxPrediction &prediction) const
     {
      ZeroMemory(prediction);
      int index=FindCache(symbol,timeframe);
      if(index<0)
         return(false);
      prediction=m_cache[index].prediction;
      return(prediction.available);
     }

   bool IsReady(void) const
     {
      return(m_ready && m_handle!=INVALID_HANDLE);
     }

   void Release(void)
     {
      if(m_handle!=INVALID_HANDLE)
        {
         OnnxRelease(m_handle);
         m_handle=INVALID_HANDLE;
        }
      m_ready=false;
      ArrayResize(m_cache,0);
     }
  };

#endif // AX_ONNXINTELLIGENCEENGINE_MQH
