local ns = NS
local pass, fail = 0, 0
local function ok(c, msg) if c then pass = pass + 1 else fail = fail + 1; out("FAIL: " .. msg) end end
local D, C, U = ns.Data, ns.Comm, ns.U

Fire("ADDON_LOADED", "CraftPal")
ok(ns.db.settings.share and ns.db.settings.tooltip, "defaults")
Fire("PLAYER_LOGIN")
Fire("GUILD_ROSTER_UPDATE")
ok(ns.ready, "started")
local mine = D.Mine()
ok(mine.profs.Alchemy and mine.profs.Alchemy[1] == 230, "professions read")
local sawV, sawW
for _, m in ipairs(SENT) do if m.text:match("^V:") then sawV = true end if m.text == "W" then sawW = true end end
ok(sawV and sawW, "hello sent V and W")

-- base36 + hash
ok(U.Dec(U.Enc(25000)) == 25000, "base36 round trip")
ok(U.Hash("abc") == U.Hash("abc") and U.Hash("abc") ~= U.Hash("abd"), "hash")

-- scanning the open Alchemy window (modern API)
Fire("TRADE_SKILL_SHOW")
ok(mine.rec.Alchemy and mine.rec.Alchemy.i[3382] and mine.rec.Alchemy.i[2454] and not mine.rec.Alchemy.i[5997], "modern scan: learned only")
ok(ns.db.diag.lastScan.api == "modern", "diag api")

