#ifndef FABLE_TRENDV2_MQH
#define FABLE_TRENDV2_MQH
//+------------------------------------------------------------------+
//|                                                      TrendV2.mqh |
//|                                   FableMultiAssets3 MQL5 Library |
//+------------------------------------------------------------------+
#property strict

#include "Math.mqh"

class CTrendV2SymStepper {
private:
    string m_symbol_name;
    int m_LOOKBACKS[6];
    int m_MAX_L;
    double m_K;
    double m_DELTA;
    double m_S0;
    int m_VOL_SPAN;
    double m_V0;
    double m_XAG_SHARE;
    int m_EXEC_HOUR;
    
    CDeque<double>* m_daily_closes;
    CEWMMean* m_sq_ret_tracker;
    
    double m_scheduled_pos;
    long m_scheduled_time;
    double m_current_pos;
    double m_held_target;
    
    long m_last_date_seconds;
    bool m_last_day_valid;
    double m_last_close;
    
    double Sign(double x) {
        if (x > 0.0) return 1.0;
        if (x < 0.0) return -1.0;
        return 0.0;
    }
    
public:
    CTrendV2SymStepper(string symbol_name) {
        m_symbol_name = symbol_name;
        
        m_LOOKBACKS[0] = 15;
        m_LOOKBACKS[1] = 25;
        m_LOOKBACKS[2] = 40;
        m_LOOKBACKS[3] = 65;
        m_LOOKBACKS[4] = 95;
        m_LOOKBACKS[5] = 125;
        m_MAX_L = 125;
        
        m_K = 1.0;
        m_DELTA = 0.15;
        m_S0 = 0.15;
        m_VOL_SPAN = 20;
        m_V0 = 0.085;
        m_XAG_SHARE = 0.5;
        m_EXEC_HOUR = 5;
        
        m_daily_closes = new CDeque<double>(m_MAX_L + 1);
        m_sq_ret_tracker = new CEWMMean((double)m_VOL_SPAN, 10);
        
        m_scheduled_pos = 0.0;
        m_scheduled_time = 0;
        m_current_pos = 0.0;
        m_held_target = 0.0;
        
        m_last_date_seconds = 0;
        m_last_close = EMPTY_VALUE;
        m_last_day_valid = false;
    }
    
    ~CTrendV2SymStepper() {
        delete m_daily_closes;
        delete m_sq_ret_tracker;
    }
    
    void OnDayClose(double close) {
        m_daily_closes.Append(close);
    }
    
    double StepHour(long t_seconds, double current_close, bool has_bar, bool day_valid, bool is_new_day_arg) {
        if (!has_bar) return m_scheduled_pos;
        long current_date = t_seconds - (t_seconds % 86400);
        bool is_new_day = (m_last_date_seconds > 0 && current_date > m_last_date_seconds);

        bool did_append = false;
        
        if (is_new_day) {
            if (m_last_day_valid && IsValid(m_last_close)) {
                OnDayClose(m_last_close);
                did_append = true;
            }
            m_last_day_valid = day_valid;
        } else {
            m_last_day_valid = m_last_day_valid || day_valid;
        }
        
        if (did_append) {
            int len = m_daily_closes.Size();
            double mean_sq_ret = EMPTY_VALUE;
            
            if (len >= 2) {
                double c1 = m_daily_closes.operator[](len - 1);
                double c2 = m_daily_closes.operator[](len - 2);
                if (IsValid(c1) && IsValid(c2) && c2 > 0.0) {
                    double ret = (c1 / c2) - 1.0;
                    double sq_ret = ret * ret;
                    mean_sq_ret = m_sq_ret_tracker.Update(sq_ret);
                } else {
                    mean_sq_ret = m_sq_ret_tracker.Update(EMPTY_VALUE);
                }
            } else {
                mean_sq_ret = m_sq_ret_tracker.Update(EMPTY_VALUE);
            }
            
            double sig_d = EMPTY_VALUE;
            if (IsValid(mean_sq_ret) && mean_sq_ret >= 0.0) {
                sig_d = MathSqrt(mean_sq_ret);
            }
            
            double ann_vol = EMPTY_VALUE;
            if (IsValid(sig_d)) {
                ann_vol = sig_d * MathSqrt(252.0);
            }
            
            double s = EMPTY_VALUE;
            double max_w = EMPTY_VALUE;
            double target = EMPTY_VALUE;
            
            if (IsValid(sig_d) && sig_d > 0.0) {
                double legs[6];
                bool any_nan = false;
                
                for (int i = 0; i < 6; i++) {
                    int L = m_LOOKBACKS[i];
                    if (len >= L + 1) {
                        double c_now = m_daily_closes.operator[](-1);
                        double c_L = m_daily_closes.operator[](-(L + 1));
                        
                        if (IsValid(c_now) && IsValid(c_L) && c_L > 0.0) {
                            double z = (c_now / c_L - 1.0) / (sig_d * MathSqrt((double)L));
                            legs[i] = MathTanh(z / m_K);
                        } else {
                            legs[i] = EMPTY_VALUE;
                            any_nan = true;
                        }
                    } else {
                        legs[i] = EMPTY_VALUE;
                        any_nan = true;
                    }
                }
                
                if (!any_nan) {
                    double sum_legs = 0.0;
                    for (int i = 0; i < 6; i++) {
                        sum_legs += legs[i];
                    }
                    double avg_leg = sum_legs / 6.0;
                    
                    double agree_count = 0.0;
                    for (int i = 0; i < 6; i++) {
                        if (Sign(legs[i]) == Sign(avg_leg)) {
                            agree_count += 1.0;
                        }
                    }
                    double agree = agree_count / 6.0;
                    s = avg_leg * agree;
                    
                    if (m_S0 > 0.0) {
                        double abs_s = MathAbs(s);
                        double diff = abs_s - m_S0;
                        if (diff < 0.0) diff = 0.0;
                        s = Sign(s) * diff / (1.0 - m_S0);
                    }
                }
                
                if (IsValid(ann_vol) && ann_vol > 0.0) {
                    max_w = m_V0 / ann_vol;
                    if (max_w > 1.0) max_w = 1.0;
                    if (m_symbol_name == "XAGUSD") {
                        max_w *= m_XAG_SHARE;
                    }
                }
                
                if (IsValid(s) && IsValid(max_w)) {
                    target = s * max_w;
                    if (target > 1.0) target = 1.0;
                    if (target < -1.0) target = -1.0;
                }
            }
            
            double mw_for_band = 1.0;
            if (IsValid(max_w)) mw_for_band = max_w;
            double band = m_DELTA * mw_for_band;
            
            if (IsValid(target)) {
                if (MathAbs(target - m_held_target) > band) {
                    m_held_target = target;
                }
            }
            
            m_scheduled_pos = m_held_target;
            
            // last_date_seconds is the timestamp of the 00:00 start of the PREVIOUS day (the day that just closed).
            // We want to add 1 day (86400) + EXEC_HOUR (5 hours = 18000).
            m_scheduled_time = m_last_date_seconds + 86400 + m_EXEC_HOUR * 3600;
            
            if (t_seconds >= m_scheduled_time) {
                m_current_pos = m_scheduled_pos;
                m_scheduled_time = 0;
            }
        }
        
        long today_00_00 = t_seconds - (t_seconds % 86400);
        m_last_date_seconds = today_00_00;
        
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
