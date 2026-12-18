for _, f in ipairs(T.events["ADDON_LOADED"] or {}) do f.scripts.OnEvent(f, "ADDON_LOADED", "MapPal") end
local DM = NS.DungeonMap
local id = 289
DM.SetRoute(id, nil)
local sel, all = DM.Route(id)
local pages = DM.Pages(DM.MAPS[id])
for i, pg in ipairs(pages) do out("PAGE", i, pg.name, pg.top, pg.left, pg.ypp, pg.px, pg.floor[1], pg.floor[2]) end
local prev = DM.StartKey(DM.RouteDoor(id))
local door, dp = DM.Door(id, DM.RouteDoor(id))
out("STOP", 0, door[1], door[2], door[3], dp)
for k, i in ipairs(sel) do
  local b = all[i]
  out("STOP", k, b[1][1], b[1][2], b[1][3], b[2])
  local pts = DM.Leg(id, prev, i)
  if pts then
    local t = {}
    for _, p in ipairs(pts) do t[#t + 1] = p[1] .. "," .. p[2] .. "," .. p[3] end
    out("LEG", k, table.concat(t, ";"))
  end
  prev = i
end
