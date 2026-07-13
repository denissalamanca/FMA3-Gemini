import sys
import os
from pathlib import Path
FMA2 = Path("/Users/dsalamanca/vs_env/FableMultiAssets2")
sys.path.insert(0, str(FMA2 / "research"))
sys.path.insert(0, str(FMA2))

import pandas as pd
import numpy as np
import core
from run_v34_hardening import build_book, SCALE
import ensemble

out_dir = Path("mt5/test_data")
out_dir.mkdir(parents=True, exist_ok=True)

# Generate Expected
pos = build_book(SCALE)
pos.to_parquet(out_dir / "master_expected.parquet")
print(f"Exported master_expected.parquet with shape {pos.shape}")

# Generate Inputs
U = core.universe_frames(tuple(core.ALL))
closes = U["close"].fillna("nan")
has_bar = U["has_bar"].astype(int)

# Need vol_d for MeanRev (which uses span_days=60)
# We can just generate core.realized_vol for all symbols.
vol_d = (core.realized_vol(U["ret"], span_days=60)
         .resample("1D").last().reindex(U["ret"].index.normalize().unique()).ffill())
# Resample vol_d to hourly (forward fill)
h_idx = closes.index
# vol_d is daily, indexed by date. Reindex to h_idx by aligning dates.
# The easiest way is to resample or just reindex with ffill, but since it's already daily,
# let's just make sure it aligns with hourly timestamps.
vol_h = vol_d.reindex(h_idx.normalize()).values

df_in = pd.DataFrame({'timestamp': h_idx.astype('int64') // 10**9})

for i, sym in enumerate(core.ALL):
    df_in[f"close_{sym}"] = closes[sym].values
    df_in[f"has_bar_{sym}"] = has_bar[sym].values
    df_in[f"vol_{sym}"] = vol_h[:, i]

df_in.to_csv(out_dir / "master_inputs.csv", index=False)
print(f"Exported master_inputs.csv with shape {df_in.shape}")
