#ifndef FABLE_CRISIS_MQH
#define FABLE_CRISIS_MQH
//+------------------------------------------------------------------+
//|                                                       Crisis.mqh |
//|                                   FableMultiAssets3 MQL5 Library |
//+------------------------------------------------------------------+
#property strict

#include "Math.mqh"

class CRollingStdPandas {
private:
    int m_window;
    CDeque<double>* m_q;
    
public:
    CRollingStdPandas(int window) {
        m_window = window;
        m_q = new CDeque<double>(window);
    }
    ~CRollingStdPandas() { delete m_q; }
    
    double Update(double x) {
        m_q.Append(x);
        
        int n = m_q.Size();
        int valid_count = 0;
        double sum = 0.0;
        for (int i = 0; i < n; i++) {
            double v = m_q.operator[](i);
            if (IsValid(v)) {
                valid_count++;
                sum += v;
            }
        }
        
        if (valid_count < 2 || valid_count < m_window) return EMPTY_VALUE;
        
        double mean = sum / valid_count;
        double var_sum = 0.0;
        for (int i = 0; i < n; i++) {
            double v = m_q.operator[](i);
            if (IsValid(v)) {
                var_sum += (v - mean) * (v - mean);
            }
        }
        
        return MathSqrt(var_sum / (valid_count - 1));
    }
};

class CRollingMax {
private:
    int m_window;
    int m_min_periods;
    CDeque<double>* m_q;
public:
    CRollingMax(int window, int min_periods) {
        m_window = window;
        m_min_periods = min_periods;
        m_q = new CDeque<double>(window);
    }
    ~CRollingMax() { delete m_q; }
    
    double Update(double x) {
        m_q.Append(x);
        int n = m_q.Size();
        int valid_count = 0;
        double max_val = 0.0;
        bool first = true;
        
        for (int i = 0; i < n; i++) {
            double v = m_q.operator[](i);
            if (IsValid(v)) {
                valid_count++;
                if (first || v > max_val) {
                    max_val = v;
                    first = false;
                }
            }
        }
        if (valid_count < m_min_periods) return EMPTY_VALUE;
        return max_val;
    }
};

class CRollingMean {
private:
    int m_window;
    int m_min_periods;
    CDeque<double>* m_q;
public:
    CRollingMean(int window, int min_periods) {
        m_window = window;
        m_min_periods = min_periods;
        m_q = new CDeque<double>(window);
    }
    ~CRollingMean() { delete m_q; }
    
    double Update(double x) {
        m_q.Append(x);
        int n = m_q.Size();
        int valid_count = 0;
        double sum = 0.0;
        
        for (int i = 0; i < n; i++) {
            double v = m_q.operator[](i);
            if (IsValid(v)) {
                valid_count++;
                sum += v;
            }
        }
        if (valid_count < m_min_periods) return EMPTY_VALUE;
        return sum / valid_count;
    }
};

class CRollingEWMMean {
private:
    double m_alpha;
    double m_val;
public:
    CRollingEWMMean(double span) {
        m_alpha = 2.0 / (span + 1.0);
        m_val = EMPTY_VALUE;
    }
    
    double Update(double x) {
        if (!IsValid(x)) return m_val;
        if (!IsValid(m_val)) m_val = x;
        else m_val = x * m_alpha + m_val * (1.0 - m_alpha);
        return m_val;
    }
};

class CCrisisStepper {
private:
    double m_V0;
    double m_D0;
    double m_FX_V0;
    double m_K_AU;
    double m_K_JP;
    int m_SMOOTH_SPAN;
    
    int m_VOL_WIN_S;
    int m_VOL_WIN_L;
    int m_DD_WIN;
    int m_MA_WIN;
    int m_SIZE_SPAN;
    double m_VOL_FLOOR;
    double m_GRID;
    int m_TRADE_LAG_H;
    double m_GROSS_CAP;
    double m_POS_CAP;

    // State tracking arrays
    double m_last_closes[10];
    double m_prev_daily_closes[10];
    
    long m_last_date_seconds;

    CRollingStdPandas* m_br_vol_s;
    CRollingStdPandas* m_br_vol_l;
    double m_eq_lev;
    CRollingMax* m_eq_lev_max;
    CRollingEWMMean* m_s_eq_ewm;
    
    CRollingStdPandas* m_fr_vol_s;
    CRollingStdPandas* m_fr_vol_l;
    double m_fx_lev;
    CRollingMean* m_fx_lev_ma;
    CRollingEWMMean* m_s_fx_ewm;
    
    CRollingMean* m_au_ma;
    
    // SYMS are XAUUSD, AUDJPY, NZDJPY, CADJPY
    CEWMStd* m_sym_vol[4];
    
