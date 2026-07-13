import numpy as np
import pandas as pd
from collections import deque
import math

class EWMMean:
    def __init__(self, span: float, min_periods: int = 0):
        self.alpha = 2.0 / (span + 1.0)
        self.sum_val = 0.0
        self.sum_weight = 0.0
        self.count = 0
        self.min_periods = min_periods
        self.is_initialized = False
        self.last_valid_mean = float('nan')

    def update(self, x: float) -> float:
        if math.isnan(x):
            if self.is_initialized:
                self.sum_val = (1.0 - self.alpha) * self.sum_val
                self.sum_weight = (1.0 - self.alpha) * self.sum_weight
                self.last_valid_mean = self.sum_val / self.sum_weight
        else:
            if not self.is_initialized:
                self.sum_val = x
                self.sum_weight = 1.0
                self.is_initialized = True
            else:
                self.sum_val = x + (1.0 - self.alpha) * self.sum_val
                self.sum_weight = 1.0 + (1.0 - self.alpha) * self.sum_weight
            self.count += 1
            self.last_valid_mean = self.sum_val / self.sum_weight
            
        if self.count < self.min_periods:
            return float('nan')
        return self.last_valid_mean

class EWMStd:
    def __init__(self, span: float, min_periods: int = 0):
        self.mean_tracker = EWMMean(span, min_periods)
        self.sq_mean_tracker = EWMMean(span, min_periods)
        self.last_valid_std = float('nan')

    def update(self, x: float) -> float:
        if math.isnan(x):
            m = self.mean_tracker.update(float('nan'))
            m2 = self.sq_mean_tracker.update(float('nan'))
        else:
            m = self.mean_tracker.update(x)
            m2 = self.sq_mean_tracker.update(x * x)
            
        if not math.isnan(m) and not math.isnan(m2):
            var = m2 - (m * m)
            if var > 0:
                bias_factor = self.mean_tracker.sum_weight / (self.mean_tracker.sum_weight - 1.0) if self.mean_tracker.sum_weight > 1.0 else 1.0
                self.last_valid_std = math.sqrt(var * bias_factor)
            else:
                self.last_valid_std = 0.0
        return self.last_valid_std

class SymbolData:
    def __init__(self, symbol: str):
        self.symbol = symbol
        self.daily_closes = deque(maxlen=200) # Max lookback needed by meanrev (TREND_L)
        self.last_date = None
        self.last_close = float('nan')
        self.vol_30d = EWMMean(span=30 * 24.0, min_periods=0)
        self.current_vol = float('nan')
        
    def update_tick(self, t: pd.Timestamp, close: float, day_valid: bool = True):
        # Update hourly volatility
        if not math.isnan(self.last_close) and not math.isnan(close):
            ret = (close / self.last_close) - 1.0
            var = self.vol_30d.update(ret * ret)
        else:
            var = self.vol_30d.update(0.0)
            
        if not math.isnan(var):
            self.current_vol = math.sqrt(var * 24.0 * 365.0)
            
        current_date = t.date()
        if self.last_date is not None and current_date > self.last_date and day_valid:
            self.daily_closes.append(self.last_close)
            
        self.last_date = current_date
        if not math.isnan(close):
            self.last_close = close

