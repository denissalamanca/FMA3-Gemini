import pandas as pd
import numpy as np
import math
from pathlib import Path
import sys

FMA2 = Path("/Users/dsalamanca/vs_env/FableMultiAssets2")
sys.path.insert(0, str(FMA2 / "research"))
import core
from sleeves.carry_breakout import breakout_book

from brain2_carry_breakout import CarryBreakoutSymStepper

def main():
    sym = "XAUUSD"
    U = core.universe_frames()
    hidx = U["ret"].index
    
    closes = U["close"][sym]
    has_bar = U["has_bar"][sym]
    
    bk_pos = breakout_book()
    bk_pos_sym = bk_pos[sym]
    
    inputs = []
    expected = []
    
    stepper = CarryBreakoutSymStepper()
    
    for i, t in enumerate(hidx):
        c = closes.at[t]
        c_val = float('nan') if pd.isna(c) else float(c)
        hb = bool(has_bar.at[t])
        
        inputs.append({
            "timestamp": int(t.timestamp()),
            "close": c_val,
            "has_bar": 1 if hb else 0
        })
        
        p = stepper.step_hour(t, c_val, hb)
        
        expected.append({
            "timestamp": int(t.timestamp()),
            "target_pos": p
        })
        
    df_inputs = pd.DataFrame(inputs)
    df_expected = pd.DataFrame(expected)
    
    df_expected['pandas_pos'] = bk_pos_sym.values
    diff = np.abs(df_expected['target_pos'] - df_expected['pandas_pos']).max()
    
    print(f"Max Diff with Pandas: {diff:.8f}")
    if diff > 1e-4:
        print("WARNING: Significant divergence from Pandas!")
    
    out_dir = Path("mt5/test_data")
    out_dir.mkdir(parents=True, exist_ok=True)
    df_inputs.to_csv(out_dir / "carry_breakout_inputs.csv", index=False)
    
    # Format target_pos to 8 decimals to ensure exact match with MQL5 string representation
    df_expected['target_pos'] = df_expected['target_pos'].apply(lambda x: f"{x:.8f}")
    df_expected[['timestamp', 'target_pos']].to_csv(out_dir / "carry_breakout_expected.csv", index=False)
    
    print("Exported to mt5/test_data/")

if __name__ == "__main__":
    main()