    double m_scheduled_pos[4];
    long m_scheduled_time;
    double m_current_pos[4];
    
public:
    CCrisisStepper() {
        m_V0 = 1.25;
        m_D0 = 0.05;
        m_FX_V0 = 1.20;
        m_K_AU = 0.30;
        m_K_JP = 0.25;
        m_SMOOTH_SPAN = 3;
        
        m_VOL_WIN_S = 10;
        m_VOL_WIN_L = 60;
        m_DD_WIN = 126;
        m_MA_WIN = 50;
        m_SIZE_SPAN = 250;
        m_VOL_FLOOR = 0.05;
        m_GRID = 0.02;
        m_TRADE_LAG_H = 14;
        m_GROSS_CAP = 3.0;
        m_POS_CAP = 1.0;
        
        m_last_date_seconds = 0;
        
        for (int i = 0; i < 10; i++) {
            m_last_closes[i] = EMPTY_VALUE;
            m_prev_daily_closes[i] = EMPTY_VALUE;
        }
        
        m_br_vol_s = new CRollingStdPandas(m_VOL_WIN_S);
        m_br_vol_l = new CRollingStdPandas(m_VOL_WIN_L);
        m_eq_lev = 1.0;
        m_eq_lev_max = new CRollingMax(m_DD_WIN, 20);
        m_s_eq_ewm = new CRollingEWMMean((double)m_SMOOTH_SPAN);
        
        m_fr_vol_s = new CRollingStdPandas(m_VOL_WIN_S);
        m_fr_vol_l = new CRollingStdPandas(m_VOL_WIN_L);
        m_fx_lev = 1.0;
        m_fx_lev_ma = new CRollingMean(m_MA_WIN, 20);
        m_s_fx_ewm = new CRollingEWMMean((double)m_SMOOTH_SPAN);
        
        m_au_ma = new CRollingMean(m_MA_WIN, 20);
        
        for (int i = 0; i < 4; i++) {
            m_sym_vol[i] = new CEWMStd((double)m_SIZE_SPAN, 60);
            m_scheduled_pos[i] = 0.0;
            m_current_pos[i] = 0.0;
        }
        m_scheduled_time = 0;
    }
    
    ~CCrisisStepper() {
        delete m_br_vol_s;
        delete m_br_vol_l;
        delete m_eq_lev_max;
        delete m_s_eq_ewm;
        
        delete m_fr_vol_s;
        delete m_fr_vol_l;
        delete m_fx_lev_ma;
        delete m_s_fx_ewm;
        
        delete m_au_ma;
        
        for (int i = 0; i < 4; i++) {
            delete m_sym_vol[i];
        }
    }
    
