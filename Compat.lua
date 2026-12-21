-- MWAF: Compat.lua
-- Every CVar / game API call goes through here. WoW: Forever runs on the modern
-- (retail-family) client, but each wrapper still checks that a function exists and
-- calls it with pcall, so a missing API or an unknown/secure CVar returns nil
-- instead of throwing a Lua error.
local _, ns = ...
local C = {}
ns.Compat = C

-- True when v is a "secret" value (modern client restriction). Secrets are never
-- compared or saved.
local function isSecret(v)
	local f = _G.issecretvalue
	if v == nil or type(f) ~= "function" then return false end
	local ok, r = pcall(f, v)
	return ok and r == true
end

-- pcall wrapper: returns up to 7 results, or nil if fn is missing or errors.
local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c, d, e, f, g = pcall(fn, ...)
	if not ok then return nil end
	if isSecret(a) then a = nil end
	return a, b, c, d, e, f, g
end
C.Call = call

-- Prefer the C_CVar namespace, fall back to the old globals.
local function api(name)
	local t = _G.C_CVar
	if type(t) == "table" and type(t[name]) == "function" then return t[name] end
	local g = _G[name]
	if type(g) == "function" then return g end
	return nil
end

-- Current value as a string, or nil when the client does not know the CVar.
function C.Get(name)
	local v = call(api("GetCVar"), name)
	if v == nil then return nil end
	return tostring(v)
end

function C.Exists(name)
	return C.Get(name) ~= nil
end

-- Default value as a string. Order: GetCVarDefault, GetCVarInfo's 2nd return,
-- then the fallback from CVarData (passed in by the caller).
function C.Default(name, fallback)
	local d = call(api("GetCVarDefault"), name)
	if d ~= nil then return tostring(d) end
	local _, d2 = call(api("GetCVarInfo"), name)
	if d2 ~= nil then return tostring(d2) end
	if fallback ~= nil then return tostring(fallback) end
	return nil
end

-- Returns a reason string if the CVar cannot be changed by addons at all, else nil.
-- GetCVarInfo returns: value, default, storedAccount, storedChar, lockedFromUser, secure, readOnly
-- "Secure" CVars (most nameplate ones) are NOT blocked: SetCVar works out of combat and
-- only fails in combat (ADDON_ACTION_BLOCKED). MWAF never applies in combat.
function C.Blocked(name)
	if not C.Exists(name) then return "Not found in this client (GetCVar returned nil)." end
	local v, _, _, _, locked, _, readOnly = call(api("GetCVarInfo"), name)
	if v ~= nil then
		if readOnly then return "Read-only CVar." end
		if locked then return "Locked by the client." end
	end
	return nil
end

-- True for combat-protected ("secure") CVars.
function C.IsSecure(name)
	local v, _, _, _, _, secure = call(api("GetCVarInfo"), name)
	return v ~= nil and secure == true
end

-- Sets one CVar. Returns true on success, or false plus an error message.
function C.Set(name, value)
	local fn = api("SetCVar")
	if not fn then return false, "SetCVar not available" end
	local ok, res = pcall(fn, name, tostring(value))
	if not ok then return false, tostring(res) end
	if res == false then return false, "client refused the value" end
	return true
end

function C.InCombat()
	local r = call(_G.InCombatLockdown)
	if r then return true end
	return call(_G.UnitAffectingCombat, "player") and true or false
end

function C.Reload()
	if type(_G.C_UI) == "table" and type(_G.C_UI.Reload) == "function" then
		return _G.C_UI.Reload()
	end
	if type(_G.ReloadUI) == "function" then return _G.ReloadUI() end
end

function C.Print(msg)
	local frame = _G.DEFAULT_CHAT_FRAME
	local text = "|cff33ccffMWAF|r: " .. tostring(msg)
	if frame and frame.AddMessage then frame:AddMessage(text) else print(text) end
end

-- Backdrop template name if BackdropTemplate exists (modern client), else nil.
C.BACKDROP = _G.BackdropTemplateMixin and "BackdropTemplate" or nil
