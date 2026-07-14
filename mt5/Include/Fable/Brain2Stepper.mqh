#ifndef FABLE_BRAIN2STEPPER_MQH
#define FABLE_BRAIN2STEPPER_MQH
//+------------------------------------------------------------------+
//|                                                 Brain2Stepper.mqh |
//|                                   FableMultiAssets3 MQL5 Library |
//+------------------------------------------------------------------+
#property strict

#include "Math.mqh"
#include "CryptoSmart.mqh"
#include "Seasonal.mqh"
#include "MeanRev.mqh"
#include "Intraday.mqh"
#include "CarryBreakout.mqh"
#include "Crisis.mqh"
#include "TrendV2.mqh"
#include "MagXau.mqh"

class CBrain2Stepper {private:
    // CryptoSmart
    int m_CryptoSmart_count;
    string m_CryptoSmart_symbols[3];
    CCryptoSmartSymStepper* m_CryptoSmart_steppers[3];

    // Seasonal
    int m_Seasonal_count;
    string m_Seasonal_symbols[1];
    CSeasonalSymStepper* m_Seasonal_steppers[1];

    // MeanRev
    int m_MeanRev_count;
    string m_MeanRev_symbols[16];
    int m_MeanRev_is_index[16];
    CMeanRevFXStepper* m_MeanRev_steppers_fx[16];
    CMeanRevIndexStepper* m_MeanRev_steppers_index[16];

    // Intraday
    int m_Intraday_count;
    string m_Intraday_symbols[2];
    CIntradaySymStepper* m_Intraday_steppers[2];

    // CarryBreakout
    int m_CarryBreakout_count;
    string m_CarryBreakout_symbols[21];
    CCarryBreakoutSymStepper* m_CarryBreakout_steppers[21];

    // Crisis
    CCrisisStepper* m_Crisis_stepper;

    // TrendV2
    int m_TrendV2_count;
    string m_TrendV2_symbols[5];
    CTrendV2SymStepper* m_TrendV2_steppers[5];

    // MagXau
    int m_MagXau_count;
    string m_MagXau_symbols[1];
    CMagXauSymStepper* m_MagXau_steppers[1];

