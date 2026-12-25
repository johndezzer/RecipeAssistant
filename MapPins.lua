-- Professions Assistant: on the world map, a pin at each vendor that sells a
-- recipe for you (the table's choice of professions; known recipes left
-- out), only those with a recipe to learn now (a green dot). Hover a
-- pin for its recipes; click it for the waypoint.
local _, ns = ...
local RA, L = ns.RA, ns.L
local Pins = {}
ns.Pins = Pins

local TEMPLATE = "RecipeAssistantPinTemplate"
local TIP_MAX = 14

-- The pin template's mixin (Pins.xml names it).
RecipeAssistantPinMixin = CreateFromMixins and MapCanvasPinMixin and CreateFromMixins(MapCanvasPinMixin) or {}

function RecipeAssistantPinMixin:OnLoad()
	if self.UseFrameLevelType then pcall(self.UseFrameLevelType, self, "PIN_FRAME_LEVEL_AREA_POI") end
	if self.SetScalingLimits then self:SetScalingLimits(1, 1.0, 1.25) end
end

function RecipeAssistantPinMixin:OnAcquired(vendor, x, y)
	self.vendor = vendor
	self:SetPosition(x, y)
	local now = false
	for _, r in ipairs(vendor.recipes) do if r.status == "now" then now = true break end end
	self.Dot:SetVertexColor(now and 0.25 or 1, now and 1 or 0.25, 0.25)
end

-- The recipe lines as two columns: names on the left, "Cooking 35" in a
-- column of its own, every one starting at the same place (user,
-- 2026-12-13, with a line drawn where). The tooltip's own right texts are
-- moved for that and put back when it hides, for the next tooltip.
local moved = {}   -- right text -> its points before

local function Restore()
	for fs, points in pairs(moved) do
		fs:ClearAllPoints()
		for _, p in ipairs(points) do fs:SetPoint(unpack(p)) end
		fs:SetWidth(0)
		fs:SetJustifyH("RIGHT")
	end
	wipe(moved)
end

local hooked
local function Columns(tip, first, last)
	if not hooked then
		hooked = true
		tip:HookScript("OnHide", Restore)
	end
	local name = tip:GetName()
	local wl, wr = 0, 0
	for i = first, last do
		wl = math.max(wl, _G[name .. "TextLeft" .. i]:GetStringWidth())
		wr = math.max(wr, _G[name .. "TextRight" .. i]:GetStringWidth())
	end
	local GAP = 16
	for i = first, last do
		local left, right = _G[name .. "TextLeft" .. i], _G[name .. "TextRight" .. i]
		if not moved[right] then
			local points = {}
			for n = 1, right:GetNumPoints() do points[n] = { right:GetPoint(n) } end
			moved[right] = points
		end
		left:SetJustifyH("LEFT")
		right:ClearAllPoints()
		right:SetPoint("LEFT", left, "LEFT", wl + GAP, 0)
		right:SetWidth(wr + 2)
		right:SetJustifyH("LEFT")
	end
	-- Room for both columns, the left text's own inset on both sides.
	local inset = _G[name .. "TextLeft" .. first]:GetLeft() and tip:GetLeft()
		and (_G[name .. "TextLeft" .. first]:GetLeft() - tip:GetLeft()) or 10
	local need = inset * 2 + wl + GAP + wr + 2
	if tip:GetWidth() < need then tip:SetWidth(need) end
end

function RecipeAssistantPinMixin:OnMouseEnter()
	local v = self.vendor
	local tip = GameTooltip
	Restore()
	tip:SetOwner(self, "ANCHOR_RIGHT")
	tip:AddLine(v.name, 1, 0.82, 0)
	tip:AddLine(("%s %.1f, %.1f%s"):format(v.area or RA.ZoneName(v.map) or "", v.x, v.y,
		v.yards and (" · " .. RA.Distance(v.yards)) or ""), 0.8, 0.8, 0.8)
	local shown, first = 0, tip:NumLines() + 1
	for _, r in ipairs(v.recipes) do
		-- only what you can learn now, as the pins (user, 2026-12-13)
		if r.status == "now" then
			shown = shown + 1
			if shown > TIP_MAX then break end
			local c = RA.STATUS_COLOR[r.status]
			tip:AddDoubleLine(r.name, ("%s %d"):format(RA.ProfessionName(r.prof), r.recipe.skill or 0),
				c[1], c[2], c[3], 0.8, 0.8, 0.8)
		end
	end
	if shown > TIP_MAX then
		local rest = 0
		for _, r in ipairs(v.recipes) do if r.status == "now" then rest = rest + 1 end end
		tip:AddLine(L.MORE:format(rest - TIP_MAX), 0.6, 0.6, 0.6)
	end
	local last = first + math.min(shown, TIP_MAX) - 1
	tip:AddLine(L.VENDOR_CLICK, 0.5, 0.8, 1)
	tip:Show()
	if last >= first then Columns(tip, first, last) end
