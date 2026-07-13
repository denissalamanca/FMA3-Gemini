#ifndef FABLE_SEASONAL_MQH
#define FABLE_SEASONAL_MQH
//+------------------------------------------------------------------+
//|                                                     Seasonal.mqh |
//|                                   FableMultiAssets3 MQL5 Library |
//+------------------------------------------------------------------+
#property strict

#include "Math.mqh"

class CSeasonalSymStepper {
private:
    CEWMMean m_vol_30d;
    double m_current_vol;
    double m_last_close;
    
    int m_entry_hour;
    int m_end_hour;
    double m_kappa;
    double m_vol_floor;

public:
    CSeasonalSymStepper() : m_vol_30d(30.0 * 24.0, 0) {
        m_current_vol = EMPTY_VALUE;
        m_last_close = EMPTY_VALUE;
        m_entry_hour = 23;
        m_end_hour = 6;
        m_kappa = 0.15;
        m_vol_floor = 0.05;
    }

    double StepHour(datetime t, double close) {
        // Update hourly volatility
        double var = EMPTY_VALUE;
        if (IsValid(m_last_close) && IsValid(close)) {
            double ret = 0.0;
            if (m_last_close != 0.0) {
                ret = (close / m_last_close) - 1.0;
            }
            var = m_vol_30d.Update(ret * ret);
        } else {
            var = m_vol_30d.Update(0.0);
        }
        
        if (IsValid(var)) {
            m_current_vol = MathSqrt(var * 24.0 * 365.0);
        }
        
        if (IsValid(close)) {
            m_last_close = close;
        }

        // Calculate w
        double w = 0.0;
        if (IsValid(m_current_vol)) {
            double vol = MathMax(m_current_vol, m_vol_floor);
            w = MathMin(1.0, m_kappa / vol);
        }

        // Determine if next hour is within holding window
        // In Python: (t + 1 hour).hour
        MqlDateTime dt;
        TimeToStruct(t + 3600, dt);
        int next_h = dt.hour;
        
        if (next_h == m_entry_hour || next_h < m_end_hour) {
            return w;
        }
        return 0.0;
    }
};

#endif