    double m_cross_cap;
    double m_gold_cap;
    double m_scale;

public:
    CBrain2Stepper() {
        m_scale = 10.0;
        m_cross_cap = 0.5 * m_scale;
        m_gold_cap = 0.18 * m_scale;

        // CryptoSmart
        m_CryptoSmart_count = 3;
        m_CryptoSmart_symbols[0] = "BTCUSD";
        m_CryptoSmart_steppers[0] = new CCryptoSmartSymStepper();
        m_CryptoSmart_symbols[1] = "ETHUSD";
        m_CryptoSmart_steppers[1] = new CCryptoSmartSymStepper();
        m_CryptoSmart_symbols[2] = "SOLUSD";
        m_CryptoSmart_steppers[2] = new CCryptoSmartSymStepper();

        // Seasonal
        m_Seasonal_count = 1;
        m_Seasonal_symbols[0] = "XAUUSD";
        m_Seasonal_steppers[0] = new CSeasonalSymStepper();

        // MeanRev
        m_MeanRev_count = 16;
        m_MeanRev_symbols[0] = "AUDNZD";
        m_MeanRev_steppers_fx[0] = NULL;
        m_MeanRev_steppers_index[0] = NULL;
        m_MeanRev_is_index[0] = 0;
        m_MeanRev_steppers_fx[0] = new CMeanRevFXStepper();
        m_MeanRev_symbols[1] = "EURCHF";
        m_MeanRev_steppers_fx[1] = NULL;
        m_MeanRev_steppers_index[1] = NULL;
        m_MeanRev_is_index[1] = 0;
        m_MeanRev_steppers_fx[1] = new CMeanRevFXStepper();
        m_MeanRev_symbols[2] = "EURGBP";
        m_MeanRev_steppers_fx[2] = NULL;
        m_MeanRev_steppers_index[2] = NULL;
        m_MeanRev_is_index[2] = 0;
        m_MeanRev_steppers_fx[2] = new CMeanRevFXStepper();
        m_MeanRev_symbols[3] = "EURSEK";
        m_MeanRev_steppers_fx[3] = NULL;
        m_MeanRev_steppers_index[3] = NULL;
        m_MeanRev_is_index[3] = 0;
        m_MeanRev_steppers_fx[3] = new CMeanRevFXStepper();
        m_MeanRev_symbols[4] = "EURNOK";
        m_MeanRev_steppers_fx[4] = NULL;
        m_MeanRev_steppers_index[4] = NULL;
        m_MeanRev_is_index[4] = 0;
        m_MeanRev_steppers_fx[4] = new CMeanRevFXStepper();
        m_MeanRev_symbols[5] = "AUDCAD";
        m_MeanRev_steppers_fx[5] = NULL;
        m_MeanRev_steppers_index[5] = NULL;
        m_MeanRev_is_index[5] = 0;
        m_MeanRev_steppers_fx[5] = new CMeanRevFXStepper();
        m_MeanRev_symbols[6] = "NZDCAD";
        m_MeanRev_steppers_fx[6] = NULL;
        m_MeanRev_steppers_index[6] = NULL;
        m_MeanRev_is_index[6] = 0;
        m_MeanRev_steppers_fx[6] = new CMeanRevFXStepper();
        m_MeanRev_symbols[7] = "CADCHF";
        m_MeanRev_steppers_fx[7] = NULL;
        m_MeanRev_steppers_index[7] = NULL;
        m_MeanRev_is_index[7] = 0;
        m_MeanRev_steppers_fx[7] = new CMeanRevFXStepper();
        m_MeanRev_symbols[8] = "EURCAD";
        m_MeanRev_steppers_fx[8] = NULL;
        m_MeanRev_steppers_index[8] = NULL;
        m_MeanRev_is_index[8] = 0;
        m_MeanRev_steppers_fx[8] = new CMeanRevFXStepper();
        m_MeanRev_symbols[9] = "EURNZD";
        m_MeanRev_steppers_fx[9] = NULL;
        m_MeanRev_steppers_index[9] = NULL;
        m_MeanRev_is_index[9] = 0;
        m_MeanRev_steppers_fx[9] = new CMeanRevFXStepper();
        m_MeanRev_symbols[10] = "DAX";
        m_MeanRev_steppers_fx[10] = NULL;
        m_MeanRev_steppers_index[10] = NULL;
        m_MeanRev_is_index[10] = 1;
        m_MeanRev_steppers_index[10] = new CMeanRevIndexStepper();
        m_MeanRev_symbols[11] = "JP225";
        m_MeanRev_steppers_fx[11] = NULL;
        m_MeanRev_steppers_index[11] = NULL;
        m_MeanRev_is_index[11] = 1;
        m_MeanRev_steppers_index[11] = new CMeanRevIndexStepper();
        m_MeanRev_symbols[12] = "UK100";
        m_MeanRev_steppers_fx[12] = NULL;
        m_MeanRev_steppers_index[12] = NULL;
        m_MeanRev_is_index[12] = 1;
        m_MeanRev_steppers_index[12] = new CMeanRevIndexStepper();
        m_MeanRev_symbols[13] = "US30";
        m_MeanRev_steppers_fx[13] = NULL;
        m_MeanRev_steppers_index[13] = NULL;
        m_MeanRev_is_index[13] = 1;
        m_MeanRev_steppers_index[13] = new CMeanRevIndexStepper();
        m_MeanRev_symbols[14] = "USA500";
        m_MeanRev_steppers_fx[14] = NULL;
        m_MeanRev_steppers_index[14] = NULL;
        m_MeanRev_is_index[14] = 1;
        m_MeanRev_steppers_index[14] = new CMeanRevIndexStepper();
        m_MeanRev_symbols[15] = "USTEC";
        m_MeanRev_steppers_fx[15] = NULL;
        m_MeanRev_steppers_index[15] = NULL;
        m_MeanRev_is_index[15] = 1;
        m_MeanRev_steppers_index[15] = new CMeanRevIndexStepper();

        // Intraday
        m_Intraday_count = 2;
        m_Intraday_symbols[0] = "USA500";
        m_Intraday_steppers[0] = new CIntradaySymStepper();
        m_Intraday_symbols[1] = "USTEC";
        m_Intraday_steppers[1] = new CIntradaySymStepper();

        // CarryBreakout
        m_CarryBreakout_count = 21;
        m_CarryBreakout_symbols[0] = "AUDJPY";
        m_CarryBreakout_steppers[0] = new CCarryBreakoutSymStepper();
        m_CarryBreakout_symbols[1] = "CADCHF";
        m_CarryBreakout_steppers[1] = new CCarryBreakoutSymStepper();
        m_CarryBreakout_symbols[2] = "CADJPY";
        m_CarryBreakout_steppers[2] = new CCarryBreakoutSymStepper();
        m_CarryBreakout_symbols[3] = "EURCAD";
        m_CarryBreakout_steppers[3] = new CCarryBreakoutSymStepper();
        m_CarryBreakout_symbols[4] = "EURNZD";
        m_CarryBreakout_steppers[4] = new CCarryBreakoutSymStepper();
        m_CarryBreakout_symbols[5] = "EURUSD";
        m_CarryBreakout_steppers[5] = new CCarryBreakoutSymStepper();
        m_CarryBreakout_symbols[6] = "GBPJPY";
        m_CarryBreakout_steppers[6] = new CCarryBreakoutSymStepper();
        m_CarryBreakout_symbols[7] = "NZDJPY";
        m_CarryBreakout_steppers[7] = new CCarryBreakoutSymStepper();
        m_CarryBreakout_symbols[8] = "USDCHF";
        m_CarryBreakout_steppers[8] = new CCarryBreakoutSymStepper();
        m_CarryBreakout_symbols[9] = "USDJPY";
        m_CarryBreakout_steppers[9] = new CCarryBreakoutSymStepper();
        m_CarryBreakout_symbols[10] = "DAX";
        m_CarryBreakout_steppers[10] = new CCarryBreakoutSymStepper();
        m_CarryBreakout_symbols[11] = "JP225";
        m_CarryBreakout_steppers[11] = new CCarryBreakoutSymStepper();
        m_CarryBreakout_symbols[12] = "UK100";
        m_CarryBreakout_steppers[12] = new CCarryBreakoutSymStepper();
        m_CarryBreakout_symbols[13] = "US30";
        m_CarryBreakout_steppers[13] = new CCarryBreakoutSymStepper();
        m_CarryBreakout_symbols[14] = "USA500";
        m_CarryBreakout_steppers[14] = new CCarryBreakoutSymStepper();
        m_CarryBreakout_symbols[15] = "USTEC";
        m_CarryBreakout_steppers[15] = new CCarryBreakoutSymStepper();
        m_CarryBreakout_symbols[16] = "XAGUSD";
        m_CarryBreakout_steppers[16] = new CCarryBreakoutSymStepper();
        m_CarryBreakout_symbols[17] = "XAUUSD";
        m_CarryBreakout_steppers[17] = new CCarryBreakoutSymStepper();
        m_CarryBreakout_symbols[18] = "XBRUSD";
        m_CarryBreakout_steppers[18] = new CCarryBreakoutSymStepper();
        m_CarryBreakout_symbols[19] = "XNGUSD";
        m_CarryBreakout_steppers[19] = new CCarryBreakoutSymStepper();
        m_CarryBreakout_symbols[20] = "XTIUSD";
        m_CarryBreakout_steppers[20] = new CCarryBreakoutSymStepper();

        // Crisis
        m_Crisis_stepper = new CCrisisStepper();

        // TrendV2
        m_TrendV2_count = 5;
        m_TrendV2_symbols[0] = "XAUUSD";
        m_TrendV2_steppers[0] = new CTrendV2SymStepper("XAUUSD");
        m_TrendV2_symbols[1] = "XAGUSD";
        m_TrendV2_steppers[1] = new CTrendV2SymStepper("XAGUSD");
        m_TrendV2_symbols[2] = "XBRUSD";
        m_TrendV2_steppers[2] = new CTrendV2SymStepper("XBRUSD");
        m_TrendV2_symbols[3] = "XTIUSD";
        m_TrendV2_steppers[3] = new CTrendV2SymStepper("XTIUSD");
        m_TrendV2_symbols[4] = "XNGUSD";
        m_TrendV2_steppers[4] = new CTrendV2SymStepper("XNGUSD");

        // MagXau
        m_MagXau_count = 1;
        m_MagXau_symbols[0] = "XAUUSD";
        m_MagXau_steppers[0] = new CMagXauSymStepper();

    }

