import sys
from pathlib import Path
import pandas as pd
import numpy as np

FMA2 = Path("/Users/dsalamanca/vs_env/FableMultiAssets2")
sys.path.insert(0, str(FMA2 / "research"))
import core

sys.path.insert(0, str(FMA2 / "research/sleeves"))
import crisis

from brain2_crisis import CrisisStepper, ALL_INSTRUMENTS, SYMS

def export_test_data():
    U = core.universe_frames()
    hidx = U["ret"].index
    
    # Get pandas dataframe output
    expected_df = crisis.make_positions()
    
    # Valid day filter
    dcA = core.daily_closes(core.ALL)
    dcA = dcA[dcA.index.dayofweek < 5]
    valid_dates = set(dcA.index.date)
    
    stepper = CrisisStepper()
    inputs = []
    actuals = []
    
    for t in hidx:
        c_dict = {}
        day_valid = t.date() in valid_dates
        for s in ALL_INSTRUMENTS:
            val = U["close"][s].at[t]
            c_dict[s] = float('nan') if pd.isna(val) else float(val)
            
        row_input = {"timestamp": int(t.timestamp()), "day_valid": 1 if day_valid else 0}
        for s in ALL_INSTRUMENTS:
            row_input[f"close_{s}"] = c_dict[s]
        inputs.append(row_input)
            
        pos = stepper.step_hour(t, c_dict)
        
        row_actual = {"timestamp": int(t.timestamp())}
        for s in SYMS:
            row_actual[f"actual_{s}"] = pos[s]
            
        actuals.append(row_actual)
        
    df_inputs = pd.DataFrame(inputs)
    df_actuals = pd.DataFrame(actuals)
    
    # Verify parity
    diffs = 0
    for s in SYMS:
        expected_series = expected_df[s].reindex(hidx).fillna(0.0)
        actual_series = df_actuals[f"actual_{s}"].values
        
        diff = np.abs(expected_series - actual_series)
        max_diff = diff.max()
        print(f"{s} Max Diff: {max_diff:.8f}")
        if max_diff > 1e-6:
            print(f"Parity failed for {s}!")
            diffs += 1
            if s == "XAUUSD":
                idx = diff.argmax()
                print("Mismatch context:")
                for i in range(idx-24, idx+25):
                    if i >= 0 and i < len(expected_series):
                        dt = pd.to_datetime(df_actuals["timestamp"].iloc[i], unit='s')
                        print(f"  {dt}: Exp {expected_series.iloc[i]:.6f}, Act {actual_series[i]:.6f}")


            
    if diffs == 0:
        print("PYTHON PARITY OK")
        
    out_dir = Path("mt5/test_data")
    out_dir.mkdir(parents=True, exist_ok=True)
    
    df_inputs.to_csv(out_dir / "crisis_inputs.csv", index=False)
    
    # For MT5 tests, we expect the output to be compared to expected pandas
    expected_output = []
    for t in hidx:
        row = {"timestamp": int(t.timestamp())}
        for s in SYMS:
            row[f"expected_{s}"] = round(float(expected_df[s].at[t]), 8)
        expected_output.append(row)
        
    pd.DataFrame(expected_output).to_csv(out_dir / "crisis_expected.csv", index=False)
    print(f"Exported to mt5/test_data/")

if __name__ == "__main__":
    export_test_data()
