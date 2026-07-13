import pandas as pd
from pathlib import Path

def validate():
    expected_file = Path("mt5/test_data/crypto_smart_expected.csv")
    actual_file = Path("/Users/dsalamanca/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/users/crossover/AppData/Roaming/MetaQuotes/Terminal/Common/Files/crypto_smart_actual.csv")
        
    df_expected = pd.read_csv(expected_file)
    df_actual = pd.read_csv(actual_file)
    
    df = pd.merge(df_expected, df_actual, on="timestamp", how="inner")
    
    # Round expected to 8 decimals to match DoubleToString(pos, 8)
    expected_rounded = df["target_pos"].round(8)
    actual_rounded = df["actual_pos"].round(8)
    
    diff = (expected_rounded - actual_rounded).abs()
    max_diff = diff.max()
    
    print(f"Max Absolute Diff after 8-decimal rounding: {max_diff:.4e}")
    if max_diff < 1e-10:
        print("PERFECT PARITY ACHIEVED!")

if __name__ == "__main__":
    validate()
