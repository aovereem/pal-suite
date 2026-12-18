-- GroupPal's Guild tab and PalKit's guild share. Run: node run.js .. test_guild.lua
local fails = 0
local function ok(c, m) if not c then fails = fails + 1; out("FAIL " .. m) else out("ok   " .. m) end end
local function strip(s)
	s = tostring(s):gsub("|T[^|]*|t ?", "")
	return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
local function fire(e, ...) for _, f in ipairs(T.events[e] or {}) do f.scripts.OnEvent(f, e, ...) end end
local function joined(lines)
	local t = {}
	for _, l in ipairs(lines) do t[#t + 1] = strip((l[1] or "") .. " | " .. (l[2] or "")) end
	return table.concat(t, "\n")
end
local function find(lines, pat) for _, l in ipairs(lines) do if strip(l[1] or ""):find(pat) then return l end end end
local function printed(pat) for _, p in ipairs(T.printed) do if strip(p):find(pat) then return true end end end

-- the guild world on top of GroupPal's mock
T.sent, T.invited = {}, {}
function GetTime() return T.now end
function GetNormalizedRealmName() return "Testrealm" end
T.guild = "Pals"
function IsInGuild() return T.guild ~= nil end
function GetGuildInfo() return T.guild end
T.roster = { { "Me-Testrealm", 31, true, "WARLOCK" }, { "Grukk-Testrealm", 32, true, "WARRIOR" },
	{ "Zul-Testrealm", 30, false, "PRIEST" } }
function GetNumGuildMembers() return #T.roster end
function GetGuildRosterInfo(i) local r = T.roster[i]; return r[1], "", 0, r[2], "", "", "", "", r[3], 0, r[4] end
C_ChatInfo = { RegisterAddonMessagePrefix = function() return true end,
	SendAddonMessage = function(prefix, text, channel) T.sent[#T.sent + 1] = { prefix, text, channel }; return 0 end }
RAID_CLASS_COLORS = { WARLOCK = { colorStr = "ff8787ed" } }
T.quests = { { "Razorfen Kraul", true, 1101 }, { "Blueleaf Tubers", false, 1101 }, { "Willix the Importer", false, 1144 },
	{ "The Barrens", true }, { "Wharfmaster Dizzywig", false, 1069 }, { "Echeyakee", false, 881, 3 } }
C_QuestLog = { GetNumQuestLogEntries = function() return #T.quests end,
	GetInfo = function(i) local q = T.quests[i]; return { title = q[1], isHeader = q[2], questID = (not q[2]) and q[3] or nil, suggestedGroup = q[4] or 0 } end,
	IsComplete = function() return false end }
T.items[200] = { "Staff of Jordan", 3, 30, 25, "INVTYPE_2HWEAPON", 900, 2, 10 }
T.items[201] = { "Mantle", 2, 30, 25, "INVTYPE_SHOULDER", 900, 4, 1 }
T.items[104] = { "Bound Robe", 3, 30, 25, "INVTYPE_CHEST", 900, 4, 1 }
T.gbag = { { 100, false }, { 102, false }, { 103, false }, { 104, true }, { 2589, false } }
T.gbank = { { 201, false } }
C_Container = {
	GetContainerNumSlots = function(bag) if bag == 0 then return #T.gbag elseif bag == -1 then return #T.gbank end return 0 end,
	GetContainerNumFreeSlots = function() return 5, 0 end,
	GetContainerItemInfo = function(bag, slot)
		local b = (bag == 0 and T.gbag or bag == -1 and T.gbank or {})[slot]
		local i = b and T.items[b[1]]
		return b and { itemID = b[1], stackCount = 1, quality = i and i[2], isBound = b[2] }
	end,
}
T.groupSize = 0
function GetNumGroupMembers() return T.groupSize end
C_PartyInfo = { InviteUnit = function(n) T.invited[#T.invited + 1] = n end }
function ChatFrame_SendTell(n) T.told = n end
function ChatEdit_GetActiveWindow() return { Insert = function(_, t) T.inserted = t end } end
function GetCursorInfo() if T.cursor then return "item", T.cursor end end
function ClearCursor() T.cursor = nil end

local G, GT, GS = NS.Guild, NS.GuildTab, NS.Kit.GuildShare
local function drain() for _ = 1, 60 do if T.ticker then T.ticker() end end end
fire("ADDON_LOADED", "GroupPal")
ok(GroupPalDB.settings.guildShare == true and GroupPalDB.settings.guildSpares == true, "guild sharing on by default")
fire("GUILD_ROSTER_UPDATE")
fire("PLAYER_LOGIN")
T.RunTimers(); T.RunTimers(); drain()
local hello, who = false, false
for _, s in ipairs(T.sent) do
	if s[1] == "GroupPalG" then
		ok(s[3] == "GUILD", "guild messages go to GUILD only")
		if s[2]:find("^V:") then hello = true end
		if s[2] == "W" then who = true end
	end
end
ok(hello and who, "says hello to the guild at login")

local p = G.Profile()
ok(p.lvl == 31 and p.cls == "WARLOCK", "level and class")
ok(p.n["Razorfen Kraul"] and p.n["Razorfen Kraul"].q == 2, "dungeon quests counted under the dungeon header")
ok(p.q[1101] and p.q[1101].d and p.q[881] and not p.q[881].d and not p.q[1069], "dungeon and group quests kept, solo quests not")
ok(p.s[100] and p.s[103] and not p.s[102] and not p.s[104] and not p.s[2589], "spares: tradeable green+ gear only")
local back = G.Parse(G.Serialize(p))
ok(back.n["Razorfen Kraul"].q == 2 and back.q[881].t == "Echeyakee" and back.s[103] and back.lvl == 31, "wire format round trip")

local function Arrive(name, prof)
	local payload = G.Serialize(prof)
	local hash = GS.Hash(payload)
	local n = math.max(1, math.ceil(#payload / 200))
	for i = 1, n do G.share.net:Receive("GroupPalG", ("D:%s:%d:%d:%s"):format(hash, i, n, payload:sub((i - 1) * 200 + 1, i * 200)), "GUILD", name) end
end
Arrive("Grukk-Testrealm", { lvl = 32, cls = "WARRIOR", n = { ["Razorfen Kraul"] = { q = 1, u = 0 } },
	q = { [881] = { t = "Echeyakee" } }, w = { [100] = true }, s = { [200] = true } })
Arrive("Zul-Testrealm", { lvl = 30, cls = "PRIEST", n = { ["Razorfen Kraul"] = { q = 0, u = 2 }, ["Wailing Caverns"] = { q = 1, u = 0 } },
	q = {}, w = {}, s = { [201] = true } })
Arrive("Me-Other Realm", { lvl = 1, cls = "WARLOCK", n = { Gnomeregan = { q = 9, u = 0 } }, q = {}, w = {}, s = {} })
G.share.net:Receive("GroupPalG", "D:zz:1:1:junk", "PARTY", "Bob-Testrealm")
ok(G.MemberCount() == 2, "two guildies stored; my own echo and non-guild messages ignored: " .. G.MemberCount())

-- Guild tab
NS.Window.Open("guild")
local lines, summary = GT.Lines()
local txt = joined(lines)
out(strip(summary)); out(txt)
ok(txt:find("^Dungeons | who needs it\nRazorfen Kraul  24 | 1 online of 2"), "my dungeon first with how many guildies online need it")
ok(strip(find(lines, "Wailing Caverns")[2]):find("0 online of 1"), "a guildie's dungeon, offline only")
ok(txt:find("City of Dalaran  28 | nobody yet"), "my level's dungeons nobody asked for yet")
local rfk = find(lines, "Razorfen Kraul")
ok(strip(rfk[4]):find("You 31 online: 2 quests") and strip(rfk[4]):find("Grukk 32 online: 1 quest") and strip(rfk[4]):find("Zul 30 offline: 2 upgrades"), "tooltip: who, level, online, why")
rfk[3]("LeftButton")
ok(#T.invited == 1 and T.invited[1] == "Grukk", "click invites online guildies who need it")
ok(printed("Invited Grukk for Razorfen Kraul"), "says who was invited")
T.invited = {}; T.groupSize = 5
rfk[3]("LeftButton")
ok(#T.invited == 0 and printed("party is full"), "a full party invites nobody")
T.groupSize = 0
find(lines, "City of Dalaran")[3]("RightButton")
ok(GroupPalDB.guild.lfg["City of Dalaran"] and G.Mine().n["City of Dalaran"].l, "right-click asks the guild for a group (shared)")
lines = GT.Lines()
ok(strip(find(lines, "City of Dalaran")[2]):find("only you so far"), "then it's mine, nobody else yet")
find(lines, "City of Dalaran")[3]("RightButton")
ok(not GroupPalDB.guild.lfg["City of Dalaran"], "right-click again stops asking")
local routed
MapPalAPI = { RouteTo = function(m, x, y, n) routed = n; return true end }
IsAltKeyDown = function() return true end
rfk[3]("LeftButton")
IsAltKeyDown = function() return false end
ok(routed == "Razorfen Kraul entrance", "Alt+click routes to the entrance")
MapPalAPI = nil
ok(txt:find("Group quests | who has it\nEcheyakee | You, Grukk"), "group quest shared with a guildie")

-- spares
ok(txt:find("Cloth Hood | wanted by Grukk 32 online"), "my spare hood is wanted by Grukk")
ok(txt:find("Spare gear for you | who has it\nNone right now"), "no spare upgrades before I want anything")
find(lines, "Cloth Hood")[3]("LeftButton")
ok(T.told == "Grukk" and T.inserted:find("I have a spare item:100"), "click offers it in a whisper")
T.cursor = 200
find(lines, "Wish list")[3]("LeftButton")
ok(GroupPalDB.guild.wants[200] and T.cursor == nil, "pick up an item, click the wish list: it's added")
lines, summary = GT.Lines()
txt = joined(lines)
ok(txt:find("Spare gear for you | who has it\nStaff of Jordan | Grukk 32 online"), "Grukk's spare staff is now listed for me")
ok(G.Mine().w[200], "wish list is shared")
WarlockPalAPI = { BisFor = function(id) if id == 201 then return { slot = "Shoulder", rank = 1, gain = 10, pct = 12 } end end }
local forMe = G.Spares()
ok(#forMe == 2 and forMe[2].id == 201 and forMe[2].why:find("best%-in%-slot #1 for Shoulder"), "WarlockPal best-in-slot upgrades count as wanted")
WarlockPalAPI = nil
find(lines, "Cloth Hood")[3]("RightButton")
ok(GroupPalDB.guild.keep[100] and not G.Mine().s[100], "right-click keeps a spare (hidden from the guild)")
find(lines, "Wish list")[3]("RightButton")
ok(next(GroupPalDB.guild.wants) == nil, "right-click clears the wish list")
fire("BANKFRAME_OPENED")
ok(G.Profile().s[201], "bank gear counts once the bank was open")

-- tooltips
GameTooltip.lines = {}
local function dl(self, l, r) self.lines[#self.lines + 1] = l .. " = " .. r end
GameTooltip.AddDoubleLine = dl
G.Fill(GameTooltip, 103)
ok(#GameTooltip.lines == 0, "nothing on items nobody has or wants")
GroupPalDB.guild.keep[100] = nil; G.Publish()
GameTooltip.groupPalGuildFor = nil
G.Fill(GameTooltip, 100)
ok(table.concat(GameTooltip.lines, "\n"):find("Wanted by = .*Grukk"), "item tooltip: who wants it")

-- sharing off: nothing is sent when asked
GroupPalDB.settings.guildShare = false
T.sent = {}
G.share.net:Receive("GroupPalG", "R:Me-Testrealm:" .. G.share.myHash, "GUILD", "Zul-Testrealm")
local dumped = false
for _, s in ipairs(T.sent) do if s[2]:find("^D:") then dumped = true end end
ok(not dumped, "sharing off: nothing sent")
ok(GT.Lines() and select(2, GT.Lines()):find("sharing is off"), "the tab says sharing is off")
GroupPalDB.settings.guildShare = true
G.share.net:Receive("GroupPalG", "R:Me-Testrealm:" .. G.share.myHash, "GUILD", "Zul-Testrealm")
drain()
for _, s in ipairs(T.sent) do if s[2]:find("^D:") then dumped = true end end
ok(dumped, "sharing on: sent when asked")

-- someone leaves
table.remove(T.roster, 2)
fire("GUILD_ROSTER_UPDATE")
ok(G.MemberCount() == 1, "members who left the guild are hidden")
T.guild = nil
lines, summary = GT.Lines()
ok(#lines == 0 and summary:find("not in a guild"), "no guild: says why")
T.guild = "Pals"

-- settings rows read alone
do
	for _, g in ipairs({ "WarlockPalAPI", "CraftPalDB", "MapPalAPI", "NotePalAPI", "QuestPalAPI", "CashPalAPI" }) do _G[g] = nil end
	NS.Minimap.ToggleMenu(nil)
	local m = _G["GroupPalMenu"]
	local function readAll(menu)
		for _, row in ipairs(menu and menu.rows or {}) do
			local item = row.item
			if item and item[2] then
				local okR, v = pcall(item[2])
				ok(okR, "alone: row '" .. tostring(item[1]) .. "' reads")
			end
		end
	end
	readAll(m); readAll(rawget(m, "advanced"))
	ok(pcall(NS.Window.Open, "guild"), "alone: Guild tab opens")
end

out(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
