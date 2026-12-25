-- Professions Assistant: its page in Options > AddOns. The window (open it, put
-- it back), the addon on or off, the addons it needs, a card with a picture
-- for each setting (user, 2026-12-24: "a heap of text, not even miniatures"),
-- the key that opens the window (set here or in Key Bindings).
local ADDON, ns = ...
local RA, L = ns.RA, ns.L
local Options = {}
ns.Options = Options

local ACTION = "RECIPEASSISTANT_TOGGLE"

local page, category

local function Text(parent, template, r, g, b)
	local fs = parent:CreateFontString(nil, "ARTWORK", template or "GameFontHighlight")
	fs:SetJustifyH("LEFT")
	if r then fs:SetTextColor(r, g, b) end
	return fs
end

-- A card as wide as the page for each setting, as in Quest Assistant's options
-- (user, 2026-12-24): a checkbox, a short name, under them what it does; right
-- of them a picture from the game as high as the card (Media/Options: 984 x
-- 512 at the left of a 1024 x 512 file). Off: the picture greys out.
-- get() for its state, set(v) when clicked.
local CW, GAP = 600, 10
local PW, PH = 400, 208
local CH = PH + 8
local TW = CW - PW - 16   -- the words' room
local cards = {}
local function Card(parent, pic, name, text, get, set)
	local card = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	card:SetSize(CW, CH)
	card:SetPoint("TOPLEFT", 0, -#cards * (CH + GAP))
	if card.SetBackdrop then
		card:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		card:SetBackdropColor(0.05, 0.04, 0.03, 0.9)
	end
	local function Border(r, g, b, a)
		if card.SetBackdropBorderColor then card:SetBackdropBorderColor(r, g, b, a) end
	end
	Border(0.6, 0.5, 0.3, 0.8)
	local t = card:CreateTexture(nil, "ARTWORK")
	t:SetPoint("TOPRIGHT", -4, -4)
	t:SetSize(PW, PH)
	t:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\Options\\" .. pic)
	t:SetTexCoord(0, 984 / 1024, 0, 1)
	local c = CreateFrame("CheckButton", nil, card, "UICheckButtonTemplate")
	c:SetSize(26, 26)
	c:SetPoint("TOPLEFT", 4, -6)
	local label = Text(card, "GameFontHighlight")
	label:SetPoint("TOPLEFT", c, "TOPRIGHT", 2, -7)
	label:SetWidth(TW - 26)
	label:SetText(name)
	local d = Text(card, "GameFontHighlightSmall")
	d:SetPoint("TOPLEFT", label, "BOTTOMLEFT", -20, -10)
	d:SetWidth(TW - 10)
	d:SetSpacing(2)
	d:SetText(text)
	function card.Refresh()
		local on, usable = get() and true or false, not ns.turnedOff
		c:SetChecked(on)
		c:SetEnabled(usable)
		t:SetDesaturated(not (on and usable))
		t:SetAlpha((on and usable) and 1 or 0.35)
		local shade = usable and 1 or 0.5
		label:SetTextColor(shade, shade, shade)
		d:SetTextColor(shade, shade, shade)
	end
	c:SetScript("OnClick", function(self)
		set(self:GetChecked() and true or false)
		card.Refresh()
	end)
	-- The whole card is the switch.
	card:EnableMouse(true)
	card:SetScript("OnMouseUp", function() if c:IsEnabled() then c:Click() end end)
	for _, w in ipairs({ card, c }) do
		w:SetScript("OnEnter", function() Border(1, 0.82, 0, 1) end)
		w:SetScript("OnLeave", function() Border(0.6, 0.5, 0.3, 0.8) end)
	end
	cards[#cards + 1] = card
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
-- The addons this one needs, at the top right across from its name: a heading,
-- then a line for each, "* name  status". The same words, look and code in all
-- of John Dezzer's addons (user, 2026-12-24). right: where the longest line
-- ends. Returns what looks at the states anew, true if all are on; an entry's
-- ready() can say that a loaded addon is still turned off.
local function NeededList(f, right, addons)
	local box = CreateFrame("Frame", nil, f)
	box:SetPoint("TOPRIGHT", f, "TOPLEFT", right, -18)
	box:SetSize(200, 12 + #addons * 18)
	local head = box:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	head:SetPoint("TOPLEFT")
	head:SetText("Requires next addons:")
	local rows = {}
	for i in ipairs(addons) do
		rows[i] = box:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		rows[i]:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -6 - (i - 1) * 18)
	end
	return function()
		local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
		local info = (C_AddOns and C_AddOns.GetAddOnInfo) or GetAddOnInfo
		local width, all = head:GetStringWidth(), true
		for i, a in ipairs(addons) do
			local state = "|cff4dff4dinstalled and on|r"
			if not (loaded and loaded(a.addon) and (not a.ready or a.ready())) then
				all = false
				local reason = info and select(6, pcall(info, a.addon))   -- pcall's own, then the 5th
				state = reason == "MISSING" and "|cffff4d4dnot installed|r" or "|cffff4d4dinstalled, but turned off|r"
			end
			rows[i]:SetText("\226\128\162 " .. (a.title or a.addon) .. "  " .. state)
			width = math.max(width, rows[i]:GetStringWidth())
		end
		box:SetWidth(width)
		return all
	end
end

local function Refresh()
	for _, card in ipairs(cards) do card.Refresh() end
	ShowKey()
end

local function Build()
	page = CreateFrame("Frame")
	page.name = RA.TITLE

	local head = Text(page, "GameFontNormalLarge")
	head:SetPoint("TOPLEFT", 16, -16)
	head:SetText(RA.TITLE)

	-- Smaller than the name, tick and words (user, 2026-12-24); the same head
	-- in all of John Dezzer's addons.
	local power = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
	power:SetSize(20, 20)
	power:SetPoint("LEFT", head, "RIGHT", 10, 0)
	local plabel = page:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	plabel:SetPoint("LEFT", power, "RIGHT", 1, 0)
	local function ShowPower(on)
		power:SetChecked(on)
		plabel:SetText(on and "The addon is |cff66ff66on|r" or "The addon is |cffff6060off|r")
	end
	power:SetScript("OnClick", function(self) RA.db.disabled = not self:GetChecked() or nil if C_UI and C_UI.Reload then C_UI.Reload() else ReloadUI() end end)
	power:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Reloads the interface.", 1, 1, 1)
		GameTooltip:Show()
	end)
	power:SetScript("OnLeave", function() GameTooltip:Hide() end)
	ShowPower(not ns.turnedOff)

	local ShowNeeded = NeededList(page, 16 + CW, { { addon = "QuestieDB" }, { addon = "Auctionator" } })

	local open = Button(page, L.OPT_OPEN, 170)
	open:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -12)
	open:SetScript("OnClick", function()
		CloseOptions()
		C_Timer.After(0.1, function() if not ns.UI.IsShown() then ns.UI.Toggle() end end)
	end)
	local reset = Button(page, L.OPT_RESET, 170)
	reset:SetPoint("LEFT", open, "RIGHT", 8, 0)
	reset:SetScript("OnClick", function() ns.UI.ResetPosition() end)

	-- The cards and the key scroll under the heading and the buttons.
	local scroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", open, "BOTTOMLEFT", 0, -12)
	scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -30, 10)
	local body = CreateFrame("Frame", nil, scroll)
	scroll:SetScrollChild(body)

	-- Where a reagent comes from, without Alt where ticked (user, 2026-12-14);
	-- on by default, unticked: with Alt.
	for _, o in ipairs({ { "tipTrade", "trade", L.OPT_TIP_TRADE, L.OPT_TIP_TRADE_TIP },
		{ "tipBags", "bags", L.OPT_TIP_BAGS, L.OPT_TIP_BAGS_TIP } }) do
		local key = o[1]
		Card(body, o[2], o[3], o[4],
			function() return RA.db[key] ~= false end,
			function(v) RA.db[key] = v end)
	end
	-- Off by default (user, 2026-12-17).
	Card(body, "mobs", L.OPT_MOBS, L.OPT_MOBS_TIP,
		function() return RA.db.mobDrops == true end,
		function(v) RA.db.mobDrops = v end)
	Card(body, "zone", L.OPT_MAP_PINS, L.OPT_MAP_PINS_TIP,
		function() return RA.db.mapPins end,
		function(v) ns.UI.SetOption("mapPins", v) end)
	Card(body, "all", L.OPT_ALL, L.OPT_ALL_TIP,
		function() return RA.db.all end,
		function(v) ns.UI.SetOption("all", v) end)

	body:SetSize(CW, #cards * (CH + GAP) + 34)
	local keyLabel = Text(body, "GameFontHighlight")
	keyLabel:SetPoint("TOPLEFT", 0, -#cards * (CH + GAP) - 9)
	keyLabel:SetText(L.OPT_KEY)
	keyText = Text(body, "GameFontHighlight", 1, 1, 1)
	keyText:SetPoint("LEFT", keyLabel, "RIGHT", 8, 0)
	keyText:SetWidth(130)
	keyButton = Button(body, L.OPT_KEY_SET, 110)
	keyButton:SetPoint("LEFT", keyText, "RIGHT", 8, 0)
	keyButton:SetScript("OnClick", function()
		listening = true
		page:EnableKeyboard(true)
		ShowKey()
	end)
	local clear = Button(body, L.OPT_KEY_CLEAR, 80)
	clear:SetPoint("LEFT", keyButton, "RIGHT", 6, 0)
	clear:SetScript("OnClick", ClearKey)
	page:SetScript("OnKeyDown", OnKey)
	page:EnableKeyboard(false)

	-- Hidden until the Options window shows it, so OnShow runs on every opening.
	page:SetScript("OnShow", function()
		ShowNeeded()
		Refresh()
	end)
	for _, b in ipairs({ open, reset, keyButton, clear }) do b:SetEnabled(not ns.turnedOff) end
	page:SetScript("OnHide", function() if listening then StopListening() end end)
	page:Hide()

	if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
		category = Settings.RegisterCanvasLayoutCategory(page, RA.TITLE)
		Settings.RegisterAddOnCategory(category)
	elseif InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(page)
	end
end

Options.Build = Build   -- Core.lua, while the addon is turned off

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
