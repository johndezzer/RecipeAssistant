-- Recipe Assistant: an Alt-clicked reagent's source on the world map as
-- small dots (user, 2026-12-13: "show where it drops, but don't litter
-- every zone"). One item at a time, only on the zone map you look at, only
-- the source Alt-click chose: its vendor, every node it is gathered from, or
-- the five mobs of the tooltip's table, each in its colour, every spawn.
-- Right-click a dot, or Alt-click the item again: the dots go.
local _, ns = ...
local RA = ns.RA
local M = {}
ns.ReagentMap = M

local TEMPLATE = "RecipeAssistantReagentPinTemplate"
local AREA = "RecipeAssistantReagentAreaTemplate"
local MAX_PER_MAP = 200   -- dots on one zone's map
local COLOR = { vendor = { 1, 0.82, 0 }, gather = { 0.3, 1, 0.3 }, drop = { 1, 0.3, 0.3 } }
local T = {
	CLEAR = "Right-click: clear the dots",
	GO = "Click: waypoint here",
	SHOWN = "%s: its places are on the world map. Right-click a dot to clear them.",
}

local mark   -- { item, kind, title, dots = { { map, x, y, name, levels } } }
-- the map list's row under the mouse: its dots while it is there, over the
-- marked ones (user, 2026-12-14: "hover shows them while held")
local peek   -- { kind, title, dots }

RecipeAssistantReagentPinMixin = CreateFromMixins and MapCanvasPinMixin and CreateFromMixins(MapCanvasPinMixin) or {}

function RecipeAssistantReagentPinMixin:OnLoad()
	if self.UseFrameLevelType then pcall(self.UseFrameLevelType, self, "PIN_FRAME_LEVEL_AREA_POI") end
	if self.SetScalingLimits then self:SetScalingLimits(1, 1.0, 1.25) end
end

function RecipeAssistantReagentPinMixin:OnAcquired(dot, kind, title)
	self.dot = dot
	self.title = title
	self:SetPosition(dot[2] / 100, dot[3] / 100)
	local c = dot[6] or COLOR[kind] or COLOR.drop
	self.Dot:SetVertexColor(c[1], c[2], c[3])
end

function RecipeAssistantReagentPinMixin:OnMouseEnter()
	local d = self.dot
	if not d then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine(d[4] or "?", 1, 0.82, 0)
	if d[5] and d[5] ~= "" then GameTooltip:AddLine(d[5], 0.8, 0.8, 0.8) end
	local title = self.title or (mark and mark.title)
	if title then GameTooltip:AddLine(title, 1, 1, 1) end
	GameTooltip:AddLine(T.GO, 0.5, 0.8, 1)
	GameTooltip:AddLine(T.CLEAR, 0.5, 0.8, 1)
	GameTooltip:Show()
end

function RecipeAssistantReagentPinMixin:OnMouseLeave() GameTooltip:Hide() end

local lastClick
local function Click(pin, button)
	local now = GetTime()
	if lastClick == now then return end
	lastClick = now
	if button == "RightButton" then
		GameTooltip:Hide()
		M.Clear()
	elseif button == "LeftButton" and pin.dot then
		local d = pin.dot
		RA.Waypoint(d[1], d[2], d[3], d[4])
	end
end

function RecipeAssistantReagentPinMixin:OnMouseUp(button, upInside)
	if upInside or (upInside == nil and self:IsMouseOver()) then Click(self, button) end
end

function RecipeAssistantReagentPinMixin:OnClick(button) Click(self, button) end

-- Mobs stand in camps: a camp is a soft patch (user, 2026-12-13: "patches
-- for mobs are fine"), its dot in the middle carries the tooltip and the
-- clicks. The patch takes no mouse, so the map's own clicks go through.
RecipeAssistantReagentAreaMixin = CreateFromMixins and MapCanvasPinMixin and CreateFromMixins(MapCanvasPinMixin) or {}

function RecipeAssistantReagentAreaMixin:OnLoad()
	if self.UseFrameLevelType then pcall(self.UseFrameLevelType, self, "PIN_FRAME_LEVEL_AREA_POI") end
	self:EnableMouse(false)
end

function RecipeAssistantReagentAreaMixin:OnAcquired(area)
	self:SetPosition(area.x / 100, area.y / 100)
	local canvas = self:GetMap():GetCanvas()
	self:SetSize(canvas:GetWidth() * area.r * 2 / 100, canvas:GetHeight() * area.r * 2 / 100)
	self.Area:SetVertexColor(1, 0.2, 0.2, 0.32)
end

-- Spawns that stand close (within NEAR, in map percent) are one camp:
-- { { map, x, y, r, names } }, the centre their middle, the radius their spread.
local NEAR = 4
local function Camps(dots)
	local byMap = {}
	for _, d in ipairs(dots) do
		byMap[d[1]] = byMap[d[1]] or {}
		table.insert(byMap[d[1]], d)
	end
	local camps = {}
	for map, list in pairs(byMap) do
		local parent = {}
		for i = 1, #list do parent[i] = i end
		local function root(i)
			while parent[i] ~= i do parent[i] = parent[parent[i]] i = parent[i] end
			return i
		end
		for i = 1, #list do
			for j = i + 1, #list do
				local dx, dy = list[i][2] - list[j][2], list[i][3] - list[j][3]
				if dx * dx + dy * dy <= NEAR * NEAR then parent[root(i)] = root(j) end
			end
		end
		local groups = {}
		for i = 1, #list do
			local g = root(i)
			groups[g] = groups[g] or {}
			table.insert(groups[g], list[i])
		end
		for _, g in pairs(groups) do
			local sx, sy = 0, 0
			for _, d in ipairs(g) do sx, sy = sx + d[2], sy + d[3] end
			local cx, cy = sx / #g, sy / #g
			local r, names, seen = 0, {}, {}
			for _, d in ipairs(g) do
				r = math.max(r, math.sqrt((d[2] - cx) ^ 2 + (d[3] - cy) ^ 2))
				local label = (d[4] or "?") .. ((d[5] and d[5] ~= "") and (" (" .. d[5] .. ")") or "")
				if not seen[label] then seen[label] = true names[#names + 1] = label end
			end
			camps[#camps + 1] = { map = map, x = cx, y = cy, r = math.min(15, math.max(2, r + 1.5)),
				names = table.concat(names, ", ") }
		end
	end
	return camps
end
M.Camps = Camps

-- ------------------------------------------------------------ the layer
local provider = CreateFromMixins and MapCanvasDataProviderMixin and CreateFromMixins(MapCanvasDataProviderMixin)
if provider then
	function provider:RemoveAllData()
		self:GetMap():RemoveAllPinsByTemplate(TEMPLATE)
		self:GetMap():RemoveAllPinsByTemplate(AREA)
	end

	-- the game's waypoint marker off a map that has our dots: the arrow stays
	local function HideMarker(map)
		if not (mark and map.EnumeratePinsByTemplate) then return end
		local mapID = map:GetMapID()
		local ours = false
		for _, d in ipairs(mark.dots) do if d[1] == mapID then ours = true break end end
		if not ours then return end
		local next_, state, start = map:EnumeratePinsByTemplate("WaypointLocationPinTemplate")
		if type(next_) ~= "function" then return end
		for pin in next_, state, start do pin:Hide() end
	end

	-- only the dots of the map you look at: a continent shows none
	local Draw
	-- an error here must not stop the map's other layers (Questie's marks)
	function provider:RefreshAllData()
		local ok, err = pcall(Draw, self)
		if not ok then geterrorhandler()(err) end
	end
	function Draw(self)
		self:RemoveAllData()
		local map = self:GetMap()
		local mapID = map:GetMapID()
		if peek then
			for _, d in ipairs(peek.dots) do
				if d[1] == mapID then map:AcquirePin(TEMPLATE, d, peek.kind, peek.title) end
			end
		end
		if not mark then return end
		HideMarker(map)
		-- the marker's own layer may draw after ours
		if C_Timer and C_Timer.After then C_Timer.After(0, function() HideMarker(map) end) end
		if mark.camps then
			for _, c in ipairs(mark.camps) do
				if c.map == mapID then map:AcquirePin(AREA, c) end
			end
			for _, c in ipairs(mark.camps) do
				if c.map == mapID then map:AcquirePin(TEMPLATE, { c.map, c.x, c.y, c.names }, mark.kind, mark.title) end
			end
			return
		end
		for _, d in ipairs(mark.dots) do
			if d[1] == mapID then map:AcquirePin(TEMPLATE, d, mark.kind, mark.title) end
		end
	end
end

local added
local function Refresh()
	if not (provider and WorldMapFrame) then return end
	if not added then
		added = true
		if not pcall(WorldMapFrame.AddDataProvider, WorldMapFrame, provider) then provider = nil return end
	end
	if WorldMapFrame:IsShown() then provider:RefreshAllData() end
end

-- ------------------------------------------------------------ marking
local function ItemName(item)
	local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	return getInfo and getInfo(item) or nil
end

function M.Item() return mark and mark.item end

function M.Show(item, s)
	local R = ns.Reagents
	if not (R and s) then return end
	local dots, seen, perMap = {}, {}, {}
	-- a drop: the tooltip table's mobs, each in its colour, every zone they
	-- spawn in, spawn by spawn (user, 2026-12-13: "the same mobs as the
	-- table, which is which, the spawns rather than patches")
	if (s.kind == "drop" or s.kind == "fish") and s.rows then
		for i = 1, math.min(#s.rows, R.DROP_ROWS) do
			local m = s.rows[i]
			for _, p in ipairs(m.spawns or (m.npc and R.Spawns("Npc", m.npc)) or {}) do
				dots[#dots + 1] = { p[1], p[2], p[3], m.name, m.levels, R.MOB_COLORS[i] }
			end
		end
		mark = { item = item, kind = s.kind, title = ItemName(item), dots = dots }
		if M.OnReplace then M.OnReplace() end
		print(("|cffffd100%s|r: %s"):format(RA.TITLE, T.SHOWN:format(mark.title or ("item " .. item))))
		Refresh()
		return
	end
	if not s.ids then return end
	for _, id in ipairs(s.ids) do
		local name = R.Get(s.entity, "name", id)
		local levels = s.entity == "Npc" and R.Levels(id) or nil
		for _, p in ipairs(R.Spawns(s.entity, id)) do
			local key = p[1] * 1e8 + math.floor(p[2] * 10) * 1e4 + math.floor(p[3] * 10)
			if (perMap[p[1]] or 0) < MAX_PER_MAP and not seen[key] and (not s.zoneOnly or p[1] == s.zoneOnly) then
				seen[key] = true
				perMap[p[1]] = (perMap[p[1]] or 0) + 1
				dots[#dots + 1] = { p[1], p[2], p[3], name, levels }
			end
		end
	end
	mark = { item = item, kind = s.kind, title = ItemName(item), dots = dots }
	if M.OnReplace then M.OnReplace() end
	print(("|cffffd100%s|r: %s"):format(RA.TITLE, T.SHOWN:format(mark.title or ("item " .. item))))
	Refresh()
end

-- Any dots, as { { map, x, y, name, levels } }: a dropped recipe's mobs
-- (UI.lua). No chat line; the map opens with them.
-- list: the map list's kept rows (MapPins.lua), which are not dropped by it
function M.ShowDots(title, kind, dots, list)
	mark = { kind = kind, title = title, dots = dots }
	if not list and M.OnReplace then M.OnReplace() end
	Refresh()
end

-- M.OnReplace (set by MapPins.lua): told when other dots take the map's or
-- the dots are cleared, so the list's kept rows are let go
function M.Clear(list)
	mark = nil
	if not list and M.OnReplace then M.OnReplace() end
	Refresh()
end

-- dots for as long as the mouse is on a row; Unpeek takes them away
function M.Peek(title, kind, dots)
	peek = { kind = kind, title = title, dots = dots }
	Refresh()
end

function M.Unpeek()
	if not peek then return end
	peek = nil
	Refresh()
end

M.Dots = function() return mark and mark.dots end

-- The map sets each pin's right-click pass-through when it places it
-- (SetPassThroughButtons), which the game blocks in combat for an addon's
-- pin: "ADDON_ACTION_BLOCKED ... (in combat)" (user, 2026-12-14). In combat
-- ours skip it: a right-click on one of them then does not zoom the map out.
-- All four kinds; MapPins.lua's mixins are made after this file, so a frame
-- later (before any map can be opened).
local function NoPassInCombat(mixin)
	if type(mixin) ~= "table" or mixin.raNoPass then return end
	mixin.raNoPass = true
	mixin.CheckMouseButtonPassthrough = function(self, ...)
		if InCombatLockdown and InCombatLockdown() then return end
		if MapCanvasPinMixin and MapCanvasPinMixin.CheckMouseButtonPassthrough then
			return MapCanvasPinMixin.CheckMouseButtonPassthrough(self, ...)
		end
	end
end
NoPassInCombat(RecipeAssistantReagentPinMixin)
NoPassInCombat(RecipeAssistantReagentAreaMixin)
C_Timer.After(0, function()
	NoPassInCombat(RecipeAssistantPinMixin)
	NoPassInCombat(RecipeAssistantFarmPinMixin)
end)