-- our own guild message echoed back with another realm spelling is ignored
SENT = {}
Fire("CHAT_MSG_ADDON", "CraftPal", "V:zzzz:1.0.2", "GUILD", "Ann-Doctor")
ok(#SENT == 0, "own echo (other realm spelling) ignored")
D.Guild().members["Ann-Doctor"] = { profs = {}, rec = {} }
D.Publish()
ok(D.Guild().members["Ann-Doctor"] == nil, "stale self entry purged")

-- serialize / parse round trip
local payload = D.Serialize(mine)
local p = D.Parse(payload)
ok(p.profs.Alchemy[1] == 230 and #p.rec.Alchemy.i == 2, "parse round trip " .. payload)

-- Bob announces; we whisper him R
local bob = { profs = { Alchemy = { 300, 300 }, Enchanting = { 120, 150 } },
	rec = { Alchemy = { i = { [3382] = true, [929] = true } }, Enchanting = { i = {}, s = { [7418] = true } } } }
local bobPayload = string.rep("", 0) .. D.Serialize(bob)
-- make it long enough to need several chunks
for i = 1, 150 do bob.rec.Alchemy.i[20000 + i] = true end
bobPayload = D.Serialize(bob)
local bobHash = U.Hash(bobPayload)
local function Pump(step, n) for i = 1, n or 40 do NOW = NOW + (step or 2); for _, f in ipairs(EVENTS.CHAT_MSG_ADDON) do if f._scripts.OnUpdate then f._scripts.OnUpdate(f, 1) end end end end
Pump()
SENT = {}
Fire("CHAT_MSG_ADDON", "CraftPal", "V:" .. bobHash .. ":1.0.0", "GUILD", "Bob-Testrealm")
Pump()
ok(SENT[1] and SENT[1].text == "R:Bob-Testrealm:" .. bobHash and SENT[1].channel == "GUILD" and not SENT[1].target, "asked Bob for data over GUILD")
for _, m in ipairs(SENT) do ok(m.channel ~= "WHISPER", "never whispers") end
-- Bob's chunks arrive out of order
local CH = 200
local total = math.ceil(#bobPayload / CH)
ok(total >= 2, "multi-chunk payload (" .. total .. ")")
for n = total, 1, -1 do
	Fire("CHAT_MSG_ADDON", "CraftPal", ("D:%s:%d:%d:%s"):format(bobHash, n, total, bobPayload:sub((n - 1) * CH + 1, n * CH)), "GUILD", "Bob-Testrealm")
end
local g = D.Guild()
ok(g.members["Bob-Testrealm"] and g.members["Bob-Testrealm"].hash == bobHash, "Bob stored")
ok(C.status.received == 1, "received count")

-- search
local rows, recipes = D.RecipeRows("troll", nil, true)
ok(#rows == 2 and rows[1].first and not rows[2].first, "two crafters of troll elixir")
ok(rows[1].who == "Bob-Testrealm", "higher rank online first")
rows = D.RecipeRows("minor health", nil, true)
ok(#rows == 1 and rows[1].kind == "s" and rows[1].who == "Bob-Testrealm", "enchant found by spell name")
rows = D.RecipeRows("", "Enchanting", true)
ok(#rows == 1, "profession filter")
local mrows = D.MemberRows("", nil, true)
ok(#mrows == 2, "members view")
mrows = D.MemberRows("enchant", nil, true)
ok(#mrows == 1 and mrows[1].who == "Bob-Testrealm", "member search by profession")

-- Bob goes offline
ROSTER[2][2] = false
Fire("GUILD_ROSTER_UPDATE")
rows = D.RecipeRows("troll", nil, false)
ok(#rows == 1 and rows[1].who == "Ann-Testrealm", "offline hidden")
ROSTER[2][2] = true
Fire("GUILD_ROSTER_UPDATE")

-- someone asks us: we send our data in chunks to GUILD, and it parses back
SENT = {}
Fire("CHAT_MSG_ADDON", "CraftPal", "R:Ann-Testrealm:" .. mine.hash, "GUILD", "Bob-Testrealm")
Pump(0, 10)
local parts = {}
for _, m in ipairs(SENT) do
	local h, n, t, chunk = m.text:match("^D:([%w]+):(%d+):(%d+):(.*)$")
	if h then ok(m.channel == "GUILD", "dump to guild"); parts[tonumber(n)] = chunk end
end
ok(table.concat(parts) == D.Serialize(mine), "our dump reassembles")
-- a request meant for someone else is ignored
SENT = {}
local mine2 = D.Mine()
Fire("CHAT_MSG_ADDON", "CraftPal", "R:Alice-Testrealm:abc", "GUILD", "Bob-Testrealm")
ok(#SENT == 0, "R for Alice ignored")
-- a second request right away is ignored (just sent)
SENT = {}
Fire("CHAT_MSG_ADDON", "CraftPal", "R:Ann-Testrealm:" .. mine.hash, "GUILD", "Alice-Testrealm")
ok(#SENT == 0, "no duplicate dump within 30s")

-- garbled data is rejected
Fire("CHAT_MSG_ADDON", "CraftPal", "D:zzz:1:1:Alchemy~1~1~abc~", "GUILD", "Alice-Testrealm")
ok(not g.members["Alice-Testrealm"], "bad hash rejected")

-- throttled sends wait and go out later
SEND_RESULT = 3
SENT = {}
C.Hello()
ok(C.QueueLength() > 0, "throttled message stays queued")
SEND_RESULT = nil
for i = 1, 20 do NOW = NOW + 2; for _, f in ipairs(EVENTS.CHAT_MSG_ADDON) do if f._scripts.OnUpdate then f._scripts.OnUpdate(f, 1) end end end
ok(C.QueueLength() == 0, "queue drained")

-- window + whisper
ns.Window.Toggle()
ok(CraftPalWindow:IsShown(), "window shown")
CraftPalWindow.search:SetText("troll")
CraftPalWindow.search._scripts.OnTextChanged(CraftPalWindow.search)
local b = CraftPalWindow.buttons[1]
ok(rawget(b, "row") and b.row.who == "Bob-Testrealm", "first row is Bob")
b.whoBtn:Click()
ok(TELL == "Bob-Testrealm" and EDITBOX._text:find("Troll", 1, true), "whisper prepared: " .. tostring(EDITBOX and EDITBOX._text))
CraftPalWindow.search:SetText("")
CraftPalWindow.tabs[2]:Click()
ok(rawget(CraftPalWindow.buttons[1], "row") and CraftPalWindow.buttons[1].row.profs, "members tab draws")
local icons = CraftPalWindow.profIcons
ok(#icons == 4 and rawget(icons[1], "prof") == nil and icons[2].prof == "Alchemy", "icon row: All + 3 professions")
icons[4]:Click()
ok(CraftPalWindow.prof == "Herbalism" and CraftPalWindow.profLabel:GetText() == "Herbalism", "picked Herbalism by icon")
ok(icons[4].icon._tex:find("NatureTouch"), "Herbalism icon")
icons[1]:Click()
ok(rawget(CraftPalWindow, "prof") == nil, "back to All")

-- tooltip
local tip = MakeFrame()
ns.Tooltip.Fill(tip, 3382)
ok(tip._lines and tip._lines[2]:find("Bob") and tip._lines[2]:find("Ann"), "tooltip names crafters")

-- menu
ns.Minimap.ToggleMenu(nil)
ok(CraftPalMenu:IsShown(), "menu")
for _, row in ipairs(CraftPalMenu.rows) do row:Click() end
ok(CraftPalMinimapButton ~= nil, "minimap button named for DockPal")

-- dropping a profession removes its recipes
PROFS[1] = { "Tailoring", 50, 75 }
Fire("SKILL_LINES_CHANGED")
ok(not mine.rec.Alchemy and mine.profs.Tailoring, "dropped Alchemy")

-- classic API fallback
SAVED_TSUI = C_TradeSkillUI
C_TradeSkillUI = nil
function GetTradeSkillLine() return "Tailoring", 50, 75 end
function GetNumTradeSkills() return 3 end
local TS = { { "Cloth", "header" }, { "Linen Bolt", "trivial", "|Hitem:2996|h" }, { "Ench", "easy", nil, "|Henchant:7418|h" } }
function GetTradeSkillInfo(i) return TS[i][1], TS[i][2] end
function GetTradeSkillItemLink(i) return TS[i][3] end
function GetTradeSkillRecipeLink(i) return TS[i][4] end
Fire("TRADE_SKILL_SHOW")
ok(mine.rec.Tailoring and mine.rec.Tailoring.i[2996] and mine.rec.Tailoring.s[7418], "classic scan")

-- no guild: nothing breaks
IN_GUILD = false
C.Hello()
ok(D.Guild() == nil, "no guild")


IN_GUILD = true
C_TradeSkillUI = SAVED_TSUI
-- the menu test above flipped every setting and forgot the guild: start clean
for k, v in pairs({ share = true, tooltip = true, showOffline = true, tooltipCost = true, boardNotice = true }) do ns.db.settings[k] = v end
PROFS[1] = { "Alchemy", 230, 300 }
Fire("SKILL_LINES_CHANGED")
Fire("TRADE_SKILL_SHOW")
for n = 1, total do
	Fire("CHAT_MSG_ADDON", "CraftPal", ("D:%s:%d:%d:%s"):format(bobHash, n, total, bobPayload:sub((n - 1) * CH + 1, n * CH)), "GUILD", "Bob-Testrealm")
end
ok(D.Guild().members["Bob-Testrealm"], "Bob back after the forget test")

-- ================= 1.1: materials, cost, craft vs buy
local M = ns.Mats
local troll = M.Get("i3382")
ok(troll and #troll.list == 3 and troll.made == 1, "reagents learned from the schematic (optional slot skipped)")
ok(M.Price(2449) == 250, "CashPal scan price newer than fetch file wins")
ok(M.Price(2447) == 100, "fetch file price")
local cost = M.Cost("i3382")
-- need 1 Peacebloom(100) have 3, 2 Earthroot(250) have 1, 1 Vial(40) have 0
ok(cost.total == 100 + 500 + 40, "materials total " .. tostring(cost.total))
ok(cost.toBuy == 250 + 40, "still to buy " .. tostring(cost.toBuy))
ok(cost.buyTotal == 5000 and cost.saving == 5000 - 640, "craft vs buy")
ok(U.Money(12345):gsub("|TInterface\\MoneyFrame\\UI%-(%a)%a-Icon[^|]*|t", string.lower) == "1g 23s 45c", "money format with coin pictures")

-- reagents asked for over the guild and answered by whoever has them
SENT = {}
M.Ask("i9876")
ok(SENT[#SENT].text == "M:i9876" and SENT[#SENT].channel == "GUILD", "asked for unknown reagents")
SENT = {}
M.Ask("i9876")
ok(#SENT == 0, "not asked twice within a minute")
Fire("CHAT_MSG_ADDON", "CraftPal", "N:i9876:1:" .. U.Enc(2447) .. "*" .. U.Enc(4), "GUILD", "Bob-Testrealm")
ok(M.Get("i9876") and M.Get("i9876").list[1][2] == 4, "answer stored")
SENT = {}
Fire("CHAT_MSG_ADDON", "CraftPal", "M:i3382", "GUILD", "Bob-Testrealm")
ok(SENT[#SENT] and SENT[#SENT].text:match("^N:i3382:"), "we answer what we know")

-- materials panel
ns.Window.Toggle("recipes")
CraftPalWindow.search:SetText("troll")
CraftPalWindow.search._scripts.OnTextChanged(CraftPalWindow.search)
local row = CraftPalWindow.buttons[1]
row:Click()
local p = CraftPalWindow.panel
ok(p.lines[1]._shown and p.lines[1].count:GetText():find("3|r/1"), "panel shows bags/need")
function SumText(p)
	local parts = {}
	for _, s in ipairs(p.sums) do if s.label._shown then parts[#parts + 1] = tostring(s.label:GetText()) .. " = " .. tostring(s.value:GetText()) end end
	parts[#parts + 1] = tostring(p.summary:GetText())
	return table.concat(parts, "\n")
end
ok(SumText(p):find("Crafting is cheaper"), "panel verdict: " .. SumText(p))
-- whisper still one click on the crafter's name
TELL = nil
row.whoBtn:Click()
ok(TELL == "Bob-Testrealm", "crafter name whispers")

-- tooltip cost line
local tip2 = MakeFrame()
ns.Tooltip.Fill(tip2, 3382)
ok(table.concat(tip2._lines or {}, "\n"):find("Crafting saves"), "tooltip cost line")

-- ================= request board
SENT = {}
p.note:SetText("for my alt: please")
p.b2:Click() -- Post request
local q = SENT[#SENT]
ok(q and q.text:match("^Q:[%w]+:i3382:1:for my alt  please$"), "request posted: " .. tostring(q and q.text))
local rows = ns.Board.Rows("", true)
ok(#rows == 1 and rows[1].mine, "own request on the board")
-- Bob claims it (he spells my realm differently)
local myId = rows[1].req.id
Fire("CHAT_MSG_ADDON", "CraftPal", "K:Ann#" .. myId, "GUILD", "Bob-Testrealm")
ok(rows[1].req.claim == "Bob-Testrealm", "claimed by Bob")
-- Bob posts a request I can craft: notice in chat
PRINTS = {}
Fire("CHAT_MSG_ADDON", "CraftPal", "Q:abc:i2454:2:asap", "GUILD", "Bob-Testrealm")
ok(#ns.Board.Rows("", true) == 2, "Bob's request stored")
ok(PRINTS[1] and PRINTS[1]:find("you can craft it"), "notice for a request I can craft")
local bobReq
for _, r in ipairs(ns.Board.Rows("", true)) do if not r.mine then bobReq = r.req end end
SENT = {}
ns.Board.Claim(bobReq)
ok(SENT[1].text == "K:bob#abc", "claim sent")
-- hello re-sends my request and my claim
SENT = {}
C.Hello()
local sawQ, sawK = false, false
for _, m in ipairs(SENT) do if m.text:match("^Q:") then sawQ = true end if m.text == "K:bob#abc" then sawK = true end end
ok(sawQ and sawK, "hello re-sends requests and claims")
-- Bob closes his
Fire("CHAT_MSG_ADDON", "CraftPal", "X:abc", "GUILD", "Bob-Testrealm")
ok(#ns.Board.Rows("", true) == 1, "Bob closed his request")
-- I close mine from the panel
CraftPalWindow.tabs[3]:Click()
CraftPalWindow.search:SetText("")
CraftPalWindow.search._scripts.OnTextChanged(CraftPalWindow.search)
CraftPalWindow.buttons[1]:Click()
ok(p.b1:GetText() == "Close request", "close button on own request")
SENT = {}
p.b1:Click()
ok(SENT[1] and SENT[1].text == "X:" .. myId and ns.Board.Count() == 0, "closed")

-- ================= cooldowns
local function Drain() for i = 1, 40 do NOW = NOW + 2; for _, f in ipairs(EVENTS.CHAT_MSG_ADDON) do if f._scripts.OnUpdate then f._scripts.OnUpdate(f, 1) end end end end
Drain()
local mineCD = D.Mine().cd
ok(mineCD[11479] and mineCD[11479] > U.Now(), "transmute cooldown seen in the scan")
SENT = {}
C.Hello()
Drain()
local sawC
for _, m in ipairs(SENT) do if m.text:match("^C:") then sawC = m.text end end
ok(sawC and sawC:find(U.Enc(11479) .. ",", 1, true), "cooldowns shared")
Fire("CHAT_MSG_ADDON", "CraftPal", "C:" .. U.Enc(11479) .. ",0." .. U.Enc(11480) .. ",0", "GUILD", "Bob-Testrealm")
local cdRows = ns.Cooldowns.Rows("", true)
ok(#cdRows == 2, "transmutes collapse into one row per person: " .. #cdRows)
ok(cdRows[1].who == "Bob-Testrealm" and cdRows[1].left == 0 and cdRows[1].name == "Transmute", "Bob's transmute ready first")
-- casting it puts it on cooldown
RECIPES[11479].cd = 0
SPELLCD[11479] = 3600
D.Mine().cd[11479] = 0
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 11479)
ok(D.Mine().cd[11479] > U.Now(), "cast puts it on cooldown")
CraftPalWindow.tabs[4]:Click()
ok(CraftPalWindow.buttons[1].right:GetText():find("ready"), "cooldowns tab draws")

-- ================= missing recipes
local mrows = ns.Missing.Rows("", nil)
local names = {}
for _, r in ipairs(mrows) do names[#names + 1] = r.name end
out("missing: " .. table.concat(names, ", "))
ok(mrows[1].name == "Swiftness Potion" and mrows[1].onAH and mrows[1].price == 90000, "recipe on the AH nobody knows")
local trollListed, defense = false, false
for _, r in ipairs(mrows) do
	if r.name == "Weak Troll's Blood Elixir" then trollListed = true end
	if r.name == "Elixir of Minor Defense" and not r.onAH then defense = true end
end
ok(not trollListed, "known recipe not listed as missing")
ok(defense, "unlearned recipe from the window listed")
CraftPalWindow.tabs[5]:Click()
CraftPalWindow.buttons[1]:Click()
ok(p.summary:GetText():find("last seen on the AH"), "missing panel")

-- ================= leveling planner
Fire("TRADE_SKILL_SHOW")
local LV = ns.Level
ok(LV.MyProfessions()[1] == "Alchemy", "leveling knows my Alchemy")
local lrows, le = LV.Rows("Alchemy", "", false)
ok(#lrows == 2, "grey transmute left out: " .. #lrows)
ok(lrows[1].name == "Elixir of Lion's Strength" and math.abs(lrows[1].perPoint - 440) < 0.01, "cheapest point first (yellow 330/0.75)")
ok(lrows[2].diff == 0 and lrows[2].perPoint == 640 and lrows[2].canMake == 0, "orange troll elixir, 640 per point, bags short")
lrows = LV.Rows("Alchemy", "", true)
ok(lrows[1].name == "Weak Troll's Blood Elixir" and lrows[1].netPerPoint < 0, "selling the result makes troll elixir a profit")
ok(LV.Header("Alchemy", le, 2):find("Alchemy 230/300"), "header: " .. LV.Header("Alchemy", le, 2))
PROFS[1] = { "Alchemy", 231, 300 }
ok(LV.Header("Alchemy", le, 2):find("press Open Alchemy to update"), "stale colours flagged")
PROFS[1] = { "Alchemy", 230, 300 }
-- classic words map too
ok(LV.Norm("optimal") == 0 and LV.Norm("medium") == 1 and LV.Norm("easy") == 2 and LV.Norm("trivial") == 3, "classic difficulty words")
-- the tab
ns.db.settings.levelResale = false
ns.Window.Toggle("leveling")
CraftPalWindow.search:SetText("")
CraftPalWindow.search._scripts.OnTextChanged(CraftPalWindow.search)
ok(CraftPalWindow.profLabel:GetText() == "Alchemy", "my profession picked by default")
ok(CraftPalWindow.buttons[1].right:GetText():find("per point"), "row shows cost per point: " .. tostring(CraftPalWindow.buttons[1].right:GetText()))
CraftPalWindow.buttons[2]:Click()
local ptxt = SumText(p)
ok(ptxt:find("Cost per skill point") and ptxt:find("Profit per point") and ptxt:find("Points from 1 crafts"), "leveling panel: " .. ptxt)
-- crafts box scales the table
p.qty:SetText("3")
p.qty._scripts.OnTextChanged(p.qty, true)
ok(p.lines[2].count:GetText():find("/6"), "3 crafts need 6 Earthroot: " .. tostring(p.lines[2].count:GetText()))
ok(SumText(p):find("Points from 3 crafts"), "points for 3 crafts")
-- crafting from our window
ok(ns.Craft.IsOpen("Alchemy"), "the open profession is known after a scan")
ok(D.Mine().rid.i3382 == 100, "recipe id kept for crafting")
ok(not p.open._shown and p.craft._shown and p.craftAll._shown, "Craft buttons while Alchemy is open")
BAGS_OK = true
CRAFTED = nil
C_TradeSkillUI.CraftRecipe = function(id, n) CRAFTED = { id, n } end
CraftPalWindow.buttons[1]:Click()
local selKey = CraftPalWindow.sel and CraftPalWindow.sel.key
p.qty:SetText("2")
p.craft:Click()
ok(CRAFTED and CRAFTED[1] == D.Mine().rid[selKey] and CRAFTED[2] == 2, "Craft calls the game with the recipe and count: " .. tostring(CRAFTED and CRAFTED[1]))
ok(ns.db.diag.lastCraft.how == "CraftRecipe" and ns.db.diag.lastCraft.ok, "craft attempt logged")
TradeSkillFrame = MakeFrame()
ns.db.settings.quietWindow = true
local alpha
TradeSkillFrame.SetAlpha = function(self, a) alpha = a end
Fire("TRADE_SKILL_CLOSE")
ok(not ns.Craft.IsOpen("Alchemy"), "closing the profession is noticed")
ok(p.open._shown and p.open:GetText() == "Open Alchemy" and not p.craft._shown, "Open button replaces Craft when closed")
p.open._scripts.PreClick(p.open)
Fire("TRADE_SKILL_SHOW")
ok(alpha == 0, "the game's window is hidden when we open it")
ok(ns.Craft.IsOpen("Alchemy"), "open again after our click")
CraftPalWindow:Hide()
ok(alpha == 1 and not ns.Craft.IsOpen("Alchemy"), "closing our window closes the profession and restores the game's window")
Fire("TRADE_SKILL_SHOW")
ok(alpha == 1, "opening it yourself shows the game's window")
ns.Window.Toggle("leveling")
Fire("TRADE_SKILL_CLOSE")
ns.Window.Refresh()
ok(p.open._shown, "Open button back")
Fire("PLAYER_REGEN_DISABLED")
ok(not p.open._shown, "Open button leaves the window before combat")
Fire("PLAYER_REGEN_ENABLED")
ok(p.open._shown, "and comes back after")
ok(ns.Craft.SpellFor("Mining") == "Smelting" and ns.Craft.SpellFor("Herbalism") == nil, "profession spells")
local herb = false
for _, b in ipairs(CraftPalWindow.profIcons) do if b._shown and b.prof == "Herbalism" then herb = true end end
ok(not herb, "gathering skills not offered for crafting")
CraftPalWindow.buttons[1]:Click()

-- breakdown through what I craft myself (Earthroot made from 3 Linen here, as a stand-in for bolts)
ns.Mats.Learn("i2449", 1, { { 2589, 3 } })
D.Mine().rec.Alchemy.i[2449] = true
local tree, raw = ns.Mats.Tree("i3382", 2)
-- Earthroot: need 4, have 1 -> craft 3 -> 9 Linen
local earth
for _, r in ipairs(tree) do if r.id == 2449 then earth = r end end
ok(earth and earth.crafts == 3 and raw[2589] == 9 and raw[2447] == 2 and raw[2449] == nil, "breakdown to raw materials")
CraftPalWindow.buttons[2]:Click()
ok(p.lines[3].name:GetText():find("craft") or p.lines[2].name:GetText():find("craft"), "in-between craft marked in the table")

-- NotePal tracking (optional)
ok(not ns.ToNotePal.Available(), "no NotePal: buttons off")
ok(p.b1._shown and p.b1:GetText() == "Track recipe", "track button shown")
NP = {}
NotePalAPI = { Set = function(src, key, f) assert(src == "CraftPal"); NP[key] = f end,
	Clear = function(src, group) for k, v in pairs(NP) do if v.group == group then NP[k] = nil end end end }
ok(ns.ToNotePal.TrackRecipe("i3382", 2), "track recipe")
ok(NP["step:i3382:2449"] and NP["step:i3382:2449"].text == "Craft 3 Earthroot" and NP["step:i3382:2449"].order == 1, "in-between craft first: " .. tostring(NP["step:i3382:2449"] and NP["step:i3382:2449"].text))
ok(NP["craft:i3382"].text == "Craft 2 Weak Troll's Blood Elixir" and NP["craft:i3382"].order == 2, "then the recipe")
ok(ns.ToNotePal.TrackMaterials("i3382", 2), "track materials")
local rawTexts = {}
for k, f in pairs(NP) do if k:match("^raw:") then rawTexts[#rawTexts + 1] = f.text end end
table.sort(rawTexts)
out("raw tasks: " .. table.concat(rawTexts, " | "))
ok(#rawTexts == 3, "three raw materials (peacebloom, linen, vial)")
ns.ToNotePal.TrackMaterials("i3382", 5)
local n = 0
for k in pairs(NP) do if k:match("^raw:") then n = n + 1 end end
ok(n == 3, "tracking again replaces the old list")
NotePalAPI = nil
ok(p.sub:GetText():find("orange"), "panel says orange")

-- menu still works with the new rows
for _, r in ipairs(CraftPalMenu.rows) do r:Click() end
ok(true, "menu rows clickable")

for _, l in ipairs(PRINTS) do out("print: " .. l) end
-- 1.7.0: the Guild crafters tab on the game's profession window
do
	local T, w = ns.SideTab, ns.Window.Frame()
	w:Hide()
	ok(T.Install() == false, "no profession window: no tab")
	local pf = CreateFrame("Frame", "ProfessionsFrame")
	pf.ProfessionsOverviewTab = CreateFrame("Frame")
	pf.rightProfessionTabs = { CreateFrame("Frame"), CreateFrame("Frame") }
	pf.rightProfessionTabs[2]:Hide()
	ns.Craft.open = "Alchemy"
	Fire("TRADE_SKILL_SHOW")
	local tab = _G.CraftPalProfessionTab
	ok(tab ~= nil, "tab made on TRADE_SKILL_SHOW")
	tab:Click()
	ok(w:IsShown() and w.mode == "recipes" and w.prof == "Alchemy", "tab opens Recipes for the open profession")
	ok(tab:GetChecked() == true, "tab lit")
	pf:Hide()
	ok(not w:IsShown() and tab:GetChecked() == false, "closing the profession closes it")
	pf:Show(); tab:Click(); tab:Click()
	ok(not w:IsShown(), "second click closes")
	ok(pf._shown, "the game's window is left alone")
end

out(("%d passed, %d failed"):format(pass, fail))

-- Works alone: no other Pal loaded. Every settings row must still read and say what's missing.
do
	local others = { "BagPalAPI", "CashPalAPI", "CashPalDB", "CashPalApiData", "CashPalBags", "CraftPalDB", "NotePalAPI", "QuestPalAPI" }
	for _, g in ipairs(others) do if g:sub(1, 8) ~= "CraftPal" then _G[g] = nil end end
	local m = _G["CraftPalMenu"]
	if not (m and m.rows) then NS.Minimap.ToggleMenu(nil); m = _G["CraftPalMenu"] end
	assert(m and m.rows and #m.rows > 0, "CraftPal: settings menu did not open")
	for _, row in ipairs(m.rows) do
		local item = row.item
		if item[2] then
			local ok, v = pcall(item[2])
			if not ok then error("CraftPal alone: row '" .. tostring(item[1]) .. "' failed: " .. tostring(v)) end
		end
	end
	(out or function(s) io.write(s .. "\n") end)("ok   CraftPal settings work with no other Pal loaded")
end
