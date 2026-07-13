#ifndef FABLE_MEANREV_MQH
#define FABLE_MEANREV_MQH
//+------------------------------------------------------------------+
//|                                                      MeanRev.mqh |
//|                                   FableMultiAssets3 MQL5 Library |
//+------------------------------------------------------------------+
#property strict

#include "Math.mqh"

class CMeanRevFXStepper {
private:
    int m_L;
    double m_Z_IN;
    double m_Z_OUT;
    double m_K;
    double m_VOL_FLOOR;
    double m_POS_CAP;
    int m_EXEC_LAG;

    CDeque<double>* m_daily_closes;
    CEWMMean* m_vol_tracker;
    int m_state;
    double m_frozen_size;
    double m_scheduled_pos;
    long m_scheduled_time;
    double m_current_pos;
    
    long m_last_date;
    double m_last_close;
    bool m_last_day_valid;
    double m_last_vol;

public:
    CMeanRevFXStepper() {
        m_L = 60;
        m_Z_IN = 2.25;
        m_Z_OUT = 0.75;
        m_K = 0.07;
        m_VOL_FLOOR = 0.05;
        m_POS_CAP = 1.0;
        m_EXEC_LAG = 14;

        m_daily_closes = new CDeque<double>(m_L);
        m_vol_tracker = new CEWMMean(30.0 * 24.0, 10);
        m_state = 0;
        m_frozen_size = 0.0;
        m_scheduled_pos = 0.0;
        m_scheduled_time = 0;
        m_current_pos = 0.0;
        
        m_last_date = 0;
        m_last_close = EMPTY_VALUE;
        m_last_day_valid = false;
        m_last_vol = EMPTY_VALUE;
    }
    
    ~CMeanRevFXStepper() {
        delete m_daily_closes;
        delete m_vol_tracker;
    }
    
    double StepHour(long t_seconds, double close, bool day_valid, double current_vol) {
        long current_date = t_seconds - (t_seconds % 86400);

        if (m_last_date != 0 && current_date > m_last_date) {
            if (m_last_day_valid && IsValid(m_last_close)) {
                m_daily_closes.Append(m_last_close);

                if (m_daily_closes.Size() == m_L) {
                    double sum = 0.0;
                    for (int i = 0; i < m_L; i++) {
                        sum += m_daily_closes.operator[](i);
                    }
                    double ma = sum / m_L;
                    
                    double var_sum = 0.0;
                    for (int i = 0; i < m_L; i++) {
                        double diff = m_daily_closes.operator[](i) - ma;
                        var_sum += diff * diff;
                    }
                    double var = var_sum / (m_L - 1);
                    double sd = (var > 0) ? MathSqrt(var) : EMPTY_VALUE;

                    double z = EMPTY_VALUE;
                    if (IsValid(sd) && sd > 0) {
                        z = (m_daily_closes.operator[](-1) - ma) / sd;
                    }

                    int new_state = m_state;
                    if (IsValid(z)) {
                        if (m_state == 0) {
                            if (z > m_Z_IN) new_state = -1;
                            else if (z < -m_Z_IN) new_state = 1;
                        } else if ((m_state == -1 && z < m_Z_OUT) || (m_state == 1 && z > -m_Z_OUT)) {
                            new_state = 0;
                        }
                    }

                    double vol = IsValid(m_last_vol) ? MathMax(m_last_vol, m_VOL_FLOOR) : m_VOL_FLOOR;
                    double w = (vol > 0) ? (m_K / vol) : 0.0;

                    if (new_state != 0 && m_state == 0) {
                        m_frozen_size = w;
                    }

                    m_state = new_state;
                    double pos = m_state * m_frozen_size;
                    
                    if (pos > m_POS_CAP) pos = m_POS_CAP;
                    if (pos < -m_POS_CAP) pos = -m_POS_CAP;
                    
                    m_scheduled_pos = pos;
                } else {
                    m_state = 0;
                    m_scheduled_pos = 0.0;
                }

                m_scheduled_time = m_last_date + 86400 + (m_EXEC_LAG - 1) * 3600;
                if (t_seconds >= m_scheduled_time) {
                    m_current_pos = m_scheduled_pos;
                    m_scheduled_time = 0;
                }
            }
            m_last_date = current_date;
            m_last_day_valid = day_valid;
        } else {
            if (m_last_date == 0) m_last_date = current_date;
            m_last_day_valid = m_last_day_valid || day_valid;
        }

        if (IsValid(current_vol)) m_last_vol = current_vol;
        if (IsValid(close)) m_last_close = close;

        if (m_scheduled_time != 0 && t_seconds >= m_scheduled_time) {
            m_current_pos = m_scheduled_pos;
            m_scheduled_time = 0;
        }

        return m_current_pos;
    }
};

