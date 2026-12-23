-- Recipe Assistant: its page in Options > AddOns. The window (open it, put
-- it back), what shows (the minimap button, the map pins), what the list
-- holds, the key that opens it (set here or in Key Bindings), how to use
-- it, and the thanks for the data.
local _, ns = ...
local RA, L = ns.RA, ns.L
local Options = {}
ns.Options = Options

local ACTION = "RECIPEASSISTANT_TOGGLE"
local WIDTH = 580

local page, category

local function Text(parent, template, r, g, b)
	local fs = parent:CreateFontString(nil, "ARTWORK", template or "GameFontHighlight")
	fs:SetJustifyH("LEFT")
	if r then fs:SetTextColor(r, g, b) end
	return fs
end

local function Heading(parent, text, anchor, gap)
	local fs = Text(parent, "GameFontNormal")
	fs:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -(gap or 18))
	fs:SetText(text)
	return fs
end

-- A checkbox: get() for its state, set(v) when clicked.
local checks = {}
local function Check(parent, text, anchor, get, set)
	local b = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	b:SetSize(26, 26)
	b:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
	local label = Text(b, "GameFontHighlight")
	label:SetPoint("LEFT", b, "RIGHT", 2, 1)
	label:SetText(text)
	b:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
	b.get = get
	checks[#checks + 1] = b
	return b
end

local function Button(parent, text, width)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width or 150, 22)
	b:SetText(text)
	return b
end

local function CloseOptions()
	if SettingsPanel and SettingsPanel:IsShown() then pcall(HideUIPanel, SettingsPanel) end
	if InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() then pcall(HideUIPanel, InterfaceOptionsFrame) end
end

-- ------------------------------------------------------------ the key
local keyText, keyButton, listening

local function KeyName()
	local key = GetBindingKey and GetBindingKey(ACTION)
	if not key then return L.OPT_KEY_NONE end
	return (GetBindingText and GetBindingText(key)) or key
end

local function ShowKey()
	if not keyText then return end
	keyText:SetText(listening and ("|cffffd100" .. L.OPT_KEY_PRESS .. "|r") or KeyName())
end

local function StopListening()
	listening = false
	page:EnableKeyboard(false)
	ShowKey()
end

local function SaveKeys()
	if SaveBindings and GetCurrentBindingSet then SaveBindings(GetCurrentBindingSet()) end
end

local MODIFIERS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true }

local function OnKey(self, key)
	if not listening then return end
	if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
	if MODIFIERS[key] then return end
	if key == "ESCAPE" then StopListening() return end
	if InCombatLockdown and InCombatLockdown() then
		print("|cffffd100" .. RA.TITLE .. "|r: " .. L.OPT_KEY_COMBAT)
		StopListening()
		return
	end
	local combo = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
		.. (IsShiftKeyDown() and "SHIFT-" or "") .. key
	local old1, old2 = GetBindingKey(ACTION)
	if old1 then SetBinding(old1) end
	if old2 then SetBinding(old2) end
	SetBinding(combo, ACTION)
	SaveKeys()
	StopListening()
end

local function ClearKey()
	if InCombatLockdown and InCombatLockdown() then
		print("|cffffd100" .. RA.TITLE .. "|r: " .. L.OPT_KEY_COMBAT)
		return
	end
	local k1, k2 = GetBindingKey(ACTION)
	if k1 then SetBinding(k1) end
	if k2 then SetBinding(k2) end
	SaveKeys()
	ShowKey()
end

-- ------------------------------------------------------------ the page
local function Refresh()
	for _, b in ipairs(checks) do b:SetChecked(b.get() and true or false) end
	ShowKey()
end

