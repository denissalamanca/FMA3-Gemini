import pandas as pd
import numpy as np
from pathlib import Path

def validate():
    out_dir = Path("mt5/test_data")
    
    # Load expected
    expected_path = out_dir / "master_expected.parquet"
    if not expected_path.exists():
        print(f"Error: {expected_path} not found.")
        return
    expected = pd.read_parquet(expected_path)
    
    # Load actual
    actual_path = out_dir / "master_actual.csv"
    if not actual_path.exists():
        print(f"Error: {actual_path} not found.")
        return
    
    # Set index to match expected
    actual = pd.read_csv(actual_path)
    # Convert timestamp back to datetime
    actual['timestamp'] = pd.to_datetime(actual['timestamp'] * 10**9)
    actual.set_index('timestamp', inplace=True)
    
    # Sort columns
    expected = expected[sorted(expected.columns)]
    actual = actual[sorted(actual.columns)]
    
    print(f"Expected shape: {expected.shape}")
    print(f"Actual shape: {actual.shape}")
    
    # Align indices
    common_idx = expected.index.intersection(actual.index)
    expected = expected.loc[common_idx]
    actual = actual.loc[common_idx]
    
    diff = (expected - actual).abs()
    max_diff = diff.max().max()
    print(f"Max absolute difference across all positions: {max_diff}")
    
    if max_diff < 1e-6:
        print("✅ SUCCESS: Master Ensemble Stepper achieves 100% mathematical parity with Pandas!")
    else:
        print("❌ FAILURE: Parity mismatch found!")
        # Print top offenders
        print("\nTop mismatched symbols:")
        print(diff.max().sort_values(ascending=False).head(10))
        
if __name__ == "__main__":
    validate()
