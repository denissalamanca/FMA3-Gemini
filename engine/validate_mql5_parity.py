import pandas as pd
from pathlib import Path

def validate():
    expected_file = Path("mt5/test_data/crypto_smart_expected.csv")
    actual_file = Path("/Users/dsalamanca/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/users/crossover/AppData/Roaming/MetaQuotes/Terminal/Common/Files/crypto_smart_actual.csv")
    
    if not expected_file.exists() or not actual_file.exists():
        print(f"Error: Could not find one or both test files.")
        print(f"Expected file exists: {expected_file.exists()}")
        print(f"Actual file exists:   {actual_file.exists()}")
        return
        
    df_expected = pd.read_csv(expected_file)
    df_actual = pd.read_csv(actual_file)
    
    df = pd.merge(df_expected, df_actual, on="timestamp", how="inner")
    diff = (df["target_pos"] - df["actual_pos"]).abs()
    max_diff = diff.max()
    
    print(f"Rows compared: {len(df)}")
    print(f"Max Absolute Diff: {max_diff:.4e}")
    
    if max_diff < 1e-14:
        print("PARITY ACHIEVED! (< 1e-14)")
    else:
        print("PARITY FAILED! Difference is too large.")
        print("\nTop 5 differences:")
        bad = df.loc[diff.nlargest(5).index]
        for _, row in bad.iterrows():
            d = abs(row['target_pos'] - row['actual_pos'])
            print(f"TS: {int(row['timestamp'])} | Expected: {row['target_pos']} | Actual: {row['actual_pos']} | Diff: {d:.4e}")

if __name__ == "__main__":
    validate()
