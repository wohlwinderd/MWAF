-- MWAF: Changelog.lua
-- Single source for the in-game changelog, the About page credits and CHANGELOG.md
-- (same pattern as QuestRoute). Newest release first. When you add a version: add a
-- release at the top, bump Log.version and the TOC, and regenerate CHANGELOG.md with
--   lua tools/gen_changelog.lua > CHANGELOG.md
local _, ns = ...
local Log = {}
ns.Changelog = Log

Log.version = "1.1.2"
Log.title = "MWAF - Make WoW Amazing Forever"

-- Credits: the same author, Twitch handle and link as QuestRoute (Changelog.lua there).
Log.author = "Raxxiety"
Log.twitch = "twitch.tv/raxxiety"
Log.website = "https://www.twitch.tv/raxxiety"

function Log.CreditPlain()
	return "by " .. Log.author .. "  " .. Log.twitch
end

function Log.CreditChat()
	return "|cffffd100by " .. Log.author .. "|r  |cffffd100" .. Log.twitch .. "|r"
end

function Log.ApplyCredit(fs)
	if fs and fs.SetText then fs:SetText(Log.CreditPlain()) end
end

-- date is a short player-facing string. notes are plain sentences, no markup.
Log.releases = {
	{
		version = "1.1.2",
		date = "November 17, 2026",
		notes = {
			"The Esc menu button now matches the menu: it uses the menu's own button instead of a red custom one, and copies the look of the buttons next to it (size, font, colours, textures) each time the menu opens, so it follows the default UI, EllesmereUI, ElvUI or any other skin.",
			"It moved to the addon group: right after EllesmereUI's button if that addon is loaded, otherwise its own group just above AddOns.",
			"Its label is a short blue MWAF; hover it to see the full name, MWAF - Make WoW Amazing Forever.",
		},
	},
	{
		version = "1.1.1",
		date = "November 17, 2026",
		notes = {
			"New button in the Esc game menu, \"MWAF - Make WoW Amazing Forever\", just below Options. It closes the menu and opens the MWAF window. On by default; turn it off in Options or with /mwaf gamemenu off.",
			"The minimap button is now off by default. Turn it on in Options or with /mwaf minimap. Updating no longer forces it back on.",
		},
	},
	{
		version = "1.1.0",
		date = "November 17, 2026",
		notes = {
			"Apply now changes settings live, with no /reload. Reload after Apply is an option and is off by default.",
			"Rows marked (R) may need a reload or game restart to take full effect (Sound channels, HDR output). MWAF offers a reload only when one of those changed.",
			"New built-in Default preset: every setting back to the game's own default. It uses the client's default values where the game reports them, otherwise the defaults shipped with MWAF.",
			"Fixed wrong fallback defaults: grass density 16, grass distance 70, grass fade 70 (were 48, 200, 70).",
			"Nameplate settings that are combat-protected are no longer greyed out. They can be changed out of combat and are marked as combat-protected.",
			"New Options, Changelog, Commands and About pages, in the game's Options > AddOns list and as tabs in the window. Minimap button right-click menu.",
			"The slash command is /mwaf only (/ck and /consolekit removed). /mwaf help lists everything.",
			"The minimap button is on by default and shown again for everyone updating.",
		},
	},
	{
		version = "1.0.1",
		date = "November 17, 2026",
		notes = {
			"Fixed rows from other tabs drawing outside the window over the game world, and staying on screen after the window was closed.",
			"Tidied the scroll bars.",
			"The built-in preset Declan was renamed Raxxiety; a saved copy carries over.",
		},
	},
	{
		version = "1.0.0",
		date = "November 17, 2026",
		notes = {
			"First release (as ConsoleKit, renamed MWAF the same day): settings window for console variables with staged Apply, defaults, paste box and presets.",
		},
	},
}

function Log.Current() return Log.version end

-- Plain text for the in-game scroll area (newest first).
function Log.Text()
	local parts = {}
	for i, rel in ipairs(Log.releases) do
		if i > 1 then parts[#parts + 1] = "" end
		local head = "MWAF " .. (rel.version or "?")
		if rel.date and rel.date ~= "" then head = head .. "  -  " .. rel.date end
		parts[#parts + 1] = head
		for _, note in ipairs(rel.notes or {}) do parts[#parts + 1] = "-  " .. note end
	end
	return table.concat(parts, "\n")
end

-- Markdown for CHANGELOG.md (same content, newest first).
function Log.Markdown()
	local parts = { "# MWAF changelog", "" }
	for i, rel in ipairs(Log.releases) do
		if i > 1 then parts[#parts + 1] = "" end
		local head = "## " .. (rel.version or "?")
		if rel.date and rel.date ~= "" then head = head .. " - " .. rel.date end
		parts[#parts + 1] = head
		parts[#parts + 1] = ""
		for _, note in ipairs(rel.notes or {}) do parts[#parts + 1] = "- " .. note end
	end
	parts[#parts + 1] = ""
	return table.concat(parts, "\n")
end

-- About page text.
function Log.AboutText()
	return table.concat({
		Log.title,
		"Version " .. Log.version .. "  -  WoW: Forever 1.60.1 (interface 16001)",
		"",
		"Made by " .. Log.author,
		"Twitch: " .. Log.twitch,
		"Website: " .. Log.website,
		"",
		"One window for the game's console variables (CVars): camera, graphics, nameplates, sound and interface. Changes are staged, then applied live with one click.",
		"",
		"Credits",
		"-  CVar names and ranges were checked against the WoW: Forever client's own interface code (build 1.60.1.70862).",
		"-  Shipped default values come from the modern client's CVar list (Ketho's BlizzardInterfaceResources, 12.1.7 build 70892). In game, the client's own defaults always win.",
		"-  Raid, quest and gathering addons by the same author: QuestRoute, GatherRoute, RaidReady.",
		"",
		"License: GPL-3.0 (see LICENSE), the same as QuestRoute.",
	}, "\n")
end
