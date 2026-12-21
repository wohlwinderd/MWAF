-- MWAF: UI.lua
-- The movable window: category tabs with checkboxes / sliders / dropdowns, the
-- Presets page, Options and About tabs, the Apply / Defaults / Revert / Cancel bar, popups for
-- Apply queued during combat, and the reload offer. Minimap and Esc-menu buttons live in
-- MinimapButton.lua and GameMenuButton.lua.
local _, ns = ...
local C = ns.Compat

local WIDTH, HEIGHT = 760, 540
local ROW_H = 30
local PASTE_KEY = "paste"
local OPTIONS_KEY, ABOUT_KEY = "options", "about"
local extraPages = {}  -- key -> frame for the Presets / Options / About tabs (children of frame)

local frame            -- main window
local tabs = {}        -- tab buttons
local pages = {}       -- category key -> tab content frame (child of `content`)
local content          -- the ONE scroll child; set once, never swapped
local rows = {}        -- lowercase CVar name -> row frame
local currentKey = "camera"
local scroll, pastePage, statusText, popup

local GREEN, GREY, YELLOW = "|cff66ff66", "|cff888888", "|cffffd100"

----------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------
local function fmt(v)
	if v == nil then return "?" end
	local n = tonumber(v)
	if n and v:find("%.") then return (("%.3f"):format(n):gsub("0+$", ""):gsub("%.$", "")) end
	return tostring(v)
end

local function optionLabel(e, value)
	for _, o in ipairs(e.options or {}) do
		if ns.Same(o[1], value) then return o[2] end
	end
	return value and ("Value " .. value) or "?"
end

local function verifyText(e)
	if e.v == "ui" then return GREEN .. "Verified|r in the WoW: Forever client UI code" end
	if e.v == "web" then return YELLOW .. "Community guides only|r (not in client UI code)" end
	return GREY .. "Unverified|r for this client"
end

local function button(parent, text, w, h)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(w or 100, h or 22)
	b:SetText(text)
	return b
end

local function editBox(parent, w)
	local eb = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	eb:SetSize(w, 20)
	eb:SetAutoFocus(false)
	eb:SetFontObject("ChatFontNormal")
	eb:SetScript("OnEscapePressed", function(self) self:ClearFocus(); ns.Changed() end)
	return eb
end

