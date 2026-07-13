import sys
from pathlib import Path
import json

base = Path("/Users/dsalamanca/vs_env/FableMultiAssets2/research/outputs")
files = {
    "CryptoSmart": "crypto_smart_pos.parquet",
    "Seasonal": "seasonal_pos.parquet",
    "MeanRev": "meanrev_pos.parquet",
    "Intraday": "intraday_pos.parquet",
    "CarryBreakout": "carry_breakout_pos.parquet",
    "Crisis": "crisis_pos.parquet",
    "TrendV2": "trend_v2_pos.parquet",
    "MagXau": "mag_xau_pos.parquet"
}

import pandas as pd
res = {}
for name, f in files.items():
    if (base / f).exists():
        df = pd.read_parquet(base / f)
        res[name] = list(df.columns)

V2_CAPS = {"MeanRev": 0.11, "CarryBreakout": 0.046, "Seasonal": 0.18,
           "Intraday": 0.168, "Crisis": 0.10, "TrendV2": 0.042,
           "CryptoSmart": 0.13}
MAG_W = 0.05
SCALE = 10.0

weights = {k: v * SCALE for k, v in V2_CAPS.items()}
weights["MagXau"] = MAG_W * SCALE

# MQL5 Header Template
lines = [
    "//+------------------------------------------------------------------+",
    "//|                                                 Brain2Stepper.mqh |",
    "//|                                   FableMultiAssets3 MQL5 Library |",
    "//+------------------------------------------------------------------+",
    "#property strict",
    "",
    "#include \"Math.mqh\"",
    "#include \"CryptoSmart.mqh\"",
    "#include \"Seasonal.mqh\"",
    "#include \"MeanRev.mqh\"",
    "#include \"Intraday.mqh\"",
    "#include \"CarryBreakout.mqh\"",
    "#include \"Crisis.mqh\"",
    "#include \"TrendV2.mqh\"",
    "#include \"MagXau.mqh\"",
    "",
    "class CBrain2Stepper {"
    "private:",
]

# Declare instances
for sleeve, symbols in res.items():
    if sleeve == "MeanRev":
        lines.append(f"    // {sleeve}")
        lines.append(f"    int m_{sleeve}_count;")
        lines.append(f"    string m_{sleeve}_symbols[{len(symbols)}];")
        lines.append(f"    int m_{sleeve}_is_index[{len(symbols)}];")
        lines.append(f"    CMeanRevFXStepper* m_{sleeve}_steppers_fx[{len(symbols)}];")
        lines.append(f"    CMeanRevIndexStepper* m_{sleeve}_steppers_index[{len(symbols)}];")
        lines.append("")
    elif sleeve == "Crisis":
        lines.append(f"    // {sleeve}")
        lines.append(f"    CCrisisStepper* m_Crisis_stepper;")
        lines.append("")
    else:
        lines.append(f"    // {sleeve}")
        lines.append(f"    int m_{sleeve}_count;")
        lines.append(f"    string m_{sleeve}_symbols[{len(symbols)}];")
        lines.append(f"    C{sleeve}SymStepper* m_{sleeve}_steppers[{len(symbols)}];")
        lines.append("")

lines.extend([
    "    double m_cross_cap;",
    "    double m_gold_cap;",
    "    double m_scale;",
    "",
    "public:",
    "    CBrain2Stepper() {",
    "        m_scale = 10.0;",
    "        m_cross_cap = 0.5 * m_scale;",
    f"        m_gold_cap = {V2_CAPS['Seasonal']} * m_scale;",
    ""
])

