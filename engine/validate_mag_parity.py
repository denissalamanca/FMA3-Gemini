import pandas as pd
import numpy as np
import sys
from pathlib import Path

FMA2 = Path("/Users/dsalamanca/vs_env/FableMultiAssets2")
sys.path.insert(0, str(FMA2))
sys.path.insert(0, str(FMA2 / "research"))
import core
from ext_import.mag_xau import make_positions

from brain2_mag import MagXauSymStepper

def export_test_data():
    print("Loading Pandas positions...")
    df_pandas = make_positions()
    print("Pandas positions loaded.")
    
    # Run stepper
    U = core.universe_frames()
    hidx = U["ret"].index
    
    # 1. Valid XAU dates filter
    # Load exactly what mag_xau.py uses to determine valid daily closes
    from ext_import.mag_xau import _daily_mid
    raw_daily = _daily_mid("XAUUSD")
    valid_xau_dates = set(raw_daily.index.date)
    
    # Precompute daily closes to ensure exact match with what _daily_mid gets
    daily_closes_dict = {d.date(): c for d, c in raw_daily.items()}
    
    closes = U["close"]["XAUUSD"]
    
    inputs = []
    expected = []
    
    stepper = MagXauSymStepper()
    
    mismatch_count = 0
    first_mismatch = True
    
    for t in hidx:
        c = closes.at[t]
        c_val = float('nan') if pd.isna(c) else float(c)
        day_valid = t.date() in valid_xau_dates
        
        inputs.append({
            "timestamp": int(t.timestamp()),
            "close": c_val,
            "day_valid": 1 if day_valid else 0
        })
        
        p = stepper.step_hour(t, c_val, day_valid)
        
        # Compare to pandas output
        p_pandas = float(df_pandas.at[t, "XAUUSD"]) if t in df_pandas.index else 0.0
        
        if abs(p - p_pandas) > 1e-6:
            if first_mismatch:
                print(f"First mismatch at {t}: stepper={p}, pandas={p_pandas}")
                first_mismatch = False
            mismatch_count += 1
            
        expected.append({
            "timestamp": int(t.timestamp()),
            "target_pos": p
        })
        
    df_inputs = pd.DataFrame(inputs)
    df_expected = pd.DataFrame(expected)
    
    out_dir = Path("mt5/test_data")
    out_dir.mkdir(parents=True, exist_ok=True)
    
    df_inputs.to_csv(out_dir / "mag_inputs.csv", index=False)
    df_expected.to_csv(out_dir / "mag_expected.csv", index=False)
    
    print(f"Exported {len(inputs)} rows to mt5/test_data/")
    print(f"Parity Mismatches vs Pandas: {mismatch_count}")
    if mismatch_count == 0:
        print("PERFECT PARITY with Pandas DataFrame!")
    else:
        print("WARNING: Parity mismatches found!")

if __name__ == "__main__":
    export_test_data()
