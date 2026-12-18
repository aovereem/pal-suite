# 1.52.0 Forever boss spots + routes (Dec 16 2026)
- fdj_pos.json: world x,y per boss from ForeverDungeonJournal's MEASURED calibration (Systems/DungeonPosition.lua,
  u = a1 + b1*y (+c1*x), v = a2 + b2*x (+c2*y), inverted). gen.py writes the DM.BOSSGUESS block (DungeonExtras.lua).
- stops_<id>.json (entrance = 0, bosses = DM.Bosses index), sp_<id>.json (z hints), graphs in project mappal-heights/graphs/G_<id>.pkl.
- Krol'dok 3039: WDT 7540069, PLAN_BOX=-7750,-6700,-4800,-3550, WMOs w_3039.json, cell 1.5.
- Dalaran 2959: WDT 6982267, PLAN_BOX=0,560,100,560, WMOs w_2959.json, cell 1.0 (sewer z ~42, streets ~90).
- Recordings on the device: _retired/mapwork/fvroutes/rec_<id>.pkl. Run plan.py in the container (../README.md), then paths.py.
