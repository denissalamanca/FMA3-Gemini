import sys
import os
from pathlib import Path
FMA2 = Path("/Users/dsalamanca/vs_env/FableMultiAssets2")
sys.path.insert(0, str(FMA2 / "research"))

import pandas as pd
from pathlib import Path
from brain2_stepper import SeasonalSymStepper, SymbolData
import core
import math

def generate_expected():
    U = core.universe_frames()
    idx = U["ret"].index
    c_xau = U["close"]["XAUUSD"]
    
    sym = SymbolData("XAUUSD")
    stepper = SeasonalSymStepper(sym)
    
    out = []
    
    for t in idx:
        c = c_xau.at[t]
        c_val = float('nan') if pd.isna(c) else float(c)
        sym.update_tick(t, c_val, True)
        pos = stepper.step_hour(t)
        
        out.append({
            'timestamp': int(t.timestamp()),
            'target_pos': pos
        })
        
    df_out = pd.DataFrame(out)
    out_dir = Path("mt5/test_data")
    out_dir.mkdir(parents=True, exist_ok=True)
    df_out.to_csv(out_dir / "seasonal_expected.csv", index=False)
    
    df_in = pd.DataFrame({
        'timestamp': df_out['timestamp'],
        'close': U["close"]["XAUUSD"].values
    })
    df_in['close'] = df_in['close'].fillna("nan")
    df_in.to_csv(out_dir / "seasonal_inputs.csv", index=False)
    print("Exported expected and inputs!")

def validate():
    expected_file = Path("mt5/test_data/seasonal_expected.csv")
    actual_file = Path("/Users/dsalamanca/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/users/crossover/AppData/Roaming/MetaQuotes/Terminal/Common/Files/seasonal_actual.csv")
    
    if not expected_file.exists() or not actual_file.exists():
        print("Missing files")
        return
        
    df_expected = pd.read_csv(expected_file)
    df_actual = pd.read_csv(actual_file)
    
    df = pd.merge(df_expected, df_actual, on="timestamp", how="inner")
    
    expected_rounded = df["target_pos"].round(8)
    actual_rounded = df["actual_pos"].round(8)
    
    diff = (expected_rounded - actual_rounded).abs()
    max_diff = diff.max()
    
    print(f"Max Absolute Diff: {max_diff:.4e}")
    if max_diff < 1e-10:
        print("PERFECT PARITY ACHIEVED!")
    else:
        print("PARITY FAILED!")
        diffs = df[diff > 1e-10]
        print(diffs.head())

if __name__ == "__main__":
    import sys
    if len(sys.argv) > 1 and sys.argv[1] == "--validate":
        validate()
    else:
        generate_expected()
