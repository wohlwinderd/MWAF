-- MWAF: MinimapButton.lua
-- Standalone button on the minimap rim (no LibDBIcon or other libraries), the same
-- pattern as QuestRoute: left-click toggles the window, right-click opens a small menu,
-- drag moves it around the rim. On by default; position is saved account-wide.
local _, ns = ...
local C = ns.Compat
local MB = {}
ns.MinimapButton = MB

local ANGLE_DEFAULT = 225 -- degrees; lower-left of the minimap
local SIZE = 32

local button, menu, menuItems

local function db() return ns.db or { minimap = {} } end
local function enabled() return not db().minimap.hide end

local function angle()
	local a = db().minimap.angle
	if type(a) ~= "number" then a = ANGLE_DEFAULT end
	return a
end

-- Place the button just outside the minimap circle at the saved angle.
function MB.UpdatePosition()
	if not button or not Minimap then return end
	local a = math.rad(angle())
	local mw = (Minimap.GetWidth and Minimap:GetWidth()) or 140
	if type(mw) ~= "number" or mw <= 0 then mw = 140 end
	local r = (mw / 2) + 2
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function cursorAngle()
	if not (Minimap and Minimap.GetCenter and GetCursorPosition) then return nil end
	local mx, my = Minimap:GetCenter()
	if type(mx) ~= "number" or type(my) ~= "number" then return nil end
	local cx, cy = GetCursorPosition()
	if type(cx) ~= "number" or type(cy) ~= "number" then return nil end
	local scale = 1
	if Minimap.GetEffectiveScale then
		local ok, s = pcall(Minimap.GetEffectiveScale, Minimap)
		if ok and type(s) == "number" and s > 0 then scale = s end
	end
	return math.deg(math.atan2(cy / scale - my, cx / scale - mx))
end

local function dragUpdate()
	local a = cursorAngle()
	if not a then return end
	db().minimap.angle = a
	MB.UpdatePosition()
end

local function hideMenu() if menu then menu:Hide() end end

local function itemLabel(kind)
	if kind == "window" then return "Open MWAF"
	elseif kind == "presets" then return "Presets and paste box"
	elseif kind == "default" then return "Stage Default preset"
	elseif kind == "apply" then return "Apply staged (" .. ns.StagedCount() .. ")"
	elseif kind == "reload" then return "Reload after Apply: " .. (db().reloadAfterApply and "on" or "off")
	elseif kind == "options" then return "Options"
	elseif kind == "changelog" then return "Changelog"
	elseif kind == "about" then return "About"
	elseif kind == "resetpos" then return "Reset window position"
	elseif kind == "hide" then return "Hide minimap button"
	end
	return kind
end

local KINDS = { "window", "presets", "default", "apply", "reload", "options", "changelog", "about", "resetpos", "hide" }

local function refreshMenuLabels()
	if not menuItems then return end
	for _, it in ipairs(menuItems) do it.label:SetText(itemLabel(it.kind)) end
end

local function onMenuClick(kind)
	if kind == "reload" then
		db().reloadAfterApply = not db().reloadAfterApply
		ns.Changed()
		refreshMenuLabels()
		return
	end
	hideMenu()
	if kind == "window" then ns.ShowWindow()
	elseif kind == "presets" then ns.OpenWindowTab("paste")
	elseif kind == "default" then ns.StagePreset(ns.DEFAULT_PRESET); ns.ShowWindow()
	elseif kind == "apply" then ns.Apply()
	elseif kind == "options" then ns.Options.Open()
	elseif kind == "changelog" then ns.Options.Open("changelog")
	elseif kind == "about" then ns.Options.Open("about")
	elseif kind == "resetpos" then ns.ResetWindowPosition(); C.Print("Window position reset.")
	elseif kind == "hide" then
		db().minimap.hide = true
		MB.Refresh()
		C.Print("Minimap button hidden. Type /mwaf minimap to show it again.")
	end
end

