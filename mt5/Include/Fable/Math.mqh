#ifndef FABLE_MATH_MQH
#define FABLE_MATH_MQH
//+------------------------------------------------------------------+
//|                                                         Math.mqh |
//|                                   FableMultiAssets3 MQL5 Library |
//+------------------------------------------------------------------+
#property strict

#include <Math\Stat\Math.mqh>

bool IsValid(double x) {
    return MathIsValidNumber(x) && x != EMPTY_VALUE;
}

//+------------------------------------------------------------------+
//| EWMMean: Exact MQL5 port of Pandas ewm(span=X, adjust=True).mean |
//+------------------------------------------------------------------+
class CEWMMean {
private:
    double m_alpha;
    double m_sum_val;
    double m_sum_weight;
    int m_count;
    int m_min_periods;
    bool m_is_initialized;
    double m_last_valid_mean;

public:
    CEWMMean(double span, int min_periods = 0) {
        m_alpha = 2.0 / (span + 1.0);
        m_sum_val = 0.0;
        m_sum_weight = 0.0;
        m_count = 0;
        m_min_periods = min_periods;
        m_is_initialized = false;
        m_last_valid_mean = EMPTY_VALUE;
    }

    double Update(double x) {
        if (!IsValid(x)) {
            if (m_is_initialized) {
                m_sum_val = (1.0 - m_alpha) * m_sum_val;
                m_sum_weight = (1.0 - m_alpha) * m_sum_weight;
                m_last_valid_mean = m_sum_val / m_sum_weight;
            }
        } else {
            if (!m_is_initialized) {
                m_sum_val = x;
                m_sum_weight = 1.0;
                m_is_initialized = true;
            } else {
                m_sum_val = x + (1.0 - m_alpha) * m_sum_val;
                m_sum_weight = 1.0 + (1.0 - m_alpha) * m_sum_weight;
            }
            m_count++;
            m_last_valid_mean = m_sum_val / m_sum_weight;
        }

        if (m_count < m_min_periods) {
            return EMPTY_VALUE;
        }
        return m_last_valid_mean;
    }
    
    double GetSumWeight() const { return m_sum_weight; }
};

//+------------------------------------------------------------------+
//| EWMStd: Exact MQL5 port of Pandas ewm(span=X).std(ddof=1)        |
//+------------------------------------------------------------------+
class CEWMStd {
private:
    CEWMMean* m_mean_tracker;
    CEWMMean* m_sq_mean_tracker;
    double m_last_valid_std;
    double m_alpha;
    int m_count;
    double m_sum_weight;
    double m_sum_weight_sq;
    int m_min_periods;

public:
    CEWMStd(double span, int min_periods = 0) {
        m_mean_tracker = new CEWMMean(span, min_periods);
        m_sq_mean_tracker = new CEWMMean(span, min_periods);
        Init(span, min_periods);
    }
    
    ~CEWMStd() {
        delete m_mean_tracker;
        delete m_sq_mean_tracker;
    }

    void Init(double span, int min_periods) {
        m_alpha = 2.0 / (span + 1.0);
        m_last_valid_std = EMPTY_VALUE;
        m_count = 0;
        m_sum_weight = 0.0;
        m_sum_weight_sq = 0.0;
        m_min_periods = min_periods;
    }

    double Update(double x) {
        double m, m2;
        if (!IsValid(x)) {
            m = m_mean_tracker.Update(EMPTY_VALUE);
            m2 = m_sq_mean_tracker.Update(EMPTY_VALUE);
            if (m_count > 0) {
                m_sum_weight = (1.0 - m_alpha) * m_sum_weight;
                m_sum_weight_sq = ((1.0 - m_alpha) * (1.0 - m_alpha)) * m_sum_weight_sq;
            }
        } else {
            m = m_mean_tracker.Update(x);
            m2 = m_sq_mean_tracker.Update(x * x);
            
            if (m_count == 0) {
                m_sum_weight = 1.0;
                m_sum_weight_sq = 1.0;
            } else {
                m_sum_weight = 1.0 + (1.0 - m_alpha) * m_sum_weight;
                m_sum_weight_sq = 1.0 + ((1.0 - m_alpha) * (1.0 - m_alpha)) * m_sum_weight_sq;
            }
            
            m_count++;
        }

        if (m_count > 0) {
            double var = m2 - (m * m);
            if (var < 0.0) var = 0.0;
            
            double bias_factor = 1.0;
            double sw_sq = m_sum_weight * m_sum_weight;
            if (sw_sq > m_sum_weight_sq) {
                bias_factor = sw_sq / (sw_sq - m_sum_weight_sq);
                m_last_valid_std = MathSqrt(var * bias_factor);
            }
        }
        
        if (m_count < m_min_periods || m_count < 2) {
            return EMPTY_VALUE;
        }
        return m_last_valid_std;
    }
};

// Helper array tracking
template<typename T>
class CDeque {
private:
    T m_data[];
    int m_max_len;
    int m_head;
    int m_count;

public:
    CDeque(int max_len) {
        m_max_len = max_len;
        ArrayResize(m_data, max_len);
        m_head = 0;
        m_count = 0;
    }

    void Append(T val) {
        m_data[m_head] = val;
        m_head = (m_head + 1) % m_max_len;
        if (m_count < m_max_len) {
            m_count++;
        }
    }

    int Size() const { return m_count; }

    T operator[](int i) const {
        // Negative indexing like Python
        if (i < 0) {
            i = m_count + i;
        }
        if (i < 0 || i >= m_count) return EMPTY_VALUE;
        
        int actual_idx;
        if (m_count < m_max_len) {
            actual_idx = i;
        } else {
            actual_idx = (m_head + i) % m_max_len;
        }
        return m_data[actual_idx];
    }
};

#endif
