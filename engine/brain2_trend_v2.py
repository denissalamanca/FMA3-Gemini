import numpy as np
import pandas as pd
import math
import sys
from pathlib import Path
from collections import deque

FMA2 = Path("/Users/dsalamanca/vs_env/FableMultiAssets2")
sys.path.insert(0, str(FMA2 / "research"))
import core
from brain2_math import EWMMean

class TrendV2SymStepper:
    def __init__(self, symbol_name: str):
        self.symbol_name = symbol_name
        self.LOOKBACKS = (15, 25, 40, 65, 95, 125)
        self.MAX_L = max(self.LOOKBACKS)
        self.K = 1.0
        self.DELTA = 0.15
        self.S0 = 0.15
        self.VOL_SPAN = 20
        self.V0 = 0.085
        self.XAG_SHARE = 0.5
        self.EXEC_HOUR = 5

        self.daily_closes = deque(maxlen=self.MAX_L + 1)
        self.sq_ret_tracker = EWMMean(span=self.VOL_SPAN, min_periods=10)
        
        self.scheduled_pos = 0.0
        self.scheduled_time = None
        self.current_pos = 0.0
        self.held_target = 0.0
        self.last_date = None
        self.last_close = float('nan')
        
    def sign(self, x: float) -> float:
        if x > 0: return 1.0
        if x < 0: return -1.0
        return 0.0

    def step_hour(self, t: pd.Timestamp, close: float, day_valid: bool) -> float:
        current_date = t.date()
        
        # New day detection
        if self.last_date is not None and current_date > self.last_date and day_valid:
            self.daily_closes.append(self.last_close)
            
            # Evaluate daily state using the new daily close
            if len(self.daily_closes) >= 2 and not math.isnan(self.daily_closes[-1]) and not math.isnan(self.daily_closes[-2]):
                ret = (self.daily_closes[-1] / self.daily_closes[-2]) - 1.0
                sq_ret = ret ** 2
                mean_sq_ret = self.sq_ret_tracker.update(sq_ret)
            else:
                mean_sq_ret = self.sq_ret_tracker.update(float('nan'))
                
            sig_d = math.sqrt(mean_sq_ret) if not math.isnan(mean_sq_ret) and mean_sq_ret >= 0 else float('nan')
            ann_vol = sig_d * math.sqrt(252.0) if not math.isnan(sig_d) else float('nan')
            
            s = float('nan')
            max_w = float('nan')
            target = float('nan')
            
            if not math.isnan(sig_d) and sig_d > 0.0:
                legs = []
                for L in self.LOOKBACKS:
                    if len(self.daily_closes) >= L + 1:
                        c_now = self.daily_closes[-1]
                        c_L = self.daily_closes[-(L + 1)]
                        if not math.isnan(c_now) and not math.isnan(c_L):
                            z = (c_now / c_L - 1.0) / (sig_d * math.sqrt(L))
                            legs.append(math.tanh(z / self.K))
                        else:
                            legs.append(float('nan'))
                    else:
                        legs.append(float('nan'))
                
                if not any(math.isnan(leg) for leg in legs):
                    avg_leg = sum(legs) / len(legs)
                    agree = sum(1.0 for leg in legs if self.sign(leg) == self.sign(avg_leg)) / len(legs)
                    s = avg_leg * agree
                    
                    if self.S0 > 0:
                        s = self.sign(s) * max(abs(s) - self.S0, 0.0) / (1.0 - self.S0)
                        
                max_w = self.V0 / ann_vol
                if max_w > 1.0: max_w = 1.0
                if self.symbol_name == "XAGUSD":
                    max_w *= self.XAG_SHARE
                    
                if not math.isnan(s) and not math.isnan(max_w):
                    target = s * max_w
                    if target > 1.0: target = 1.0
                    if target < -1.0: target = -1.0
            
            band = self.DELTA * (max_w if not math.isnan(max_w) else 1.0)
            
            if not math.isnan(target):
                if abs(target - self.held_target) > band:
                    self.held_target = target
                    
            self.scheduled_pos = self.held_target
            self.scheduled_time = pd.Timestamp(self.last_date) + pd.Timedelta(days=1, hours=self.EXEC_HOUR)
            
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
