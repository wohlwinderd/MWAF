-- MWAF: Core.lua
-- Saved variables, the staging table, Apply / defaults, presets, custom CVars,
-- combat lockdown handling and the /mwaf slash command. The window lives in UI.lua,
-- the Settings panels in Options.lua, the minimap button in MinimapButton.lua.
local ADDON, ns = ...
local C = ns.Compat

ns.staged = {}          -- lowercase name -> { name = "RealName", value = "string" }
ns.pendingApply = false -- Apply was pressed in combat; offer it again after combat

local DB_VERSION = 2
ns.DEFAULT_PRESET = "Default" -- built-in, read-only: every exposed CVar at its default

local function defaults()
	return {
		version = DB_VERSION,
		minimap = { hide = true, angle = 225 }, -- minimap button off by default (1.1.1)
		gameMenuButton = true,    -- MWAF button in the Esc game menu
		reloadAfterApply = false, -- Apply sets CVars live; reload only when asked
		confirmRestart = true,    -- offer a reload popup when a restart-flagged CVar changed
		presets = {},   -- name -> { {cvar, value}, ... }
		seeded = {},    -- built-in presets already copied (so a deleted one stays deleted)
		custom = {},    -- list of CVar names added from the paste box
	}
end

-- Fill missing keys without touching existing ones.
local function merge(dst, src)
	for k, v in pairs(src) do
		if dst[k] == nil then
			if type(v) == "table" then dst[k] = {}; merge(dst[k], v) else dst[k] = v end
		elseif type(v) == "table" and type(dst[k]) == "table" then
			merge(dst[k], v)
		end
	end
end

function ns.InitDB()
	if type(MWAFDB) ~= "table" then MWAFDB = {} end
	merge(MWAFDB, defaults())
	ns.db = MWAFDB
	-- 1.1.0 (DB v2): Apply works live, so reload-after-apply starts off. The minimap
	-- button setting is left as the player had it (off by default since 1.1.1).
	if (tonumber(ns.db.version) or 1) < 2 then
		ns.db.reloadAfterApply = false
		ns.db.version = DB_VERSION
	end
	-- 1.0.1: the built-in preset "Declan" was renamed "Raxxiety". Carry over a saved copy.
	if ns.db.seeded.Declan and not ns.db.seeded.Raxxiety then
		if ns.db.presets.Declan and not ns.db.presets.Raxxiety then
			ns.db.presets.Raxxiety = ns.db.presets.Declan
			ns.db.presets.Declan = nil
		end
		ns.db.seeded.Raxxiety = true
		ns.db.seeded.Declan = nil
	end
	for name, list in pairs(ns.BuiltinPresets) do
		if not ns.db.seeded[name] then
			local copy = {}
			for i, it in ipairs(list) do copy[i] = { it[1], it[2] } end
			ns.db.presets[name] = copy
			ns.db.seeded[name] = true
		end
	end
	ns.RebuildCustom()
end