local function Build()
	page = CreateFrame("Frame")
	page.name = RA.TITLE

	local head = Text(page, "GameFontNormalLarge")
	head:SetPoint("TOPLEFT", 16, -16)
	head:SetText(RA.TITLE)
	local about = Text(page, "GameFontHighlight")
	about:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -8)
	about:SetText(L.OPT_ABOUT)

	local open = Button(page, L.OPT_OPEN, 170)
	open:SetPoint("TOPLEFT", about, "BOTTOMLEFT", 0, -12)
	open:SetScript("OnClick", function()
		CloseOptions()
		C_Timer.After(0.1, function() if not ns.UI.IsShown() then ns.UI.Toggle() end end)
	end)
	local reset = Button(page, L.OPT_RESET, 170)
	reset:SetPoint("LEFT", open, "RIGHT", 8, 0)
	reset:SetScript("OnClick", function() ns.UI.ResetPosition() end)

	local show = Heading(page, L.OPT_SHOW, open, 20)
	local mm = Check(page, L.OPT_MINIMAP, show,
		function() return ns.MinimapButton and ns.MinimapButton.IsShown() end,
		function(v) if ns.MinimapButton then ns.MinimapButton.SetShown(v) end end)
	local pins = Check(page, L.OPT_MAP_PINS, mm,
		function() return RA.db.mapPins end,
		function(v) ns.UI.SetOption("mapPins", v) end)
	-- Off by default; off means no table on a mob at all, not even with Alt (user, 2026-12-17).
	local mobs = Check(page, L.OPT_MOB_DROPS, pins,
		function() return RA.db.mobDrops == true end,
		function(v) RA.db.mobDrops = v end)

	local listHead = Heading(page, L.OPT_LIST, mobs, 14)
	local all = Check(page, L.OPT_ALL, listHead,
		function() return RA.db.all end,
		function(v) ns.UI.SetOption("all", v) end)
	local known = Check(page, L.OPT_HIDE_KNOWN, all,
		function() return RA.db.hideKnown end,
		function(v) ns.UI.SetOption("hideKnown", v) end)

	-- The source and loot tables, without Alt where ticked (user,
	-- 2026-12-14); every one on by default, unticked: with Alt as before.
	local tipsHead = Heading(page, L.OPT_TIPS, known, 14)
	local last = tipsHead
	for _, o in ipairs({ { "tipTrade", L.OPT_TIP_TRADE }, { "tipBags", L.OPT_TIP_BAGS },
		{ "tipMap", L.OPT_TIP_MAP }, { "tipMobs", L.OPT_TIP_MOBS } }) do
		local key = o[1]
		last = Check(page, o[2], last,
			function() return RA.db[key] ~= false end,
			function(v) RA.db[key] = v end)
	end

	local controls = Heading(page, L.OPT_CONTROLS, last, 14)
	local keyLabel = Text(page, "GameFontHighlight")
	keyLabel:SetPoint("TOPLEFT", controls, "BOTTOMLEFT", 0, -12)
	keyLabel:SetText(L.OPT_KEY)
	keyText = Text(page, "GameFontHighlight", 1, 1, 1)
	keyText:SetPoint("LEFT", keyLabel, "RIGHT", 8, 0)
	keyText:SetWidth(130)
	keyButton = Button(page, L.OPT_KEY_SET, 110)
	keyButton:SetPoint("LEFT", keyText, "RIGHT", 8, 0)
	keyButton:SetScript("OnClick", function()
		listening = true
		page:EnableKeyboard(true)
		ShowKey()
	end)
	local clear = Button(page, L.OPT_KEY_CLEAR, 80)
	clear:SetPoint("LEFT", keyButton, "RIGHT", 6, 0)
	clear:SetScript("OnClick", ClearKey)
	page:SetScript("OnKeyDown", OnKey)
	page:EnableKeyboard(false)

	local howto = Text(page, "GameFontHighlightSmall", 0.85, 0.85, 0.85)
	howto:SetPoint("TOPLEFT", keyLabel, "BOTTOMLEFT", 0, -18)
	howto:SetWidth(WIDTH)
	howto:SetWordWrap(true)
	howto:SetSpacing(3)
	howto:SetText(L.OPT_HOWTO)

	local credits = Text(page, "GameFontDisableSmall")
	credits:SetPoint("TOPLEFT", howto, "BOTTOMLEFT", 0, -20)
	credits:SetWidth(WIDTH)
	credits:SetWordWrap(true)
	credits:SetText(L.OPT_CREDITS)

	-- Hidden until the Options window shows it, so OnShow runs on every opening.
	page:SetScript("OnShow", Refresh)
	page:SetScript("OnHide", function() if listening then StopListening() end end)
	page:Hide()

	if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
		category = Settings.RegisterCanvasLayoutCategory(page, RA.TITLE)
		Settings.RegisterAddOnCategory(category)
	elseif InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(page)
	end
end

function Options.Open()
	if not page then return end
	if category and Settings and Settings.OpenToCategory then
		pcall(Settings.OpenToCategory, category.GetID and category:GetID() or category)
	elseif InterfaceOptionsFrame_OpenToCategory then
		InterfaceOptionsFrame_OpenToCategory(page)
		InterfaceOptionsFrame_OpenToCategory(page)
	end
end

-- The main window's boxes changed: this page too, if open.
ns.UI.OnOption(function() if page and page:IsShown() then Refresh() end end)

RA.OnChange(function(event)
	if event == "PLAYER_LOGIN" and not page then Build() end
end)
