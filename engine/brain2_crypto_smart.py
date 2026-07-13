import numpy as np
import pandas as pd
import math
import sys
from pathlib import Path
from collections import deque

FMA2 = Path("/Users/dsalamanca/vs_env/FableMultiAssets2")
sys.path.insert(0, str(FMA2 / "research"))
import core
from brain2_math import EWMStd

class CryptoSmartSymStepper:
    def __init__(self):
        self.L_MOM = 28
        self.Z_LONG = 0.75
        self.Z_SHORT = 0.25
        self.F_EXIT = 0.35
        self.MA_REGIME = 120
        self.VOL_BUDGET = 0.065
        self.CAP = 0.5
        
        self.daily_closes = deque(maxlen=self.MA_REGIME)
        self.vol_tracker = EWMStd(span=30, min_periods=30)
        self.state = 0
        self.scheduled_pos = 0.0
        self.scheduled_time = None
        self.current_pos = 0.0
        self.last_date = None
        self.last_close = float('nan')
        
    def step_hour(self, t: pd.Timestamp, close: float, day_valid: bool) -> float:
        current_date = t.date()
        
        # New day detection
        if self.last_date is not None and current_date > self.last_date and day_valid:
            self.daily_closes.append(self.last_close)
            
            # Evaluate daily state using the new daily close
            if len(self.daily_closes) >= 2 and not math.isnan(self.daily_closes[-1]) and not math.isnan(self.daily_closes[-2]):
                lr = math.log(self.daily_closes[-1]) - math.log(self.daily_closes[-2])
                sig_d = self.vol_tracker.update(lr)
            else:
                sig_d = self.vol_tracker.update(float('nan'))
                
            sig_ann = sig_d * math.sqrt(365.0) if not math.isnan(sig_d) else float('nan')
            
            if len(self.daily_closes) == self.MA_REGIME and not math.isnan(sig_ann) and not math.isnan(self.daily_closes[-1]) and not math.isnan(self.daily_closes[-(self.L_MOM + 1)]):
                valid_closes = [c for c in self.daily_closes if not math.isnan(c)]
                if len(valid_closes) == self.MA_REGIME:
                    ma = sum(self.daily_closes) / self.MA_REGIME
                    above = self.daily_closes[-1] > ma
                else:
                    ma = float('nan')
                    above = False
                
                logp_now = math.log(self.daily_closes[-1])
                logp_L = math.log(self.daily_closes[-(self.L_MOM + 1)]) 
                z = (logp_now - logp_L) / (sig_d * math.sqrt(self.L_MOM))
                w = min(self.CAP, self.VOL_BUDGET / sig_ann)
                
                print(f"INSIDE STEP HOUR z={z}")
                if self.state == 0:
                    if z >= self.Z_LONG: self.state = 1
                    elif z <= -self.Z_SHORT and not above: self.state = -1
                elif self.state == 1:
                    if z < self.F_EXIT * self.Z_LONG: self.state = 0
                    if self.state == 0 and z <= -self.Z_SHORT and not above: self.state = -1
                else:
                    if z > -self.F_EXIT * self.Z_SHORT or above: self.state = 0
                    if self.state == 0 and z >= self.Z_LONG: self.state = 1
                            
                self.scheduled_pos = self.state * w if not math.isnan(ma) else 0.0
            else:
                self.state = 0
                self.scheduled_pos = 0.0
                
            self.scheduled_time = pd.Timestamp(current_date) + pd.Timedelta(hours=8)
            if t >= self.scheduled_time:
                self.current_pos = self.scheduled_pos
                self.scheduled_time = None

        # Track last state
        self.last_date = current_date
        if not math.isnan(close):
            self.last_close = close
            
        # Apply schedule
        if self.scheduled_time is not None and t >= self.scheduled_time:
            self.current_pos = self.scheduled_pos
            self.scheduled_time = None
            
        return self.current_pos

def export_test_data():
    U = core.universe_frames()
    hidx = U["ret"].index
    crypto_syms = ["BTCUSD", "ETHUSD", "SOLUSD"]
    
    # 1. valid crypto dates filter
    daily_idx = pd.date_range(hidx.min().date(), hidx.max().date(), freq='D')
    d_close = core.daily_closes(crypto_syms).reindex(daily_idx)
    has_data = d_close.notna().any(axis=1)
    valid_crypto_dates = set(has_data[has_data].index.date)
    
    # 2. Extract inputs for BTCUSD
    closes = U["close"]["BTCUSD"]
    
    inputs = []
    expected = []
    
    stepper = CryptoSmartSymStepper()
    for t in hidx:
        c = closes.at[t]
        c_val = float('nan') if pd.isna(c) else float(c)
        day_valid = t.date() in valid_crypto_dates
        
        inputs.append({
            "timestamp": int(t.timestamp()),
            "close": c_val,
            "day_valid": 1 if day_valid else 0
        })
        
        p = stepper.step_hour(t, c_val, day_valid)
        expected.append({
            "timestamp": int(t.timestamp()),
            "target_pos": p
        })
        
    df_inputs = pd.DataFrame(inputs)
    df_expected = pd.DataFrame(expected)
    
    out_dir = Path("mt5/test_data")
    out_dir.mkdir(parents=True, exist_ok=True)
    
    df_inputs.to_csv(out_dir / "crypto_smart_inputs.csv", index=False)
    df_expected.to_csv(out_dir / "crypto_smart_expected.csv", index=False)
    
    print(f"Exported {len(inputs)} rows to mt5/test_data/")

if __name__ == "__main__":
    export_test_data()
