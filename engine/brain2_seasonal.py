import numpy as np
import pandas as pd
import math
import sys
from pathlib import Path

FMA2 = Path("/Users/dsalamanca/vs_env/FableMultiAssets2")
sys.path.insert(0, str(FMA2 / "research"))
import core
from brain2_math import EWMMean

class SeasonalSymStepper:
    def __init__(self):
        self.entry_hour = 23
        self.end_hour = 6
        self.kappa = 0.15
        self.vol_floor = 0.05
        self.span_days = 30
        
        self.var_tracker = EWMMean(span=self.span_days * 24.0, min_periods=0)
        self.last_close = float('nan')
        
    def step_hour(self, t: pd.Timestamp, close: float) -> float:
        h = t.hour
        
        if not math.isnan(self.last_close) and not math.isnan(close):
            ret = (close / self.last_close) - 1.0
            ret_sq = ret * ret
            var = self.var_tracker.update(ret_sq)
        else:
            # U["ret"] in Pandas does .pct_change().fillna(0.0), so first row is 0.0!
            var = self.var_tracker.update(0.0)
            
        if not math.isnan(close):
            self.last_close = close
            
        if not math.isnan(var):
            vol = math.sqrt(var * 24.0 * 365.0)
            vol = max(vol, self.vol_floor)
            w = min(1.0, self.kappa / vol)
        else:
            w = 0.0
            
        next_t = t + pd.Timedelta(hours=1)
        next_h = next_t.hour
        
        if next_h == self.entry_hour or next_h < self.end_hour:
            return w
        else:
            return 0.0

def test_parity():
    df_pandas = pd.read_parquet(FMA2 / "research/outputs/seasonal_pos.parquet")
    U = core.universe_frames()
    hidx = U["ret"].index
    
    closes = U["close"]["XAUUSD"]
    stepper = SeasonalSymStepper()
    my_pos = []
    
    for t in hidx:
        c = closes.at[t]
        p = stepper.step_hour(t, c)
        my_pos.append(p)
        
    df_mine = pd.DataFrame(my_pos, index=hidx, columns=["XAUUSD"])
    diff = (df_pandas - df_mine).abs().max().max()
    print(f"Max Diff: {diff:.2e}")
    if diff > 1e-6:
        max_diff = (df_pandas["XAUUSD"] - df_mine["XAUUSD"]).abs().max()
        print(f"diff: {max_diff:.2e}")
        assert False, "Parity failed"
    print("PASS!")

if __name__ == "__main__":
    test_parity()
