for _, f in ipairs(T.events["ADDON_LOADED"] or {}) do f.scripts.OnEvent(f, "ADDON_LOADED", "MapPal") end
local DM, F = NS.DungeonMap, NS.DungeonMap.Floors
local d = DM.FLOORS3D[289]
for ai, a in ipairs(d.angles) do
 for fi = 1, 3 do
  for _i, b in ipairs(DM.Bosses(289)) do
    local s = b[1]
    local f = F.FloorOfPage(d, b[2])
    local z = d.zmid[f]
    for _, from in ipairs({0}) do local pts = DM.Leg(289, from, _i) if pts then z = pts[#pts][3] end end
    local u, v = F.Project(d, a, s[2], s[3], z)
    local dy = F.Offset(d, f, fi)
    out("B", ai, fi, f, u, v + dy, s[1])
  end
  local sel = DM.Route(289)
  for k = 1, #sel do
    local pts = DM.Leg(289, k == 1 and 0 or sel[k-1], sel[k])
    for _, p in ipairs(pts or {}) do
      local f = F.FloorOfZ(289, d, p[3]) or fi
      local u, v = F.Project(d, a, p[1], p[2], p[3])
      local dy = F.Offset(d, f, fi)
      out("R", ai, fi, f, u, v + dy, k)
    end
  end
 end
end
NS.db.settings.dungeonFloors = true
for ai = 1, 4 do
  NS.db.settings.dungeonFloorsAngle = ai
  for fi = 1, 3 do
    DM.Show(289, d.pages[fi])
    for _, m in ipairs(F.stairMarks) do if m:IsShown() then out("S", ai, fi, m.f, m.u, m.v, m.w.letter) end end
  end
end
