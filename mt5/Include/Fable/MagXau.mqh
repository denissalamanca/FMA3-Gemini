#ifndef FABLE_MAGXAU_MQH
#define FABLE_MAGXAU_MQH
//+------------------------------------------------------------------+
//|                                                       MagXau.mqh |
//|                                   FableMultiAssets3 MQL5 Library |
//+------------------------------------------------------------------+
#property strict

#include "Math.mqh"

class CMagXauSymStepper {
private:
    double m_STEP;
    double m_BAND;
    double m_MIND;
    double m_OFFSET;
    double m_SIDE;
    double m_VT;
    double m_CAP;
    int m_VOL_WIN;
    
    CDeque<double>* m_daily_closes;
    
    double m_scheduled_pos;
    long m_scheduled_time;
    double m_current_pos;
    
    long m_last_date_seconds;
    double m_last_close;
    bool m_last_day_valid;
    
public:
    CMagXauSymStepper() {
        m_STEP = 100.0;
        m_BAND = 0.18;
        m_MIND = 0.03;
        m_OFFSET = 0.0;
        m_SIDE = 1.0;
        m_VT = 0.15;
        m_CAP = 6.0;
        m_VOL_WIN = 20;
        
        m_daily_closes = new CDeque<double>(m_VOL_WIN + 1);
        
        m_scheduled_pos = 0.0;
        m_scheduled_time = 0;
        m_current_pos = 0.0;
        m_last_date_seconds = 0;
        m_last_close = EMPTY_VALUE;
        m_last_day_valid = false;
    }
    
    ~CMagXauSymStepper() {
        delete m_daily_closes;
    }
    
    double StepHour(long t_seconds, double current_close, bool day_valid, bool is_new_day_arg) {
        long current_date = t_seconds - (t_seconds % 86400);
        bool is_new_day = (m_last_date_seconds > 0 && current_date > m_last_date_seconds);

        
        if (is_new_day) {
            if (m_last_day_valid) {
                if (IsValid(m_last_close)) {
                    m_daily_closes.Append(m_last_close);
                }
                
                int len = m_daily_closes.Size();
                if (len == m_VOL_WIN + 1) {
                    double d = m_daily_closes.operator[](-1);
                    
                    double sum_ret = 0.0;
                    double returns[20];
                    for (int i = 1; i < len; i++) {
                        double c_prev = m_daily_closes.operator[](i - 1);
                        double c_curr = m_daily_closes.operator[](i);
                        double ret = (c_curr / c_prev) - 1.0;
                        returns[i-1] = ret;
                        sum_ret += ret;
                    }
                    
                    double mean_ret = sum_ret / m_VOL_WIN;
                    double var_ret = 0.0;
                    for (int i = 0; i < m_VOL_WIN; i++) {
                        double diff = returns[i] - mean_ret;
                        var_ret += diff * diff;
                    }
                    var_ret /= (m_VOL_WIN - 1);
                    
                    double std_ret = MathSqrt(var_ret);
                    double ann = std_ret * MathSqrt(252.0);
                    
                    if (ann > 0.0) {
                        double val = d / m_STEP - m_OFFSET;
                        // Banker's rounding emulator to match Pandas exactly:
                        double rounded = MathRound(val);
                        if (MathAbs(val - MathFloor(val) - 0.5) < 1e-9) {
                            long trunc = (long)MathFloor(val);
                            if (trunc % 2 != 0) {
                                rounded = (double)(trunc + 1);
                                } else {
                                rounded = (double)trunc;
                            }
                            if (val < 0) {
                                trunc = (long)MathCeil(val);
                                if (trunc % 2 != 0) {
                                    rounded = (double)(trunc - 1);
                                } else {
                                    rounded = (double)trunc;
                                }
                            }
                        }
                        
                        double near = (rounded + m_OFFSET) * m_STEP;
                        double dist = (d - near) / m_STEP;
                        
                        double sig = 0.0;
                        if (m_SIDE > 0.0) {
                            if (dist < -m_MIND && dist > -m_BAND) sig = 1.0;
                        } else {
                            if (dist > m_MIND && dist < m_BAND) sig = -1.0;
                        }
                        
                        double raw_pos = sig * m_VT / ann;
                        m_scheduled_pos = MathMax(-m_CAP, MathMin(m_CAP, raw_pos));
                    } else {
                        m_scheduled_pos = 0.0;
                    }
                } else {
                    m_scheduled_pos = 0.0;
                }
            }
            
            long today_00_00 = t_seconds - (t_seconds % 86400);
            m_scheduled_time = today_00_00;
            
            if (t_seconds >= m_scheduled_time) {
                m_current_pos = m_scheduled_pos;
                m_scheduled_time = 0;
            }
        }
        
        if (is_new_day) {
            m_last_day_valid = day_valid;
        } else {
            m_last_day_valid = m_last_day_valid || day_valid;
        }
        
        m_last_date_seconds = current_date;
        if (IsValid(current_close)) {
            m_last_close = current_close;
        }
        
        if (m_scheduled_time > 0 && t_seconds >= m_scheduled_time) {
            m_current_pos = m_scheduled_pos;
            m_scheduled_time = 0;
        }
        
        return m_current_pos;
    }
};

#endif
