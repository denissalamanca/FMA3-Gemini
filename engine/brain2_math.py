import numpy as np
import pandas as pd
import math

class EWMMean:
    """Iterative Exponential Weighted Moving Average (matches pandas ewm(span=S, adjust=True).mean())."""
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
    """Alternative implementation tracking EWM(x) and EWM(x^2)"""
    def __init__(self, span: float, min_periods: int = 0):
        self.mean_tracker = EWMMean(span, 0)
        self.sq_mean_tracker = EWMMean(span, 0)
        self.alpha = 2.0 / (span + 1.0)
        self.sum_weight = 0.0
        self.sum_weight_sq = 0.0
        self.count = 0
        self.min_periods = min_periods
        self.last_valid_std = float('nan')
        
    def update(self, x: float) -> float:
        if math.isnan(x):
            m = self.mean_tracker.update(float('nan'))
            m2 = self.sq_mean_tracker.update(float('nan'))
            if self.count > 0:
                self.sum_weight = (1.0 - self.alpha) * self.sum_weight
                self.sum_weight_sq = ((1.0 - self.alpha)**2) * self.sum_weight_sq
        else:
            m = self.mean_tracker.update(x)
            m2 = self.sq_mean_tracker.update(x**2)
            
            if self.count == 0:
                self.sum_weight = 1.0
                self.sum_weight_sq = 1.0
            else:
                self.sum_weight = 1.0 + (1.0 - self.alpha) * self.sum_weight
                self.sum_weight_sq = 1.0 + ((1.0 - self.alpha)**2) * self.sum_weight_sq
                
            self.count += 1
            
        if self.count > 0:
            var = m2 - m**2
            if var < 0:
                var = 0.0
                
            if self.sum_weight**2 > self.sum_weight_sq:
                bias_factor = (self.sum_weight**2) / (self.sum_weight**2 - self.sum_weight_sq)
                self.last_valid_std = math.sqrt(var * bias_factor)
            
        if self.count < self.min_periods or self.count < 2:
            return float('nan')
        return self.last_valid_std


if __name__ == "__main__":
    np.random.seed(42)
    data = np.random.randn(1000)
    data[10:15] = np.nan # inject some NaNs
    
    s = pd.Series(data)
    
    # Test EWM Mean
    pandas_mean = s.ewm(span=20, min_periods=5, adjust=True).mean().to_numpy()
    
    my_mean_tracker = EWMMean(span=20, min_periods=5)
    my_mean = np.array([my_mean_tracker.update(x) for x in data])
    
    mask = ~np.isnan(pandas_mean)
    diff_mean = np.abs(pandas_mean[mask] - my_mean[mask]).max()
    print(f"EWM Mean Max Diff: {diff_mean:.2e}")
    assert diff_mean < 1e-10, "EWM Mean failed"
    
    # Test EWM Std
    pandas_std = s.ewm(span=20, min_periods=5, adjust=True).std().to_numpy()
    
    my_std_tracker = EWMStd(span=20, min_periods=5)
    my_std = np.array([my_std_tracker.update(x) for x in data])
    
    mask = ~np.isnan(pandas_std)
    diff_std = np.abs(pandas_std[mask] - my_std[mask]).max()
    print(f"EWM Std Max Diff: {diff_std:.2e}")
    assert diff_std < 1e-10, "EWM Std failed"
    
    print("ALL MATH PRIMITIVES PASSED")
