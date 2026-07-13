import math
import pandas as pd
import numpy as np
from collections import deque

class MeanRevFXStepper:
    def __init__(self):
        self.L = 60
        self.Z_IN = 2.25
        self.Z_OUT = 0.75
        self.K = 0.07
        self.VOL_FLOOR = 0.05
        self.POS_CAP = 1.0
        self.EXEC_LAG = 14

        self.daily_closes = deque(maxlen=self.L)
        self.state = 0
        self.frozen_size = 0.0
        self.scheduled_pos = 0.0
        self.scheduled_time = None
        self.current_pos = 0.0
        self.last_date = None
        self.last_close = float('nan')
        self.last_day_valid = False
        self.last_vol = float('nan')

    def step_hour(self, t: pd.Timestamp, close: float, day_valid: bool, current_vol: float) -> float:
        current_date = t.date()

        if self.last_date is not None and current_date > self.last_date:
            if self.last_day_valid and not math.isnan(self.last_close):
                self.daily_closes.append(self.last_close)

                if len(self.daily_closes) == self.L:
                    closes = list(self.daily_closes)
                    ma = sum(closes) / self.L
                    var = sum((x - ma)**2 for x in closes) / (self.L - 1)
                    sd = math.sqrt(var) if var > 0 else float('nan')

                    if not math.isnan(sd) and sd > 0:
                        z = (closes[-1] - ma) / sd
                    else:
                        z = float('nan')

                    new_state = self.state
                    if not math.isnan(z):
                        if self.state == 0:
                            if z > self.Z_IN: new_state = -1
                            elif z < -self.Z_IN: new_state = 1
                        elif (self.state == -1 and z < self.Z_OUT) or (self.state == 1 and z > -self.Z_OUT):
                            new_state = 0

                    vol = max(self.last_vol, self.VOL_FLOOR) if not math.isnan(self.last_vol) else self.VOL_FLOOR
                    w = self.K / vol if vol > 0 else 0.0

                    if new_state != 0 and self.state == 0:
                        self.frozen_size = w

                    self.state = new_state
                    pos = self.state * self.frozen_size
                    
                    if pos > self.POS_CAP: pos = self.POS_CAP
                    if pos < -self.POS_CAP: pos = -self.POS_CAP
                    
                    self.scheduled_pos = pos
                else:
                    self.state = 0
                    self.scheduled_pos = 0.0

                self.scheduled_time = pd.Timestamp(self.last_date) + pd.Timedelta(days=1, hours=self.EXEC_LAG - 1)
                if t >= self.scheduled_time:
                    self.current_pos = self.scheduled_pos
                    self.scheduled_time = None

        self.last_date = current_date
        self.last_day_valid = day_valid
        if not math.isnan(current_vol):
            self.last_vol = current_vol
        if not math.isnan(close):
            self.last_close = close

        if self.scheduled_time is not None and t >= self.scheduled_time:
            self.current_pos = self.scheduled_pos
            self.scheduled_time = None

        return self.current_pos


class MeanRevIndexStepper:
    def __init__(self):
        self.D = 5
        self.Z_ENTRY = 1.5
        self.Z_EXIT = 0.0
        self.TREND_L = 200
        self.MAX_HOLD = 10
        self.K = 0.07
        self.VOL_FLOOR = 0.05
        self.POS_CAP = 1.0
        self.EXEC_LAG = 14

        self.daily_closes = deque(maxlen=self.TREND_L)
        self.state = 0
        self.held = 0
        self.frozen_size = 0.0
        self.scheduled_pos = 0.0
        self.scheduled_time = None
        self.current_pos = 0.0
        self.last_date = None
        self.last_close = float('nan')
        self.last_day_valid = False
        self.last_vol = float('nan')

    def step_hour(self, t: pd.Timestamp, close: float, day_valid: bool, current_vol: float) -> float:
        current_date = t.date()

        if self.last_date is not None and current_date > self.last_date:
            if self.last_day_valid and not math.isnan(self.last_close):
                self.daily_closes.append(self.last_close)

                if len(self.daily_closes) == self.TREND_L:
                    closes = list(self.daily_closes)
                    ma = sum(closes) / self.TREND_L
                    above = closes[-1] > ma
                else:
                    above = False

                if len(self.daily_closes) >= self.D + 1:
                    p_now = self.daily_closes[-1]
                    p_prev = self.daily_closes[-(self.D + 1)]
                    
                    if p_prev > 0:
                        pct_change = (p_now / p_prev) - 1.0
                    else:
                        pct_change = float('nan')
                    
                    vol_d = self.last_vol
                    if math.isnan(vol_d) or vol_d <= 0 or math.isnan(pct_change):
                        z = float('nan')
                    else:
                        z = pct_change / (vol_d * math.sqrt(self.D / 365.25))
                else:
                    z = float('nan')

                new_state = self.state
                new_held = self.held
                
                if not math.isnan(z):
                    if self.state == 0:
                        if len(self.daily_closes) == self.TREND_L:
                            if z < -self.Z_ENTRY and above:
                                new_state = 1
                                new_held = 0
                    else:
                        new_held += 1
                        if z > self.Z_EXIT or new_held >= self.MAX_HOLD:
                            new_state = 0

                vol = max(self.last_vol, self.VOL_FLOOR) if not math.isnan(self.last_vol) else self.VOL_FLOOR
                w = self.K / vol if vol > 0 else 0.0

                if new_state != 0 and self.state == 0:
                    self.frozen_size = w

                self.state = new_state
                self.held = new_held
                
                pos = self.state * self.frozen_size
                if pos > self.POS_CAP: pos = self.POS_CAP
                if pos < -self.POS_CAP: pos = -self.POS_CAP
                
                self.scheduled_pos = pos

                self.scheduled_time = pd.Timestamp(self.last_date) + pd.Timedelta(days=1, hours=self.EXEC_LAG - 1)
                if t >= self.scheduled_time:
                    self.current_pos = self.scheduled_pos
                    self.scheduled_time = None

        self.last_date = current_date
        self.last_day_valid = day_valid
        if not math.isnan(current_vol):
            self.last_vol = current_vol
        if not math.isnan(close):
            self.last_close = close

        if self.scheduled_time is not None and t >= self.scheduled_time:
            self.current_pos = self.scheduled_pos
            self.scheduled_time = None

        return self.current_pos
