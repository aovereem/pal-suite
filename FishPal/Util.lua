-- Helpers shared by the other files. Every API lookup is guarded: this
-- client can lack an API, or hand addons "secret" values that can be passed
-- around but not compared or parsed.
local _, ns = ...
local U = {}
ns.U = U

function U.Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff4fc3f7FishPal|r: " .. tostring(msg))
end

local issecretvalue = issecretvalue

function U.IsSecret(v)
	return issecretvalue ~= nil and issecretvalue(v) == true
end

-- Calls an API that answers yes/no. nil when the API is missing, errors, or
-- keeps the answer secret.
function U.Bool(fn, ...)
	if not fn then return nil end
	local ok, v = pcall(fn, ...)
	if not ok or U.IsSecret(v) then return nil end
	return v and true or false
end

-- "GameObject-0-server-instance-zone-ID-spawn" -> "GameObject", ID.
-- nil when the GUID is missing or secret.
function U.ParseGUID(guid)
	if U.IsSecret(guid) or type(guid) ~= "string" or guid == "" then return nil end
	local kind, _, _, _, _, id = strsplit("-", guid)
	return kind, tonumber(id)
end

-- A GUID that is safe to store and compare, or nil.
function U.PlainGUID(guid)
	if U.IsSecret(guid) or type(guid) ~= "string" or guid == "" then return nil end
	return guid
end

function U.SpellName(id)
	if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
	if GetSpellInfo then return (GetSpellInfo(id)) end
end

function U.GetCVar(name)
	local ok, v
	if C_CVar and C_CVar.GetCVar then
		ok, v = pcall(C_CVar.GetCVar, name)
	elseif GetCVar then
		ok, v = pcall(GetCVar, name)
	end
	if ok then return v end
end

function U.SetCVar(name, value)
	local set = (C_CVar and C_CVar.SetCVar) or SetCVar
	return set ~= nil and pcall(set, name, tostring(value))
end

-- 0 = off, 1 = gamepad only, 2 = keyboard and mouse, 3 = both.
function U.InteractKeyEnabled()
	local v = tonumber(U.GetCVar("softTargetInteract"))
	return v == nil or v >= 2
end

function U.KeyText(key)
	return (GetBindingText and GetBindingText(key)) or key
end