# Initialize instances
for sleeve, symbols in res.items():
    if sleeve == "MeanRev":
        lines.append(f"        // {sleeve}")
        lines.append(f"        m_{sleeve}_count = {len(symbols)};")
        for i, sym in enumerate(symbols):
            lines.append(f"        m_{sleeve}_symbols[{i}] = \"{sym}\";")
            lines.append(f"        m_{sleeve}_steppers_fx[{i}] = NULL;")
            lines.append(f"        m_{sleeve}_steppers_index[{i}] = NULL;")
            if sym in ["DAX", "JP225", "UK100", "US30", "USA500", "USTEC"]:
                lines.append(f"        m_{sleeve}_is_index[{i}] = 1;")
                lines.append(f"        m_{sleeve}_steppers_index[{i}] = new CMeanRevIndexStepper();")
            else:
                lines.append(f"        m_{sleeve}_is_index[{i}] = 0;")
                lines.append(f"        m_{sleeve}_steppers_fx[{i}] = new CMeanRevFXStepper();")
        lines.append("")
    elif sleeve == "Crisis":
        lines.append(f"        // {sleeve}")
        lines.append(f"        m_Crisis_stepper = new CCrisisStepper();")
        lines.append("")
    else:
        lines.append(f"        // {sleeve}")
        lines.append(f"        m_{sleeve}_count = {len(symbols)};")
        for i, sym in enumerate(symbols):
            lines.append(f"        m_{sleeve}_symbols[{i}] = \"{sym}\";")
            if sleeve in ["TrendV2"]:
                lines.append(f"        m_{sleeve}_steppers[{i}] = new C{sleeve}SymStepper(\"{sym}\");")
            else:
                lines.append(f"        m_{sleeve}_steppers[{i}] = new C{sleeve}SymStepper();")
        lines.append("")

lines.extend([
    "    }",
    "",
    "    ~CBrain2Stepper() {"
])

for sleeve in res.keys():
    if sleeve == "MeanRev":
        lines.append(f"        for (int i = 0; i < m_{sleeve}_count; i++) {{")
        lines.append(f"            if (m_{sleeve}_steppers_fx[i] != NULL) delete m_{sleeve}_steppers_fx[i];")
        lines.append(f"            if (m_{sleeve}_steppers_index[i] != NULL) delete m_{sleeve}_steppers_index[i];")
        lines.append("        }")
    elif sleeve == "Crisis":
        lines.append("        delete m_Crisis_stepper;")
    else:
        lines.append(f"        for (int i = 0; i < m_{sleeve}_count; i++) {{")
        lines.append(f"            delete m_{sleeve}_steppers[i];")
        lines.append("        }")

lines.extend([
    "    }",
    ""
])

# StepTick definition
lines.extend([
    "    // Accepts current timestamp, total number of symbols, an array of symbol names, their current close prices, and day validity.",
    "    // Since not all sleeves trade all symbols, we map them efficiently.",
    "    // Note: in a real EA, we would track ALL ticks here, but we'll assume we're stepping hourly for this backtest parity.",
    "    void StepHour(datetime t, int num_symbols, string &sym_names[], double &sym_closes[], bool &sym_has_bar[], double &sym_vols[], double &out_positions[]) {",
    "        // Initialize outputs to 0",
    "        for (int i = 0; i < num_symbols; i++) {",
    "            out_positions[i] = 0.0;",
    "        }",
    ""
])

