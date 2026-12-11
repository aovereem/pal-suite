local fails = 0
local function ok(c, m) if c then out("ok   " .. m) else fails = fails + 1; out("FAIL " .. m) end end
C_AddOns = { GetAddOnMetadata = function(a, k) if k == "SavedVariables" then return a .. "DB" end end }
function InCombatLockdown() return T.combat end
local errs = {}
function geterrorhandler() return function(e) errs[#errs + 1] = e; out("ERR " .. tostring(e)) end end
local saved = {}
local function Session(pals)
	PalGuide, PalGuideFrame = nil, nil
	T.events = {}; T.timers = {}
	for _, p in ipairs(pals) do
		_G[p .. "DB"] = saved[p] or {}
		saved[p] = _G[p .. "DB"]
		_G["NS_" .. p] = {}
		LoadKit(p)
		local opened = false
		_G["NS_" .. p].Kit.OptionsPage({ name = p, notes = p .. " does things.",
			main = { "Open " .. p, function() T.opened = p end }, settings = function() end })
	end
	T.events.PLAYER_LOGIN.scripts.OnEvent(T.events.PLAYER_LOGIN, "PLAYER_LOGIN")
	T.RunTimers()
	return PalGuideFrame
end
local f = Session({ "APal", "BPal" })
ok(f and f:IsShown(), "first login: guide opens by itself")
ok(f.intro:GetText():find("Welcome"), "first login: welcome text")
ok(#PalGuide.list == 2 and f.rows[1].name:GetText() == "APal  |cff55ff55New|r", "lists both Pals, marked New")
ok(f.rows[2].how:GetText() == "Minimap button: left-click to open BPal, right-click for settings.", "how-to text from main/settings")
f.rows[2].open.scripts.OnClick(); ok(T.opened == "BPal", "Open button opens that Pal")
f:Hide(); f.scripts.OnHide(f)
ok(saved.APal.palGuide.seen.BPal and saved.BPal.palGuide.seen.APal, "closing saves seen list in every Pal")
f = Session({ "APal", "BPal" })
ok(not (f and f:IsShown()), "second login: stays closed")
f = Session({ "APal", "BPal", "CPal" })
ok(f and f:IsShown() and f.intro:GetText():find("New since last time: CPal"), "new Pal added: opens, names it")
ok(f.rows[1].name:GetText() == "APal" and f.rows[3].name:GetText():find("New"), "only the new Pal marked New")
f.box:SetChecked(false); f.box.scripts.OnClick(f.box); f.scripts.OnHide(f)
f = Session({ "APal", "BPal", "CPal", "DPal" })
ok(not (f and f:IsShown()), "box off: a new Pal does not open it")
NS_APal.Kit.GuideOpen(); ok(PalGuideFrame:IsShown() and not PalGuideFrame.intro:GetText():find("Welcome"), "opens on demand")
ok(saved.DPal.palGuide == nil and saved.APal.palGuide.quiet == true, "box choice saved")
-- one Pal alone, keeping BPal's memory only
saved = { BPal = saved.BPal }
f = Session({ "BPal" })
ok(not (f and f:IsShown()), "BPal alone remembers it was seen")
saved = {}
f = Session({ "EPal" })
ok(f and f:IsShown() and #PalGuide.list == 1, "a Pal alone shows its own guide")
-- combat: wait
saved = {}; T.combat = true
f = Session({ "FPal" })
ok(not (f and f:IsShown()) and T.events.PLAYER_REGEN_ENABLED, "in combat: waits")
T.combat = false; T.events.PLAYER_REGEN_ENABLED.scripts.OnEvent(T.events.PLAYER_REGEN_ENABLED, "PLAYER_REGEN_ENABLED")
ok(PalGuideFrame:IsShown(), "after combat: opens")
-- the menu "?" button
local m = NS_FPal.Kit.Menu({ name = "FMenu", items = { { "x", nil, function() end } } }); m:Open()
PalGuideFrame:Hide(); m.frame.help.scripts.OnClick(); ok(PalGuideFrame:IsShown(), "menu ? opens the guide")
ok(#errs == 0, "no errors")
out(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
