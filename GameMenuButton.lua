-- MWAF: GameMenuButton.lua
-- "MWAF" button in the Esc game menu, in the addon group above AddOns (next to
-- EllesmereUI's button when that addon is loaded).
--
-- How this client builds the menu (client UI dump, Blizzard_GameMenu/Shared and
-- Blizzard_SharedXML/Shared/Frame/MainMenuFrameTemplates.lua): GameMenuFrame is a
-- VerticalLayoutFrame. Every time it opens, GameMenuFrameMixin:InitButtons() releases its
-- button pool and re-adds every button with self:AddButton(text, callback), which takes
-- a button from the pool (template GameMenuFrameButtonTemplate), gives it the next whole
-- number layoutIndex and an optional topPadding (section gap). LayoutMixin then stacks
-- all shown children by layoutIndex.
--
-- Taint-safe approach (the same route EllesmereUI-style addons use):
--   * hooksecurefunc(GameMenuFrame, "InitButtons", ...) - a post-hook; Blizzard's own code
--     runs first, untouched.
--   * The button comes from GameMenuFrame:AddButton(), so it is the same pooled template
--     the menu uses for every button and any UI skin that styles the menu's buttons styles
--     it too. No custom texture, font object or skin.
--   * Each time the menu opens (and once more on the next frame, after skins that style
--     late) MWAF copies the look of a sibling menu button onto its own (GMB.CopyLook):
--     size, font objects, label font/colour, textures, backdrop. Nothing is hardcoded.
--     Everything else it sets (text, click, layoutIndex, topPadding, OnEnter) AddButton
--     resets on every use, so nothing odd carries over when Blizzard reuses the pooled
--     button. No Blizzard button, secure frame or protected function is changed;
--     Blizzard's buttons are only read.
--   * The click hides the menu with HideUIPanel(GameMenuFrame) first, then opens MWAF.
--   * Older clients (static GameMenuButtonX buttons, no InitButtons) get no button.
local _, ns = ...
local GMB = {}
ns.GameMenuButton = GMB

GMB.ACCENT = "33ccff" -- MWAF's colour (same as the chat prefix)
GMB.LABEL = "|cff" .. GMB.ACCENT .. "MWAF|r"
GMB.FULL_NAME = "MWAF - Make WoW Amazing Forever"
GMB.SECTION_GAP = 20 -- MainMenuFrameMixin:AddSection() default

local button, hooked

local function enabled() return not ns.db or ns.db.gameMenuButton ~= false end

local function plain(text)
	if type(text) ~= "string" then return "" end
	return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function findButton(menu, match)
	for _, b in ipairs(menu.buttons or {}) do
		if b ~= button and b.GetText and match(plain(b:GetText())) then return b end
	end
end

-- A layoutIndex strictly between after and the next index used by any other button,
-- so it never duplicates one (the layout warns on duplicates).
local function indexAfter(menu, after)
	local nextIdx
	for _, b in ipairs(menu.buttons or {}) do
		local i = b ~= button and tonumber(b.layoutIndex)
		if i and i > after and (not nextIdx or i < nextIdx) then nextIdx = i end
	end
	return nextIdx and (after + nextIdx) / 2 or after + 0.5
end

local function indexBefore(menu, before)
	local prevIdx
	for _, b in ipairs(menu.buttons or {}) do
		local i = b ~= button and tonumber(b.layoutIndex)
		if i and i < before and (not prevIdx or i > prevIdx) then prevIdx = i end
	end
	return prevIdx and (prevIdx + before) / 2 or before - 0.5
end

local function isEllesmere(t) return t:lower():find("ellesmere", 1, true) ~= nil end
local function isAddOns(t)
	return t == (ADDONS or "AddOns") or t:lower() == "addons"
end

-- Where the button goes: right after EllesmereUI's button (same group, no gap), else
-- its own section just above AddOns, else its own section before the last group.
-- Returns layoutIndex, topPadding.
function GMB.Slot(menu)
	menu = menu or GameMenuFrame
	local ell = findButton(menu, isEllesmere)
	if ell and tonumber(ell.layoutIndex) then
		return indexAfter(menu, ell.layoutIndex), nil
	end
	local addons = findButton(menu, isAddOns)
	if addons and tonumber(addons.layoutIndex) then
		return indexBefore(menu, addons.layoutIndex), GMB.SECTION_GAP
	end
	return (tonumber(menu.nextLayoutIndex) or 50) + 0.5, GMB.SECTION_GAP
end

-- Width of Blizzard's own menu buttons (after any skin has sized them).
local function menuButtonWidth(menu)
	for _, b in ipairs(menu.buttons or {}) do
		if b ~= button and b.GetWidth then
			local w = tonumber(b:GetWidth())
			if w and w > 0 then return w end
		end
	end
end

-- The Blizzard menu button to copy the look from: AddOns if present, else any other.
local function sibling(menu)
	return findButton(menu, isAddOns) or findButton(menu, function() return true end)
end

local function call(obj, method, ...)
	local fn = obj and obj[method]
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c, d = pcall(fn, obj, ...)
	if ok then return a, b, c, d end
end

local function copyTexture(src, dst, kind)
	local st = call(src, "Get" .. kind .. "Texture")
	if not st then return end
	local atlas = call(st, "GetAtlas")
	if atlas and dst["Set" .. kind .. "Atlas"] then
		call(dst, "Set" .. kind .. "Atlas", atlas)
	else
		local file = call(st, "GetTexture")
		if file then call(dst, "Set" .. kind .. "Texture", file) end
	end
	local dt = call(dst, "Get" .. kind .. "Texture")
	if dt then
		local r, g, b, a = call(st, "GetVertexColor")
		if r then call(dt, "SetVertexColor", r, g, b, a) end
		local alpha = call(st, "GetAlpha")
		if alpha then call(dt, "SetAlpha", alpha) end
	end
end

-- Copies a sibling menu button's look at runtime, after any skin has styled it: size,
-- font objects, the label's font and colour, normal/highlight/pushed/disabled textures,
-- backdrop, and the shown state of the template's three-slice pieces. Nothing is
-- hardcoded, so the button follows the default UI, EllesmereUI, ElvUI or any other skin.
-- Everything copied equals the sibling's own state, so a Blizzard button that later reuses
-- this pooled frame looks exactly like its neighbours anyway.
function GMB.CopyLook(src, dst)
	if not (src and dst) then return end
	local w, h = call(src, "GetSize")
	if w and w > 0 then call(dst, "SetSize", w, h) end
	for _, kind in ipairs({ "Normal", "Highlight", "Disabled" }) do
		local f = call(src, "Get" .. kind .. "FontObject")
		if f then call(dst, "Set" .. kind .. "FontObject", f) end
	end
	local sfs, dfs = call(src, "GetFontString"), call(dst, "GetFontString")
	if sfs and dfs then
		local font, size, flags = call(sfs, "GetFont")
		if font then call(dfs, "SetFont", font, size, flags) end
		local r, g, b, a = call(sfs, "GetTextColor")
		if r then call(dfs, "SetTextColor", r, g, b, a) end
		local sr, sg, sb, sa = call(sfs, "GetShadowColor")
		if sr then call(dfs, "SetShadowColor", sr, sg, sb, sa) end
	end
	for _, kind in ipairs({ "Normal", "Highlight", "Pushed", "Disabled" }) do copyTexture(src, dst, kind) end
	local bd = call(src, "GetBackdrop")
	if bd and dst.SetBackdrop then
		call(dst, "SetBackdrop", bd)
		local r, g, b, a = call(src, "GetBackdropColor")
		if r then call(dst, "SetBackdropColor", r, g, b, a) end
		r, g, b, a = call(src, "GetBackdropBorderColor")
		if r then call(dst, "SetBackdropBorderColor", r, g, b, a) end
	end
	for _, key in ipairs({ "Left", "Middle", "Center", "Right" }) do
		local s, d = src[key], dst[key]
		if type(s) == "table" and type(d) == "table" and s ~= d then
			call(d, "SetShown", call(s, "IsShown") and true or false)
			local alpha = call(s, "GetAlpha")
			if alpha then call(d, "SetAlpha", alpha) end
		end
	end
	call(dst, "SetText", GMB.LABEL) -- re-set so the copied font applies; colour code = accent only
end

local function place()
	if not button then return end
	local menu = GameMenuFrame
	button.layoutIndex, button.topPadding = GMB.Slot(menu)
	local src = sibling(menu)
	if src then
		GMB.CopyLook(src, button)
	else
		local w = menuButtonWidth(menu)
		if w and button.SetWidth then button:SetWidth(w) end
	end
	if menu.MarkDirty then menu:MarkDirty() end
end

local function onClick()
	if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION) end
	if HideUIPanel then HideUIPanel(GameMenuFrame) else GameMenuFrame:Hide() end
	ns.ShowWindow()
