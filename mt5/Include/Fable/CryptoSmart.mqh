#ifndef FABLE_CRYPTOSMART_MQH
#define FABLE_CRYPTOSMART_MQH
//+------------------------------------------------------------------+
//|                                                  CryptoSmart.mqh |
//|                                   FableMultiAssets3 MQL5 Library |
//+------------------------------------------------------------------+
#property strict

#include "Math.mqh"

class CCryptoSmartSymStepper {
private:
    int m_L_MOM;
    double m_Z_LONG;
    double m_Z_SHORT;
    double m_F_EXIT;
    int m_MA_REGIME;
    double m_VOL_BUDGET;
    double m_CAP;
    
    CDeque<double>* m_daily_closes;
    CEWMStd* m_vol_tracker;
    
    int m_state;
    double m_scheduled_pos;
    long m_scheduled_time; // Timestamp when scheduled pos takes effect
    double m_current_pos;
    
    int m_last_len;
    double m_last_close;
    
    long m_last_date;
    bool m_last_day_valid;
    
public:
    CCryptoSmartSymStepper() {
        m_L_MOM = 28;
        m_Z_LONG = 0.75;
        m_Z_SHORT = 0.25;
        m_F_EXIT = 0.35;
        m_MA_REGIME = 120;
        m_VOL_BUDGET = 0.065;
        m_CAP = 0.5;
        
        m_daily_closes = new CDeque<double>(m_MA_REGIME);
        m_vol_tracker = new CEWMStd(30.0, 30);
        
        m_state = 0;
        m_scheduled_pos = 0.0;
        m_scheduled_time = 0;
        m_current_pos = 0.0;
        m_last_len = 0;
        m_last_close = EMPTY_VALUE;
        m_last_date = 0;
    }
    
    ~CCryptoSmartSymStepper() {
        delete m_daily_closes;
        delete m_vol_tracker;
    }
    
    // Call this at the close of every day (if day is valid for crypto)
    void OnDayClose(double close) {
        m_daily_closes.Append(close);
    }
    
    // Call this at the close of every hour
    double StepHour(long t_seconds, double current_close, bool day_valid, bool is_new_day) {
        
        bool did_append = false;
        long current_date = t_seconds - (t_seconds % 86400);
        if (m_last_date > 0 && current_date > m_last_date) {
            if (IsValid(m_last_close)) {
                OnDayClose(m_last_close);
                did_append = true;
            }
        }
        
        if (m_last_date == 0 || current_date > m_last_date) {
            m_last_date = current_date;
        }
        
        if (did_append) {
            m_last_len = m_daily_closes.Size();
            
            double sig_d = EMPTY_VALUE;
            if (m_last_len >= 2) {
                double c1 = m_daily_closes.operator[](m_last_len - 1);
                double c2 = m_daily_closes.operator[](m_last_len - 2);
                if (IsValid(c1) && IsValid(c2) && c1 > 0 && c2 > 0) {
                    double lr = MathLog(c1) - MathLog(c2);
                    sig_d = m_vol_tracker.Update(lr);
                } else {
                    sig_d = m_vol_tracker.Update(EMPTY_VALUE);
                }
            } else {
                sig_d = m_vol_tracker.Update(EMPTY_VALUE);
            }
            
            double sig_ann = EMPTY_VALUE;
            if (IsValid(sig_d)) {
                sig_ann = sig_d * MathSqrt(365.0);
            }
            
            if (m_last_len == m_MA_REGIME && IsValid(sig_ann)) {
                double c_now = m_daily_closes.operator[](-1);
                double c_L = m_daily_closes.operator[](-(m_L_MOM + 1));
                
                if (IsValid(c_now) && IsValid(c_L) && c_now > 0 && c_L > 0) {
                    // Check if all closes are valid
                    bool all_valid = true;
                    double sum_ma = 0.0;
                    for (int i = 0; i < m_MA_REGIME; i++) {
                        double c = m_daily_closes.operator[](i);
                        if (!IsValid(c)) {
                            all_valid = false;
                            break;
                        }
                        sum_ma += c;
                    }
                    
                    double ma = EMPTY_VALUE;
                    bool above = false;
                    if (all_valid) {
                        ma = sum_ma / m_MA_REGIME;
                        above = (c_now > ma);
                    }
                    
                    double logp_now = MathLog(c_now);
                    double logp_L = MathLog(c_L);
                    double z = 0.0;
                    double w = 0.0;
                    if (sig_d > 0.0 && sig_ann > 0.0) {
                        z = (logp_now - logp_L) / (sig_d * MathSqrt((double)m_L_MOM));
                        w = MathMin(m_CAP, m_VOL_BUDGET / sig_ann);
                    } else {
                        m_state = 0;
                    }
                    
                    if (t_seconds == 1752220800) Print("MQL5 z=", z);
                    if (m_state == 0) {
                        if (z >= m_Z_LONG) m_state = 1;
                        else if (z <= -m_Z_SHORT && !above) m_state = -1;
                    } else if (m_state == 1) {
                        if (z < m_F_EXIT * m_Z_LONG) m_state = 0;
                        if (m_state == 0 && z <= -m_Z_SHORT && !above) m_state = -1;
                    } else {
                        if (z > -m_F_EXIT * m_Z_SHORT || above) m_state = 0;
                        if (m_state == 0 && z >= m_Z_LONG) m_state = 1;
                    }
                    
                    if (IsValid(ma)) {
                        m_scheduled_pos = m_state * w;
                    } else {
                        m_scheduled_pos = 0.0;
                    }
                } else {
                    m_state = 0;
                    m_scheduled_pos = 0.0;
                }
            } else {
                m_state = 0;
                m_scheduled_pos = 0.0;
            }
            
            // Schedule position to be active at 08:00 UTC today
            // t_seconds is the bar timestamp
            // Calculate today's 00:00 UTC timestamp
            long today_00_00 = t_seconds - (t_seconds % 86400);
            m_scheduled_time = today_00_00 + 8 * 3600; // + 8 hours
            
            if (t_seconds >= m_scheduled_time) {
                m_current_pos = m_scheduled_pos;
                m_scheduled_time = 0;
            }
        }
        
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
