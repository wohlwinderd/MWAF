-- MWAF: Commands.lua
-- One table of slash commands, used by the /mwaf handler, /mwaf help and the Commands
-- page, so the list cannot drift out of date (same pattern as QuestRoute).
local _, ns = ...
local C = ns.Compat
local Cmd = {}
ns.Commands = Cmd

Cmd.GROUPS = { "Window", "Settings", "Presets", "Info" }

local function onOff(arg, current)
	arg = (arg or ""):lower()
	if arg == "on" then return true elseif arg == "off" then return false end
	return not current
end

-- Compares the client's GetCVarDefault with the shipped defaults (Defaults.lua),
-- prints differences and saves them in MWAFDB.defaultsCheck for bug reports.
function Cmd.CheckDefaults()
	local same, diff, noClient = 0, {}, {}
	for name, d in pairs(ns.Defaults or {}) do
		if C.Exists(name) then
			local live = C.Default(name, nil)
			if live == nil then
				noClient[#noClient + 1] = name
			elseif ns.Same(live, d.value) then
				same = same + 1
			else
				diff[#diff + 1] = name .. " client " .. live .. " / shipped " .. d.value
			end
		end
	end
	table.sort(diff); table.sort(noClient)
	ns.db.defaultsCheck = { same = same, diff = diff, noClient = noClient }
	C.Print(("Defaults check: %d match the client, %d differ, %d not reported by the client."):format(same, #diff, #noClient))
	for _, line in ipairs(diff) do C.Print("  " .. line) end
	if #noClient > 0 then C.Print("  No client default: " .. table.concat(noClient, ", ")) end
	return same, diff, noClient
end

-- id: first word after /mwaf ("" for bare /mwaf). run(rest) does the work.
Cmd.list = {
	{ id = "", group = "Window", usage = "/mwaf", desc = "Open or close the MWAF window.",
		run = function() ns.ToggleWindow() end },
	{ id = "show", group = "Window", usage = "/mwaf show", desc = "Open the MWAF window.",
		run = function() ns.ShowWindow() end },
	{ id = "reset", group = "Window", usage = "/mwaf reset", desc = "Move the window back to the center of the screen.",
		run = function() if ns.ResetWindowPosition then ns.ResetWindowPosition() end; C.Print("Window position reset.") end },
	{ id = "minimap", group = "Window", usage = "/mwaf minimap [on|off]", desc = "Show or hide the minimap button (off by default).",
		run = function(arg)
			ns.db.minimap.hide = not onOff(arg, not ns.db.minimap.hide)
			if ns.MinimapButton then ns.MinimapButton.Refresh() end
			C.Print("Minimap button " .. (ns.db.minimap.hide and "hidden." or "shown."))
		end },
	{ id = "gamemenu", group = "Window", usage = "/mwaf gamemenu [on|off]", desc = "Show or hide the MWAF button in the Esc game menu (on by default).",
		run = function(arg)
			ns.db.gameMenuButton = onOff(arg, ns.db.gameMenuButton ~= false)
			if ns.GameMenuButton then ns.GameMenuButton.Refresh() end
			C.Print("Esc menu button " .. (ns.db.gameMenuButton and "shown." or "hidden."))
		end },
	{ id = "apply", group = "Settings", usage = "/mwaf apply", desc = "Apply staged changes now (live, no reload needed).",
		run = function() ns.Apply() end },
	{ id = "reload", group = "Settings", usage = "/mwaf reload [on|off]", desc = "Reload the UI after every Apply (off by default).",
		run = function(arg)
			ns.db.reloadAfterApply = onOff(arg, ns.db.reloadAfterApply)
			C.Print("Reload after Apply: " .. (ns.db.reloadAfterApply and "on" or "off"))
			ns.Changed()
		end },
	{ id = "checkdefaults", group = "Settings", usage = "/mwaf checkdefaults", desc = "Compare the game's own defaults with MWAF's shipped defaults and list differences.",
		run = function() Cmd.CheckDefaults() end },
	{ id = "config", aliases = { "options" }, group = "Settings", usage = "/mwaf config", desc = "Open MWAF in the game's Options > AddOns list. /mwaf options also works.",
		run = function() if ns.Options then ns.Options.Open() end end },
	{ id = "default", group = "Presets", usage = "/mwaf default", desc = "Stage every setting at the game's default (press Apply to use it).",
		run = function() ns.StagePreset(ns.DEFAULT_PRESET); ns.ShowWindow() end },
	{ id = "preset", group = "Presets", usage = "/mwaf preset <name>", desc = "Stage a preset, for example /mwaf preset Raxxiety.",
		run = function(arg)
			if arg == "" then C.Print("Usage: /mwaf preset <name>"); return end
			local match
			for _, n in ipairs(ns.PresetNames()) do if n:lower() == arg:lower() then match = n end end
			local ok, err = ns.StagePreset(match or arg)
			if not ok then C.Print(err) else ns.ShowWindow() end
		end },
	{ id = "presets", group = "Presets", usage = "/mwaf presets", desc = "List your presets.",
		run = function() C.Print("Presets: " .. table.concat(ns.PresetNames(), ", ")) end },
	{ id = "changelog", group = "Info", usage = "/mwaf changelog", desc = "Show what changed in each version.",
		run = function() if ns.Options then ns.Options.Open("changelog") end end },
	{ id = "commands", group = "Info", usage = "/mwaf commands", desc = "Show this list on its own page.",
		run = function() if ns.Options then ns.Options.Open("commands") end end },
	{ id = "about", group = "Info", usage = "/mwaf about", desc = "Who made MWAF, version and credits.",
		run = function() if ns.Options then ns.Options.Open("about") end end },
	{ id = "help", group = "Info", usage = "/mwaf help", desc = "Print this list in chat.",
		run = function() Cmd.PrintHelp() end },
}

local function grouped()
	local by = {}
	for _, e in ipairs(Cmd.list) do
		by[e.group] = by[e.group] or {}
		table.insert(by[e.group], e)
	end
	return by
end

function Cmd.Find(token)
	token = (token or ""):lower()
	for _, e in ipairs(Cmd.list) do
		if e.id == token then return e end
		for _, a in ipairs(e.aliases or {}) do if a == token then return e end end
	end
end

-- Plain text for the Commands page.
function Cmd.Text()
	local parts, by = {}, grouped()
	for i, name in ipairs(Cmd.GROUPS) do
		if i > 1 then parts[#parts + 1] = "" end
		parts[#parts + 1] = name
		for _, e in ipairs(by[name] or {}) do parts[#parts + 1] = e.usage .. "  -  " .. e.desc end
	end
	return table.concat(parts, "\n")
end

function Cmd.ChatLines()
	local lines = { ns.Changelog.CreditChat(), "Slash commands (/mwaf). The same list is under Options > AddOns > MWAF > Commands." }
	local by = grouped()
	for _, name in ipairs(Cmd.GROUPS) do
		lines[#lines + 1] = name .. ":"
		for _, e in ipairs(by[name] or {}) do lines[#lines + 1] = "  " .. e.usage .. "  -  " .. e.desc end
	end
	return lines
end

function Cmd.PrintHelp()
	for _, line in ipairs(Cmd.ChatLines()) do C.Print(line) end
end

function Cmd.Run(msg)
	msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local token, rest = msg:match("^(%S+)%s*(.*)$")
	local e = Cmd.Find(token or "")
	if not e then Cmd.PrintHelp(); return end
	e.run(rest or "")
end