----------------------------------------------------------------------
-- Dropdown popup (one shared list frame; avoids UIDropDownMenu taint)
----------------------------------------------------------------------
local function showChoices(anchor, e)
	if not popup then
		popup = CreateFrame("Frame", "MWAFChoices", frame, C.BACKDROP)
		popup:SetFrameStrata("FULLSCREEN_DIALOG")
		popup:SetClampedToScreen(true)
		if popup.SetBackdrop then
			popup:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
				edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
				insets = { left = 3, right = 3, top = 3, bottom = 3 } })
			popup:SetBackdropColor(0, 0, 0, 0.95)
		end
		popup.items = {}
	end
	if popup:IsShown() and popup.owner == anchor then popup:Hide(); return end
	popup.owner = anchor
	for _, it in ipairs(popup.items) do it:Hide() end
	local current = ns.Effective(e.name)
	for i, o in ipairs(e.options) do
		local it = popup.items[i]
		if not it then
			it = CreateFrame("Button", nil, popup)
			it:SetHeight(18)
			it:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
			it.text = it:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			it.text:SetPoint("LEFT", 6, 0)
			popup.items[i] = it
		end
		it:ClearAllPoints()
		it:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 18)
		it:SetPoint("RIGHT", -4, 0)
		it.text:SetText((ns.Same(o[1], current) and "> " or "   ") .. o[2])
		it:SetScript("OnClick", function()
			popup:Hide()
			local ok, why = ns.Stage(e.name, o[1])
			if not ok then C.Print(why) end
		end)
		it:Show()
	end
	popup:SetSize(math.max(anchor:GetWidth(), 160), #e.options * 18 + 8)
	popup:ClearAllPoints()
	popup:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
	popup:Show()
end

----------------------------------------------------------------------
-- Rows
----------------------------------------------------------------------
local function rowTooltip(row)
	local e = row.entry
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:AddLine(e.name, 1, 1, 1)
	GameTooltip:AddLine(verifyText(e), 1, 1, 1, true)
	if e.src then GameTooltip:AddLine("Source: " .. e.src, 0.8, 0.8, 0.8, true) end
	if e.tip then GameTooltip:AddLine(e.tip, 1, 0.82, 0, true) end
	local blocked = C.Blocked(e.name)
	if blocked then
		GameTooltip:AddLine(blocked, 1, 0.3, 0.3, true)
	else
		GameTooltip:AddLine(("Current %s, default %s"):format(fmt(ns.Current(e.name)), fmt(ns.Default(e.name))), 0.6, 0.9, 1)
		local _, d = ns.ShippedDefault(e.name)
		if d and d.doubt and C.Default(e.name, nil) == nil then
			GameTooltip:AddLine("Default not reported by the client; shipped value needs checking: " .. d.doubt, 1, 0.6, 0.2, true)
		end
		if C.IsSecure(e.name) then GameTooltip:AddLine("Combat-protected: can only change out of combat.", 1, 0.6, 0.2, true) end
		if e.reload then GameTooltip:AddLine("(R) May need a reload or game restart to take full effect.", 1, 0.6, 0.2, true) end
		if ns.IsStaged(e.name) then GameTooltip:AddLine("Staged: " .. fmt(ns.Effective(e.name)) .. "  (right-click to unstage)", 0.4, 1, 0.4) end
	end
	GameTooltip:Show()
end

local function hookTooltip(widget, row)
	widget:HookScript("OnEnter", function() rowTooltip(row) end)
	widget:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

local function stageFromBox(row, text)
	local e = row.entry
	text = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if text == "" then ns.Changed(); return end
	if e.kind == "range" and not tonumber(text) then C.Print(e.name .. ": enter a number."); ns.Changed(); return end
	local ok, why = ns.Stage(e.name, text)
	if not ok then C.Print(e.name .. ": " .. tostring(why)); ns.Changed() end
end

local function createRow(parent, e)
	local row = CreateFrame("Frame", nil, parent)
	row:SetHeight(ROW_H)
	row:EnableMouse(true)
	row.entry = e
	row:SetScript("OnEnter", rowTooltip)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	row:SetScript("OnMouseUp", function(self, btn) if btn == "RightButton" then ns.Unstage(e.name) end end)

	row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	row.label:SetPoint("LEFT", 6, 0)
	row.label:SetWidth(230)
	row.label:SetJustifyH("LEFT")
	row.label:SetWordWrap(false)

	if e.kind == "bool" then
		local cb = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
		cb:SetSize(24, 24)
		cb:SetPoint("LEFT", 240, 0)
		cb:SetScript("OnClick", function(self)
			local ok, why = ns.Stage(e.name, self:GetChecked() and "1" or "0")
			if not ok then C.Print(why); ns.Changed() end
		end)
		hookTooltip(cb, row)
		row.control = cb
	elseif e.kind == "range" then
		local s = CreateFrame("Slider", nil, row, C.BACKDROP)
		s:SetOrientation("HORIZONTAL")
		s:SetSize(170, 16)
		s:SetPoint("LEFT", 244, 0)
		if s.SetBackdrop then
			s:SetBackdrop({ bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
				edgeFile = "Interface\\Buttons\\UI-SliderBar-Border", tile = true, tileSize = 8, edgeSize = 8,
				insets = { left = 3, right = 3, top = 6, bottom = 6 } })
		end
		s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
		s:SetMinMaxValues(e.min, e.max)
		s:SetValueStep(e.step)
		if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
		s:SetScript("OnValueChanged", function(self, value)
			if row.updating then return end
			value = math.floor(value / e.step + 0.5) * e.step
			local text = (e.step < 1) and fmt(("%.3f"):format(value)) or tostring(math.floor(value + 0.5))
			row.box:SetText(text)
			local ok, why = ns.Stage(e.name, text)
			if not ok then C.Print(why) end
		end)
		hookTooltip(s, row)
		local box = editBox(row, 60)
		box:SetPoint("LEFT", s, "RIGHT", 12, 0)
		box:SetScript("OnEnterPressed", function(self) self:ClearFocus(); stageFromBox(row, self:GetText()) end)
		hookTooltip(box, row)
		row.control, row.box = s, box
	elseif e.kind == "choice" then
		local b = button(row, "", 180, 22)
		b:SetPoint("LEFT", 240, 0)
		b:SetScript("OnClick", function(self) showChoices(self, e) end)
		hookTooltip(b, row)
		row.control = b
	else -- text (custom CVars)
		local box = editBox(row, 160)
		box:SetPoint("LEFT", 246, 0)
		box:SetScript("OnEnterPressed", function(self) self:ClearFocus(); stageFromBox(row, self:GetText()) end)
		hookTooltip(box, row)
		row.control, row.box = box, box
		local del = button(row, "Remove", 64, 20)
		del:SetPoint("LEFT", box, "RIGHT", 8, 0)
		del:SetScript("OnClick", function() ns.RemoveCustom(e.name); ns.SelectTab("custom") end)
		row.del = del
	end

	row.info = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.info:SetPoint("RIGHT", -6, 0)
	row.info:SetJustifyH("RIGHT")
	return row
end

-- Pushes current / staged / default values into one row.
local function refreshRow(row)
	local e = row.entry
	local blocked = C.Blocked(e.name)
	local value = ns.Effective(e.name)
	local staged = ns.IsStaged(e.name)
	row.updating = true

	if blocked then
		row.label:SetText(GREY .. e.label .. "|r")
		row.info:SetText(GREY .. (C.Exists(e.name) and "protected" or "not in client") .. "|r")
		if row.control.Disable then row.control:Disable() end
		if row.box and row.box ~= row.control then row.box:Disable(); row.box:SetText("") end
		if row.box == row.control then row.box:SetText("") end
		row.updating = false
		return
	end
	if row.control.Enable then row.control:Enable() end
	if row.box then row.box:Enable() end

	local mark = staged and (GREEN .. "* ") or ""
	local verified = (e.v == "ui") and "" or (GREY .. " (?)|r")
	local reloadMark = e.reload and " |cffff9900(R)|r" or ""
	row.label:SetText(mark .. e.label .. (staged and "|r" or "") .. reloadMark .. verified)
	row.info:SetText(("cur %s  |  def %s"):format(fmt(ns.Current(e.name)), fmt(ns.Default(e.name))))

	if e.kind == "bool" then
		row.control:SetChecked(value == "1" or tonumber(value or "") and tonumber(value) ~= 0)
	elseif e.kind == "range" then
		local n = tonumber(value) or e.min
		row.control:SetValue(math.max(e.min, math.min(e.max, n)))
		if not row.box:HasFocus() then row.box:SetText(fmt(value)) end
	elseif e.kind == "choice" then
		row.control:SetText(optionLabel(e, value))
	else
		if not row.box:HasFocus() then row.box:SetText(value or "") end
	end
	row.updating = false
end

----------------------------------------------------------------------
-- Pages
----------------------------------------------------------------------
local function categoryByKey(key)
	for _, cat in ipairs(ns.Categories) do if cat.key == key then return cat end end
end

-- Builds (or rebuilds) one tab's content frame. Parent chain:
-- row -> page -> content (scroll child) -> scroll -> frame (MWAFFrame) -> UIParent.
-- Rows are built once per tab; only the Custom tab is rebuilt (when `dirty`).
function ns.BuildPage(key, force)
	local cat = categoryByKey(key)
	if not cat or not frame then return end
	local page = pages[key]
	if not page then
		page = CreateFrame("Frame", nil, content)
		page:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
		page:SetWidth(content:GetWidth())
		page:Hide()
		pages[key] = page
	elseif page.built and not force then
		return page
	end
	if page.rows then for _, r in ipairs(page.rows) do r:Hide() end end
	page.rows = {}
	local y = -4
	if #cat == 0 then
		page.empty = page.empty or page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		page.empty:SetPoint("TOPLEFT", 8, -8)
		page.empty:SetText("No custom CVars yet. Paste /console lines on the Presets tab\nand press \"Stage lines\" to add any CVar that is not in the built-in tabs.")
		page.empty:SetJustifyH("LEFT")
		page.empty:Show()
		y = -50
	elseif page.empty then
		page.empty:Hide()
	end
	for _, e in ipairs(cat) do
		local row = rows[e.name:lower()]
		if not row or row:GetParent() ~= page then
			row = createRow(page, e)
			rows[e.name:lower()] = row
		end
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, y)
		row:SetPoint("RIGHT", page, "RIGHT", 0, 0)
		row:Show()
		page.rows[#page.rows + 1] = row
		y = y - ROW_H
	end
	page:SetHeight(-y + 8)
	page.built = true
	return page
end

local function refreshPage()
	if not frame or not frame:IsShown() then return end
	local page = pages[currentKey]
	if page and page.rows then for _, r in ipairs(page.rows) do refreshRow(r) end end
	if pastePage and pastePage:IsShown() then ns.RefreshPresets() end
	local n = ns.StagedCount()
	local txt = n == 0 and "No changes staged." or (GREEN .. n .. "|r change(s) staged.")
	if ns.pendingApply then txt = txt .. "  |cffff6060Apply waits for combat to end.|r" end
	statusText:SetText(txt)
	frame.applyButton:SetText(ns.db.reloadAfterApply and "Apply & Reload" or "Apply")
	frame.reloadCB:SetChecked(ns.db.reloadAfterApply and true or false)
end
ns.OnChanged = refreshPage

local function selectTab(key)
	currentKey = key
	if popup then popup:Hide() end
	for _, t in ipairs(tabs) do
		if t.key == key then t:LockHighlight() else t:UnlockHighlight() end
	end
	-- Only the active tab's frame is shown; all others are hidden.
	for k, page in pairs(pages) do
		if k ~= key then page:Hide() end
	end
	for k, p in pairs(extraPages) do
		if k ~= key then p:Hide() end
	end
	if extraPages[key] then
		scroll:Hide()
		extraPages[key]:Show()
	else
		scroll:Show()
		local page = ns.BuildPage(key, key == "custom")
		page:Show()
		content:SetHeight(page:GetHeight())
		if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
		scroll:SetVerticalScroll(0)
	end
	refreshPage()
end
ns.SelectTab = selectTab

local function buildTabs()
	for _, t in ipairs(tabs) do t:Hide() end
	local list = {}
	for _, cat in ipairs(ns.Categories) do list[#list + 1] = { cat.key, cat.title } end
	list[#list + 1] = { PASTE_KEY, "Presets" }
	list[#list + 1] = { OPTIONS_KEY, "Options" }
	list[#list + 1] = { ABOUT_KEY, "About" }
	local x = 14
	for i, it in ipairs(list) do
		local t = tabs[i] or button(frame, "", 80, 22)
		tabs[i] = t
		t.key = it[1]
		t:SetText(it[2])
		t:SetWidth((t:GetFontString() and t:GetFontString():GetStringWidth() or 60) + 20)
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", x, -44)
		t:SetScript("OnClick", function() selectTab(it[1]) end)
		t:Show()
		x = x + t:GetWidth() + 2
	end
end

----------------------------------------------------------------------
-- Presets page (paste box + preset list)
----------------------------------------------------------------------
local pasteBox, nameBox, pasteStatus, presetList
local presetRows = {}

local function parsePaste()
	local list, errors = ns.Parser.Parse(pasteBox:GetText())
	return list, errors
end

local function setPasteStatus(msg) pasteStatus:SetText(msg or "") end

function ns.RefreshPresets()
	if not presetList then return end
	for _, r in ipairs(presetRows) do r:Hide() end
	local y = -2
	for i, name in ipairs(ns.PresetNames()) do
		local r = presetRows[i]
		if not r then
			r = CreateFrame("Frame", nil, presetList)
			r:SetHeight(24)
			r.name = CreateFrame("Button", nil, r)
			r.name:SetPoint("LEFT", 2, 0)
			r.name:SetSize(110, 22)
			r.name.text = r.name:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			r.name.text:SetAllPoints()
			r.name.text:SetJustifyH("LEFT")
			r.name:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
			r.stage = button(r, "Stage", 52, 20)
			r.stage:SetPoint("LEFT", r.name, "RIGHT", 2, 0)
			r.del = button(r, "Del", 38, 20)
			r.del:SetPoint("LEFT", r.stage, "RIGHT", 2, 0)
			presetRows[i] = r
		end
		local list = ns.GetPreset(name) or {}
		r.name.text:SetText(name .. GREY .. " (" .. #list .. ")|r")
		r.name:SetScript("OnClick", function()
			pasteBox:SetText(ns.Parser.Format(ns.GetPreset(name)))
			nameBox:SetText(name)
			setPasteStatus("Loaded preset \"" .. name .. "\" into the box.")
		end)
		r.name:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_LEFT")
			GameTooltip:AddLine(name, 1, 1, 1)
			if ns.IsReadOnlyPreset(name) then
				GameTooltip:AddLine("Built in: every setting at the game's default. Cannot be deleted.", 0.8, 0.8, 0.8, true)
			end
			for n, it in ipairs(ns.GetPreset(name) or {}) do
				if n > 20 then GameTooltip:AddLine("...", 0.8, 0.8, 0.8); break end
				local missing = not C.Exists(it[1])
				GameTooltip:AddDoubleLine(it[1], it[2] .. (missing and " (not in client)" or ""), 0.9, 0.9, 0.9, missing and 1 or 0.6, missing and 0.4 or 1, missing and 0.4 or 0.6)
			end
			GameTooltip:AddLine("Click to load into the box.", 0.6, 0.9, 1)
			GameTooltip:Show()
		end)
		r.name:SetScript("OnLeave", function() GameTooltip:Hide() end)
		r.stage:SetScript("OnClick", function() ns.StagePreset(name); setPasteStatus("Staged preset \"" .. name .. "\". Press Apply.") end)
		if ns.IsReadOnlyPreset(name) then r.del:Disable() else r.del:Enable() end
		r.del:SetScript("OnClick", function()
			ns.DeletePreset(name)
			setPasteStatus("Deleted preset \"" .. name .. "\".")
			ns.RefreshPresets()
		end)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, y)
		r:SetPoint("RIGHT", presetList, "RIGHT", 0, 0)
		r:Show()
		y = y - 26
	end
	presetList:SetHeight(-y + 4)
end

-- Tidies a UIPanelScrollFrameTemplate scroll bar: anchored just inside the given right
-- inset, hidden when there is nothing to scroll, with a dark track behind it.
local function tidyScrollBar(sf)
	sf.scrollBarHideable = true
	local bar = sf.ScrollBar or (sf:GetName() and _G[sf:GetName() .. "ScrollBar"])
	if not bar then return end
	bar:ClearAllPoints()
	bar:SetPoint("TOPLEFT", sf, "TOPRIGHT", 4, -16)
	bar:SetPoint("BOTTOMLEFT", sf, "BOTTOMRIGHT", 4, 16)
	local track = bar:CreateTexture(nil, "BACKGROUND")
	track:SetPoint("TOPLEFT", 0, 16)
	track:SetPoint("BOTTOMRIGHT", 0, -16)
	track:SetColorTexture(0, 0, 0, 0.35)
end

local function buildPastePage()
	pastePage = CreateFrame("Frame", nil, frame)
	pastePage:SetPoint("TOPLEFT", 14, -72)
	pastePage:SetPoint("BOTTOMRIGHT", -14, 48)
	pastePage:Hide()
	extraPages[PASTE_KEY] = pastePage

	local help = pastePage:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	help:SetPoint("TOPLEFT", 4, -2)
	help:SetJustifyH("LEFT")
	help:SetText("Paste lines like  /console cameraDistanceMaxZoomFactor 2.6  or  /run SetCVar(\"name\", value)  (one or more per line).")

	-- Multi-line box inside a scroll frame
	local bg = CreateFrame("Frame", nil, pastePage, C.BACKDROP)
	bg:SetPoint("TOPLEFT", 0, -18)
	bg:SetSize(430, 300)
	if bg.SetBackdrop then
		bg:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
			insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		bg:SetBackdropColor(0, 0, 0, 0.6)
	end
	local sf = CreateFrame("ScrollFrame", "MWAFPasteScroll", bg, "UIPanelScrollFrameTemplate")
	sf:SetPoint("TOPLEFT", 6, -6)
	sf:SetPoint("BOTTOMRIGHT", -26, 6)
	sf:SetClipsChildren(true)
	tidyScrollBar(sf)
	pasteBox = CreateFrame("EditBox", nil, sf)
	pasteBox:SetMultiLine(true)
	pasteBox:SetAutoFocus(false)
	pasteBox:SetFontObject("ChatFontNormal")
	pasteBox:SetWidth(390)
	pasteBox:SetMaxLetters(0)
	pasteBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	pasteBox:SetScript("OnCursorChanged", function(self, x, y, w, h)
		-- keep the cursor visible while typing
		local top = sf:GetVerticalScroll()
		local bottom = top + sf:GetHeight()
		if -y < top then sf:SetVerticalScroll(-y) elseif -y + h > bottom then sf:SetVerticalScroll(-y + h - sf:GetHeight()) end
	end)
	sf:SetScrollChild(pasteBox)
	bg:EnableMouse(true)
	bg:SetScript("OnMouseDown", function() pasteBox:SetFocus() end)

	local stageBtn = button(pastePage, "Stage lines", 110, 22)
	stageBtn:SetPoint("TOPLEFT", bg, "BOTTOMLEFT", 0, -8)
	stageBtn:SetScript("OnClick", function()
		local list, errors = parsePaste()
		if #list == 0 then setPasteStatus("|cffff6060No CVar lines found.|r " .. table.concat(errors, "; ")); return end
		local n, skipped = ns.StagePairs(list, true)
		local msg = n .. " staged (unknown names were added to the Custom tab)."
		if #skipped > 0 then msg = msg .. "\n|cffff6060Skipped:|r " .. table.concat(skipped, ", ") end
		if #errors > 0 then msg = msg .. "\n|cffffd100Ignored:|r " .. table.concat(errors, "; ") end
		setPasteStatus(msg)
		buildTabs()
	end)
	stageBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine("Stage every parsed line. CVars not in the built-in tabs get a control on the Custom tab.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	stageBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

	local nameLabel = pastePage:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	nameLabel:SetPoint("LEFT", stageBtn, "RIGHT", 14, 0)
	nameLabel:SetText("Preset name:")
	nameBox = editBox(pastePage, 120)
	nameBox:SetPoint("LEFT", nameLabel, "RIGHT", 8, 0)
	local saveBtn = button(pastePage, "Save preset", 96, 22)
	saveBtn:SetPoint("LEFT", nameBox, "RIGHT", 6, 0)
	saveBtn:SetScript("OnClick", function()
		local list, errors = parsePaste()
		local ok, err = ns.SavePreset(nameBox:GetText(), list)
		if ok then
			setPasteStatus("Saved preset \"" .. nameBox:GetText() .. "\" with " .. #list .. " CVar(s)." ..
				(#errors > 0 and ("\n|cffffd100Ignored:|r " .. table.concat(errors, "; ")) or ""))
			ns.RefreshPresets()
		else
			setPasteStatus("|cffff6060" .. err .. "|r")
		end
	end)

	pasteStatus = pastePage:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	pasteStatus:SetPoint("TOPLEFT", stageBtn, "BOTTOMLEFT", 0, -8)
	pasteStatus:SetWidth(430)
	pasteStatus:SetJustifyH("LEFT")

	-- Preset list on the right
	local title = pastePage:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOPLEFT", bg, "TOPRIGHT", 16, 14)
	title:SetText("Presets")
	local psf = CreateFrame("ScrollFrame", "MWAFPresetScroll", pastePage, "UIPanelScrollFrameTemplate")
	psf:SetPoint("TOPLEFT", bg, "TOPRIGHT", 12, 0)
	psf:SetPoint("BOTTOMRIGHT", pastePage, "BOTTOMRIGHT", -24, 0)
	psf:SetClipsChildren(true)
	tidyScrollBar(psf)
	presetList = CreateFrame("Frame", nil, psf)
	presetList:SetWidth(210)
	presetList:SetHeight(10)
	psf:SetScrollChild(presetList)
end

----------------------------------------------------------------------
-- Main window
----------------------------------------------------------------------
----------------------------------------------------------------------
-- Options tab (same settings as the Options > AddOns > MWAF panel)
----------------------------------------------------------------------
-- { key, label, tooltip, onChange } read/written through ns.Options.Get/Set.
ns.OPTION_CHECKS = {
	{ "gameMenuButton", "Button in the Esc game menu", "Adds an MWAF button to the Esc menu, in the addon group above AddOns. /mwaf gamemenu" },
	{ "minimap", "Minimap button", "Off by default. Left-click opens MWAF, right-click opens a menu, drag to move. /mwaf minimap" },
	{ "reloadAfterApply", "Reload the UI after every Apply", "Off by default: Apply changes settings live. Turn on only if a setting seems not to stick." },
	{ "confirmRestart", "Offer a reload when an (R) setting changed", "Rows marked (R) may need a reload or game restart. When on, MWAF asks after Apply." },
}

local function textPage(key, getText)
	local p = CreateFrame("Frame", nil, frame)
	p:SetPoint("TOPLEFT", 14, -72)
	p:SetPoint("BOTTOMRIGHT", -36, 48)
	p:Hide()
	local sf = CreateFrame("ScrollFrame", "MWAF" .. key .. "Scroll", p, "UIPanelScrollFrameTemplate")
	sf:SetAllPoints()
	sf:SetClipsChildren(true)
	tidyScrollBar(sf)
	local child = CreateFrame("Frame", nil, sf)
	child:SetSize(WIDTH - 60, 10)
	sf:SetScrollChild(child)
	local body = child:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	body:SetPoint("TOPLEFT", 6, -6)
	body:SetWidth(WIDTH - 80)
	body:SetJustifyH("LEFT")
	body:SetJustifyV("TOP")
	body:SetWordWrap(true)
	p.body, p.child, p.scroll = body, child, sf
	p:SetScript("OnShow", function()
		body:SetText(getText())
		local h = body.GetStringHeight and body:GetStringHeight() or 0
		child:SetHeight(math.max(10, (tonumber(h) or 0) + 12))
		sf:SetVerticalScroll(0)
	end)
	extraPages[key] = p
	return p
end

local function buildOptionsPage()
	local p = CreateFrame("Frame", nil, frame)
	p:SetPoint("TOPLEFT", 14, -72)
	p:SetPoint("BOTTOMRIGHT", -14, 48)
	p:Hide()
	extraPages[OPTIONS_KEY] = p
	local title = p:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 4, -4)
	title:SetText("Options")
	local credit = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	credit:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
	ns.Changelog.ApplyCredit(credit)
	p.checks = {}
	local y = -50
	for _, c in ipairs(ns.OPTION_CHECKS) do
		local cb = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
		cb:SetSize(26, 26)
		cb:SetPoint("TOPLEFT", 4, y)
		local label = p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		label:SetPoint("LEFT", cb, "RIGHT", 4, 0)
		label:SetText(c[2])
		cb.option = c[1]
		cb:SetScript("OnClick", function(self) ns.Options.Set(c[1], self:GetChecked() and true or false) end)
		cb:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(c[3], 1, 1, 1, 1, true); GameTooltip:Show()
		end)
		cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
		p.checks[#p.checks + 1] = cb
		y = y - 30
	end
	local check = button(p, "Check defaults", 120, 22)
	check:SetPoint("TOPLEFT", 8, y - 10)
	check:SetScript("OnClick", function() ns.Commands.CheckDefaults() end)
	check:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Compare the game's own defaults with the ones MWAF ships and list differences in chat (/mwaf checkdefaults).", 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	check:SetScript("OnLeave", function() GameTooltip:Hide() end)
	local default = button(p, "Stage Default preset", 150, 22)
	default:SetPoint("LEFT", check, "RIGHT", 8, 0)
	default:SetScript("OnClick", function() ns.StagePreset(ns.DEFAULT_PRESET) end)
	local open = button(p, "Open in game Options", 150, 22)
	open:SetPoint("LEFT", default, "RIGHT", 8, 0)
	open:SetScript("OnClick", function() frame:Hide(); ns.Options.Open() end)
	local help = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	help:SetPoint("TOPLEFT", check, "BOTTOMLEFT", 0, -14)
	help:SetWidth(WIDTH - 60)
	help:SetJustifyH("LEFT")
	help:SetText("Apply changes settings live; no /reload needed. Rows marked (R) may need a reload or restart, (?) means the setting is not verified in the Forever client code. Commands: /mwaf help.")
	p:SetScript("OnShow", function()
		for _, cb in ipairs(p.checks) do cb:SetChecked(ns.Options.Get(cb.option) and true or false) end
	end)
end

local function createWindow()
	if frame then return end -- build guard: the window is created exactly once
	frame = CreateFrame("Frame", "MWAFFrame", UIParent, C.BACKDROP)
	frame:SetSize(WIDTH, HEIGHT)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("DIALOG")
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, rel, x, y = self:GetPoint()
		ns.db.window = { point = point, rel = rel, x = x, y = y }
	end)
	if frame.SetBackdrop then
		frame:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
			edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 32,
			insets = { left = 11, right = 12, top = 12, bottom = 11 } })
	end
	if ns.db.window then
		local w = ns.db.window
		frame:ClearAllPoints()
		frame:SetPoint(w.point or "CENTER", UIParent, w.rel or "CENTER", w.x or 0, w.y or 0)
	end
	tinsert(UISpecialFrames, "MWAFFrame") -- Escape closes it
	frame:SetScript("OnHide", function()
		if popup then popup:Hide() end
		if ns.StagedCount() > 0 then C.Print(ns.StagedCount() .. " change(s) still staged. /mwaf to review, Cancel to discard.") end
	end)

	local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOP", 0, -10)
	title:SetText("MWAF")
	local subtitle = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	subtitle:SetPoint("TOP", title, "BOTTOM", 0, -1)
	subtitle:SetText("Make WoW Amazing Forever")
	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -6, -6)

	scroll = CreateFrame("ScrollFrame", "MWAFScroll", frame, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 14, -72)
	scroll:SetPoint("BOTTOMRIGHT", -36, 48)
	scroll:SetClipsChildren(true)
	tidyScrollBar(scroll)
	-- One fixed scroll child. Swapping scroll children with SetScrollChild orphans the
	-- old child (it loses its parent and renders on its own over the world), so each tab
	-- is a child frame of `content` instead, shown or hidden.
	content = CreateFrame("Frame", nil, scroll)
	content:SetSize(WIDTH - 50, 10)
	scroll:SetScrollChild(content)

	buildPastePage()
	buildOptionsPage()
	textPage(ABOUT_KEY, function()
		return ns.Changelog.AboutText() .. "\n\n\nChangelog\n\n" .. ns.Changelog.Text()
	end)
	buildTabs()

	-- Bottom bar
	local apply = button(frame, "Apply", 120, 24)
	apply:SetPoint("BOTTOMLEFT", 16, 16)
	apply:SetScript("OnClick", function() ns.Apply() end)
	local defaultsBtn = button(frame, "Defaults", 80, 24)
	defaultsBtn:SetPoint("LEFT", apply, "RIGHT", 6, 0)
	defaultsBtn:SetScript("OnClick", function()
		-- Shift-click, or clicking on the Paste tab, stages defaults for every tab.
		local all = (IsShiftKeyDown and IsShiftKeyDown()) or currentKey == PASTE_KEY
		local n = ns.StageDefaults(not all and currentKey or nil)
		C.Print(n .. " default(s) staged" .. (all and " (all tabs)" or "") .. ". Press Apply to save.")
	end)
	defaultsBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine("Stage default values for this tab.", 1, 1, 1)
		GameTooltip:AddLine("Shift-click: every tab. Nothing changes until Apply.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	defaultsBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
	local revert = button(frame, "Revert", 70, 24)
	revert:SetPoint("LEFT", defaultsBtn, "RIGHT", 6, 0)
	revert:SetScript("OnClick", function() ns.ClearStaged() end)
	local cancel = button(frame, "Cancel", 70, 24)
	cancel:SetPoint("BOTTOMRIGHT", -16, 16)
	cancel:SetScript("OnClick", function() ns.ClearStaged(); frame:Hide() end)

	local reloadCB = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
	reloadCB:SetSize(22, 22)
	reloadCB:SetPoint("LEFT", revert, "RIGHT", 10, 0)
	reloadCB:SetChecked(ns.db.reloadAfterApply)
	reloadCB:SetScript("OnClick", function(self)
		ns.db.reloadAfterApply = self:GetChecked() and true or false
		ns.Changed()
	end)
	reloadCB:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Reload the UI after every Apply. Off by default: Apply works live.", 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	reloadCB:SetScript("OnLeave", function() GameTooltip:Hide() end)
	frame.applyButton, frame.reloadCB = apply, reloadCB
	local reloadLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	reloadLabel:SetPoint("LEFT", reloadCB, "RIGHT", 0, 0)
	reloadLabel:SetText("Reload after Apply")

	statusText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	statusText:SetPoint("LEFT", reloadLabel, "RIGHT", 12, 0)
	statusText:SetPoint("RIGHT", cancel, "LEFT", -8, 0)
	statusText:SetJustifyH("LEFT")

	frame:Hide()
end

function ns.ShowWindow()
	if not ns.db then return end
	createWindow()
	buildTabs()
	frame:Show()
	selectTab(currentKey)
end

function ns.ToggleWindow()
	if frame and frame:IsShown() then frame:Hide() else ns.ShowWindow() end
end

function ns.ResetWindowPosition()
	ns.db.window = nil
	if frame then frame:ClearAllPoints(); frame:SetPoint("CENTER") end
end

----------------------------------------------------------------------
-- Apply queued during combat: ask again once combat ends (a click is a hardware
-- event, so ReloadUI is safe to call from the popup).
----------------------------------------------------------------------
local QUEUED_POPUP = {
	text = "MWAF (Make WoW Amazing Forever): combat has ended. Apply %d staged CVar change(s) now?",
	button1 = YES or "Yes",
	button2 = NO or "No",
	OnAccept = function() ns.Apply() end,
	OnCancel = function() ns.pendingApply = false; ns.Changed() end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

if StaticPopupDialogs then StaticPopupDialogs["MWAF_APPLY_QUEUED"] = QUEUED_POPUP end

function ns.ConfirmQueuedApply()
	if StaticPopup_Show and StaticPopupDialogs and StaticPopupDialogs["MWAF_APPLY_QUEUED"] then
		StaticPopup_Show("MWAF_APPLY_QUEUED", ns.StagedCount())
	else
		C.Print("Combat ended. Type /mwaf apply to apply your staged changes.")
	end
end

----------------------------------------------------------------------
-- Reload offer after Apply, only when an (R) CVar changed.
----------------------------------------------------------------------
local RELOAD_POPUP = {
	text = "MWAF: these changes may need a reload (or a game restart) to take full effect:\n%s\n\nReload the UI now?",
	button1 = "Reload",
	button2 = "Later",
	OnAccept = function() C.Reload() end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}
if StaticPopupDialogs then StaticPopupDialogs["MWAF_RELOAD"] = RELOAD_POPUP end

function ns.OfferReload(names)
	if StaticPopup_Show and StaticPopupDialogs and StaticPopupDialogs["MWAF_RELOAD"] then
		StaticPopup_Show("MWAF_RELOAD", table.concat(names, ", "))
	end
end

function ns.OpenWindowTab(key)
	ns.ShowWindow()
	ns.SelectTab(key)
end
