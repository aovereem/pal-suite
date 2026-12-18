-- Gear tooltips: the item's points for your spec, how many it adds over what you wear,
-- and its place on your best-in-slot list. Uses what the tooltip already shows
-- (never loads other items). Setting: "Score on item tooltips".
local _, ns = ...
local U = ns.U
local T = {}
ns.Tooltip = T

local function Fmt(v)
	if math.abs(v) >= 10 then return ("%d"):format(math.floor(v + 0.5)) end
	return ("%.1f"):format(v)
end

local function Num(text)
	local pt = rawget(_G, "PalTip")
	if type(pt) == "table" and type(pt.Num) == "function" then
		local ok, out = pcall(pt.Num, text)
		if ok and type(out) == "string" then return out end
	end
	return text
end

-- -> list of { left, right, lr, lg, lb, rr, rg, rb } or nil
-- line 1: the item's points for your spec (and its BiS place);
-- line 2: how many points it adds or loses against what you wear.
function T.Lines(link)
	local c = ns.Plan.Compare(link)
	if not c then return nil end
	if c.cannot then
		return { { "ClassPal: your class can't use this", nil, 0.6, 0.6, 0.6 } }
	end
	local W = ns.Weights.For(U.Class(), ns.Profile())
	local spec = W and W.label or "you"
	local bis = ns.API.BisFor(c.id)
	local right = Num(Fmt(c.score))
	if bis and bis.rank then right = ("|cffffd100BiS #%d|r  "):format(bis.rank) .. right end
	local out = { { "ClassPal (" .. spec .. ")", right, 1, 0.82, 0, 1, 1, 1 } }
	if c.equipped then
		out[2] = { "  you wear this", nil, 0.6, 0.6, 0.6 }
		return out
	end
	local d, vs = c.gain, "  vs " .. (c.what or "what you wear")
	if math.abs(d) < 0.05 then
		out[2] = { vs, Num("same"), 0.6, 0.6, 0.6, 0.8, 0.8, 0.8 }
	elseif d > 0 then
		local pct = c.pct and ("(+%d%%)  "):format(math.floor(c.pct + 0.5)) or ""
		out[2] = { vs, pct .. Num("+" .. Fmt(d)), 0.6, 0.6, 0.6, 0.2, 1, 0.2 }
	else
		local pct = c.pct and ("(%d%%)  "):format(math.floor(c.pct - 0.5)) or ""
		out[2] = { vs, pct .. Num(Fmt(d)), 0.6, 0.6, 0.6, 1, 0.3, 0.3 }
	end
	return out
end

-- first line's texts (left, right) and the second's, for callers that want text only
function T.Line(link)
	local lines = T.Lines(link)
	if not lines then return nil end
	local a, b = lines[1], lines[2] or {}
	return a[1], a[2], b[1], b[2]
end

local function Fill(tip, data)
	if not (ns.db and ns.db.tooltip ~= false) then return end
	local link
	if tip.GetItem then
		local ok, _, l = pcall(tip.GetItem, tip)
		if ok and type(l) == "string" and not U.Secret(l) then link = l end
	end
	if not link and data and type(data.hyperlink) == "string" and not U.Secret(data.hyperlink) then link = data.hyperlink end
	if not link and data and type(data.id) == "number" then link = "item:" .. data.id end
	if not link or rawget(tip, "classPalFor") == link then return end
	local lines = T.Lines(link)
	if not lines then return end
	tip.classPalFor = link
	for _, l in ipairs(lines) do
		if l[2] then
			tip:AddDoubleLine(l[1], l[2], l[3], l[4], l[5], l[6], l[7], l[8])
		else
			tip:AddLine(l[1], l[3], l[4], l[5])
		end
	end
	tip:Show()
end

function T.Init()
	local function OnItem(tip, data) U.Guard("the item tooltip", Fill, tip, data) end
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItem)
	else
		for _, tip in ipairs({ GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }) do
			if tip and tip.HookScript then tip:HookScript("OnTooltipSetItem", function(self) OnItem(self, nil) end) end
		end
	end
	for _, tip in ipairs({ GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }) do
		if tip and tip.HookScript then tip:HookScript("OnTooltipCleared", function(self) self.classPalFor = nil end) end
	end
	local pt = rawget(_G, "PalTip")
	if type(pt) == "table" and type(pt.Track) == "function" then pt.Track("classPalFor") end
end