end

local function onEnter(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine(GMB.FULL_NAME, 1, 1, 1)
	GameTooltip:AddLine("Open the MWAF settings window.", 0.8, 0.8, 0.8, true)
	GameTooltip:AddLine("Hide this button in MWAF's Options or with /mwaf gamemenu off.", 0.6, 0.6, 0.6, true)
	GameTooltip:Show()
end
local function onLeave() GameTooltip:Hide() end

-- Post-hook of GameMenuFrame:InitButtons: Blizzard has just rebuilt the menu.
function GMB.OnInitButtons(menu)
	menu = menu or GameMenuFrame
	button = nil
	if not enabled() or type(menu.AddButton) ~= "function" then return end
	button = menu:AddButton(GMB.LABEL, onClick)
	if not button then return end
	button:SetScript("OnEnter", onEnter)
	button:SetScript("OnLeave", onLeave)
	place()
	-- Another addon's hook may add its button (EllesmereUI) or apply its skin (ElvUI etc.)
	-- after ours: re-check the slot and re-copy the look once on the next frame.
	if C_Timer and C_Timer.After then
		local mine = button
		C_Timer.After(0, function()
			if button == mine and menu:IsShown() then place() end
		end)
	end
end

function GMB.Init()
	if hooked then return true end
	if not (GameMenuFrame and type(GameMenuFrame.InitButtons) == "function" and hooksecurefunc) then
		return false
	end
	hooksecurefunc(GameMenuFrame, "InitButtons", GMB.OnInitButtons)
	hooked = true
	return true
end

-- Option changed. Turning it off hides the button in an open menu at once; turning it on
-- takes effect the next time the menu opens (MWAF never rebuilds Blizzard's menu itself).
function GMB.Refresh()
	if not hooked then GMB.Init() end
	if not enabled() and button then
		button:Hide()
		button.layoutIndex = nil
		button = nil
		if GameMenuFrame and GameMenuFrame.MarkDirty then GameMenuFrame:MarkDirty() end
	end
end

function GMB.GetButton() return button end
