import pandas as pd
import numpy as np
import sys
from pathlib import Path
import math

FMA2 = Path("/Users/dsalamanca/vs_env/FableMultiAssets2")
sys.path.insert(0, str(FMA2 / "research"))
import core

from brain2_intraday import IntradaySymStepper

def main():
    U = core.universe_frames()
    hidx = U["ret"].index
    sym = "USA500"
    
    closes = U["close"][sym]
    hasb = U["has_bar"][sym]
    
    sys.path.insert(0, str(FMA2 / "research/sleeves"))
    from intraday import make_positions
    
    pos_df = make_positions(symbols=(sym,))
    expected_pos = pos_df[sym]
    
    stepper = IntradaySymStepper()
    inputs = []
    actual = []
    
    for t in hidx:
        c_val = float(closes.at[t])
        hb_val = bool(hasb.at[t])
        
        inputs.append({
            "timestamp": int(t.timestamp()),
            "close": c_val,
            "has_bar": 1 if hb_val else 0
        })
        
        p = stepper.step_hour(t, c_val, hb_val)
        actual.append(p)
        
    actual_pos = pd.Series(actual, index=hidx)
    diff = np.abs(expected_pos.fillna(0.0) - actual_pos.fillna(0.0)).max()
    print(f"Parity check for {sym}: max diff = {diff:.2e}")
    if diff > 1e-6:
        print("PARITY FAILED!")
        mask = np.abs(expected_pos.fillna(0.0) - actual_pos.fillna(0.0)) > 1e-6
        print(pd.DataFrame({'expected': expected_pos[mask], 'actual': actual_pos[mask]}).head(20))
        sys.exit(1)
    else:
        print("PARITY PASSED!")
        
    df_inputs = pd.DataFrame(inputs)
    expected_out = []
    for t, p in zip(hidx, actual):
        expected_out.append({
            "timestamp": int(t.timestamp()),
            "actual_pos": round(p, 8)
        })
    df_expected = pd.DataFrame(expected_out)
    
    out_dir = Path("../mt5/test_data")
    out_dir.mkdir(parents=True, exist_ok=True)
    df_inputs.to_csv(out_dir / "intraday_inputs.csv", index=False)
    df_expected.to_csv(out_dir / "intraday_expected.csv", index=False)
    print("Exported data for MT5 tests.")

if __name__ == "__main__":
    main()
