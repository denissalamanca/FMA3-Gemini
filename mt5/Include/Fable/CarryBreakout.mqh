#ifndef FABLE_CARRYBREAKOUT_MQH
#define FABLE_CARRYBREAKOUT_MQH
//+------------------------------------------------------------------+
//|                                                CarryBreakout.mqh |
//|                                   FableMultiAssets3 MQL5 Library |
//+------------------------------------------------------------------+
#property strict

#include "Math.mqh"

class CCarryBreakoutSymStepper {
private:
    int m_N_FAST;
    int m_N_SLOW;
    double m_EXIT_RATIO;
    double m_M_ATR;
    double m_RISK_PER_POS;
    double m_VOL_FLOOR;
    int m_ATR_DAYS;
    int m_VOL_SPAN_DAYS;
    
    int m_n_fast_h;
    int m_x_fast_days;
    int m_x_fast_h;
    
    int m_n_slow_h;
    int m_x_slow_days;
    int m_x_slow_h;
    
    int m_max_lookback;
    CDeque<double>* m_closes;
    
    CEWMMean* m_atr_tracker;
    CEWMMean* m_vol_tracker;
    
    double m_last_close;
    
    int m_state_fast;
    double m_size_fast;
    double m_best_fast;
    
    int m_state_slow;
    double m_size_slow;
    double m_best_slow;
    
    double m_current_pos;

public:
    CCarryBreakoutSymStepper() {
        m_N_FAST = 20;
        m_N_SLOW = 40;
        m_EXIT_RATIO = 0.4;
        m_M_ATR = 3.0;
        m_RISK_PER_POS = 0.02;
        m_VOL_FLOOR = 0.05;
        m_ATR_DAYS = 20;
        m_VOL_SPAN_DAYS = 30;
        
        m_n_fast_h = m_N_FAST * 24;
        m_x_fast_days = (int)MathRound(m_EXIT_RATIO * m_N_FAST);
        if (m_x_fast_days < 5) m_x_fast_days = 5;
        m_x_fast_h = m_x_fast_days * 24;
        
        m_n_slow_h = m_N_SLOW * 24;
        m_x_slow_days = (int)MathRound(m_EXIT_RATIO * m_N_SLOW);
        if (m_x_slow_days < 5) m_x_slow_days = 5;
        m_x_slow_h = m_x_slow_days * 24;
        
        m_max_lookback = m_n_fast_h > m_n_slow_h ? m_n_fast_h : m_n_slow_h;
        m_closes = new CDeque<double>(m_max_lookback);
        
        m_atr_tracker = new CEWMMean(m_ATR_DAYS * 24.0, 0);
        m_vol_tracker = new CEWMMean(m_VOL_SPAN_DAYS * 24.0, 0);
        
        m_last_close = EMPTY_VALUE;
        
        m_state_fast = 0;
        m_size_fast = 0.0;
        m_best_fast = EMPTY_VALUE;
        
        m_state_slow = 0;
        m_size_slow = 0.0;
        m_best_slow = EMPTY_VALUE;
        
        m_current_pos = 0.0;
    }
    
    ~CCarryBreakoutSymStepper() {
        delete m_closes;
        delete m_atr_tracker;
        delete m_vol_tracker;
    }
    