    // INDICES: 0: US30, 1: USA500, 2: USTEC, 3: DAX, 4: JP225, 5: UK100
    // JPX: 6: AUDJPY, 7: NZDJPY, 8: CADJPY
    // GOLD: 9: XAUUSD
    void StepHour(long t_seconds, const double &closes[], double &out_pos[]) {
        long current_day_seconds = t_seconds - (t_seconds % 86400);
        
        if (m_last_date_seconds > 0 && current_day_seconds > m_last_date_seconds) {
            
            // Time to MqlDateTime to get weekday
            MqlDateTime dt;
            TimeToStruct((datetime)m_last_date_seconds, dt);
            
            if (dt.day_of_week >= 1 && dt.day_of_week <= 5) {
                
                double rA[10];
                for (int i = 0; i < 10; i++) {
                    double c = m_last_closes[i];
                    double prev = m_prev_daily_closes[i];
                    if (IsValid(c) && IsValid(prev) && prev > 0.0) {
                        rA[i] = c / prev - 1.0;
                    } else {
                        rA[i] = EMPTY_VALUE;
                    }
                    if (IsValid(c)) {
                        m_prev_daily_closes[i] = c;
                    }
                }
                
                // Equity stress
                double br_sum = 0.0;
                int br_count = 0;
                for (int i = 0; i < 6; i++) {
                    if (IsValid(rA[i])) {
                        br_sum += rA[i];
                        br_count++;
                    }
                }
                double br = (br_count > 0) ? (br_sum / br_count) : EMPTY_VALUE;
                
                double vr_s = m_br_vol_s.Update(br);
                double vr_l = m_br_vol_l.Update(br);
                double vr = EMPTY_VALUE;
                if (IsValid(vr_s) && IsValid(vr_l) && vr_l > 0.0) {
                    vr = vr_s / vr_l;
                }
                
                if (IsValid(br)) {
                    m_eq_lev *= (1.0 + br);
                }
                
                double eq_max = m_eq_lev_max.Update(m_eq_lev);
                double dd = EMPTY_VALUE;
                if (IsValid(eq_max) && eq_max > 0.0) {
                    dd = (m_eq_lev / eq_max) - 1.0;
                }
                
                double eq_cond = 0.0;
                if ((IsValid(vr) && vr > m_V0) || (IsValid(dd) && dd < -m_D0)) {
                    eq_cond = 1.0;
                }
                double s_eq = m_s_eq_ewm.Update(eq_cond);
                
                // FX stress
                double fr_sum = 0.0;
                int fr_count = 0;
                for (int i = 6; i < 9; i++) {
                    if (IsValid(rA[i])) {
                        fr_sum += rA[i];
                        fr_count++;
                    }
                }
                double fr = (fr_count > 0) ? (fr_sum / fr_count) : EMPTY_VALUE;
                
                double fvr_s = m_fr_vol_s.Update(fr);
                double fvr_l = m_fr_vol_l.Update(fr);
                double fvr = EMPTY_VALUE;
                if (IsValid(fvr_s) && IsValid(fvr_l) && fvr_l > 0.0) {
                    fvr = fvr_s / fvr_l;
                }
                
                if (IsValid(fr)) {
                    m_fx_lev *= (1.0 + fr);
                }
                
                double fma = m_fx_lev_ma.Update(m_fx_lev);
                double fx_cond = 0.0;
                if ((IsValid(fvr) && fvr > m_FX_V0) && (IsValid(fma) && m_fx_lev < fma)) {
                    fx_cond = 1.0;
                }
                double s_fx = m_s_fx_ewm.Update(fx_cond);
                
                // Gold qualifier
                double au_close = m_last_closes[9];
                double au_m = m_au_ma.Update(au_close);
                double up_au = 0.0;
                if (IsValid(au_close) && IsValid(au_m) && au_close > au_m) {
                    up_au = 1.0;
                }
                
                // Vol sizing
                // SYMS order: 0: XAUUSD, 1: AUDJPY, 2: NZDJPY, 3: CADJPY
                // Corresponding rA idx: 9, 6, 7, 8
                int sym_indices[4] = {9, 6, 7, 8};
                double vol[4];
                for (int i = 0; i < 4; i++) {
                    double v = m_sym_vol[i].Update(rA[sym_indices[i]]);
                    if (IsValid(v)) {
                        double ann_v = v * MathSqrt(252.0);
                        vol[i] = MathMax(ann_v, m_VOL_FLOOR);
                    } else {
                        vol[i] = EMPTY_VALUE;
                    }
                }
                
                // Target positions
                double w[4] = {0.0, 0.0, 0.0, 0.0};
                if (IsValid(s_eq) && IsValid(vol[0])) {
                    w[0] = s_eq * up_au * (m_K_AU / vol[0]);
                }
                
                for (int i = 1; i < 4; i++) {
                    if (IsValid(s_fx) && IsValid(vol[i])) {
                        w[i] = -s_fx * (m_K_JP / 3.0) / vol[i];
                    }
                }
                
                // Hysteresis and caps
                double gross = 0.0;
                for (int i = 0; i < 4; i++) {
                    double w_grid = MathRound(w[i] / m_GRID) * m_GRID;
                    w_grid = MathMax(-m_POS_CAP, MathMin(m_POS_CAP, w_grid));
                    w[i] = w_grid;
                    gross += MathAbs(w_grid);
                }
                
                if (gross > 0.0) {
                    double mult = MathMin(1.0, m_GROSS_CAP / gross);
                    for (int i = 0; i < 4; i++) {
                        w[i] *= mult;
                    }
                }
                
                for (int i = 0; i < 4; i++) {
                    m_scheduled_pos[i] = w[i];
                }
                
                // Scheduled time = last_date + 1 day + 13 hours
                m_scheduled_time = m_last_date_seconds + 86400 + 13 * 3600;
                
                if (t_seconds >= m_scheduled_time) {
                    for (int i = 0; i < 4; i++) m_current_pos[i] = m_scheduled_pos[i];
                    m_scheduled_time = 0;
                }
            }
        }
        
        m_last_date_seconds = current_day_seconds;
        for (int i = 0; i < 10; i++) {
            if (IsValid(closes[i])) {
                m_last_closes[i] = closes[i];
            }
        }
        
        if (m_scheduled_time > 0 && t_seconds >= m_scheduled_time) {
            for (int i = 0; i < 4; i++) m_current_pos[i] = m_scheduled_pos[i];
            m_scheduled_time = 0;
        }
        
        for (int i = 0; i < 4; i++) out_pos[i] = m_current_pos[i];
    }
};

#endif
