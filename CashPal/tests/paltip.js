// PalTip on its own: columns line up, one Shift line however many Pals add to it.
// node paltip.js  (needs fengari)
const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring}=require('fengari');
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
function run(name,src,arg){ if(lauxlib.luaL_loadbuffer(L,to_luastring(src),null,to_luastring('@'+name))!==lua.LUA_OK){console.error(lua.lua_tojsstring(L,-1));process.exit(1);}
 let n=0; if(arg){lua.lua_pushstring(L,to_luastring(arg));n=1;}
 if(lua.lua_pcall(L,n,0,0)!==lua.LUA_OK){console.error(name+': '+lua.lua_tojsstring(L,-1));process.exit(1);} }
run('mock',`
-- a font where every character is 6 wide and every picture 13 (spacers: their own width)
local function W(t)
	local w = 0
	t = t:gsub("|T[^|]-PalTip:1:(%d+)|t", function(px) w = w + tonumber(px); return "" end)
	t = t:gsub("|T.-|t", function() w = w + 13; return "" end)
	t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	return w + #t * 6
end
UIParent = {}
function CreateFrame() return { Hide = function() end, RegisterEvent = function() end, SetScript = function() end,
	CreateFontString = function() local fs = {}; function fs:SetText(t) self.t = t end
		function fs:GetStringWidth() return W(self.t) end; return fs end } end
WIDTH = W
local lines = {}
GameTooltip = { lines = lines, AddLine = function(self, t) lines[#lines + 1] = t end, Show = function() end }
SHIFT = false
function IsShiftKeyDown() return SHIFT end
`);
const src=fs.readFileSync(path.join(__dirname,'..','..','WarlockPal','PalTip.lua'),'utf8');
run('PalTip.lua (CashPal)',src,'CashPal');
run('PalTip.lua (DropPal)',src,'DropPal'); // a second Pal's copy: must not set up twice
run('test',`
local fails = 0
local function ok(c, what) print((c and "ok   " or "FAIL ") .. what); if not c then fails = fails + 1 end end
local P = PalTip
local a, b, c = P.Money(10082), P.Money(1373), P.Money(1234567)
ok(WIDTH(a:match("|t (.*)$")) == WIDTH(b), "silver+copper of 1g 0s 82c as wide as 13s 73c")
ok(WIDTH(c:match("^.-|t (.*)$")) == WIDTH(b), "same for 123g 45s 67c")
ok(WIDTH(P.Money(5)) == WIDTH(P.Money(75)), "copper column fixed width")
ok(WIDTH(P.Num("21")) - WIDTH("21") == WIDTH(P.Money(5):match("(|T[^|]*Copper[^|]*|t)$")), "plain numbers end where copper digits end")
ok(WIDTH(P.Pad("5%", 40)) == 40 and WIDTH(P.PadRight("Dust", 50)) == 50, "pad to a column")
P.More(GameTooltip, "price details"); P.More(GameTooltip, "more drops"); P.More(GameTooltip, "price details")
P.Finish(GameTooltip); P.Finish(GameTooltip)
ok(#GameTooltip.lines == 1 and GameTooltip.lines[1] == "Hold Shift: price details, more drops", "one combined Shift line, once")
P.has[GameTooltip] = nil; P.hinted[GameTooltip] = nil; GameTooltip.lines[1] = nil
SHIFT = true; P.More(GameTooltip, "x"); P.Finish(GameTooltip)
ok(#GameTooltip.lines == 0, "no Shift line while Shift is held")
-- item loads: asked once a minute at most
NOW = 100; function GetTime() return NOW end
local asks = 0
C_Item = { RequestLoadItemDataByID = function() asks = asks + 1 end }
P.Ask(123); P.Ask(123); P.Ask(456)
ok(asks == 2, "an item is asked for once, not on every redraw")
NOW = 161; P.Ask(123)
ok(asks == 3, "asked again after a minute")
ok(P.Failed(false) and not P.Failed(true) and not P.Failed(nil), "failed loads are told apart")
-- flicker watch: reports once, after 6 flips to and from Retrieving
local reported
function geterrorhandler() return function(m) reported = (reported or 0) + 1; LAST = m end end
GameTooltip.GetName = function() return "GameTooltip" end
GameTooltipTextLeft1 = { GetText = function() return TEXT end }
P.watch.gii[999] = { all = 7, fail = 7 }; P.watch.who[999] = "SomeAddon"; P.watch.since = NOW
for i = 1, 10 do TEXT = "Retrieving item information"; P.Watch(GameTooltip, { id = i }); TEXT = "Item " .. i; P.Watch(GameTooltip, { id = i }) end
ok(reported == nil, "sweeping over 10 unloaded items is not a flicker")
P.watch.was, P.watch.id, P.watch.flips, P.watch.t0 = nil, nil, 0, nil
for i = 1, 3 do TEXT = "Retrieving item information"; P.Watch(GameTooltip); TEXT = "Linen Cloth"; P.Watch(GameTooltip) end
ok(reported == nil, "no report before 6 flips")
TEXT = "Retrieving item information"; P.Watch(GameTooltip); TEXT = "Linen Cloth"; P.Watch(GameTooltip)
for i = 1, 6 do TEXT = "Retrieving item information"; P.Watch(GameTooltip); TEXT = "Linen Cloth"; P.Watch(GameTooltip) end
ok(reported == 1, "reported once a session")
ok(LAST and LAST:find("999 x7 %(7 failed%) asked by SomeAddon") ~= nil, "the report names the looping item and who asked: " .. tostring(LAST))
print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
`);
