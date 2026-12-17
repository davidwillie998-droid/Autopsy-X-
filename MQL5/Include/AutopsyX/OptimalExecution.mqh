#property strict
#ifndef AX_OPTIMAL_EXECUTION_MQH
#define AX_OPTIMAL_EXECUTION_MQH
#define AX_OPT_EXEC_MAX_INTERVALS 256

// Horizon and volatility time units must match. Analytics only.
class COptimalExecutionPlanner
  {
private:
   int m_intervals;
   double m_totalQuantity,m_horizon,m_dt,m_temporaryImpact;
   double m_volatility,m_riskAversion,m_kappa;
   double m_temporaryCost,m_inventoryRisk,m_objective;
   bool m_ready;
   double m_inventory[AX_OPT_EXEC_MAX_INTERVALS+1];
   double m_childQuantity[AX_OPT_EXEC_MAX_INTERVALS];
   double m_childRate[AX_OPT_EXEC_MAX_INTERVALS];

   void Reset(void)
     {
      m_intervals=0; m_totalQuantity=0.0; m_horizon=0.0; m_dt=0.0;
      m_temporaryImpact=0.0; m_volatility=0.0; m_riskAversion=0.0;
      m_kappa=0.0; m_temporaryCost=0.0; m_inventoryRisk=0.0;
      m_objective=0.0; m_ready=false;
      ArrayInitialize(m_inventory,0.0);
      ArrayInitialize(m_childQuantity,0.0);
      ArrayInitialize(m_childRate,0.0);
     }
public:
                     COptimalExecutionPlanner(void) { Reset(); }

   // Minimise eta*SUM((x[i]-x[i-1])^2/dt)
   // + lambda*sigma^2*dt*SUM(x[i]^2), i=0..N-1.
   // x[0]=quantity and x[N]=0. No order or position API is called.
   bool BuildSchedule(const double quantity,const int intervals,
                      const double horizon,const double volatilityPerSqrtUnit,
                      const double temporaryImpact,const double riskAversion)
     {
      Reset();
      if(!MathIsValidNumber(quantity) || !MathIsValidNumber(horizon) ||
         !MathIsValidNumber(volatilityPerSqrtUnit) ||
         !MathIsValidNumber(temporaryImpact) || !MathIsValidNumber(riskAversion) ||
         quantity<=0.0 || intervals<1 || intervals>AX_OPT_EXEC_MAX_INTERVALS ||
         horizon<=0.0 || volatilityPerSqrtUnit<0.0 ||
         temporaryImpact<=0.0 || riskAversion<0.0)
         return(false);

      m_intervals=intervals; m_totalQuantity=quantity; m_horizon=horizon;
      m_dt=horizon/(double)intervals; m_temporaryImpact=temporaryImpact;
      m_volatility=volatilityPerSqrtUnit; m_riskAversion=riskAversion;
      m_kappa=MathSqrt(riskAversion*volatilityPerSqrtUnit*
                       volatilityPerSqrtUnit/temporaryImpact);
      m_inventory[0]=quantity;
      m_inventory[intervals]=0.0;

      if(intervals>1)
        {
         double lower[AX_OPT_EXEC_MAX_INTERVALS];
         double diagonal[AX_OPT_EXEC_MAX_INTERVALS];
         double upper[AX_OPT_EXEC_MAX_INTERVALS];
         double rhs[AX_OPT_EXEC_MAX_INTERVALS];
         double cPrime[AX_OPT_EXEC_MAX_INTERVALS];
         double dPrime[AX_OPT_EXEC_MAX_INTERVALS];
         ArrayInitialize(lower,0.0); ArrayInitialize(diagonal,0.0);
         ArrayInitialize(upper,0.0); ArrayInitialize(rhs,0.0);
         ArrayInitialize(cPrime,0.0); ArrayInitialize(dPrime,0.0);

         double a=temporaryImpact/m_dt;
         double b=riskAversion*volatilityPerSqrtUnit*
                  volatilityPerSqrtUnit*m_dt;
         int unknowns=intervals-1;
         for(int i=0;i<unknowns;i++)
           {
            diagonal[i]=2.0*a+b;
            if(i>0) lower[i]=-a;
            if(i<unknowns-1) upper[i]=-a;
           }
         rhs[0]=a*quantity;
         if(MathAbs(diagonal[0])<1e-18) return(false);
         cPrime[0]=(unknowns>1 ? upper[0]/diagonal[0] : 0.0);
         dPrime[0]=rhs[0]/diagonal[0];
         for(int i=1;i<unknowns;i++)
           {
            double denominator=diagonal[i]-lower[i]*cPrime[i-1];
            if(!MathIsValidNumber(denominator) || MathAbs(denominator)<1e-18)
               return(false);
            cPrime[i]=(i<unknowns-1 ? upper[i]/denominator : 0.0);
            dPrime[i]=(rhs[i]-lower[i]*dPrime[i-1])/denominator;
           }
         m_inventory[intervals-1]=dPrime[unknowns-1];
         for(int i=unknowns-2;i>=0;i--)
            m_inventory[i+1]=dPrime[i]-cPrime[i]*m_inventory[i+2];
        }

      double tolerance=MathMax(1e-10,quantity*1e-9);
      for(int i=0;i<intervals;i++)
        {
         if(!MathIsValidNumber(m_inventory[i]) ||
            m_inventory[i]<-tolerance ||
            m_inventory[i]>m_inventory[i+1]+tolerance)
           { Reset(); return(false); }
         if(m_inventory[i]<0.0) m_inventory[i]=0.0;
         m_childQuantity[i]=m_inventory[i]-m_inventory[i+1];
         if(m_childQuantity[i]<0.0 && MathAbs(m_childQuantity[i])<=tolerance)
            m_childQuantity[i]=0.0;
         m_childRate[i]=m_childQuantity[i]/m_dt;
         m_temporaryCost+=temporaryImpact*m_childRate[i]*m_childRate[i]*m_dt;
         m_inventoryRisk+=riskAversion*volatilityPerSqrtUnit*
                          volatilityPerSqrtUnit*m_inventory[i]*m_inventory[i]*m_dt;
        }
      m_inventory[0]=quantity;
      m_inventory[intervals]=0.0;
      m_objective=m_temporaryCost+m_inventoryRisk;
      if(!MathIsValidNumber(m_objective))
        { Reset(); return(false); }
      m_ready=true;
      return(true);
     }

   bool IsReady(void) const { return(m_ready); }
   int Intervals(void) const { return(m_ready ? m_intervals : 0); }
   double TotalQuantity(void) const { return(m_ready ? m_totalQuantity : 0.0); }
   double Horizon(void) const { return(m_ready ? m_horizon : 0.0); }
   double TimeStep(void) const { return(m_ready ? m_dt : 0.0); }
   double Kappa(void) const { return(m_ready ? m_kappa : 0.0); }
   double TemporaryCost(void) const { return(m_ready ? m_temporaryCost : 0.0); }
   double InventoryRisk(void) const { return(m_ready ? m_inventoryRisk : 0.0); }
   double Objective(void) const { return(m_ready ? m_objective : 0.0); }
   double RemainingInventory(const int i) const
     { return(m_ready && i>=0 && i<=m_intervals ? m_inventory[i] : 0.0); }
   double ChildQuantity(const int i) const
     { return(m_ready && i>=0 && i<m_intervals ? m_childQuantity[i] : 0.0); }
   double ChildRate(const int i) const
     { return(m_ready && i>=0 && i<m_intervals ? m_childRate[i] : 0.0); }
  };
#endif
