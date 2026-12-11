-- Bite alerts. The game has no "a fish bit" event, and Blizzard keeps it that
-- way on purpose. Two ways around it:
--
-- Hover: rest the mouse on the bobber. The bite yanks the bobber down, out
-- from under a still mouse, and what the game reports under the mouse
-- changes. (The floating "Fishing Bobber" label never moves, only the
-- bobber does, so the mouse has to be on the bobber itself.)
--
-- Finder: the bobber's state also changes on a bite, and some of that may
-- show through to addons without hovering. While you fish this records what
-- an addon can see (the soft target's flags and icon, every game event).
-- After each catch it looks at what changed in the seconds before you
-- pressed the key. A signal that changed before every catch, and stayed
-- still while you waited, becomes a bite alert too.
local _, ns = ...
local U, F = ns.U, ns.F
local B = {}
ns.B = B

local S = F.S
local WINDOW = 3         -- seconds before the catch press to look for the bite
local SETTLE = 1         -- seconds after the bobber lands before changes count
local NEEDED = 2         -- catches that must agree before the alert turns on
local GIVE_UP = 3        -- catches with no candidate before giving up
local MAX_RECORDS = 4000
local HOVER_ARM = 0.75   -- seconds with a still mouse on the bobber before watching
local HOVER_LOST = 0.05  -- seconds off the bobber (mouse still) that count as a bite
local MOUSE_STILL = 3    -- pixels the mouse may drift and still count as still

-- too frequent to be worth keeping
local SKIP = { COMBAT_LOG_EVENT_UNFILTERED = true, COMBAT_LOG_EVENT = true }

local rec = {}   -- this cast: { time, signal }
local last = {}  -- signal -> last value seen
local recording, analyzed = false, false
local castAt, pressAt

local probeTex = UIParent:CreateTexture(nil, "BACKGROUND")
probeTex:Hide()

local function db() return ns.db.finder end

local function Record(signal)
	if not recording or #rec >= MAX_RECORDS then return end
	local now = GetTime()
	rec[#rec + 1] = { now, signal }
	B:OnSignal(signal, now)
end

-- Records a change of a watched value; the first value seen is the baseline.
local function Watch(signal, value)
	if value == nil then return end
	local old = last[signal]
	last[signal] = value
	if old ~= nil and old ~= value then Record(signal) end
end

---------------------------------------------------------------------------
-- Hover
---------------------------------------------------------------------------

local hover = { since = nil, armed = false, x = 0, y = 0, lostAt = nil }

local function FocusName()
	if not GetMouseFoci then return "?" end
	local ok, foci = pcall(GetMouseFoci)
	if not ok or type(foci) ~= "table" then return "?" end
	local top = foci[1]
	if top == nil then return "none" end
	if top == WorldFrame then return "world" end
	local name = top.GetName and top:GetName()
	if name and not U.IsSecret(name) then return name end
	return "frame"
end

local function TooltipText()
	if not (GameTooltip and GameTooltip:IsShown()) then return nil end
	local fs = _G.GameTooltipTextLeft1
	local text = fs and fs:GetText()
	if U.IsSecret(text) then return "secret" end
	return text
end

-- What the game says is under the mouse, one check at a time.
local function MouseChecks()
	local go = U.Bool(UnitIsGameObject, "mouseover")
	local cursor = SetUnitCursorTexture and U.Bool(SetUnitCursorTexture, probeTex, "mouseover")
	local world
	if C_TooltipInfo and C_TooltipInfo.GetWorldCursor then
		local ok, data = pcall(C_TooltipInfo.GetWorldCursor)
		if ok then world = U.IsSecret(data) or data ~= nil end
	end
	return go, cursor, world, TooltipText()
end

-- Is the mouse on an object in the world (the bobber, during a cast)?
function B:MouseOnObject()
	local go, cursor, world, tip = MouseChecks()
	if go then return U.Bool(UnitIsUnit, "mouseover", "softinteract") ~= false end
	return cursor or world or (tip ~= nil and tip == self:BobberName()) or false
end

function B:BobberName()
	local ok, name = pcall(UnitName, "softinteract")
	if ok and name and not U.IsSecret(name) then return name end
	return "Fishing Bobber"
end

local function Moved(x, y)
	return math.abs(x - hover.x) > MOUSE_STILL or math.abs(y - hover.y) > MOUSE_STILL
end

local function HoverUpdate()
	if not S.channeling or S.biteAt or GetTime() - S.castAt < 1 then
		hover.since, hover.armed, hover.lostAt = nil, false, nil
		return
	end
	local now = GetTime()
	local over = B:MouseOnObject()
	local x, y = GetCursorPosition()
	if hover.armed then
		if Moved(x, y) then
			hover.armed, hover.since, hover.lostAt = false, nil, nil
			B:Box("hover: mouse moved, stopped watching")
		elseif over then
			hover.lostAt = nil
		else
			hover.lostAt = hover.lostAt or now
			if now - hover.lostAt >= HOVER_LOST then
				hover.armed = false
				Record("mouse lost the bobber")
				B:Box("hover: lost the bobber, mouse still -> FISH ON")
				F:BiteAlert(now)
			end
		end
	elseif over then
		if not hover.since or Moved(x, y) then
			hover.since, hover.x, hover.y = now, x, y
		elseif now - hover.since >= HOVER_ARM then
			hover.armed = true
			B:Box("hover: watching")
		end
	else
		hover.since = nil
	end
end

local BoxSample -- the flight recorder, below

local hoverFrame = CreateFrame("Frame")
hoverFrame:SetScript("OnUpdate", function()
	-- runs every frame: report a failure once instead of every frame
	local ok, err = pcall(HoverUpdate)
	if ok and S.channeling then ok, err = pcall(BoxSample) end
	if not ok then ns:Report("hover update", err) end
end)

-- "watching": armed on the bobber; "settling": on it, waiting to arm.
function B:HoverState()
	if hover.armed then return "watching" end
	if hover.since then return "settling" end
end

---------------------------------------------------------------------------
-- Flight recorder: what the game reported during the last few casts, saved
-- with the settings (FishPalDB.blackbox) so it can be read after a /reload.
---------------------------------------------------------------------------

local BOX_CASTS, BOX_LINES = 3, 300
local box, boxLast, boxX, boxY, boxMoveAt

function B:Box(msg)
	if not box or #box >= BOX_LINES then return end
	box[#box + 1] = ("%6.2f %s"):format(GetTime() - S.castAt, msg)
end

local function YesNo(v)
	if v == nil then return "?" end
	return v and "1" or "0"
end

local function Plain(v)
	if U.IsSecret(v) then return "secret" end
	return tostring(v)
end

function BoxSample()
	if not box then return end
	local go, cursor, world, tip = MouseChecks()
	local line = ("%s hover=%s mouse=%s go=%s cur=%s wc=%s tip=%s | %s"):format(
		S.phase, B:HoverState() or "-", FocusName(), YesNo(go), YesNo(cursor), YesNo(world),
		tip and ("'" .. tip .. "'") or "-", F.Describe(S.probe))
	if line ~= boxLast then
		boxLast = line
		B:Box(line)
	end
	local x, y = GetCursorPosition()
	local now = GetTime()
	if not boxX then
		boxX, boxY = x, y
	elseif (math.abs(x - boxX) > 3 or math.abs(y - boxY) > 3) and (not boxMoveAt or now - boxMoveAt > 0.25) then
		boxX, boxY, boxMoveAt = x, y, now
		B:Box(("mouse moved to %d,%d"):format(x, y))
	end
end

local boxEvents = CreateFrame("Frame")
for _, event in ipairs({ "CURSOR_CHANGED", "UPDATE_MOUSEOVER_UNIT", "WORLD_CURSOR_TOOLTIP_UPDATE",
	"PLAYER_SOFT_INTERACT_CHANGED", "PLAYER_SOFT_TARGET_INTERACTION", "LOOT_READY", "LOOT_OPENED",
	"UNIT_SPELLCAST_CHANNEL_UPDATE" }) do
	pcall(boxEvents.RegisterEvent, boxEvents, event)
end
boxEvents:SetScript("OnEvent", function(_, event, ...)
	if not box then return end
	local args = {}
	for i = 1, math.min(select("#", ...), 3) do args[i] = Plain((select(i, ...))) end
	B:Box(("event %s %s"):format(event, table.concat(args, " ")))
end)

local function StartBox()
	local bb = ns.db.blackbox
	box = { "cast at " .. date("%H:%M:%S") .. ", FishPal " .. (C_AddOns and C_AddOns.GetAddOnMetadata
		and C_AddOns.GetAddOnMetadata("FishPal", "Version") or "?") }
	bb[#bb + 1] = box
	while #bb > BOX_CASTS do table.remove(bb, 1) end
	boxLast, boxX, boxY, boxMoveAt = nil, nil, nil, nil
end

---------------------------------------------------------------------------
-- Finder
---------------------------------------------------------------------------

local function Sample()
	Watch("flag in reach", U.Bool(UnitIsInInteractRange, "softinteract"))
	Watch("flag lootable", U.Bool(UnitHasLootInteraction, "softinteract"))
	Watch("flag interactable", U.Bool(UnitIsInteractable, "softinteract"))
	Watch("flag object", U.Bool(UnitIsGameObject, "softinteract"))
	if SetUnitCursorTexture then
		local ok, has = pcall(SetUnitCursorTexture, probeTex, "softinteract")
		if ok and not U.IsSecret(has) then
			local tex = has and probeTex:GetTexture() or "none"
			if not U.IsSecret(tex) then Watch("cursor icon", tostring(tex)) end
		end
	end
end

local sampler = CreateFrame("Frame")
sampler:Hide()
sampler:SetScript("OnUpdate", Sample)

-- Registered for every event once, and never changed after: the game may not
-- let an addon touch that frame's registrations again.
local events = CreateFrame("Frame")
local listening = false
events:SetScript("OnEvent", function(_, event, arg1)
	if not recording or SKIP[event] then return end
	if event == "PLAYER_SOFT_TARGET_INTERACTION" and not pressAt then pressAt = GetTime() end
	local signal = "event " .. event
	if not U.IsSecret(arg1) and type(arg1) == "string" then
		if arg1 == "player" or arg1 == "target" or arg1 == "softinteract" or arg1 == "mouseover" then
			signal = signal .. " " .. arg1
		elseif arg1:find("^nameplate") then
			signal = signal .. " nameplate"
		end
	end
	Record(signal)
end)

-- The catch press: Interact runs C_PlayerInteractionManager.InteractUnit.
if C_PlayerInteractionManager and C_PlayerInteractionManager.InteractUnit and hooksecurefunc then
	pcall(hooksecurefunc, C_PlayerInteractionManager, "InteractUnit", function()
		B:Box("press (Interact)")
		if recording and not pressAt then pressAt = GetTime() end
	end)
end

function B:Start()
	self:Stop()
	StartBox()
	local d = db()
	if d.done and not d.signal then return end -- gave up: nothing to watch for
	wipe(rec)
	wipe(last)
	castAt, pressAt = GetTime(), nil
	analyzed = false
	recording = true
	sampler:Show()
	if not listening then listening = pcall(events.RegisterAllEvents, events) end
end

function B:Stop()
	if box then
		B:Box("cast ended")
		box = nil
	end
	recording = false
	sampler:Hide()
end

-- Bite alert from a signal the finder proved.
function B:OnSignal(signal, now)
	local d = db()
	if d.signal ~= signal or S.phase ~= "catch" or S.biteAt then return end
	if not S.bobberAt or now < S.bobberAt + SETTLE then return end
	F:BiteAlert(now)
end

local function Lead(sec) return ("%.1fs"):format(sec) end

-- A camera move while waiting can trip a signal once; forgive one in three.
local function AllowedNoise(d) return math.floor(d.catches / 3) end

-- Called when a fish is looted from the bobber.
function B:OnCatch()
	B:Box("caught a fish")
	if analyzed or not castAt or not S.bobberAt then return end
	analyzed = true
	local d = db()
	if d.done and not d.signal then return end

	local press = pressAt or (GetTime() - 0.4)
	local settle = S.bobberAt + SETTLE
	local winStart = math.max(settle, press - WINDOW)
	local hits, noisy = {}, {}
	for _, r in ipairs(rec) do
		local t, signal = r[1], r[2]
		if t >= settle and t < winStart then
			noisy[signal] = true
		elseif t >= winStart and t < press - 0.05 and not hits[signal] then
			hits[signal] = press - t
		end
	end
	local waited = winStart - settle

	d.catches = d.catches + 1
	for signal in pairs(hits) do
		local st = d.signals[signal] or { hits = 0, clean = 0, noisy = 0 }
		d.signals[signal] = st
		st.hits = st.hits + 1
		if not noisy[signal] and waited >= 2 then st.clean = st.clean + 1 end
	end
	for signal in pairs(noisy) do
		local st = d.signals[signal] or { hits = 0, clean = 0, noisy = 0 }
		d.signals[signal] = st
		st.noisy = st.noisy + 1
	end

	-- the armed signal must keep showing up before catches
	if d.signal then
		if not hits[d.signal] then
			d.misses = (d.misses or 0) + 1
			if d.misses >= 2 then
				U.Print(("bite signal \"%s\" missed twice, learning again."):format(d.signal))
				B:Reset()
			end
		else
			d.misses = 0
		end
		return
	end

	-- report what this catch showed
	local list = {}
	for signal, lead in pairs(hits) do
		if not noisy[signal] then list[#list + 1] = { signal, lead } end
	end
	table.sort(list, function(a, b) return a[1] < b[1] end)
	local parts = {}
	for i = 1, math.min(#list, 6) do
		parts[#parts + 1] = ("%s (%s before)"):format(list[i][1], Lead(list[i][2]))
	end
	if ns.db.debug then
		U.Print(("bite finder, catch %d: %s."):format(d.catches,
			#parts > 0 and ("changed before your press: " .. table.concat(parts, ", ")) or "nothing changed before your press"))
	end

	-- a signal that showed up before every catch and not while waiting
	local best
	for signal, st in pairs(d.signals) do
		if signal ~= "mouse lost the bobber" and st.hits == d.catches and st.noisy <= AllowedNoise(d)
			and st.clean >= 1 and d.catches >= NEEDED then
			if not best or st.clean > d.signals[best].clean or (st.clean == d.signals[best].clean and signal < best) then
				best = signal
			end
		end
	end
	if best then
		d.signal = best
		U.Print(("found a bite signal: %s. Bite alert on, no hovering needed."):format(best))
		return
	end

	local alive = false
	for signal, st in pairs(d.signals) do
		if signal ~= "mouse lost the bobber" and st.hits == d.catches and st.noisy <= AllowedNoise(d) then
			alive = true
		end
	end
	if not alive and d.catches >= GIVE_UP then
		d.done = true
		if ns.db.debug then
			U.Print(("bite finder: nothing in %d catches shows the bite to addons."):format(d.catches))
		end
	end
end

function B:Status()
	local d = db()
	if d.signal then
		return ("bite alert on (signal: %s)"):format(d.signal)
	elseif d.done then
		return "bite alert: rest your mouse on the bobber (nothing else shows the bite; /fish bite reset to relearn)"
	end
	return ("bite alert: rest your mouse on the bobber; also learning other signals (%d/%d catches)"):format(d.catches, NEEDED)
end

function B:Reset()
	local d = db()
	d.catches, d.misses, d.signal, d.done = 0, 0, nil, false
	wipe(d.signals)
end