    ~CBrain2Stepper() {
        for (int i = 0; i < m_CryptoSmart_count; i++) {
            delete m_CryptoSmart_steppers[i];
        }
        for (int i = 0; i < m_Seasonal_count; i++) {
            delete m_Seasonal_steppers[i];
        }
        for (int i = 0; i < m_MeanRev_count; i++) {
            if (m_MeanRev_steppers_fx[i] != NULL) delete m_MeanRev_steppers_fx[i];
            if (m_MeanRev_steppers_index[i] != NULL) delete m_MeanRev_steppers_index[i];
        }
        for (int i = 0; i < m_Intraday_count; i++) {
            delete m_Intraday_steppers[i];
        }
        for (int i = 0; i < m_CarryBreakout_count; i++) {
            delete m_CarryBreakout_steppers[i];
        }
        delete m_Crisis_stepper;
        for (int i = 0; i < m_TrendV2_count; i++) {
            delete m_TrendV2_steppers[i];
        }
        for (int i = 0; i < m_MagXau_count; i++) {
            delete m_MagXau_steppers[i];
        }
    }

    // Accepts current timestamp, total number of symbols, an array of symbol names, their current close prices, and day validity.
    // Since not all sleeves trade all symbols, we map them efficiently.
    // Note: in a real EA, we would track ALL ticks here, but we'll assume we're stepping hourly for this backtest parity.
    void StepHour(datetime t, int num_symbols, string &sym_names[], double &sym_closes[], bool &sym_has_bar[], bool &sym_day_valid[], double &sym_vols[], double &out_positions[]) {
        // Initialize outputs to 0
        for (int i = 0; i < num_symbols; i++) {
            out_positions[i] = 0.0;
        }

        // Evaluate CryptoSmart
        for (int i = 0; i < m_CryptoSmart_count; i++) {
            string sym = m_CryptoSmart_symbols[i];
            int idx = -1;
            for (int k = 0; k < num_symbols; k++) {
                if (sym_names[k] == sym) { idx = k; break; }
            }
            if (idx >= 0) {
                double c = sym_closes[idx];
                bool has_bar = sym_has_bar[idx];
                double pos = m_CryptoSmart_steppers[i].StepHour(t, c, has_bar, false);
                out_positions[idx] += pos * 1.3;
            }
        }

        // Evaluate Seasonal
        for (int i = 0; i < m_Seasonal_count; i++) {
            string sym = m_Seasonal_symbols[i];
            int idx = -1;
            for (int k = 0; k < num_symbols; k++) {
                if (sym_names[k] == sym) { idx = k; break; }
            }
            if (idx >= 0) {
                double c = sym_closes[idx];
                bool has_bar = sym_has_bar[idx];
                double pos = m_Seasonal_steppers[i].StepHour(t, c);
                out_positions[idx] += pos * 1.7999999999999998;
            }
        }

        // Evaluate MeanRev
        for (int i = 0; i < m_MeanRev_count; i++) {
            string sym = m_MeanRev_symbols[i];
            int idx = -1;
            for (int k = 0; k < num_symbols; k++) {
                if (sym_names[k] == sym) { idx = k; break; }
            }
            if (idx >= 0) {
                double c = sym_closes[idx];
                bool has_bar = sym_has_bar[idx];
                double pos = 0.0;
                if (m_MeanRev_is_index[i]) {
                    pos = m_MeanRev_steppers_index[i].StepHour((long)t, c, has_bar, sym_vols[idx]);
                } else {
                    pos = m_MeanRev_steppers_fx[i].StepHour((long)t, c, has_bar, sym_vols[idx]);
                }
                out_positions[idx] += pos * 1.1;
            }
        }

        // Evaluate Intraday
        for (int i = 0; i < m_Intraday_count; i++) {
            string sym = m_Intraday_symbols[i];
            int idx = -1;
            for (int k = 0; k < num_symbols; k++) {
                if (sym_names[k] == sym) { idx = k; break; }
            }
            if (idx >= 0) {
                double c = sym_closes[idx];
                bool has_bar = sym_has_bar[idx];
                double pos = m_Intraday_steppers[i].StepHour((long)t, c, has_bar);
                out_positions[idx] += pos * 1.6800000000000002;
            }
        }

        // Evaluate CarryBreakout
        for (int i = 0; i < m_CarryBreakout_count; i++) {
            string sym = m_CarryBreakout_symbols[i];
            int idx = -1;
            for (int k = 0; k < num_symbols; k++) {
                if (sym_names[k] == sym) { idx = k; break; }
            }
            if (idx >= 0) {
                double c = sym_closes[idx];
                bool has_bar = sym_has_bar[idx];
                double pos = m_CarryBreakout_steppers[i].StepHour((long)t, c, has_bar);
                out_positions[idx] += pos * 0.9430000000000001; // W_BK (2.05) * weight (0.046) * scale (10.0)
            }
        }

        // Evaluate TrendV2
        for (int i = 0; i < m_TrendV2_count; i++) {
            string sym = m_TrendV2_symbols[i];
            int idx = -1;
            for (int k = 0; k < num_symbols; k++) {
                if (sym_names[k] == sym) { idx = k; break; }
            }
            if (idx >= 0) {
                double c = sym_closes[idx];
                bool has_bar = sym_has_bar[idx];
                double pos = m_TrendV2_steppers[i].StepHour((long)t, c, sym_has_bar[idx], sym_day_valid[idx], false);
                out_positions[idx] += pos * 0.42000000000000004;
            }
        }

        // Evaluate MagXau
        for (int i = 0; i < m_MagXau_count; i++) {
            string sym = m_MagXau_symbols[i];
            int idx = -1;
            for (int k = 0; k < num_symbols; k++) {
                if (sym_names[k] == sym) { idx = k; break; }
            }
            if (idx >= 0) {
                double c = sym_closes[idx];
                bool has_bar = sym_has_bar[idx];
                double pos = m_MagXau_steppers[i].StepHour((long)t, c, sym_day_valid[idx], false);
                out_positions[idx] += pos * 0.5;
            }
        }

        // Evaluate Crisis
        double crisis_closes[10];
        string crisis_syms[10] = {"US30", "USA500", "USTEC", "DAX", "JP225", "UK100", "AUDJPY", "NZDJPY", "CADJPY", "XAUUSD"};
        for (int i=0; i<10; i++) {
            crisis_closes[i] = EMPTY_VALUE;
            for (int k=0; k<num_symbols; k++) {
                if (sym_names[k] == crisis_syms[i]) {
                    crisis_closes[i] = sym_closes[k];
                    break;
                }
            }
        }
        double crisis_pos[4];
        m_Crisis_stepper.StepHour((long)t, crisis_closes, crisis_pos);
        string crisis_out[4] = {"XAUUSD", "AUDJPY", "NZDJPY", "CADJPY"};
        for (int i=0; i<4; i++) {
            for (int k=0; k<num_symbols; k++) {
                if (sym_names[k] == crisis_out[i]) {
                    out_positions[k] += crisis_pos[i] * 1.0;
                    break;
                }
            }
        }

        if (t == 1764972000) { // 2025-12-05 22:00:00
            for (int k=0; k<num_symbols; k++) {
                if (sym_names[k] == "XAUUSD") {
                    PrintFormat("2025-12-05 22:00:00 Pre-cap XAUUSD = %.6f", out_positions[k]);
                }
            }
        }

        // Apply Hard Limits
        MqlDateTime dt;
        TimeToStruct(t, dt);
        bool overnight = (dt.hour >= 21) || (dt.hour < 6);

        for (int k = 0; k < num_symbols; k++) {
            string sym = sym_names[k];
            if (sym == "EURCHF" || sym == "EURSEK" || sym == "EURNOK" || sym == "AUDNZD") {
                if (out_positions[k] > m_cross_cap) out_positions[k] = m_cross_cap;
                if (out_positions[k] < -m_cross_cap) out_positions[k] = -m_cross_cap;
            }
            if (sym == "XAUUSD" && overnight) {
                if (out_positions[k] > m_gold_cap) out_positions[k] = m_gold_cap;
                if (out_positions[k] < -m_gold_cap) out_positions[k] = -m_gold_cap;
            }
        }

        if (t == 1764972000) { // 2025-12-05 22:00:00
            for (int k=0; k<num_symbols; k++) {
                if (sym_names[k] == "XAUUSD") {
                    PrintFormat("2025-12-05 22:00:00 Post-cap XAUUSD = %.6f", out_positions[k]);
                }
            }
        }
    }
};

#endif
