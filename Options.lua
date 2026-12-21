-- MWAF: Options.lua
-- Settings panels in Esc > Options > AddOns > MWAF (same structure as QuestRoute):
-- the main options page, plus Changelog, Commands and About subcategories. The same
-- checkboxes are also on the window's Options tab (UI.lua, ns.OPTION_CHECKS).
local _, ns = ...
local Options = {}
ns.Options = Options

local panel, category
local sub = {} -- key -> { panel = frame, category = cat }

-- Option values. "minimap" is stored inverted as db.minimap.hide.
function Options.Get(key)
	if key == "minimap" then return not ns.db.minimap.hide end
	return ns.db[key]
end

function Options.Set(key, value)
	if key == "minimap" then
		ns.db.minimap.hide = not value
		if ns.MinimapButton then ns.MinimapButton.Refresh() end
	else
		ns.db[key] = value
		if key == "gameMenuButton" and ns.GameMenuButton then ns.GameMenuButton.Refresh() end
	end
	ns.Changed()
end

local function registerAddonCategory(frame, name, parentCategory)
	frame.name = name
	if parentCategory then frame.parent = "MWAF" end
	if Settings and Settings.RegisterCanvasLayoutCategory then
		if parentCategory and Settings.RegisterCanvasLayoutSubcategory then
			local ok, cat = pcall(Settings.RegisterCanvasLayoutSubcategory, parentCategory, frame, name)
			if ok and cat then return cat end
		elseif not parentCategory then
			local ok, cat = pcall(Settings.RegisterCanvasLayoutCategory, frame, name)
			if ok and cat then
				if Settings.RegisterAddOnCategory then pcall(Settings.RegisterAddOnCategory, cat) end
				return cat
			end
		end
	end
	if InterfaceOptions_AddCategory then pcall(InterfaceOptions_AddCategory, frame) end
	return nil
end

-- Title + "by Raxxiety  twitch.tv/raxxiety" + subtitle, like QuestRoute's panels.
local function header(p, titleText, subtitle)
	local title = p:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText(titleText)
	local author = p:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	author:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
	ns.Changelog.ApplyCredit(author)
	local s = p:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	s:SetPoint("TOPLEFT", author, "BOTTOMLEFT", 0, -2)
	s:SetPoint("RIGHT", p, "RIGHT", -16, 0)
	s:SetJustifyH("LEFT")
	s:SetText(subtitle or "")
	p.title, p.author, p.sub = title, author, s
end

local function buildTextPanel(key, name, titleText, subtitle, getText, parentCategory)
	local p = CreateFrame("Frame", "MWAF" .. name .. "Panel", UIParent)
	p:Hide()
	header(p, titleText, subtitle)
	local scroll = CreateFrame("ScrollFrame", "MWAF" .. name .. "PanelScroll", p, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 16, -72)
	scroll:SetPoint("BOTTOMRIGHT", -32, 16)
	scroll:SetClipsChildren(true)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(600, 100)
	scroll:SetScrollChild(content)
	local body = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	body:SetPoint("TOPLEFT", 0, 0)
	body:SetWidth(590)
	body:SetJustifyH("LEFT")
	body:SetJustifyV("TOP")
	body:SetWordWrap(true)
	p.body = body
	p:SetScript("OnShow", function()
		body:SetText(getText() or "")
		local h = body.GetStringHeight and body:GetStringHeight() or 0
		content:SetHeight(math.max(100, (tonumber(h) or 0) + 8))
	end)
	sub[key] = { panel = p, category = registerAddonCategory(p, name, parentCategory) }
	return p
end

local function build()
	if panel then return panel end
	panel = CreateFrame("Frame", "MWAFOptionsPanel", UIParent)
	panel:Hide()
	header(panel, ns.Changelog.title, "Console variable settings for WoW: Forever. Slash: /mwaf help")
	panel.checks = {}
	local y = -80
	for _, c in ipairs(ns.OPTION_CHECKS) do
		local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
		cb:SetSize(26, 26)
		cb:SetPoint("TOPLEFT", 16, y)
		local label = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		label:SetPoint("LEFT", cb, "RIGHT", 4, 0)
		label:SetText(c[2])
		cb.option = c[1]
		cb:SetScript("OnClick", function(self) Options.Set(c[1], self:GetChecked() and true or false) end)
		cb:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(c[3], 1, 1, 1, 1, true); GameTooltip:Show()
		end)
		cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
		panel.checks[#panel.checks + 1] = cb
		y = y - 30
	end
	local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	open:SetSize(160, 24)
	open:SetPoint("TOPLEFT", 20, y - 10)
	open:SetText("Open MWAF window")
	open:SetScript("OnClick", function()
		if SettingsPanel and SettingsPanel.Close then pcall(SettingsPanel.Close, SettingsPanel) end
		ns.ShowWindow()
	end)
	local note = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	note:SetPoint("TOPLEFT", open, "BOTTOMLEFT", 0, -12)
	note:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
	note:SetJustifyH("LEFT")
	note:SetText("The settings themselves (camera, graphics, nameplates, sound, interface) are in the MWAF window. Changelog, Commands and About are the pages under MWAF in this list.")
	panel:SetScript("OnShow", function()
		for _, cb in ipairs(panel.checks) do cb:SetChecked(Options.Get(cb.option) and true or false) end
	end)
	category = registerAddonCategory(panel, "MWAF")
	buildTextPanel("changelog", "Changelog", "MWAF changelog", "Newest first.  /mwaf changelog",
		function() return ns.Changelog.Text() end, category)
	buildTextPanel("commands", "Commands", "MWAF commands", "/mwaf help prints this list in chat.",
		function() return ns.Commands.Text() end, category)
	buildTextPanel("about", "About", "About MWAF", "Who made it, version and credits.",
		function() return ns.Changelog.AboutText() end, category)
	return panel
end

function Options.Init() pcall(build) end

-- Opens the main page or "changelog" / "commands" / "about". Falls back to the
-- MWAF window's own tabs if the game's Settings panel cannot be opened.
function Options.Open(which)
	build()
	local cat = category
	if which and sub[which] then cat = sub[which].category end
	if cat and Settings and Settings.OpenToCategory then
		local id = cat.GetID and cat:GetID() or cat.ID or cat
		if pcall(Settings.OpenToCategory, id) then return true end
	end
	if InterfaceOptionsFrame_OpenToCategory then
		local p = (which and sub[which] and sub[which].panel) or panel
		if pcall(InterfaceOptionsFrame_OpenToCategory, p) then return true end
	end
	ns.OpenWindowTab((which == "changelog" or which == "about") and "about" or "options")
	return false
end

function Options.GetPanel(which) if which then return sub[which] and sub[which].panel end return panel end
