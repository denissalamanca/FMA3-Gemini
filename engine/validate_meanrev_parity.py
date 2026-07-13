import sys
from pathlib import Path
import pandas as pd
import numpy as np
import math

FMA2 = Path("/Users/dsalamanca/vs_env/FableMultiAssets2")
sys.path.insert(0, str(FMA2 / "research"))
import core
from sleeves import meanrev
from brain2_meanrev import MeanRevFXStepper, MeanRevIndexStepper

def export_test_data():
    p = meanrev.PARAMS
    sym_fx = "CADCHF"
    sym_idx = meanrev.INDICES[0]
    
    U = core.universe_frames()
    h_idx = U["ret"].index
    
    px = core.daily_closes([sym_fx, sym_idx])
    vol_d = (core.realized_vol(U["ret"][[sym_fx, sym_idx]], span_days=p["VOL_SPAN"])
             .resample("1D").last().reindex(px.index).ffill())
             
    # Generate Pandas baseline using the sleeve's internal functions
    st_fx = meanrev._fx_states(px[[sym_fx]], p["L"], p["Z_IN"], p["Z_OUT"])
    st_ix = meanrev._idx_states(px[[sym_idx]], vol_d[[sym_idx]], p["D"], p["Z_ENTRY"],
                                p["Z_EXIT"], p["TREND_L"], p["MAX_HOLD"])
    states = pd.concat([st_fx, st_ix], axis=1)
    
    w = p["K"] / vol_d.clip(lower=p["VOL_FLOOR"])
    pos_d = meanrev._freeze_size(states, w).clip(-p["POS_CAP"], p["POS_CAP"])
    
    # Do not apply GROSS_CAP for this component test!
    
    pos_h = core.to_hourly(pos_d, h_idx, lag_hours=p["EXEC_LAG"]).fillna(0.0).astype(float)
    
    # 1. valid dates filter
    daily_idx = pd.date_range(h_idx.min().date(), h_idx.max().date(), freq='D')
    d_close = core.daily_closes([sym_fx, sym_idx]).reindex(daily_idx)
    
    has_data_fx = d_close[[sym_fx]].notna().any(axis=1)
    valid_dates_fx = set(has_data_fx[has_data_fx].index.date)
    
    has_data_idx = d_close[[sym_idx]].notna().any(axis=1)
    valid_dates_idx = set(has_data_idx[has_data_idx].index.date)
    
    closes_fx = U["close"][sym_fx]
    closes_idx = U["close"][sym_idx]
    
    inputs = []
    expected = []
    
    stepper_fx = MeanRevFXStepper()
    stepper_idx = MeanRevIndexStepper()
    
    for t in h_idx:
        c_fx = closes_fx.at[t]
        c_fx_val = float('nan') if pd.isna(c_fx) else float(c_fx)
        dv_fx = t.date() in valid_dates_fx
        
        c_idx = closes_idx.at[t]
        c_idx_val = float('nan') if pd.isna(c_idx) else float(c_idx)
        dv_idx = t.date() in valid_dates_idx
        
        # We need the vol_d from the PREVIOUS day when making a decision at current day.
        # However, `vol_d` index is daily. For t.date(), we can just pass the value.
        vd_fx = vol_d.at[pd.Timestamp(t.date()), sym_fx]
        vd_fx_val = float('nan') if pd.isna(vd_fx) else float(vd_fx)
        
        vd_idx = vol_d.at[pd.Timestamp(t.date()), sym_idx]
        vd_idx_val = float('nan') if pd.isna(vd_idx) else float(vd_idx)
        
        inputs.append({
            "timestamp": int(t.timestamp()),
            "close_fx": c_fx_val,
            "day_valid_fx": 1 if dv_fx else 0,
            "vol_fx": vd_fx_val,
            "close_idx": c_idx_val,
            "day_valid_idx": 1 if dv_idx else 0,
            "vol_idx": vd_idx_val
        })
        
        p_fx = stepper_fx.step_hour(t, c_fx_val, dv_fx, vd_fx_val)
        p_idx = stepper_idx.step_hour(t, c_idx_val, dv_idx, vd_idx_val)
        
        expected.append({
            "timestamp": int(t.timestamp()),
            "actual_pos_fx": round(p_fx, 8),
            "actual_pos_idx": round(p_idx, 8)
        })
        
    df_inputs = pd.DataFrame(inputs)
    df_expected = pd.DataFrame(expected)
    
    out_dir = Path("mt5/test_data")
    out_dir.mkdir(parents=True, exist_ok=True)
    
    df_inputs.to_csv(out_dir / "meanrev_inputs.csv", index=False)
    df_expected.to_csv(out_dir / "meanrev_expected.csv", index=False)
    print(f"Exported {len(inputs)} rows to mt5/test_data/")

    # Parity check
    df_expected.set_index("timestamp", inplace=True)
    pandas_pos_fx = pos_h[sym_fx].values
    pandas_pos_idx = pos_h[sym_idx].values
    
    stepper_pos_fx = df_expected["actual_pos_fx"].values
    stepper_pos_idx = df_expected["actual_pos_idx"].values
    
    diff_fx = np.abs(pandas_pos_fx - stepper_pos_fx).max()
    diff_idx = np.abs(pandas_pos_idx - stepper_pos_idx).max()
    
    print(f"Max diff FX: {diff_fx}")
    print(f"Max diff Index: {diff_idx}")
    
    assert diff_fx < 1e-6, "FX Stepper Parity Failed"
    assert diff_idx < 1e-6, "Index Stepper Parity Failed"
    print("Python Parity OK!")

if __name__ == "__main__":
    export_test_data()