class CryptoSmartSymStepper:
    def __init__(self, sym_data: SymbolData):
        self.sym = sym_data
        self.L_MOM = 28
        self.Z_LONG = 0.75
        self.Z_SHORT = 0.25
        self.F_EXIT = 0.35
        self.MA_REGIME = 120
        self.VOL_BUDGET = 0.065
        self.CAP = 0.5
        
        self.vol_tracker = EWMStd(span=30, min_periods=30)
        self.state = 0
        self.scheduled_pos = 0.0
        self.scheduled_time = None
        self.current_pos = 0.0
        self.last_len = 0
        
    def step_hour(self, t: pd.Timestamp) -> float:
        # Evaluate daily state if a new day close was added
        if len(self.sym.daily_closes) > self.last_len:
            self.last_len = len(self.sym.daily_closes)
            if self.last_len >= 2 and not math.isnan(self.sym.daily_closes[-1]) and not math.isnan(self.sym.daily_closes[-2]):
                lr = math.log(self.sym.daily_closes[-1]) - math.log(self.sym.daily_closes[-2])
                sig_d = self.vol_tracker.update(lr)
            else:
                sig_d = self.vol_tracker.update(float('nan'))
                
            sig_ann = sig_d * math.sqrt(365.0) if not math.isnan(sig_d) else float('nan')
            
            if self.last_len >= self.MA_REGIME and not math.isnan(sig_ann) and not math.isnan(self.sym.daily_closes[-1]) and not math.isnan(self.sym.daily_closes[-(self.L_MOM + 1)]):
                valid_closes = [c for c in list(self.sym.daily_closes)[-self.MA_REGIME:] if not math.isnan(c)]
                if len(valid_closes) == self.MA_REGIME:
                    ma = sum(list(self.sym.daily_closes)[-self.MA_REGIME:]) / self.MA_REGIME
                    above = self.sym.daily_closes[-1] > ma
                else:
                    ma = float('nan')
                    above = False
                
                logp_now = math.log(self.sym.daily_closes[-1])
                logp_L = math.log(self.sym.daily_closes[-(self.L_MOM + 1)]) 
                z = (logp_now - logp_L) / (sig_d * math.sqrt(self.L_MOM))
                w = min(self.CAP, self.VOL_BUDGET / sig_ann)
                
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
                
            self.scheduled_time = pd.Timestamp(t.date()) + pd.Timedelta(hours=8)
            if t >= self.scheduled_time:
                self.current_pos = self.scheduled_pos
                self.scheduled_time = None

        if self.scheduled_time is not None and t >= self.scheduled_time:
            self.current_pos = self.scheduled_pos
            self.scheduled_time = None
            
        return self.current_pos

class SeasonalSymStepper:
    def __init__(self, sym_data: SymbolData):
        self.sym = sym_data
        self.entry_hour = 23
        self.end_hour = 6
        self.kappa = 0.15
        self.vol_floor = 0.05
        
    def step_hour(self, t: pd.Timestamp) -> float:
        vol = max(self.sym.current_vol, self.vol_floor) if not math.isnan(self.sym.current_vol) else float('nan')
        w = min(1.0, self.kappa / vol) if not math.isnan(vol) else 0.0
        
        next_h = (t + pd.Timedelta(hours=1)).hour
        if next_h == self.entry_hour or next_h < self.end_hour:
            return w
        return 0.0

# Master stepper combining sleeves
class Brain2Stepper:
    def __init__(self):
        # Initialize symbol data trackers
        from core import ALL
        self.symbols = {s: SymbolData(s) for s in ALL}
        
        # Initialize sleeves
        self.crypto_smart = {s: CryptoSmartSymStepper(self.symbols[s]) for s in ["BTCUSD", "ETHUSD", "SOLUSD"]}
        self.seasonal = SeasonalSymStepper(self.symbols["XAUUSD"])
        
    def step_tick(self, t: pd.Timestamp, prices: dict, valid_days_by_sleeve: dict):
        """prices: {symbol: close} for the current tick"""
        
        # 1. Update primitive data trackers
        for s in self.symbols:
            c = prices.get(s, float('nan'))
            day_valid = True # In reality, derive this from the stream
            self.symbols[s].update_tick(t, c, day_valid)
            
        # 2. Evaluate sleeves
        target_positions = {}
        
        # Crypto Smart
        for s in self.crypto_smart:
            target_positions[s] = self.crypto_smart[s].step_hour(t)
            
        # Seasonal
        target_positions["XAUUSD"] = self.seasonal.step_hour(t)
        
        # (Other sleeves will be added here)
        
        return target_positions