class CMeanRevIndexStepper {
private:
    int m_D;
    double m_Z_ENTRY;
    double m_Z_EXIT;
    int m_TREND_L;
    int m_MAX_HOLD;
    double m_K;
    double m_VOL_FLOOR;
    double m_POS_CAP;
    int m_EXEC_LAG;

    CDeque<double>* m_daily_closes;
    int m_state;
    int m_held;
    double m_frozen_size;
    double m_scheduled_pos;
    long m_scheduled_time;
    double m_current_pos;
    
    long m_last_date;
    double m_last_close;
    bool m_last_day_valid;
    double m_last_vol;

public:
    CMeanRevIndexStepper() {
        m_D = 5;
        m_Z_ENTRY = 1.5;
        m_Z_EXIT = 0.0;
        m_TREND_L = 200;
        m_MAX_HOLD = 10;
        m_K = 0.07;
        m_VOL_FLOOR = 0.05;
        m_POS_CAP = 1.0;
        m_EXEC_LAG = 14;

        m_daily_closes = new CDeque<double>(m_TREND_L);
        m_state = 0;
        m_held = 0;
        m_frozen_size = 0.0;
        m_scheduled_pos = 0.0;
        m_scheduled_time = 0;
        m_current_pos = 0.0;
        
        m_last_date = 0;
        m_last_close = EMPTY_VALUE;
        m_last_day_valid = false;
        m_last_vol = EMPTY_VALUE;
    }
    
    ~CMeanRevIndexStepper() {
        delete m_daily_closes;
    }
    
    double StepHour(long t_seconds, double close, bool day_valid, double current_vol) {
        long current_date = t_seconds - (t_seconds % 86400);

        if (m_last_date != 0 && current_date > m_last_date) {
            if (m_last_day_valid && IsValid(m_last_close)) {
                m_daily_closes.Append(m_last_close);

                bool above = false;
                if (m_daily_closes.Size() == m_TREND_L) {
                    double sum = 0.0;
                    for (int i = 0; i < m_TREND_L; i++) {
                        sum += m_daily_closes.operator[](i);
                    }
                    double ma = sum / m_TREND_L;
                    above = (m_daily_closes.operator[](-1) > ma);
                }

                double z = EMPTY_VALUE;
                if (m_daily_closes.Size() >= m_D + 1) {
                    double p_now = m_daily_closes.operator[](-1);
                    double p_prev = m_daily_closes.operator[](-(m_D + 1));
                    
                    double pct_change = EMPTY_VALUE;
                    if (p_prev > 0) {
                        pct_change = (p_now / p_prev) - 1.0;
                    }
                    
                    double vol_d = m_last_vol;
                    if (!IsValid(vol_d) || vol_d <= 0 || !IsValid(pct_change)) {
                        z = EMPTY_VALUE;
                    } else {
                        z = pct_change / (vol_d * MathSqrt((double)m_D / 365.25));
                    }
                }

                int new_state = m_state;
                int new_held = m_held;
                
                if (IsValid(z)) {
                    if (m_state == 0) {
                        if (m_daily_closes.Size() == m_TREND_L) {
                            if (z < -m_Z_ENTRY && above) {
                                new_state = 1;
                                new_held = 0;
                            }
                        }
                    } else {
                        new_held++;
                        if (z > m_Z_EXIT || new_held >= m_MAX_HOLD) {
                            new_state = 0;
                        }
                    }
                }

                double vol = IsValid(m_last_vol) ? MathMax(m_last_vol, m_VOL_FLOOR) : m_VOL_FLOOR;
                double w = (vol > 0) ? (m_K / vol) : 0.0;

                if (new_state != 0 && m_state == 0) {
                    m_frozen_size = w;
                }

                m_state = new_state;
                m_held = new_held;
                
                double pos = m_state * m_frozen_size;
                
                if (pos > m_POS_CAP) pos = m_POS_CAP;
                if (pos < -m_POS_CAP) pos = -m_POS_CAP;
                
                m_scheduled_pos = pos;

                m_scheduled_time = m_last_date + 86400 + (m_EXEC_LAG - 1) * 3600;
                if (t_seconds >= m_scheduled_time) {
                    m_current_pos = m_scheduled_pos;
                    m_scheduled_time = 0;
                }
            }
            m_last_date = current_date;
            m_last_day_valid = day_valid;
        } else {
            if (m_last_date == 0) m_last_date = current_date;
            m_last_day_valid = m_last_day_valid || day_valid;
        }
        if (IsValid(current_vol)) m_last_vol = current_vol;
        if (IsValid(close)) m_last_close = close;

        if (m_scheduled_time != 0 && t_seconds >= m_scheduled_time) {
            m_current_pos = m_scheduled_pos;
            m_scheduled_time = 0;
        }

        return m_current_pos;
    }
};

#endif
