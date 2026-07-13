import numpy as np
import pandas as pd
import math
import sys
from pathlib import Path
from collections import deque

FMA2 = Path("/Users/dsalamanca/vs_env/FableMultiAssets2")
sys.path.insert(0, str(FMA2 / "research"))
import core

# Constants from crisis.py
V0 = 1.25
D0 = 0.05
FX_V0 = 1.20
K_AU = 0.30
K_JP = 0.25
SMOOTH_SPAN = 3

_VOL_WIN_S = 10
_VOL_WIN_L = 60
_DD_WIN = 126
_MA_WIN = 50
_SIZE_SPAN = 250
_VOL_FLOOR = 0.05
_GRID = 0.02
_TRADE_LAG_H = 14
_GROSS_CAP = 3.0
_POS_CAP = 1.0

INDICES = ["US30", "USA500", "USTEC", "DAX", "JP225", "UK100"]
JPX = ["AUDJPY", "NZDJPY", "CADJPY"]
SYMS = ["XAUUSD"] + JPX
ALL_INSTRUMENTS = INDICES + JPX + ["XAUUSD"]

class RollingEWMMean:
    def __init__(self, span: float):
        self.alpha = 2.0 / (span + 1.0)
        self.val = float('nan')
        
    def update(self, x: float) -> float:
        if math.isnan(x):
            return self.val
        if math.isnan(self.val):
            self.val = x
        else:
            self.val = x * self.alpha + self.val * (1.0 - self.alpha)
        return self.val

class EWMStdPandas:
    """Matches pandas ewm(span=X, min_periods=Y).std(ddof=1)"""
    def __init__(self, span: float, min_periods: int):
        self.alpha = 2.0 / (span + 1.0)
        self.sum_val = 0.0
        self.sum_weight = 0.0
        self.sum_weight_sq = 0.0
        self.sum_val_sq = 0.0
        self.count = 0
        self.min_periods = min_periods
        
    def update(self, x: float) -> float:
        if not math.isnan(x):
            if self.count == 0:
                self.sum_weight = 1.0
                self.sum_weight_sq = 1.0
                self.sum_val = x
                self.sum_val_sq = x**2
            else:
                self.sum_weight = 1.0 + (1.0 - self.alpha) * self.sum_weight
                self.sum_weight_sq = 1.0 + ((1.0 - self.alpha)**2) * self.sum_weight_sq
                self.sum_val = x + (1.0 - self.alpha) * self.sum_val
                self.sum_val_sq = x**2 + (1.0 - self.alpha) * self.sum_val_sq
            self.count += 1
        else:
            if self.count > 0:
                self.sum_weight = (1.0 - self.alpha) * self.sum_weight
                self.sum_weight_sq = ((1.0 - self.alpha)**2) * self.sum_weight_sq
                self.sum_val = (1.0 - self.alpha) * self.sum_val
                self.sum_val_sq = (1.0 - self.alpha) * self.sum_val_sq
                
        if self.count < self.min_periods or self.count < 2:
            return float('nan')
            
        m = self.sum_val / self.sum_weight
        m2 = self.sum_val_sq / self.sum_weight
        var = m2 - m**2
        if var < 0:
            var = 0.0
            
        bias = (self.sum_weight**2) / (self.sum_weight**2 - self.sum_weight_sq)
        return math.sqrt(var * bias)


class RollingStdPandas:
    """Matches pandas rolling(window).std(ddof=1) exactly. Ignores NaNs."""
    def __init__(self, window: int):
        self.window = window
        self.q = deque()
        
    def update(self, x: float) -> float:
        self.q.append(x)
        if len(self.q) > self.window:
            self.q.popleft()
            
        valid = [v for v in self.q if not math.isnan(v)]
        if len(valid) < 2 or len(valid) < self.window:
            return float('nan')
            
        mean = sum(valid) / len(valid)
        var = sum((v - mean)**2 for v in valid) / (len(valid) - 1)
        return math.sqrt(var)

class RollingMax:
    def __init__(self, window: int, min_periods: int):
        self.window = window
        self.min_periods = min_periods
        self.q = deque()
        
    def update(self, x: float) -> float:
        self.q.append(x)
        if len(self.q) > self.window:
            self.q.popleft()
            
        valid = [v for v in self.q if not math.isnan(v)]
        if len(valid) < self.min_periods:
            return float('nan')
        return max(valid)

class RollingMean:
    def __init__(self, window: int, min_periods: int):
        self.window = window
        self.min_periods = min_periods
        self.q = deque()
        
    def update(self, x: float) -> float:
        self.q.append(x)
        if len(self.q) > self.window:
            self.q.popleft()
            
        valid = [v for v in self.q if not math.isnan(v)]
        if len(valid) < self.min_periods:
            return float('nan')
        return sum(valid) / len(valid)

