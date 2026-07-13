import numpy as np
import pandas as pd
import math
import sys
from pathlib import Path
from collections import deque

FMA2 = Path("/Users/dsalamanca/vs_env/FableMultiAssets2")
sys.path.insert(0, str(FMA2 / "research"))
import core

class MagXauSymStepper:
    def __init__(self):
        self.STEP = 100.0
        self.BAND = 0.18
        self.MIND = 0.03
        self.OFFSET = 0.0
        self.SIDE = 1.0
        self.VT = 0.15
        self.CAP = 6.0
        self.VOL_WIN = 20
        
        self.daily_closes = deque(maxlen=self.VOL_WIN + 1)
        self.scheduled_pos = 0.0
        self.scheduled_time = None
        self.current_pos = 0.0
        self.last_date = None
        self.last_close = float('nan')
        self.last_day_valid = False
        
    def step_hour(self, t: pd.Timestamp, close: float, day_valid: bool) -> float:
        current_date = t.date()
        
        # New day detection
        if self.last_date is not None and current_date > self.last_date:
            if self.last_day_valid:
                self.daily_closes.append(self.last_close)
                
                # Evaluate daily state using the new daily close
                d = self.daily_closes[-1]
                if len(self.daily_closes) == self.VOL_WIN + 1:
                    # Calculate returns
                    returns = []
                    for i in range(1, len(self.daily_closes)):
                        ret = (self.daily_closes[i] / self.daily_closes[i-1]) - 1.0
                        returns.append(ret)
                    
                    # Sample std
                    n = len(returns)
                    mean_ret = sum(returns) / n
                    var_ret = sum((x - mean_ret) ** 2 for x in returns) / (n - 1)
                    std_ret = math.sqrt(var_ret)
                    ann = std_ret * math.sqrt(252.0)
                    
                    if ann > 0.0:
                        val = d / self.STEP - self.OFFSET
                        near = (round(val) + self.OFFSET) * self.STEP
                        dist = (d - near) / self.STEP
                        
                        if self.SIDE > 0:
                            sig = 1.0 if (dist < -self.MIND and dist > -self.BAND) else 0.0
                        else:
                            sig = -1.0 if (dist > self.MIND and dist < self.BAND) else 0.0
                            
                        raw_pos = sig * self.VT / ann
                        self.scheduled_pos = max(-self.CAP, min(self.CAP, raw_pos))
                    else:
                        self.scheduled_pos = 0.0
                else:
                    self.scheduled_pos = 0.0
                    
            self.scheduled_time = pd.Timestamp(current_date)
            if t >= self.scheduled_time:
                self.current_pos = self.scheduled_pos
                self.scheduled_time = None
                
        # Track last state
        self.last_date = current_date
        self.last_day_valid = day_valid
        if not math.isnan(close):
            self.last_close = close
            
        # Apply schedule
        if self.scheduled_time is not None and t >= self.scheduled_time:
            self.current_pos = self.scheduled_pos
            self.scheduled_time = None
            
        return self.current_pos