end

function RecipeAssistantPinMixin:OnMouseLeave() GameTooltip:Hide() end

-- A click: the map calls OnMouseUp and, on clients that have it, OnClick
-- too; one waypoint per click (user, 2026-12-13: the click did nothing,
-- since the map replaced the pin's own OnMouseUp script).
local lastClick
local function Click(pin, button)
	if button ~= "LeftButton" or not pin.vendor then return end
	local now = GetTime()
	if lastClick == now then return end
	lastClick = now
	local v = pin.vendor
	RA.Waypoint(v.map, v.x, v.y, v.name)
end

function RecipeAssistantPinMixin:OnMouseUp(button, upInside)
	if upInside or (upInside == nil and self:IsMouseOver()) then Click(self, button) end
end

function RecipeAssistantPinMixin:OnClick(button) Click(self, button) end

-- ------------------------------------------------------------ the provider
local provider = CreateFromMixins and MapCanvasDataProviderMixin and CreateFromMixins(MapCanvasDataProviderMixin)

local function MapPos(vendor, mapID)
	if vendor.map == mapID then return vendor.x / 100, vendor.y / 100 end
	if not (C_Map.GetWorldPosFromMapPos and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return end
	local ok, inst, world = pcall(C_Map.GetWorldPosFromMapPos, vendor.map, CreateVector2D(vendor.x / 100, vendor.y / 100))
	if not (ok and inst and world) then return end
	local ok2, shownMap, pos = pcall(C_Map.GetMapPosFromWorldPos, inst, world, mapID)
	if not (ok2 and shownMap == mapID and pos) then return end
	local x, y = pos.x, pos.y
	if pos.GetXY then x, y = pos:GetXY() end
	if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then return x, y end
end

if provider then
	function provider:RemoveAllData()
		self:GetMap():RemoveAllPinsByTemplate(TEMPLATE)
	end

	function provider:RefreshAllData()
		self:RemoveAllData()
		-- no recipe vendor marks on any map (user, 2026-12-14)
		if true then return end
		if not (RA.db and RA.db.mapPins) then return end
		local map = self:GetMap()
		local mapID = map:GetMapID()
		if not mapID then return end
		local opts = ns.UI and ns.UI.Options and ns.UI.Options() or {}
		local zones = RA.BuildZones({ all = opts.all, hideKnown = true })
		local placed = {}
		-- only vendors with a recipe to learn now: the ones for later
		-- crowded the map (user, 2026-12-13)
		local function Now(v)
			for _, r in ipairs(v.recipes) do if r.status == "now" then return true end end
		end
		for _, zone in ipairs(zones) do
			for _, v in ipairs(zone.vendors) do
				local key = v.name .. v.map .. v.x .. v.y
				if not placed[key] and Now(v) then
					local x, y = MapPos(v, mapID)
					if x then
						placed[key] = true
						map:AcquirePin(TEMPLATE, v, x, y)
					end
				end
			end
		end
	end
end

-- ------------------------------------------------------------ mobs to farm
-- The zone's mobs most worth killing for their profession loot (user,
-- 2026-12-13: "the top 10 on the map when you open the zone, so it shows"):
-- a coin at the densest spot of each, what a kill brings under it, green
-- when its loot's price rises, red when it falls. Counted when the map shows
-- the zone, not by itself.
local FARM = "RecipeAssistantFarmPinTemplate"
RecipeAssistantFarmPinMixin = CreateFromMixins and MapCanvasPinMixin and CreateFromMixins(MapCanvasPinMixin) or {}

function RecipeAssistantFarmPinMixin:OnLoad()
	if self.UseFrameLevelType then pcall(self.UseFrameLevelType, self, "PIN_FRAME_LEVEL_AREA_POI") end
	if self.SetScalingLimits then self:SetScalingLimits(1, 1.0, 1.25) end
end

function RecipeAssistantFarmPinMixin:OnAcquired(mob)
	self.mob = mob
	self:SetPosition(mob.x / 100, mob.y / 100)
	-- under the coin only its loot's price move, no sum (user, 2026-12-13)
	self.Label:SetText(ns.Reagents.TrendText(mob.trend))
end

function RecipeAssistantFarmPinMixin:OnMouseEnter()
	local m, R = self.mob, ns.Reagents
	local tip = GameTooltip
	tip:SetOwner(self, "ANCHOR_RIGHT")
	tip:AddLine(m.name, 1, 0.3, 0.3)
	tip:AddLine((m.lo == m.hi and tostring(m.lo) or (m.lo .. "-" .. m.hi)) .. "  " .. ("(%d)"):format(m.count),
		0.8, 0.8, 0.8)
	tip:Show()
	R.DrawLoot(tip, R.LootTable(m.list, m.perKill))
end

function RecipeAssistantFarmPinMixin:OnMouseLeave() GameTooltip:Hide() end

function RecipeAssistantFarmPinMixin:OnMouseUp(button, upInside)
	if button == "LeftButton" and (upInside or (upInside == nil and self:IsMouseOver())) then
		RA.Waypoint(self.mob.map, self.mob.x, self.mob.y, self.mob.name)
	end
end

local farm = CreateFromMixins and MapCanvasDataProviderMixin and CreateFromMixins(MapCanvasDataProviderMixin)
if farm then
	function farm:RemoveAllData() self:GetMap():RemoveAllPinsByTemplate(FARM) end
	function farm:RefreshAllData()
		self:RemoveAllData()
		if not (RA.db and RA.db.mapPins and ns.Reagents and ns.Reagents.ZoneFarm) then return end
		local map = self:GetMap()
		local mapID = map:GetMapID()
		local info = mapID and C_Map.GetMapInfo(mapID)
		local ZONE = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
		if not (info and info.mapType == ZONE) then return end
		-- no coins on the map any more (user, 2026-12-13: "take the coins off
		-- the map"): the zone's drops are the list beside it
		local okList, err = pcall(Pins.PanelRefresh, mapID)
		if not okList then geterrorhandler()(err) end
	end
end

-- ------------------------------------------------------------ the map's drop tab
-- A coin button under the map's side tabs; it opens, over the quest log's
-- place, the list of the profession reagents that drop in the zone the map
-- shows: price, move, chance where known, mobs (user, 2026-12-13: "a third
-- tab, the items of this zone as a list"). Pointing at a row puts its mobs
-- on the map. Our own frames over theirs: nothing of the quest log changed.
local panel, tabButton, panelMap
local PANEL_ROW = 16
local BAR = 18   -- a part's bar (the accordion)
local COLS = { { "name" }, { "rate", "RIGHT" }, { "price", "RIGHT" }, { "trend", "RIGHT" }, { "mobs", "RIGHT" } }
local GAP = 6

-- Under the second tab from the top, the gap between the first two kept:
-- the tabs taken as they stand on the screen, not by name, since one of the
-- named ones is there but empty on this client (user, 2026-12-13: a gap
-- above the coin, twice).
local QA_TOP, QA_STEP = -34, 46   -- Quest Assistant's map tabs: the first, from the map's top; tab to tab
local function Loaded(name)
	local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	return f and f(name)
end

-- Quest Assistant's tabs may start lower, under other addons' buttons down
-- the map's edge (user, 2026-12-15: Spoken's): this one goes with them.
local function QAShift()
	return (QuestAssistant_MapTabShift and QuestAssistant_MapTabShift()) or 0
end

local PlaceTab
function PlaceTab()
	if not tabButton then return end
	-- Quest Assistant's two tabs are the ones that show on this client: the
	-- third in their row, as they stand (outside the map's right edge, or in
	-- it on a map filling the screen)
	if Loaded("QuestAssistant") then
		-- the border's edge, as Quest Assistant's: it goes out with the wider
		-- quest log
		local f = WorldMapFrame.BorderFrame or WorldMapFrame
		local right = f:GetRight()
		local screen = UIParent:GetRight() * UIParent:GetEffectiveScale() / f:GetEffectiveScale()
		local shift = QAShift()
		tabButton:ClearAllPoints()
		if right and right + 40 <= screen then
			tabButton:SetPoint("TOPLEFT", f, "TOPRIGHT", 1, QA_TOP - shift - 2 * QA_STEP)
		else
			tabButton:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, QA_TOP - shift - 2 * QA_STEP)
		end
		return
	end
	local q, tabs, seen = QuestMapFrame, {}, {}
	if q then
		for key, t in pairs(q) do
			if type(key) == "string" and key:find("Tab$") and type(t) == "table" and t.GetTop and t ~= tabButton
				and not seen[t] and t:IsShown() and t:GetTop() and t:GetWidth() > 10 then
				seen[t] = true
				tabs[#tabs + 1] = t
			end
		end
	end
	table.sort(tabs, function(a, b) return a:GetTop() > b:GetTop() end)
	tabButton:ClearAllPoints()
	local first, second = tabs[1], tabs[2]
	if second then
		-- the same step, top to top, as from the first to the second
		local step = math.floor(first:GetTop() - second:GetTop() + 0.5)
		tabButton:SetPoint("TOP", second, "TOP", 0, -step)
	elseif first then
		tabButton:SetPoint("TOP", first, "BOTTOM", 0, -2)
	else
		tabButton:SetPoint("TOPLEFT", WorldMapFrame, "TOPRIGHT", 2, -140)
	end
end
-- Quest Assistant calls it when its tabs move (MapZones.lua)
RecipeAssistant_PlaceMapTab = PlaceTab

local function RowDots(e)
	local R = ns.Reagents
	local dots = {}
	for i, npc in ipairs(e.mobs) do
		local name = R.Get("Npc", "name", npc)
		local color = R.MOB_COLORS and R.MOB_COLORS[((i - 1) % #R.MOB_COLORS) + 1]
		for _, p in ipairs(R.Spawns("Npc", npc)) do
			if not panelMap or p[1] == panelMap then
				dots[#dots + 1] = { p[1], p[2], p[3], name, R.Levels(npc), color }
			end
		end
	end
	return dots
end

-- Rows clicked: their dots stay, each click adding one, a second click on
-- the same row taking it off; the mouse on a row: its dots till it leaves
-- (user, 2026-12-14: "hover shows while held, a click adds, hovered and
-- not clicked: gone"). A right-click on a row lets all of them go (user,
-- 2026-12-14: "how to take the whole bunch off"); so does a right-click on
-- a dot, or other dots put on the map (an Alt-click).
local pinned = {}
local function Pinned() return pinned end
if ns.ReagentMap then
	ns.ReagentMap.OnReplace = function()
		if #pinned == 0 then return end
		pinned = {}
		if panel and panel:IsShown() then pcall(Pins.PanelRefresh) end
	end
end

local function ShowPinned()
	local M, R = ns.ReagentMap, ns.Reagents
	if not (M and M.ShowDots and M.Clear) then return end
	local dots, names = {}, {}
	for _, p in ipairs(pinned) do
		for _, d in ipairs(p.dots) do dots[#dots + 1] = d end
		names[#names + 1] = R.ItemLabel(p.item)
	end
	if #dots == 0 then
		if M.Dots and M.Dots() and not (M.Item and M.Item()) then M.Clear(true) end
		return
	end
	M.ShowDots(table.concat(names, ", "), "drop", dots, true)
end

local function TogglePin(e)
	local list = Pinned()
	for i, p in ipairs(list) do
		if p.item == e.item then
			table.remove(list, i)
			ShowPinned()
			return
		end
	end
	list[#list + 1] = { item = e.item, dots = RowDots(e) }
	ShowPinned()
end

local function IsPinned(item)
	for _, p in ipairs(Pinned()) do if p.item == item then return true end end
	return false
end

-- On a wide panel (Quest Assistant widens the quest log) the texts are as
-- large as the quest log's beside it: the bars as its sections, the rows as
-- its quests (user, 2026-12-24). On the game's own, 330 wide, the small ones:
-- the columns would leave the names no room.
local WIDE_FROM = 400
local big = false
local function SetTextSize(fs, font, more)
	local justify = fs:GetJustifyH()
	fs:SetFontObject(font)
	if more then
		local file, size, flags = fs:GetFont()
		if file and size then fs:SetFont(file, size + more, flags) end
	end
	fs:SetJustifyH(justify)
	fs:SetWordWrap(false)
end

local function RowSize(row)
	row:SetHeight(PANEL_ROW)
	for _, fs in pairs(row.cells) do SetTextSize(fs, big and "GameFontHighlight" or "GameFontHighlightSmall") end
end

local function PanelSize()
	local now = (panel:GetWidth() or 0) >= WIDE_FROM
	if now == big then return end
	big = now
	PANEL_ROW, BAR = big and 20 or 16, big and 24 or 18
	for _, sec in ipairs(panel.parts) do
		sec.bar:SetHeight(BAR)
		SetTextSize(sec.bar.label, big and "GameFontNormalLarge" or "GameFontNormal", big and 2 or nil)
		sec.head:SetHeight(PANEL_ROW + 2)
		for _, fs in pairs(sec.head.cells) do SetTextSize(fs, big and "GameFontNormal" or "GameFontNormalSmall") end
		for _, row in ipairs(sec.rows) do RowSize(row) end
	end
end

local function PanelRow(sec, i)
	local row = sec.rows[i]
	if row then return row end
	row = CreateFrame("Button", nil, sec.content)
	row:SetHeight(PANEL_ROW)
	row.cells = {}
	for _, c in ipairs(COLS) do
		local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetJustifyH(c[2] or "LEFT")
		fs:SetWordWrap(false)
		row.cells[c[1]] = fs
	end
	RowSize(row)
	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.08)
	local stripe = row:CreateTexture(nil, "BACKGROUND")
	stripe:SetAllPoints()
	stripe:SetColorTexture(1, 1, 1, 0.03)
	row.stripe = stripe
	local on = row:CreateTexture(nil, "BACKGROUND", nil, 1)
	on:SetAllPoints()
	on:SetColorTexture(1, 0.82, 0, 0.14)
	on:Hide()
	row.on = on
	row:SetScript("OnEnter", function(self)
		local M, R = ns.ReagentMap, ns.Reagents
		if self.e and M and M.Peek and not IsPinned(self.e.item) then
			M.Peek(R.ItemLabel(self.e.item), "drop", RowDots(self.e))
		end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if self.e and GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.e.item) end
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function()
		GameTooltip:Hide()
		local M = ns.ReagentMap
		if M and M.Unpeek then M.Unpeek() end
	end)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row:SetScript("OnClick", function(self, button)
		local M = ns.ReagentMap
		if M and M.Unpeek then M.Unpeek() end
		if button == "RightButton" then
			pinned = {}
			ShowPinned()
		elseif self.e then
			TogglePin(self.e)
		end
		Pins.PanelRefresh()
	end)
	sec.rows[i] = row
	return row
end

-- each column as wide as its widest text, its head's included; the name
-- takes what is left (user, 2026-12-13: "Chance, Trend, M do not fit")
local function Widths(sec, n, w)
	local widths, used = {}, 0
	for k = 2, #COLS do
		local key, most = COLS[k][1], sec.head.cells[COLS[k][1]]:GetStringWidth() or 0
		for i = 1, n do most = math.max(most, sec.rows[i].cells[key]:GetStringWidth() or 0) end
		widths[key] = math.ceil(most) + GAP
		used = used + widths[key]
	end
	widths.name = math.max(60, w - 8 - used)
	return widths
end

-- head: the heads of the number columns start where the column's widest
-- value starts, left-aligned; the numbers stay right-aligned (user,
-- 2026-12-14: "why is the column's name not at its left edge").
local function LayCells(row, widths, head)
	local x = 4
	for _, c in ipairs(COLS) do
		local fs, cw = row.cells[c[1]], widths[c[1]]
		fs:ClearAllPoints()
		if head and c[1] ~= "name" then
			fs:SetPoint("LEFT", row, "LEFT", x + GAP, 0)
			fs:SetWidth(cw - GAP)
		else
			fs:SetPoint("LEFT", row, "LEFT", x, 0)
			fs:SetWidth(c[1] == "name" and cw - 4 or cw)
		end
		x = x + cw
	end
end

-- A head clicked sorts by its column, again the other way; none: a known
-- chance first, highest down, then price (user, 2026-12-13: "sorting")
local function Sorted(sec, list)
	local R = ns.Reagents
	if R and R.SortItems then R.SortItems(list, sec.sortKey, sec.sortDesc) end
	return list
end

-- One part's rows, w wide; the height they take back
local function Fill(sec, list, w)
	local R = ns.Reagents
	for _, c in ipairs(COLS) do
		local fs = sec.head.cells[c[1]]
		if sec.sortKey == c[1] then fs:SetTextColor(1, 1, 1) else fs:SetTextColor(1, 0.82, 0) end
	end
	sec.content:SetWidth(w)
	for i, e in ipairs(list) do
		local row = PanelRow(sec, i)
		row.e = e
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -(i - 1) * PANEL_ROW)
		row:SetPoint("RIGHT", sec.content, "RIGHT")
		row.stripe:SetShown(i % 2 == 0)
		row.on:SetShown(IsPinned(e.item))
		row.cells.name:SetText(R.ItemLabel(e.item))
		row.cells.rate:SetText(e.chance and (R.Percent(e.chance) .. (e.own and "*" or "")) or "-")
		row.cells.price:SetText(e.price and R.Coins(e.price) or "")
		row.cells.trend:SetText(R.TrendText(e.trend))
		row.cells.mobs:SetText(tostring(#e.mobs))
		row:Show()
	end
	local widths = Widths(sec, #list, w)
	LayCells(sec.head, widths, true)
	for i = 1, #list do LayCells(sec.rows[i], widths) end
	for i = #list + 1, #sec.rows do sec.rows[i]:Hide() sec.rows[i].e = nil end
	sec.content:SetHeight(math.max(1, #list * PANEL_ROW))
	sec.bar.label:SetText(("%s %s (%d)"):format(sec.open and "-" or "+", sec.title, #list))
	return #list * PANEL_ROW
end

-- The two parts one under the other, each under its bar; a bar clicked
-- folds its part (user, 2026-12-14: an accordion, the profession drops and
-- the rest). The first at most half the height while the second is open,
-- so the second is always in sight.
-- A part with nothing in this zone is not shown, its bar neither (user,
-- 2026-12-14: "if empty, hide")
local function Lay(needA, needB, showA, showB)
	local a, b = panel.parts[1], panel.parts[2]
	local around = PANEL_ROW + 2 + 2 + 6   -- its column heads, the gaps
	local bars = (showA and 1 or 0) + (showB and 1 or 0)
	local avail = math.max(0, (panel:GetHeight() or 0) - 12 - bars * (BAR + 2))
	local openA, openB = showA and a.open, showB and b.open
	local hA, hB = 0, 0
	if openA then hA = math.floor(math.min(needA + around, openB and avail * 0.5 or avail)) end
	if openB then hB = math.floor(math.max(0, math.min(needB + around, avail - hA))) end
	a.bar:SetShown(showA)
	a.body:SetShown(openA and true or false)
	a.body:SetHeight(math.max(1, hA))
	b.bar:SetShown(showB)
	b.bar:ClearAllPoints()
	if showA then
		local above = openA and a.body or a.bar
		b.bar:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -2)
		b.bar:SetPoint("TOPRIGHT", above, "BOTTOMRIGHT", 0, -2)
	else
		b.bar:SetPoint("TOPLEFT", 6, -6)
		b.bar:SetPoint("TOPRIGHT", -6, -6)
	end
	b.body:SetShown(openB and true or false)
	b.body:SetHeight(math.max(1, hB))
end

local laying
local SidePanel
-- Nothing drops in the zone (a city): no list, no coin tab; the quest log
-- shows. Both come back on a zone that has drops.
function Pins.PanelRefresh(mapID)
	panelMap = mapID or panelMap
	if laying then return end
	-- the list closed: nothing counted (2026-12-14: counting on every
	-- map open, list shut, is the likely reason Questie's "!" went missing)
	if not (RA.db and RA.db.mapPanel) then
		if tabButton and SidePanel and SidePanel() then tabButton:Show() end
		return
	end
	local R = ns.Reagents
	local la = (R and R.ZoneItems and panelMap) and R.ZoneItems(panelMap) or {}
	local lb = (R and R.ZoneOther and panelMap) and R.ZoneOther(panelMap) or {}
	local ready = R and R.zonesIndexed
	local empty = ready and #la == 0 and #lb == 0
	if tabButton and SidePanel and SidePanel() then tabButton:SetShown(not empty) end
	if not panel then return end
	if empty then
		if panel:IsShown() then panel:Hide() end
		return
	end
	if not panel:IsShown() then
		-- hidden for an empty zone, wanted open: back (its OnShow lays it)
		if RA.db and RA.db.mapPanel and SidePanel and SidePanel() then panel:Show() end
		return
	end
	laying = true
	local ok, err = pcall(function()
		local a, b = panel.parts[1], panel.parts[2]
		PanelSize()
		Sorted(a, la)
		Sorted(b, lb)
		-- the width it has now; not known on the frame it opens in, so laid
		-- again when its size comes (OnSizeChanged)
		local w = a.scroll:GetWidth() or 0
		if w < 100 then w = math.max(200, (panel:GetWidth() or 0) - 36) end
		Lay(Fill(a, la, w), Fill(b, lb, w), #la > 0 or not ready, #lb > 0)
		-- still gathering after the login: said so, not an empty list (user,
		-- 2026-12-13: "one may think it does not work"); filled when done
		panel.loading:SetShown(a.open and #la == 0 and not ready)
	end)
	laying = false
	if not ok then error(err, 0) end
end

-- over the quest list, its scroll bar's room taken too, the search line
-- above left free
local function Anchor()
	local host = QuestScrollFrame or (QuestMapFrame and QuestMapFrame.ScrollFrame) or QuestMapFrame
	panel:ClearAllPoints()
	if not host then
		panel:SetPoint("TOPLEFT", WorldMapFrame, "TOPRIGHT", -330, -70)
		panel:SetSize(320, 400)
		return
	end
	local dx = 0
	if QuestMapFrame and QuestMapFrame ~= host and QuestMapFrame:GetRight() and host:GetRight() then
		dx = math.max(0, math.floor(QuestMapFrame:GetRight() - host:GetRight() - 4))
	end
	panel:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
	panel:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", dx, 0)
end

-- the map's side panel open: where our tab and list go
function SidePanel()
	if not (RA.db and RA.db.mapPins) then return false end   -- off in Options: no tab, no list
	local f = QuestMapFrame
	return WorldMapFrame:IsShown() and f and f:IsShown() and f:IsVisible() and (f:GetWidth() or 0) > 100
end

-- A part: its bar (click: fold), and under it the column heads (click:
-- sort) and the rows, scrolled
local function MakePart(key, title, nameWord)
	local sec = { rows = {}, title = title }
	RA.db.mapParts = RA.db.mapParts or {}
	sec.open = RA.db.mapParts[key] ~= false
	sec.bar = CreateFrame("Button", nil, panel)
	sec.bar:SetHeight(BAR)
	local band = sec.bar:CreateTexture(nil, "BACKGROUND")
	band:SetAllPoints()
	band:SetColorTexture(0.2, 0.16, 0.04, 0.9)
	local hl = sec.bar:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.08)
	sec.bar.label = sec.bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	sec.bar.label:SetPoint("LEFT", 6, 0)
	sec.bar:SetScript("OnClick", function()
		sec.open = not sec.open
		RA.db.mapParts[key] = sec.open
		Pins.PanelRefresh()
	end)
	sec.body = CreateFrame("Frame", nil, panel)
	sec.body:SetPoint("TOPLEFT", sec.bar, "BOTTOMLEFT", 0, -2)
	sec.body:SetPoint("TOPRIGHT", sec.bar, "BOTTOMRIGHT", 0, -2)
	sec.head = CreateFrame("Frame", nil, sec.body)
	sec.head:SetPoint("TOPLEFT", 0, 0)
	sec.head:SetPoint("TOPRIGHT", -18, 0)
	sec.head:SetHeight(PANEL_ROW + 2)
	local hb = sec.head:CreateTexture(nil, "BACKGROUND")
	hb:SetAllPoints()
	hb:SetColorTexture(0.3, 0.24, 0.05, 0.85)
	sec.head.cells = {}
	local words = { name = nameWord, rate = L.FCOL_CHANCE, price = L.FCOL_PRICE, trend = L.FCOL_TREND,
		mobs = L.FCOL_MOBS }
	for _, c in ipairs(COLS) do
		local fs = sec.head:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		fs:SetJustifyH("LEFT")   -- at the column's left edge (LayCells)
		fs:SetWordWrap(false)
		fs:SetText(words[c[1]])
		sec.head.cells[c[1]] = fs
		local hit = CreateFrame("Button", nil, sec.head)
		hit:SetPoint("TOPLEFT", fs, "TOPLEFT", -2, 2)
		hit:SetPoint("BOTTOMRIGHT", fs, "BOTTOMRIGHT", 2, -2)
		hit:SetScript("OnClick", function()
			if sec.sortKey == c[1] then sec.sortDesc = not sec.sortDesc
			else sec.sortKey, sec.sortDesc = c[1], c[1] ~= "name" end
			Pins.PanelRefresh()
		end)
	end
	sec.scroll = CreateFrame("ScrollFrame", nil, sec.body, "UIPanelScrollFrameTemplate")
	sec.scroll:SetPoint("TOPLEFT", sec.head, "BOTTOMLEFT", 0, -2)
	sec.scroll:SetPoint("BOTTOMRIGHT", -18, 4)
	sec.content = CreateFrame("Frame", nil, sec.scroll)
	sec.content:SetSize(1, 1)
	sec.scroll:SetScrollChild(sec.content)
	sec.scroll:SetScript("OnSizeChanged", function()
		if panel:IsShown() then pcall(Pins.PanelRefresh) end
	end)
	return sec
end

local function BuildPanel()
	if panel or not WorldMapFrame then return end
	-- over the quest list only, the search line above it left free, and a
	-- layer above the map's, so nothing of the quest log shows through
	-- (user, 2026-12-13: the list lay under the quests)
	-- UIParent's, as Quest Assistant's list: a child of the world map
	-- taints it; shown only with the map
	panel = CreateFrame("Frame", "RecipeAssistantMapPanel", UIParent)
	panel:SetFrameStrata("FULLSCREEN_DIALOG")
	panel:SetFrameLevel(60)
	panel:EnableMouse(true)
	local bg = panel:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.06, 0.05, 0.03, 1)
	panel.parts = {
		MakePart("prof", L.MAP_PART_PROF, L.FCOL_REAGENT),
		MakePart("other", L.MAP_PART_OTHER, L.FCOL_ITEM),
	}
	local a = panel.parts[1]
	a.bar:SetPoint("TOPLEFT", 6, -6)
	a.bar:SetPoint("TOPRIGHT", -6, -6)
	panel.loading = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	panel.loading:SetPoint("TOP", a.head, "BOTTOM", 0, -12)
	panel.loading:SetText(L.LOADING)
	panel.loading:Hide()
	panel:SetScript("OnSizeChanged", function()
		if panel:IsShown() then pcall(Pins.PanelRefresh) end
	end)
	panel:SetScript("OnShow", function()
		Anchor()
		Pins.PanelRefresh()
		if tabButton then tabButton:SetChecked(true) end
	end)
	panel:SetScript("OnHide", function()
		if tabButton then tabButton:SetChecked(false) end
		local M = ns.ReagentMap
		if M and M.Unpeek then M.Unpeek() end
	end)
	-- an item of the list came from the game, maybe a grey one: drawn again,
	-- once for all that come within a moment
	local soon
	pcall(panel.RegisterEvent, panel, "GET_ITEM_INFO_RECEIVED")
	panel:SetScript("OnEvent", function(_, _, item)
		local R = ns.Reagents
		if not (R and R.CameForList and R.CameForList(item)) or soon then return end
		soon = true
		C_Timer.After(0.3, function()
			soon = nil
			if panel:IsShown() then pcall(Pins.PanelRefresh) end
		end)
	end)
	panel:Hide()
end

local function ShowTab()
	if not tabButton then return end
	local show = SidePanel() and true or false
	tabButton:SetShown(show)
	if show then
		PlaceTab()
		if RA.db and RA.db.mapPanel then
			BuildPanel()
			panel:Show()
		end
		Pins.PanelRefresh(WorldMapFrame:GetMapID())
	elseif panel then
		panel:Hide()
	end
end

-- Quest Assistant's tabs put the list away (it calls this when it is there)
RecipeAssistant_MapPanelHide = function()
	if panel and panel:IsShown() then
		panel:Hide()
		RA.db.mapPanel = false
	end
end

local function BuildTab()
	if tabButton or not WorldMapFrame then return end
	-- UIParent's, the look of Quest Assistant's map tabs beside it
	tabButton = CreateFrame("CheckButton", "RecipeAssistantMapTab", UIParent)
	tabButton:SetFrameStrata("FULLSCREEN_DIALOG")
	tabButton:SetSize(32, 32)
	local frame = tabButton:CreateTexture(nil, "BACKGROUND")
	frame:SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab")
	frame:SetSize(64, 64)
	frame:SetPoint("TOPLEFT", -3, 11)
	tabButton:SetNormalTexture("Interface\\Icons\\INV_Misc_Coin_01")
	tabButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	tabButton:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight")
	if tabButton.GetCheckedTexture and tabButton:GetCheckedTexture() then tabButton:GetCheckedTexture():SetBlendMode("ADD") end
	tabButton:SetScript("OnClick", function(self)
		if not pcall(BuildPanel) or not panel then return end
		local open = not panel:IsShown()
		panel:SetShown(open)
		self:SetChecked(open)
		RA.db.mapPanel = open
		if open then Pins.PanelRefresh(WorldMapFrame:GetMapID()) end
	end)
	tabButton:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(L.MAP_TAB, 1, 1, 1)
		GameTooltip:Show()
	end)
	tabButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
	tabButton:Hide()
	-- nothing here may stop the map's other handlers: an error of ours took
	-- the coins with it once
	local function Safe()
		local ok, err = pcall(ShowTab)
		if not ok then geterrorhandler()(err) end
		C_Timer.After(0, function() pcall(ShowTab) end)
	end
	WorldMapFrame:HookScript("OnShow", Safe)
	WorldMapFrame:HookScript("OnHide", function()
		if tabButton then tabButton:Hide() end
		if panel then panel:Hide() end
	end)
	if QuestMapFrame then
		QuestMapFrame:HookScript("OnShow", Safe)
		QuestMapFrame:HookScript("OnHide", Safe)
	end
end

-- Drops are put into zones some seconds after the login: a map open by
-- then gets its coins and list once that is done (once; nothing kept
-- redrawing)
function Pins.AfterIndex()
	if WorldMapFrame and WorldMapFrame:IsShown() then pcall(Pins.PanelRefresh) end
end

local added
function Pins.Refresh()
	if not provider or not WorldMapFrame then return end
	if not added then
		if not (RA.db and RA.db.mapPins) then pcall(ShowTab) return end
		added = true
		if not pcall(WorldMapFrame.AddDataProvider, WorldMapFrame, provider) then provider = nil return end
		if farm and not pcall(WorldMapFrame.AddDataProvider, WorldMapFrame, farm) then farm = nil end
	end
	if WorldMapFrame:IsShown() then
		provider:RefreshAllData()
		if farm then farm:RefreshAllData() end
	end
	pcall(ShowTab)   -- the tab goes or comes with the option
end

RA.OnChange(function(event)
	if event == "PLAYER_LOGIN" then
		Pins.Refresh()
		pcall(BuildTab)
	end
end)
