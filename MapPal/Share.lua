-- Guild roads: stretches of road you learn are sent to guildmates who also
-- run MapPal, and theirs come to you, so everyone's routes improve faster.
-- New stretches go out as you ride; once per session your older ones trickle
-- out slowly too. Only guild members are listened to.
local _, ns = ...
local U = ns.U
local Sh = {}
ns.Share = Sh

local PREFIX = "MapPalR"
local EVERY = 3          -- seconds between messages
local PER_MSG = 10       -- stretches per message (fits the 255-character limit)
local out = {}           -- queued "inst,ax,ay,bx,by"
local backlogDone = false
Sh.received = 0

local function S() return ns.db.settings end
local function On() return S().shareRoads ~= false and IsInGuild and IsInGuild() end

local function Enc(inst, ax, ay, bx, by)
	return ("%d,%d,%d,%d,%d"):format(inst, math.floor(ax + 0.5), math.floor(ay + 0.5), math.floor(bx + 0.5), math.floor(by + 0.5))
end

function Sh.Queue(inst, ax, ay, bx, by)
	if #out < 5000 then out[#out + 1] = Enc(inst, ax, ay, bx, by) end
end

-- Builds one message from the queue: "1;inst,ax,ay,bx,by;..."
function Sh.NextMessage()
	if #out == 0 then return nil end
	local parts = { "1" }
	for _ = 1, PER_MSG do
		local s = table.remove(out, 1)
		if not s then break end
		parts[#parts + 1] = s
	end
	return table.concat(parts, ";")
end

function Sh.Receive(text)
	local ver, rest = text:match("^(%d+);(.*)$")
	if ver ~= "1" then return 0 end
	local n = 0
	for seg in rest:gmatch("[^;]+") do
		local inst, ax, ay, bx, by = seg:match("^(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+)$")
		if inst then
			ns.Roads.AddSegment(tonumber(inst), tonumber(ax), tonumber(ay), tonumber(bx), tonumber(by))
			n = n + 1
		end
	end
	Sh.received = Sh.received + n
	return n
end

local function Me()
	local name, realm = UnitName and UnitName("player")
	return name
end

local function Send()
	if not On() then return end
	if not backlogDone then
		backlogDone = true
		ns.Roads.EachLink(Sh.Queue)
	end
	local msg = Sh.NextMessage()
	if msg and C_ChatInfo and C_ChatInfo.SendAddonMessage then
		pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "GUILD")
	end
end

function Sh.Init()
	ns.Roads.OnNewLink = function(...) if S().shareRoads ~= false then Sh.Queue(...) end end
	if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
	local f = CreateFrame("Frame")
	pcall(f.RegisterEvent, f, "CHAT_MSG_ADDON")
	f:SetScript("OnEvent", function(_, _, prefix, text, channel, sender)
		if prefix ~= PREFIX or channel ~= "GUILD" or S().shareRoads == false then return end
		local who = sender and sender:match("^([^%-]+)") or sender
		if who == Me() then return end
		U.Guard("reading a guildmate's roads", function() Sh.Receive(text) end)
	end)
	if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(EVERY, function() U.Guard("sharing roads", Send) end) end
end
