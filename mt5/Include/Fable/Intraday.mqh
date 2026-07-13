#ifndef FABLE_INTRADAY_MQH
#define FABLE_INTRADAY_MQH
//+------------------------------------------------------------------+
//|                                                     Intraday.mqh |
//|                                   FableMultiAssets3 MQL5 Library |
//+------------------------------------------------------------------+
#property strict

#include "Math.mqh"

class CIntradaySymStepper {
private:
    int m_entry_hour;
    int m_exit_hour;
    double m_zcap;
    double m_span_days;
    double m_ref_vol;
    double m_scale;
    
    CEWMMean* m_sc_tracker;
    double m_last_sc;
    
    CEWMMean* m_vol_30d;
    double m_vol_d;
    double m_current_vol;
    
    double m_last_close;
    double m_c_pre;
    
    double m_current_pos;
    double m_target_pos;
    
    long m_last_date_seconds;

public:
    CIntradaySymStepper(int entry_hour=16, int exit_hour=21, double zcap=2.0, double span_days=60.0, double ref_vol=0.15, double scale=1.111) {
        m_entry_hour = entry_hour;
        m_exit_hour = exit_hour;
        m_zcap = zcap;
        m_span_days = span_days;
        m_ref_vol = ref_vol;
        m_scale = scale;
        
        m_sc_tracker = new CEWMMean(span_days, 20);
        m_last_sc = EMPTY_VALUE;
        
        m_vol_30d = new CEWMMean(30.0 * 24.0, 0);
        m_vol_d = EMPTY_VALUE;
        m_current_vol = EMPTY_VALUE;
        
        m_last_close = EMPTY_VALUE;
        m_c_pre = EMPTY_VALUE;
        
        m_current_pos = 0.0;
        m_target_pos = 0.0;
        m_last_date_seconds = 0;
    }
    
    ~CIntradaySymStepper() {
        delete m_sc_tracker;
        delete m_vol_30d;
    }
    
    double StepHour(long t_seconds, double current_close, bool has_bar) {
        int h = (int)((t_seconds % 86400) / 3600);
        long day_seconds = t_seconds - (t_seconds % 86400);
        
        if (m_last_date_seconds != 0 && day_seconds > m_last_date_seconds) {
            if (day_seconds - m_last_date_seconds > 86400) {
                m_vol_d = EMPTY_VALUE;
            } else {
                m_vol_d = m_current_vol;
            }
        }
        
        m_last_date_seconds = day_seconds;
        
        double var = EMPTY_VALUE;
        if (IsValid(m_last_close) && IsValid(current_close) && m_last_close > 0) {
            double ret = (current_close / m_last_close) - 1.0;
            var = m_vol_30d.Update(ret * ret);
        } else {
            var = m_vol_30d.Update(0.0);
        }
        
        if (IsValid(var) && var >= 0) {
            m_current_vol = MathSqrt(var * 24.0 * 365.25);
        }
        
        if (h == m_entry_hour - 1) {
            if (has_bar) {
                m_c_pre = current_close;
            } else {
                m_c_pre = EMPTY_VALUE;
            }
        }
        
        if (h == m_entry_hour) {
            double c_open = EMPTY_VALUE;
            if (has_bar) {
                c_open = current_close;
            }
            
            bool has_pre = IsValid(m_c_pre);
            bool has_open = IsValid(c_open);
            
            if (has_pre || has_open) {
                if (has_pre && has_open && m_c_pre > 0) {
                    double mv = c_open / m_c_pre - 1.0;
                    
                    if (IsValid(m_last_sc) && m_last_sc > 0) {
                        double z = mv / m_last_sc;
                        z = MathMax(-m_zcap, MathMin(m_zcap, z)) / m_zcap;
                        
                        if (IsValid(m_vol_d) && m_vol_d > 0) {
                            double w = MathMin(1.0, m_ref_vol / m_vol_d);
                            double sig = z * w * m_scale;
                            sig = MathMax(-1.0, MathMin(1.0, sig));
                            m_target_pos = sig;
                        } else {
                            m_target_pos = 0.0;
                        }
                    } else {
                        m_target_pos = 0.0;
                    }
                    m_last_sc = m_sc_tracker.Update(MathAbs(mv));
                } else {
                    m_target_pos = 0.0;
                    m_last_sc = m_sc_tracker.Update(EMPTY_VALUE);
                }
            } else {
                m_target_pos = 0.0;
            }
        }
        
        if (h >= m_entry_hour && h < m_exit_hour) {
            m_current_pos = m_target_pos;
        } else {
            m_current_pos = 0.0;
        }
        
        if (IsValid(current_close)) {
            m_last_close = current_close;
        }
        
        return m_current_pos;
    }
};

#endif
