import numpy as np
import pandas as pd
import sys
from pathlib import Path

FMA2 = Path("/Users/dsalamanca/vs_env/FableMultiAssets2")
sys.path.insert(0, str(FMA2 / "research"))
import core
from sleeves.trend_v2 import make_positions

from brain2_trend_v2 import TrendV2SymStepper

def export_and_validate_trend_v2():
    print("Running Pandas baseline...")
    pos_df = make_positions()
    
    U = core.universe_frames()
    hidx = U["ret"].index
    
    syms = ["XAUUSD", "XAGUSD", "XBRUSD", "XTIUSD", "XNGUSD"]
    
    # valid dates filter
    daily_idx = pd.date_range(hidx.min().date(), hidx.max().date(), freq='D')
    d_close = core.daily_closes(syms).reindex(daily_idx)
    has_data = d_close.notna().any(axis=1)
    valid_dates = set(has_data[has_data].index.date)
    
    closes = U["close"]
    
    # We will test XAGUSD to exercise XAG_SHARE and general logic
    test_sym = "XAGUSD"
    
    inputs = []
    expected = []
    
    stepper = TrendV2SymStepper(test_sym)
    for t in hidx:
        c = closes.at[t, test_sym]
        c_val = float('nan') if pd.isna(c) else float(c)
        day_valid = t.date() in valid_dates
        
        inputs.append({
            "timestamp": int(t.timestamp()),
            "close": c_val,
            "day_valid": 1 if day_valid else 0
        })
        
        p = stepper.step_hour(t, c_val, day_valid)
        expected.append({
            "timestamp": int(t.timestamp()),
            "actual_pos": round(p, 8)
        })
        
    df_expected = pd.DataFrame(expected)
    df_expected.rename(columns={"actual_pos": "target_pos"}, inplace=True)
    
    out_dir = Path("../mt5/test_data")
    out_dir.mkdir(parents=True, exist_ok=True)
    
    pd.DataFrame(inputs).to_csv(out_dir / "trend_v2_inputs.csv", index=False)
    df_expected.to_csv(out_dir / "trend_v2_expected.csv", index=False)
    print(f"Exported to {out_dir}")
    
    # Validate parity
    actual_series = []
    stepper2 = TrendV2SymStepper(test_sym)
    for t in hidx:
        c = closes.at[t, test_sym]
        c_val = float('nan') if pd.isna(c) else float(c)
        day_valid = t.date() in valid_dates
        p = stepper2.step_hour(t, c_val, day_valid)
        actual_series.append(p)
        
    actual_pos = pd.Series(actual_series, index=hidx)
    target_pos = pos_df[test_sym]
    
    diff = (actual_pos - target_pos).abs()
    max_diff = diff.max()
    print(f"Max Diff {test_sym}: {max_diff:.8f}")
    
    if max_diff > 1e-6:
        print("MISMATCH FOUND!")
        bad_idx = diff[diff > 1e-6].index
        for bi in bad_idx[:10]:
            print(f"Mismatch at {bi}: Stepper={actual_pos.loc[bi]:.6f}, Pandas={target_pos.loc[bi]:.6f}")
    else:
        print("PARITY VALIDATED!")

if __name__ == "__main__":
    export_and_validate_trend_v2()