----------------------------------------------------------------------
-- Custom CVars (added from the paste box) become a "Custom" tab.
----------------------------------------------------------------------
function ns.RebuildCustom()
	local cat
	for _, c in ipairs(ns.Categories) do if c.key == "custom" then cat = c end end
	if not cat then
		cat = { key = "custom", title = "Custom" }
		table.insert(ns.Categories, cat)
	end
	for i = #cat, 1, -1 do
		ns.ByName[cat[i].name:lower()] = nil
		cat[i] = nil
	end
	for _, name in ipairs(ns.db and ns.db.custom or {}) do
		if not ns.ByName[name:lower()] then
			local e = { name = name, label = name, kind = "text", v = false, src = "added from the paste box", category = "custom" }
			cat[#cat + 1] = e
			ns.ByName[name:lower()] = e
		end
	end
end

-- Adds a CVar to the Custom tab unless it is already in the catalog. Returns the entry.
function ns.AddCustom(name)
	local e = ns.ByName[name:lower()]
	if e then return e end
	table.insert(ns.db.custom, name)
	ns.RebuildCustom()
	return ns.ByName[name:lower()]
end

function ns.RemoveCustom(name)
	for i = #ns.db.custom, 1, -1 do
		if ns.db.custom[i]:lower() == name:lower() then table.remove(ns.db.custom, i) end
	end
	ns.Unstage(name)
	ns.RebuildCustom()
end

----------------------------------------------------------------------
-- Values and staging
----------------------------------------------------------------------
function ns.Current(name) return C.Get(name) end

-- Shipped fallback default (Defaults.lua), matched case-insensitively.
function ns.ShippedDefault(name)
	local d = ns.Defaults and ns.Defaults[name]
	if not d and ns.Defaults then
		for k, v in pairs(ns.Defaults) do if k:lower() == name:lower() then d = v; break end end
	end
	return d and d.value, d
end

-- The client's default (GetCVarDefault) first, then the shipped value.
function ns.Default(name)
	return C.Default(name, (ns.ShippedDefault(name)))
end

-- Numbers compare numerically ("4" == "4.0"), everything else as text.
function ns.Same(a, b)
	if a == nil or b == nil then return a == b end
	local na, nb = tonumber(a), tonumber(b)
	if na and nb then return math.abs(na - nb) < 1e-6 end
	return tostring(a) == tostring(b)
end

-- The value the window should show: staged if any, else current.
function ns.Effective(name)
	local s = ns.staged[name:lower()]
	if s then return s.value end
	return ns.Current(name)
end

function ns.IsStaged(name) return ns.staged[name:lower()] ~= nil end

-- Stages a value. Staging the current value removes the entry. Returns false + reason
-- when the CVar is missing or blocked.
function ns.Stage(name, value)
	if value == nil then return ns.Unstage(name) end
	value = tostring(value)
	local blocked = C.Blocked(name)
	if blocked then return false, blocked end
	if ns.Same(ns.Current(name), value) then
		ns.staged[name:lower()] = nil
	else
		ns.staged[name:lower()] = { name = name, value = value }
	end
	ns.Changed()
	return true
end

function ns.Unstage(name)
	ns.staged[name:lower()] = nil
	ns.Changed()
	return true
end

function ns.ClearStaged()
	for k in pairs(ns.staged) do ns.staged[k] = nil end
	ns.Changed()
end

function ns.StagedCount()
	local n = 0
	for _ in pairs(ns.staged) do n = n + 1 end
	return n
end

-- Stages defaults for one category key, or all categories when key is nil.
-- Returns how many were staged.
function ns.StageDefaults(key)
	local n = 0
	for _, cat in ipairs(ns.Categories) do
		if key == nil or cat.key == key then
			for _, e in ipairs(cat) do
				local d = ns.Default(e.name)
				if d ~= nil and not C.Blocked(e.name) then
					ns.Stage(e.name, d)
					if ns.IsStaged(e.name) then n = n + 1 end
				end
			end
		end
	end
	return n
end

-- Stages a list of {name, value}. Unknown names go to the Custom tab when addCustom is
-- true. Returns staged count and a list of skipped "name (reason)" strings.
function ns.StagePairs(list, addCustom)
	local n, skipped = 0, {}
	for _, it in ipairs(list) do
		local name, value = it[1], it[2]
		local e = ns.ByName[name:lower()]
		if not e and addCustom then e = ns.AddCustom(name) end
		local realName = e and e.name or name
		local ok, why = ns.Stage(realName, value)
		if ok then n = n + 1 else skipped[#skipped + 1] = realName .. " (" .. tostring(why) .. ")" end
	end
	return n, skipped
end

----------------------------------------------------------------------
-- Apply
----------------------------------------------------------------------
-- Sets every staged CVar live. Reloads only when "Reload after Apply" is on; otherwise,
-- if a changed CVar is flagged reload = "restart", offers a reload popup / prints a note.
-- In combat nothing is set: the request is queued until PLAYER_REGEN_ENABLED.
-- Returns okCount, failed list, restart list (for tests).
function ns.Apply()
	if ns.StagedCount() == 0 then C.Print("Nothing staged."); return 0, {}, {} end
	if C.InCombat() then
		ns.pendingApply = true
		ns.eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
		C.Print("In combat: Apply is blocked. You will be asked again when combat ends.")
		return 0, {}, {}
	end
	local okCount, failed, restart = 0, {}, {}
	for key, s in pairs(ns.staged) do
		local ok, err = C.Set(s.name, s.value)
		if ok then
			okCount = okCount + 1
			ns.staged[key] = nil
			local e = ns.ByName[key]
			if e and e.reload then restart[#restart + 1] = e.name end
		else
			failed[#failed + 1] = s.name .. " (" .. tostring(err) .. ")"
		end
	end
	ns.pendingApply = false
	if #failed > 0 then C.Print("Not applied: " .. table.concat(failed, ", ")) end
	C.Print(okCount .. " CVar(s) applied" .. (okCount > 0 and " and active now." or "."))
	ns.Changed()
	if okCount > 0 and ns.db.reloadAfterApply then
		C.Reload()
	elseif #restart > 0 then
		table.sort(restart)
		C.Print("May need a reload or game restart to take full effect: " .. table.concat(restart, ", "))
		if ns.db.confirmRestart and ns.OfferReload then ns.OfferReload(restart) end
	end
	return okCount, failed, restart
end

----------------------------------------------------------------------
-- Presets
----------------------------------------------------------------------
-- The built-in "Default" preset, built on demand: each exposed CVar at the client's default
-- (GetCVarDefault) when the client gives one, else the shipped value from Defaults.lua.
-- Returns the list and how many values came from the client.
function ns.DefaultPresetList()
	local list, fromClient = {}, 0
	for _, cat in ipairs(ns.Categories) do
		if cat.key ~= "custom" then
			for _, e in ipairs(cat) do
				local live = C.Default(e.name, nil)
				local value = live or ns.ShippedDefault(e.name)
				if live then fromClient = fromClient + 1 end
				if value then list[#list + 1] = { e.name, value } end
			end
		end
	end
	return list, fromClient
end

function ns.GetPreset(name)
	if name == ns.DEFAULT_PRESET then return (ns.DefaultPresetList()) end
	return ns.db.presets[name]
end

function ns.IsReadOnlyPreset(name) return name == ns.DEFAULT_PRESET end

function ns.SavePreset(name, list)
	name = (name or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if name == "" then return false, "Give the preset a name." end
	if ns.IsReadOnlyPreset(name) then return false, "\"" .. name .. "\" is built in; pick another name." end
	if #list == 0 then return false, "No CVar lines found." end
	local copy = {}
	for i, it in ipairs(list) do copy[i] = { it[1], it[2] } end
	ns.db.presets[name] = copy
	return true
end

function ns.DeletePreset(name)
	if ns.IsReadOnlyPreset(name) then return false end
	ns.db.presets[name] = nil
	return true
end

-- "Default" first, then saved presets alphabetically.
function ns.PresetNames()
	local t = {}
	for name in pairs(ns.db.presets) do
		if name ~= ns.DEFAULT_PRESET then t[#t + 1] = name end
	end
	table.sort(t, function(a, b) return a:lower() < b:lower() end)
	table.insert(t, 1, ns.DEFAULT_PRESET)
	return t
end

-- Stages a preset (user still presses Apply). Unknown CVars go to the Custom tab.
function ns.StagePreset(name)
	local list = ns.GetPreset(name)
	if not list then return false, "No preset named " .. tostring(name) end
	local n, skipped = ns.StagePairs(list, true)
	C.Print(("Preset %s: %d staged%s. Press Apply to save them."):format(name, n,
		#skipped > 0 and (", skipped " .. table.concat(skipped, ", ")) or ""))
	return true
end

----------------------------------------------------------------------
-- Change notification (UI.lua sets ns.OnChanged)
----------------------------------------------------------------------
function ns.Changed()
	if ns.OnChanged then ns.OnChanged() end
end

----------------------------------------------------------------------
-- Events
----------------------------------------------------------------------
local f = CreateFrame("Frame")
ns.eventFrame = f
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		ns.InitDB()
		self:UnregisterEvent("ADDON_LOADED")
	elseif event == "PLAYER_LOGIN" then
		if ns.Options then ns.Options.Init() end
		if ns.MinimapButton then ns.MinimapButton.Refresh() end
		if ns.GameMenuButton then ns.GameMenuButton.Init() end
	elseif event == "PLAYER_REGEN_ENABLED" then
		self:UnregisterEvent("PLAYER_REGEN_ENABLED")
		if ns.pendingApply and ns.StagedCount() > 0 and ns.ConfirmQueuedApply then
			ns.ConfirmQueuedApply()
		end
	end
end)

----------------------------------------------------------------------
-- Slash command: /mwaf (handlers and help text come from Commands.lua)
----------------------------------------------------------------------
SLASH_MWAF1 = "/mwaf"
SlashCmdList["MWAF"] = function(msg)
	if ns.Commands and ns.Commands.Run then ns.Commands.Run(msg) end
end
