-- DoT tracker: a list of the mobs you've put DoTs on, with each DoT's time
-- left. A DoT that ran out on a mob that's still alive shows red, so you can
-- see who needs a refresh when multi-dotting.
local _, ns = ...
local C = ns.C
local M = ns:NewModule("Tracker", "tracker")

local ROWS, ICONS, ICON = 8, 6, 18
local FORGET = 20  -- seconds after its last DoT runs out that a mob leaves the list

local function db() return ns.db.tracker end

local frame

local function CreateRow(parent, i)
	local r = CreateFrame("Frame", nil, parent)
	r:SetSize(220, ICON + 2)
	r:SetPoint("TOPLEFT", 4, -18 - (i - 1) * (ICON + 4))
	r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.name:SetPoint("LEFT", 2, 0)
	r.name:SetWidth(90)
	r.name:SetJustifyH("LEFT")
	r.name:SetWordWrap(false)
	r.icons = {}
	for j = 1, ICONS do
		local ic = CreateFrame("Frame", nil, r)
		ic:SetSize(ICON, ICON)
		ic:SetPoint("LEFT", 94 + (j - 1) * (ICON + 2), 0)
		ic.tex = ic:CreateTexture(nil, "ARTWORK")
		ic.tex:SetAllPoints()
		ic.time = ic:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
		ic.time:SetPoint("BOTTOM", 0, -2)
		r.icons[j] = ic
	end
	return r
end

local function Build()
	local f = CreateFrame("Frame", "WarlockPalTracker", UIParent, "BackdropTemplate")
	f:SetSize(232, 22)
	f:EnableMouse(true)
	ns:Movable(f, "tracker", { "TOPLEFT", "CENTER", 260, 120 })
	ns:ApplyBackdrop(f)
	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.title:SetPoint("TOPLEFT", 6, -5)
	f.title:SetText("DoTs")
	f.rows = {}
	for i = 1, ROWS do f.rows[i] = CreateRow(f, i) end
	f:Hide()
	frame = f
end

-- The mobs to list: { guid, name, dots = { {def, left, missing} } }.
function M:Collect(now)
	local D = ns.Dots
	local out = {}
	for guid, r in pairs(D.recent) do
		local list = D.onUnit[guid]
		local dots, active = {}, false
		for _, def in ipairs(D:AllDefs()) do
			if r.keys[def.key] then
				local e = list and list[def.key]
				if e and now <= e.expires then
					dots[#dots + 1] = { def = def, left = e.expires - now }
					active = true
				else
					dots[#dots + 1] = { def = def, missing = true }
				end
			end
		end
		-- soonest to need a recast on the left: ran out first, then least time left
		table.sort(dots, function(x, y)
			if x.missing ~= y.missing then return x.missing and true or false end
			return (x.left or 0) < (y.left or 0)
		end)
		if active then r.last = now end
		if not active and now - (r.last or 0) > FORGET then
			D.recent[guid] = nil
		else
			out[#out + 1] = { guid = guid, name = D.names[guid] or "?", dots = dots, last = r.last or 0 }
		end
	end
	table.sort(out, function(a, b) return a.last > b.last end)
	return out
end

local acc = 0

function M:Update(now)
	if not frame then return end
	-- the kill bar does this when it's on; otherwise do it here
	if not ns.Dots.loaded then
		acc = acc + 1
		if acc >= 5 then
			acc = 0
			ns.Dots:CheckAllAuras(now)
		end
	end
	local mobs = self.preview and self.preview(now) or self:Collect(now)
	local show = db().show and #mobs > 0
	frame:SetShown(show)
	if not show then return end
	local target = ns.Dots:Key("target")
	local n = math.min(#mobs, ROWS)
	for i, row in ipairs(frame.rows) do
		local mob = mobs[i]
		row:SetShown(mob ~= nil)
		if mob then
			row.name:SetText(mob.name)
			-- dungeons hide mob names from addons, but the game will still
			-- write the hidden name into our text for us
			local token = type(mob.guid) == "string" and (mob.guid:match("^plate:(.+)") or (mob.guid == "target" and "target"))
			if mob.name == "?" and token and C.Test(UnitExists, token) then
				pcall(row.name.SetText, row.name, UnitName(token))
			end
			if mob.guid == target then row.name:SetTextColor(1, 0.82, 0) else row.name:SetTextColor(1, 1, 1) end
			for j, ic in ipairs(row.icons) do
				local d = mob.dots[j]
				ic:SetShown(d ~= nil)
				if d then
					ic.tex:SetTexture(d.def.icon)
					if d.missing then
						ic.tex:SetVertexColor(1, 0.2, 0.2)
						ic:SetAlpha(0.8)
						ic.time:SetText("")
					else
						local soon = d.left < (db().warn or 3)
						ic.tex:SetVertexColor(1, soon and 0.5 or 1, soon and 0.5 or 1)
						ic:SetAlpha(1)
						ic.time:SetText(("%d"):format(math.ceil(d.left)))
					end
				end
			end
		end
	end
	frame:SetHeight(22 + n * (ICON + 4))
end

function M:Init()
	ns.Dots:InitTracking()
	Build()
end

function M:Test()
	local D = ns.Dots
	local defs = D:AllDefs()
	local untilT = GetTime() + 8
	self.preview = function(now)
		if now > untilT then M.preview = nil return {} end
		return {
			{ guid = "x1", name = "Ogre Mage", dots = { { def = defs[1], left = 14 }, { def = defs[2], left = 2 }, { def = defs[3], missing = true } } },
			{ guid = "x2", name = "Ogre Brute", dots = { { def = defs[1], left = 7 }, { def = defs[2], left = 19 } } },
			{ guid = "x3", name = "Ogre Shaman", dots = { { def = defs[1], missing = true }, { def = defs[2], left = 11 } } },
		}
	end
end

ns.Shell:AddPage({
	key = "tracker", label = "DoT tracker", tool = true, order = 35,
	short = "which mobs need their DoTs refreshed",
	desc = "A list of every mob you've put DoTs on, with the time left on each, soonest to run out on the left. Red icon = that DoT ran out and the mob is still up. Your target's name is gold.",
	build = function(f, ui)
		local x, y = 8, -60
		ui.Check(f, "Show the tracker", x, y, function() return db().show end, function(v) db().show = v end)
		y = y - 30
		ui.Label(f, "Turn an icon pink at", "GameFontHighlight"):SetPoint("TOPLEFT", x + 4, y - 3)
		local warn = ui.NumberBox(f, 36, function() return db().warn or 3 end, function(v) db().warn = math.max(0, v) end)
		warn:SetPoint("TOPLEFT", x + 150, y)
		ui.Note(f, "seconds left", x + 194, y - 4, 200)
		y = y - 34
		local test = ui.Button(f, "Show sample", 120, function() M:Test() end)
		test:SetPoint("TOPLEFT", x, y)
		y = y - 34
		ui.Note(f, "Mobs leave the list when they die, or 20 seconds after their last DoT runs out. Drag the list (when "
			.. "frames are unlocked) to move it.", x, y, 440)
	end,
})
