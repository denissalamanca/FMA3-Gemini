import numpy as np
import pandas as pd
import math
import sys
from pathlib import Path
from collections import deque

from brain2_math import EWMMean

class CarryBreakoutSymStepper:
    def __init__(self):
        self.N_FAST = 20
        self.N_SLOW = 40
        self.EXIT_RATIO = 0.4
        self.M_ATR = 3.0
        self.RISK_PER_POS = 0.02
        self.VOL_FLOOR = 0.05
        self.ATR_DAYS = 20
        self.VOL_SPAN_DAYS = 30
        
        self.n_fast_h = int(self.N_FAST * 24)
        self.x_fast_days = max(5, int(round(self.EXIT_RATIO * self.N_FAST)))
        self.x_fast_h = self.x_fast_days * 24
        
        self.n_slow_h = int(self.N_SLOW * 24)
        self.x_slow_days = max(5, int(round(self.EXIT_RATIO * self.N_SLOW)))
        self.x_slow_h = self.x_slow_days * 24
        
        self.max_lookback = max(self.n_fast_h, self.n_slow_h)
        self.closes = deque(maxlen=self.max_lookback)
        
        self.atr_tracker = EWMMean(span=self.ATR_DAYS * 24)
        self.vol_tracker = EWMMean(span=self.VOL_SPAN_DAYS * 24)
        
        self.last_close = float('nan')
        
        self.state_fast = 0
        self.size_fast = 0.0
        self.best_fast = float('nan')
        
        self.state_slow = 0
        self.size_slow = 0.0
        self.best_slow = float('nan')
        
        self.current_pos = 0.0

    def step_hour(self, t: pd.Timestamp, close: float, has_bar: bool) -> float:
        # Update trackers
        if not math.isnan(self.last_close) and not math.isnan(close):
            diff = abs(close - self.last_close)
            ret = (close / self.last_close) - 1.0
            a_val = self.atr_tracker.update(diff) * 24.0
            v_var = self.vol_tracker.update(ret * ret)
            v_val = math.sqrt(v_var * 24.0 * 365.25) if not math.isnan(v_var) else float('nan')
        else:
            # First tick or missing data
            if math.isnan(close):
                a_val = self.atr_tracker.update(float('nan')) * 24.0
                v_var = self.vol_tracker.update(float('nan'))
                v_val = math.sqrt(v_var * 24.0 * 365.25) if not math.isnan(v_var) else float('nan')
            else:
                # pandas fillna(0.0) for ret and diff on the first tick!
                a_val = self.atr_tracker.update(0.0) * 24.0
                v_var = self.vol_tracker.update(0.0)
                v_val = math.sqrt(v_var * 24.0 * 365.25) if not math.isnan(v_var) else float('nan')
        
        # Calculate trailing max/min BEFORE appending current close
        hi_fast = float('nan')
        if len(self.closes) >= self.n_fast_h:
            hi_fast = max(list(self.closes)[-self.n_fast_h:])
            
        xlo_fast = float('nan')
        if len(self.closes) >= self.x_fast_h:
            xlo_fast = min(list(self.closes)[-self.x_fast_h:])
            
        hi_slow = float('nan')
        if len(self.closes) >= self.n_slow_h:
            hi_slow = max(list(self.closes)[-self.n_slow_h:])
            
        xlo_slow = float('nan')
        if len(self.closes) >= self.x_slow_h:
            xlo_slow = min(list(self.closes)[-self.x_slow_h:])
            
        if not math.isnan(close):
            self.closes.append(close)
            
        # Fast system
        if not has_bar or math.isnan(hi_fast) or math.isnan(a_val):
            out_fast = self.state_fast * self.size_fast
        else:
            if self.state_fast == 0:
                if close > hi_fast:
                    self.state_fast = 1
                    self.best_fast = close
                    self.size_fast = min(self.RISK_PER_POS / max(v_val, self.VOL_FLOOR), 1.0)
            else:
                self.best_fast = max(self.best_fast, close)
                if close < xlo_fast or close < self.best_fast - self.M_ATR * a_val:
                    self.state_fast = 0
                    self.size_fast = 0.0
            out_fast = self.state_fast * self.size_fast

        # Slow system
        if not has_bar or math.isnan(hi_slow) or math.isnan(a_val):
            out_slow = self.state_slow * self.size_slow
        else:
            if self.state_slow == 0:
                if close > hi_slow:
                    self.state_slow = 1
                    self.best_slow = close
                    self.size_slow = min(self.RISK_PER_POS / max(v_val, self.VOL_FLOOR), 1.0)
            else:
                self.best_slow = max(self.best_slow, close)
                if close < xlo_slow or close < self.best_slow - self.M_ATR * a_val:
                    self.state_slow = 0
                    self.size_slow = 0.0
            out_slow = self.state_slow * self.size_slow

        if not math.isnan(close):
            self.last_close = close
            
        self.current_pos = (out_fast + out_slow) / 2.0
        return self.current_pos

