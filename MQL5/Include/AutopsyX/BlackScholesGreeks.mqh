//+------------------------------------------------------------------+
//|                                      BlackScholesGreeks.mqh       |
//| European option valuation and Garman-Kohlhagen FX adaptation     |
//| Research/diagnostic component only. No execution or sizing hooks. |
//+------------------------------------------------------------------+
#property strict
#ifndef AX_BLACK_SCHOLES_GREEKS_MQH
#define AX_BLACK_SCHOLES_GREEKS_MQH

enum ENUM_AX_OPTION_TYPE
  {
   AX_OPTION_CALL=0,
   AX_OPTION_PUT=1
  };

struct SAxBlackScholesResult
  {
   double price;
   double delta;
   double gamma;
   double vega;
   double thetaPerYear;
   double rhoPerYear;
   double carryRhoPerYear;
   double d1;
   double d2;
   string reason;
  };

class CBlackScholesGreeks
  {
private:
   double NormalPdf(const double x) const
     {
      if(!MathIsValidNumber(x)) return(0.0);
      return(MathExp(-0.5*x*x)/MathSqrt(2.0*M_PI));
     }

   // Abramowitz-Stegun 7.1.26 approximation. Maximum absolute CDF
   // error is approximately 7.5e-8 over the real line.
   double NormalCdf(const double x) const
     {
      if(x>8.0) return(1.0);
      if(x< -8.0) return(0.0);
      double z=MathAbs(x);
      double t=1.0/(1.0+0.2316419*z);
      double polynomial=t*(0.319381530+t*(-0.356563782+
                         t*(1.781477937+t*(-1.821255978+
                         t*1.330274429))));
      double tail=NormalPdf(z)*polynomial;
      if(x>=0.0) return(1.0-tail);
      return(tail);
     }

   void Reset(SAxBlackScholesResult &out,const string reason) const
     {
      out.price=0.0;
      out.delta=0.0;
      out.gamma=0.0;
      out.vega=0.0;
      out.thetaPerYear=0.0;
      out.rhoPerYear=0.0;
      out.carryRhoPerYear=0.0;
      out.d1=0.0;
      out.d2=0.0;
      out.reason=reason;
     }

public:
   bool Calculate(const double spot,const double strike,
                  const double timeToExpiryYears,
                  const double domesticRate,
                  const double volatility,
                  const double carryYield,
                  const ENUM_AX_OPTION_TYPE optionType,
                  SAxBlackScholesResult &out) const
     {
      Reset(out,"INVALID_INPUT");
      if(!MathIsValidNumber(spot) || !MathIsValidNumber(strike) ||
         !MathIsValidNumber(timeToExpiryYears) ||
         !MathIsValidNumber(domesticRate) ||
         !MathIsValidNumber(volatility) ||
         !MathIsValidNumber(carryYield) ||
         spot<=0.0 || strike<=0.0 || timeToExpiryYears<=0.0 ||
         volatility<=0.0 ||
         (optionType!=AX_OPTION_CALL && optionType!=AX_OPTION_PUT))
        {
         Reset(out,"INVALID_INPUT");
         return(false);
        }

      double rootTime=MathSqrt(timeToExpiryYears);
      double sigmaRootTime=volatility*rootTime;
      double discountDomestic=MathExp(-domesticRate*timeToExpiryYears);
      double discountCarry=MathExp(-carryYield*timeToExpiryYears);
      if(!MathIsValidNumber(rootTime) || !MathIsValidNumber(sigmaRootTime) ||
         !MathIsValidNumber(discountDomestic) || !MathIsValidNumber(discountCarry) ||
         sigmaRootTime<=0.0)
        {
         Reset(out,"NUMERIC_DOMAIN_ERROR");
         return(false);
        }

      double d1=(MathLog(spot/strike)+
                 (domesticRate-carryYield+
                  0.5*volatility*volatility)*timeToExpiryYears)/sigmaRootTime;
      double d2=d1-sigmaRootTime;
      if(!MathIsValidNumber(d1) || !MathIsValidNumber(d2))
        {
         Reset(out,"NUMERIC_DOMAIN_ERROR");
         return(false);
        }

      double pdf=NormalPdf(d1);
      double nD1=NormalCdf(d1);
      double nD2=NormalCdf(d2);
      double nMinusD1=NormalCdf(-d1);
      double nMinusD2=NormalCdf(-d2);
      double commonGamma=discountCarry*pdf/(spot*sigmaRootTime);
      double commonVega=spot*discountCarry*pdf*rootTime;
      double commonTheta=-spot*discountCarry*pdf*volatility/(2.0*rootTime);

      out.d1=d1;
      out.d2=d2;
      out.gamma=commonGamma;
      out.vega=commonVega;

      if(optionType==AX_OPTION_CALL)
        {
         out.price=spot*discountCarry*nD1-
                   strike*discountDomestic*nD2;
         out.delta=discountCarry*nD1;
         out.thetaPerYear=commonTheta+
                          carryYield*spot*discountCarry*nD1-
                          domesticRate*strike*discountDomestic*nD2;
         out.rhoPerYear=strike*timeToExpiryYears*
                        discountDomestic*nD2;
         out.carryRhoPerYear=-spot*timeToExpiryYears*
                             discountCarry*nD1;
        }
      else
        {
         out.price=strike*discountDomestic*nMinusD2-
                   spot*discountCarry*nMinusD1;
         out.delta=discountCarry*(nD1-1.0);
         out.thetaPerYear=commonTheta-
                          carryYield*spot*discountCarry*nMinusD1+
                          domesticRate*strike*discountDomestic*nMinusD2;
         out.rhoPerYear=-strike*timeToExpiryYears*
                        discountDomestic*nMinusD2;
         out.carryRhoPerYear=spot*timeToExpiryYears*
                             discountCarry*nMinusD1;
        }

      if(!MathIsValidNumber(out.price) || !MathIsValidNumber(out.delta) ||
         !MathIsValidNumber(out.gamma) || !MathIsValidNumber(out.vega) ||
         !MathIsValidNumber(out.thetaPerYear) ||
         !MathIsValidNumber(out.rhoPerYear) ||
         !MathIsValidNumber(out.carryRhoPerYear))
        {
         Reset(out,"NON_FINITE_OUTPUT");
         return(false);
        }
      out.reason="READY";
      return(true);
     }
  };
#endif // AX_BLACK_SCHOLES_GREEKS_MQH
