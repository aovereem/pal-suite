# Running plan.py in the cloud container (device has only 4 GB)
Big outdoor graphs (terrain + many WMOs) get OOM-killed on the device. Instead:
1. Device: `rec.py OUT.pkl <plan.py args>` (in _retired/mapwork) with the same PLAN_* env plus a tiny PLAN_CROP:
   it runs plan.py and saves every CASC file it read (fdid -> bytes). plan.py crashes on the empty crop; the pickle is still written.
2. Stage the pickle + mapwork/terrain_py/*.py into the container; replace terrain/casc.py with casc_stub.py
   (reads REC_PKL), run terrain/plan.py with the real env (PLAN_GRAPH=...). 15 GB here; AQ20 at cell 1.0 took 3.3 min.
3. paths.py runs in the container too (pure Python).
AQ20 (Dec 15 2026): WDT 775637 (listfile), env in aq20_env.sh, stops tools/maps/raids/route_stops_raids.json, spawns sp/R509.json.
adt.py/terrain_tris.py here also read high-res terrain holes (MCNK flag 0x10000, 8 bytes at 0x14); the older copies only read low-res holes.
