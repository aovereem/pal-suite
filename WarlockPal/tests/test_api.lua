-- WarlockPalAPI: the BiS list for other Pals
local addon = {}
for _, f in ipairs(ADDON_FILES) do
  local chunk = assert(load(f.src, "@" .. f.name))
  chunk("WarlockPal", addon)
end
Fire("ADDON_LOADED", "WarlockPal")
Fire("PLAYER_LOGIN")
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1; out("FAIL", msg) else out("ok  ", msg) end end
local ns = addon
ns.db.profile = "affliction"
ns.Weights:Changed()
check(type(WarlockPalAPI) == "table" and WarlockPalAPI.version == 1, "WarlockPalAPI is there")
local up = WarlockPalAPI.Upgrades()
check(#up > 0, "wearing nothing: there are upgrades (" .. #up .. ")")
for i = 2, #up do if up[i - 1].gain < up[i].gain then check(false, "upgrades sorted") break end end
local first = up[1]
check(first and first.id and first.slot and first.gain > 0, "an upgrade says what, where and how much: " .. tostring(first and first.name))
local b = first and WarlockPalAPI.BisFor(first.id)
check(b and b.rank >= 1 and b.rank <= 3, "BisFor finds it again, rank " .. tostring(b and b.rank))
check(WarlockPalAPI.BisFor(1) == nil, "an item not on the list: nil")
local places = WarlockPalAPI.Places()
check(#places > 0 and places[1].place and #places[1].items > 0, "upgrades grouped by place, best first: " .. tostring(places[1] and places[1].place))
for i = 2, #places do if places[i - 1].gain < places[i].gain then check(false, "places sorted") break end end
local s0 = WarlockPalAPI.stamp()
Fire("PLAYER_EQUIPMENT_CHANGED", 1)
check(WarlockPalAPI.stamp() ~= s0, "changing gear changes the stamp")
out(("%d failed"):format(fails))
if fails > 0 then error("tests failed") end