local function makeMenu()
	if menu then return menu end
	menu = CreateFrame("Frame", "MWAFMinimapMenu", UIParent, C.BACKDROP)
	menu:SetFrameStrata("DIALOG")
	menu:SetSize(200, 10)
	menu:SetClampedToScreen(true)
	if menu.SetBackdrop then
		menu:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 16, edgeSize = 12,
			insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		menu:SetBackdropColor(0, 0, 0, 0.92)
		menu:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
	end
	menuItems = {}
	local y, rowH = -6, 18
	for _, kind in ipairs(KINDS) do
		local b = CreateFrame("Button", nil, menu)
		b:SetPoint("TOPLEFT", 6, y)
		b:SetPoint("RIGHT", menu, "RIGHT", -6, 0)
		b:SetHeight(rowH)
		local hl = b:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetColorTexture(1, 1, 1, 0.12)
		b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.label:SetPoint("LEFT", 4, 0)
		b.label:SetPoint("RIGHT", -4, 0)
		b.label:SetJustifyH("LEFT")
		b.kind = kind
		b:SetScript("OnClick", function(self) onMenuClick(self.kind) end)
		menuItems[#menuItems + 1] = b
		y = y - rowH
	end
	menu:SetHeight(12 + #KINDS * rowH)
	menu:EnableMouse(true)
	menu:SetScript("OnLeave", function(self)
		if self.IsMouseOver and self:IsMouseOver() then return end
		self:Hide()
	end)
	menu:Hide()
	return menu
end

local function showMenu()
	makeMenu()
	refreshMenuLabels()
	menu:ClearAllPoints()
	menu:SetPoint("TOPRIGHT", button, "BOTTOMLEFT", 0, 0)
	menu:Show()
end

local function setTooltip()
	GameTooltip:SetOwner(button, "ANCHOR_LEFT")
	GameTooltip:AddLine(ns.Changelog.title, 1, 1, 1)
	GameTooltip:AddLine(ns.Changelog.CreditPlain(), 1, 0.82, 0)
	local n = ns.StagedCount()
	if n > 0 then GameTooltip:AddLine(n .. " change(s) staged", 0.4, 1, 0.4) end
	GameTooltip:AddLine("Left-click: open or close the window", 0.7, 0.7, 0.7)
	GameTooltip:AddLine("Right-click: menu", 0.7, 0.7, 0.7)
	GameTooltip:AddLine("Drag to move around the minimap", 0.7, 0.7, 0.7)
	GameTooltip:Show()
end

local function onClick(self, mouse)
	if self._dragging then return end
	if mouse == "RightButton" then
		if menu and menu:IsShown() then hideMenu() else showMenu() end
		return
	end
	hideMenu()
	ns.ToggleWindow()
end

function MB.Create()
	if button then return button end
	if not Minimap then return nil end
	button = CreateFrame("Button", "MWAFMinimapButton", Minimap)
	button:SetSize(SIZE, SIZE)
	button:SetFrameStrata("MEDIUM")
	if button.SetFrameLevel and Minimap.GetFrameLevel then
		pcall(button.SetFrameLevel, button, (Minimap:GetFrameLevel() or 1) + 8)
	end
	button:SetMovable(true)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetSize(20, 20)
	button.icon:SetPoint("CENTER", 0, 1)
	button.icon:SetTexture("Interface\\Icons\\INV_Misc_Gear_01")
	button.border = button:CreateTexture(nil, "OVERLAY")
	button.border:SetSize(52, 52)
	button.border:SetPoint("TOPLEFT", 0, 0)
	button.border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	button:SetScript("OnEnter", setTooltip)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	button:SetScript("OnClick", onClick)
	button:SetScript("OnDragStart", function(self)
		hideMenu()
		self._dragging = true
		self:SetScript("OnUpdate", dragUpdate)
	end)
	button:SetScript("OnDragStop", function(self)
		self:SetScript("OnUpdate", nil)
		dragUpdate()
		self._dragging = false
	end)
	MB.UpdatePosition()
	return button
end

function MB.Refresh()
	if not Minimap then return end
	if enabled() then
		MB.Create()
		if button then button:Show(); MB.UpdatePosition() end
	elseif button then
		button:Hide()
		hideMenu()
	end
end

function MB.GetButton() return button end
function MB.GetMenu() return menu end
