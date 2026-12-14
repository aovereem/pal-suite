-- 0.21.3: typing a stat weight and pressing Enter saves it
local addon = {}
local boxes = {}
local realCreate = CreateFrame
function CreateFrame(kind, name, parent, tpl)
  local f = realCreate(kind, name, parent, tpl)
  if kind == "EditBox" then boxes[#boxes+1] = f end
  return f
end
for _, f in ipairs(ADDON_FILES) do
  local chunk = assert(load(f.src, "@" .. f.name))
  chunk("WarlockPal", addon)
end
Fire("ADDON_LOADED", "WarlockPal")
Fire("PLAYER_LOGIN")
Fire("PLAYER_ENTERING_WORLD")
local ns = addon
local page
for _, p in ipairs(ns.Shell.pages) do if p.key == "scores" or p.label == "Item scores" then page = p end end

local holder = CreateFrame("Frame")
local n0 = #boxes
local ok, err = pcall(page.build, holder, ns.Shell.ui or ns.Shell.UI)
out("build", ok, err)
out("boxes", #boxes - n0)
local b = boxes[n0 + 1]
b._text = "2"
b:SetText("2")
b.GetText = function(self) return self._text end
b.ClearFocus = function() end
b.HasFocus = function() return false end
local ok2, err2 = pcall(b._scripts.OnEnterPressed, b)
out("commit", ok2, err2)
local p = ns.Weights:Profile(); out((ok2 and ns.db.weights[p] and ns.db.weights[p].sp == 2) and "ALL PASS" or "FAIL weight not saved")