for sleeve, symbols in res.items():
    if sleeve == "Crisis":
        continue
    lines.append(f"        // Evaluate {sleeve}")
    lines.append(f"        for (int i = 0; i < m_{sleeve}_count; i++) {{")
    lines.append(f"            string sym = m_{sleeve}_symbols[i];")
    lines.append("            int idx = -1;")
    lines.append("            for (int k = 0; k < num_symbols; k++) {")
    lines.append("                if (sym_names[k] == sym) { idx = k; break; }")
    lines.append("            }")
    lines.append("            if (idx >= 0) {")
    lines.append("                double c = sym_closes[idx];")
    lines.append("                bool has_bar = sym_has_bar[idx];")
    
    # Sleeve specific call parameters
    if sleeve == "CryptoSmart":
        lines.append("                double pos = m_CryptoSmart_steppers[i].StepHour(t, c, has_bar, false);")
    elif sleeve == "Seasonal":
        lines.append("                double pos = m_Seasonal_steppers[i].StepHour(t, c);")
    elif sleeve == "MeanRev":
        lines.append("                double pos = 0.0;")
        lines.append(f"                if (m_{sleeve}_is_index[i]) {{")
        lines.append(f"                    pos = m_{sleeve}_steppers_index[i].StepHour((long)t, c, has_bar, sym_vols[idx]);")
        lines.append("                } else {")
        lines.append(f"                    pos = m_{sleeve}_steppers_fx[i].StepHour((long)t, c, has_bar, sym_vols[idx]);")
        lines.append("                }")
    elif sleeve == "Intraday":
        lines.append("                double pos = m_Intraday_steppers[i].StepHour((long)t, c, has_bar);")
    elif sleeve == "CarryBreakout":
        lines.append("                double pos = m_CarryBreakout_steppers[i].StepHour((long)t, c, has_bar);")
    elif sleeve == "TrendV2":
        lines.append("                double pos = m_TrendV2_steppers[i].StepHour((long)t, c, has_bar, false);")
    elif sleeve == "MagXau":
        lines.append("                double pos = m_MagXau_steppers[i].StepHour((long)t, c, has_bar, false);")
        
    if sleeve != "Crisis":
        lines.append(f"                out_positions[idx] += pos * {weights[sleeve]};")
    lines.append("            }")
    lines.append("        }")
    lines.append("")

lines.extend([
    "        // Evaluate Crisis",
    "        double crisis_closes[10];",
    "        string crisis_syms[10] = {\"US30\", \"USA500\", \"USTEC\", \"DAX\", \"JP225\", \"UK100\", \"AUDJPY\", \"NZDJPY\", \"CADJPY\", \"XAUUSD\"};",
    "        for (int i=0; i<10; i++) {",
    "            crisis_closes[i] = EMPTY_VALUE;",
    "            for (int k=0; k<num_symbols; k++) {",
    "                if (sym_names[k] == crisis_syms[i]) {",
    "                    crisis_closes[i] = sym_closes[k];",
    "                    break;",
    "                }",
    "            }",
    "        }",
    "        double crisis_pos[4];",
    "        m_Crisis_stepper.StepHour((long)t, crisis_closes, crisis_pos);",
    "        string crisis_out[4] = {\"XAUUSD\", \"AUDJPY\", \"NZDJPY\", \"CADJPY\"};",
    "        for (int i=0; i<4; i++) {",
    "            for (int k=0; k<num_symbols; k++) {",
    "                if (sym_names[k] == crisis_out[i]) {",
    "                    out_positions[k] += crisis_pos[i] * " + str(weights["Crisis"]) + ";",
    "                    break;",
    "                }",
    "            }",
    "        }",
    ""
])

# Apply hard limits
lines.extend([
    "        // Apply Hard Limits",
    "        MqlDateTime dt;",
    "        TimeToStruct(t, dt);",
    "        bool overnight = (dt.hour >= 21) || (dt.hour < 6);",
    "",
    "        for (int k = 0; k < num_symbols; k++) {",
    "            string sym = sym_names[k];",
    "            if (sym == \"EURCHF\" || sym == \"EURSEK\" || sym == \"EURNOK\" || sym == \"AUDNZD\") {",
    "                if (out_positions[k] > m_cross_cap) out_positions[k] = m_cross_cap;",
    "                if (out_positions[k] < -m_cross_cap) out_positions[k] = -m_cross_cap;",
    "            }",
    "            if (sym == \"XAUUSD\" && overnight) {",
    "                if (out_positions[k] > m_gold_cap) out_positions[k] = m_gold_cap;",
    "                if (out_positions[k] < -m_gold_cap) out_positions[k] = -m_gold_cap;",
    "            }",
    "        }",
    "    }",
    "};"
])

with open("mt5/Include/Fable/Brain2Stepper.mqh", "w") as f:
    f.write("\n".join(lines) + "\n")
print("Generated Brain2Stepper.mqh")
