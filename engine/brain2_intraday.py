import math
import pandas as pd
from brain2_math import EWMMean

class IntradaySymStepper:
    def __init__(self, entry_hour=16, exit_hour=21, zcap=2.0, span_days=60, ref_vol=0.15, scale=1.111):
        self.entry_hour = entry_hour
        self.exit_hour = exit_hour
        self.zcap = zcap
        self.span_days = span_days
        self.ref_vol = ref_vol
        self.scale = scale
        
        self.sc_tracker = EWMMean(span=span_days, min_periods=20)
        self.last_sc = float('nan')
        
        self.vol_30d = EWMMean(span=30 * 24.0, min_periods=0)
        self.vol_d = float('nan')
        self.current_vol = float('nan')
        
        self.last_close = float('nan')
        self.c_pre = float('nan')
        
        self.current_pos = 0.0
        self.target_pos = 0.0
        self.last_date = None
        
    def step_hour(self, t: pd.Timestamp, close: float, has_bar: bool) -> float:
        h = t.hour
        d = t.date()
        
        if self.last_date is not None and d > self.last_date:
            if (d - self.last_date).days > 1:
                self.vol_d = float('nan')
            else:
                self.vol_d = self.current_vol
            
        self.last_date = d
        
        if not math.isnan(self.last_close) and not math.isnan(close):
            ret = (close / self.last_close) - 1.0
            var = self.vol_30d.update(ret * ret)
        else:
            var = self.vol_30d.update(0.0)
            
        if not math.isnan(var):
            self.current_vol = math.sqrt(var * 24.0 * 365.25)
            
        if h == self.entry_hour - 1:
            if has_bar:
                self.c_pre = close
            else:
                self.c_pre = float('nan')
                
        if h == self.entry_hour:
            if has_bar:
                c_open = close
            else:
                c_open = float('nan')
                
            has_pre = not math.isnan(self.c_pre)
            has_open = not math.isnan(c_open)
            
            if has_pre or has_open:
                if has_pre and has_open and self.c_pre > 0:
                    mv = c_open / self.c_pre - 1.0
                    
                    if not math.isnan(self.last_sc) and self.last_sc > 0:
                        z = mv / self.last_sc
                        z = max(-self.zcap, min(self.zcap, z)) / self.zcap
                        
                        if not math.isnan(self.vol_d) and self.vol_d > 0:
                            w = min(1.0, self.ref_vol / self.vol_d)
                            sig = z * w * self.scale
                            sig = max(-1.0, min(1.0, sig))
                            self.target_pos = sig
                        else:
                            self.target_pos = 0.0
                    else:
                        self.target_pos = 0.0
                        
                    self.last_sc = self.sc_tracker.update(abs(mv))
                else:
                    self.target_pos = 0.0
                    self.last_sc = self.sc_tracker.update(float('nan'))
            else:
                self.target_pos = 0.0
                
        if self.entry_hour <= h < self.exit_hour:
            self.current_pos = self.target_pos
        else:
            self.current_pos = 0.0
            
        if not math.isnan(close):
            self.last_close = close
            
        return self.current_pos