class CrisisStepper:
    def __init__(self):
        self.last_date = None
        self.last_closes = {s: float('nan') for s in ALL_INSTRUMENTS}
        self.prev_daily_closes = {s: float('nan') for s in ALL_INSTRUMENTS}
        
        self.br_vol_s = RollingStdPandas(_VOL_WIN_S)
        self.br_vol_l = RollingStdPandas(_VOL_WIN_L)
        self.eq_lev = 1.0
        self.eq_lev_max = RollingMax(_DD_WIN, min_periods=20)
        self.s_eq_ewm = RollingEWMMean(SMOOTH_SPAN)
        
        self.fr_vol_s = RollingStdPandas(_VOL_WIN_S)
        self.fr_vol_l = RollingStdPandas(_VOL_WIN_L)
        self.fx_lev = 1.0
        self.fx_lev_ma = RollingMean(_MA_WIN, min_periods=20)
        self.s_fx_ewm = RollingEWMMean(SMOOTH_SPAN)
        
        self.au_ma = RollingMean(_MA_WIN, min_periods=20)
        
        self.sym_vol = {s: EWMStdPandas(_SIZE_SPAN, min_periods=60) for s in SYMS}
        
        self.scheduled_pos = {s: 0.0 for s in SYMS}
        self.scheduled_time = None
        self.current_pos = {s: 0.0 for s in SYMS}
        
    def step_hour(self, t: pd.Timestamp, closes: dict) -> dict:
        current_date = t.date()
        
        # New day detection
        if self.last_date is not None and current_date > self.last_date:
            if self.last_date.weekday() < 5:
                # Process yesterday's close
                rA = {}
                for s in ALL_INSTRUMENTS:
                    c = self.last_closes[s]
                    prev = self.prev_daily_closes[s]
                    if not math.isnan(c) and not math.isnan(prev) and prev > 0:
                        rA[s] = c / prev - 1.0
                    else:
                        rA[s] = float('nan')
                    if not math.isnan(c):
                        self.prev_daily_closes[s] = c
                
                # Equity stress
                br_vals = [rA[s] for s in INDICES if not math.isnan(rA[s])]
                br = sum(br_vals)/len(br_vals) if br_vals else float('nan')
                
                vr_s = self.br_vol_s.update(br)
                vr_l = self.br_vol_l.update(br)
                vr = vr_s / vr_l if (not math.isnan(vr_s) and not math.isnan(vr_l) and vr_l > 0) else float('nan')
                
                if not math.isnan(br):
                    self.eq_lev *= (1.0 + br)
                    
                eq_max = self.eq_lev_max.update(self.eq_lev)
                dd = (self.eq_lev / eq_max - 1.0) if (not math.isnan(eq_max) and eq_max > 0) else float('nan')
                
                eq_cond = 0.0
                if (not math.isnan(vr) and vr > V0) or (not math.isnan(dd) and dd < -D0):
                    eq_cond = 1.0
                s_eq = self.s_eq_ewm.update(eq_cond)
                
                # FX stress
                fr_vals = [rA[s] for s in JPX if not math.isnan(rA[s])]
                fr = sum(fr_vals)/len(fr_vals) if fr_vals else float('nan')
                
                fvr_s = self.fr_vol_s.update(fr)
                fvr_l = self.fr_vol_l.update(fr)
                fvr = fvr_s / fvr_l if (not math.isnan(fvr_s) and not math.isnan(fvr_l) and fvr_l > 0) else float('nan')
                
                if not math.isnan(fr):
                    self.fx_lev *= (1.0 + fr)
                    
                fma = self.fx_lev_ma.update(self.fx_lev)
                
                fx_cond = 0.0
                if (not math.isnan(fvr) and fvr > FX_V0) and (not math.isnan(fma) and self.fx_lev < fma):
                    fx_cond = 1.0
                s_fx = self.s_fx_ewm.update(fx_cond)
                
                # Gold qualifier
                au_close = self.last_closes["XAUUSD"]
                au_m = self.au_ma.update(au_close)
                up_au = 1.0 if (not math.isnan(au_close) and not math.isnan(au_m) and au_close > au_m) else 0.0
                
                # Vol sizing
                vol = {}
                for s in SYMS:
                    v = self.sym_vol[s].update(rA[s])
                    if not math.isnan(v):
                        ann_v = v * math.sqrt(252.0)
                        vol[s] = max(ann_v, _VOL_FLOOR)
                    else:
                        vol[s] = float('nan')
                        
                # Target positions
                w = {s: 0.0 for s in SYMS}
                if not math.isnan(s_eq) and not math.isnan(vol["XAUUSD"]):
                    w["XAUUSD"] = s_eq * up_au * (K_AU / vol["XAUUSD"])
                
                for s in JPX:
                    if not math.isnan(s_fx) and not math.isnan(vol[s]):
                        w[s] = -s_fx * (K_JP / 3.0) / vol[s]
                        
                # Hysteresis and caps
                gross = 0.0
                for s in SYMS:
                    w_grid = round(w[s] / _GRID) * _GRID
                    w_grid = max(-_POS_CAP, min(_POS_CAP, w_grid))
                    w[s] = w_grid
                    gross += abs(w_grid)
                    
                if gross > 0:
                    mult = min(1.0, _GROSS_CAP / gross)
                    for s in SYMS:
                        w[s] *= mult
                        
                self.scheduled_pos = w.copy()
                self.scheduled_time = pd.Timestamp(self.last_date) + pd.Timedelta(days=1, hours=13)
                
                if t >= self.scheduled_time:
                    self.current_pos = self.scheduled_pos.copy()
                    self.scheduled_time = None

                
        self.last_date = current_date
        for s in ALL_INSTRUMENTS:
            if s in closes and not math.isnan(closes[s]):
                self.last_closes[s] = closes[s]
                
        if self.scheduled_time is not None and t >= self.scheduled_time:
            self.current_pos = self.scheduled_pos.copy()
            self.scheduled_time = None
            
        return self.current_pos