    double StepHour(long t_seconds, double close, bool has_bar) {
        double a_val = EMPTY_VALUE;
        double v_val = EMPTY_VALUE;
        
        if (IsValid(m_last_close) && IsValid(close)) {
            double diff = MathAbs(close - m_last_close);
            double ret = 0.0;
            if (m_last_close != 0.0) {
                ret = (close / m_last_close) - 1.0;
            }
            
            a_val = m_atr_tracker.Update(diff) * 24.0;
            double v_var = m_vol_tracker.Update(ret * ret);
            if (IsValid(v_var)) {
                v_val = MathSqrt(v_var * 24.0 * 365.25);
            }
        } else {
            if (!IsValid(close)) {
                a_val = m_atr_tracker.Update(EMPTY_VALUE) * 24.0;
                double v_var = m_vol_tracker.Update(EMPTY_VALUE);
                if (IsValid(v_var)) {
                    v_val = MathSqrt(v_var * 24.0 * 365.25);
                }
            } else {
                a_val = m_atr_tracker.Update(0.0) * 24.0;
                double v_var = m_vol_tracker.Update(0.0);
                if (IsValid(v_var)) {
                    v_val = MathSqrt(v_var * 24.0 * 365.25);
                }
            }
        }
        
        double hi_fast = EMPTY_VALUE;
        if (m_closes.Size() >= m_n_fast_h) {
            hi_fast = -DBL_MAX;
            for (int i = 1; i <= m_n_fast_h; i++) {
                double val = m_closes.operator[](-i);
                if (val > hi_fast) hi_fast = val;
            }
        }
        
        double xlo_fast = EMPTY_VALUE;
        if (m_closes.Size() >= m_x_fast_h) {
            xlo_fast = DBL_MAX;
            for (int i = 1; i <= m_x_fast_h; i++) {
                double val = m_closes.operator[](-i);
                if (val < xlo_fast) xlo_fast = val;
            }
        }
        
        double hi_slow = EMPTY_VALUE;
        if (m_closes.Size() >= m_n_slow_h) {
            hi_slow = -DBL_MAX;
            for (int i = 1; i <= m_n_slow_h; i++) {
                double val = m_closes.operator[](-i);
                if (val > hi_slow) hi_slow = val;
            }
        }
        
        double xlo_slow = EMPTY_VALUE;
        if (m_closes.Size() >= m_x_slow_h) {
            xlo_slow = DBL_MAX;
            for (int i = 1; i <= m_x_slow_h; i++) {
                double val = m_closes.operator[](-i);
                if (val < xlo_slow) xlo_slow = val;
            }
        }
        
        if (IsValid(close)) {
            m_closes.Append(close);
        }
        
        double out_fast = 0.0;
        if (!has_bar || !IsValid(hi_fast) || !IsValid(a_val)) {
            out_fast = m_state_fast * m_size_fast;
        } else {
            if (m_state_fast == 0) {
                if (close > hi_fast) {
                    m_state_fast = 1;
                    m_best_fast = close;
                    double v_max = v_val > m_VOL_FLOOR ? v_val : m_VOL_FLOOR;
                    m_size_fast = m_RISK_PER_POS / v_max;
                    if (m_size_fast > 1.0) m_size_fast = 1.0;
                }
            } else {
                if (close > m_best_fast) m_best_fast = close;
                if (close < xlo_fast || close < m_best_fast - m_M_ATR * a_val) {
                    m_state_fast = 0;
                    m_size_fast = 0.0;
                }
            }
            out_fast = m_state_fast * m_size_fast;
        }
        
        double out_slow = 0.0;
        if (!has_bar || !IsValid(hi_slow) || !IsValid(a_val)) {
            out_slow = m_state_slow * m_size_slow;
        } else {
            if (m_state_slow == 0) {
                if (close > hi_slow) {
                    m_state_slow = 1;
                    m_best_slow = close;
                    double v_max = v_val > m_VOL_FLOOR ? v_val : m_VOL_FLOOR;
                    m_size_slow = m_RISK_PER_POS / v_max;
                    if (m_size_slow > 1.0) m_size_slow = 1.0;
                }
            } else {
                if (close > m_best_slow) m_best_slow = close;
                if (close < xlo_slow || close < m_best_slow - m_M_ATR * a_val) {
                    m_state_slow = 0;
                    m_size_slow = 0.0;
                }
            }
            out_slow = m_state_slow * m_size_slow;
        }
        
        if (IsValid(close)) {
            m_last_close = close;
        }
        
        m_current_pos = (out_fast + out_slow) / 2.0;
        return m_current_pos;
    }
};

#endif
