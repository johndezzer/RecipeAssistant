-- Professions Assistant: the windows. The zone table (as Quest Assistant's zone
-- table: your zone first, then the nearest), and beside it the vendors of the
-- zone picked, each with the recipes it sells for you.
local _, ns = ...
local RA, L = ns.RA, ns.L
local UI = {}
ns.UI = UI

-- its own sign, not Quest Assistant's scroll (user, 2026-12-13): an anvil
local ICON = "Interface\\Icons\\Trade_BlackSmithing"
local BG = { 30 / 255, 23 / 255, 18 / 255 }   -- Quest Assistant's plain window colour
local ROW_H = 18
local MAIN_W, MAIN_H, LIST_W = 520, 544, 480
-- The main window grows to its widest table, names and trainers whole
-- (user, 2026-12-13: "the names don't fit"): innerW is its tables' width now,
-- needW the widest one asked for while filling.
local innerW, needW = MAIN_W - 40, 0
local function Need(w) if w and w > needW then needW = w end end
local TOP = 136                                 -- the table's header line, from the top

-- Columns of the zone table: key, title, width, right-aligned.
local COLUMNS = {
	{ key = "zone", title = L.COL_ZONE, tip = L.COL_TIP_ZONE, w = 156 },
	{ key = "level", title = L.COL_LEVEL, tip = L.COL_TIP_LEVEL, w = 50 },
	{ key = "vendors", title = L.COL_VENDORS, tip = L.COL_TIP_VENDORS, w = 52 },
	{ key = "now", title = L.COL_NOW, tip = L.COL_TIP_NOW, w = 46 },
	{ key = "later", title = L.COL_LATER, tip = L.COL_TIP_LATER, w = 48 },
	{ key = "known", title = L.COL_KNOWN, tip = L.COL_TIP_KNOWN, w = 52 },
	{ key = "dist", title = L.COL_DIST, tip = L.COL_TIP_DIST, w = 74 },
}

local main, list

local zones, selected = {}, nil

-- ------------------------------------------------------------ frames
local function Font(parent, template, r, g, b)
	local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
	fs:SetWordWrap(false)
	fs:SetJustifyH("LEFT")   -- a text held at both sides would sit in the middle
	if r then fs:SetTextColor(r, g, b) end
	return fs
end

local function Movable(f)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local p, _, rp, x, y = self:GetPoint()
		RA.db.pos = { p, rp, x, y }
	end)
end

-- The game's window: with the round portrait when the client has the
-- template (as Quest Assistant's main window), else the metal frame.
local function Window(name, w, h, portrait)
	local f
	if portrait then
		local ok, made = pcall(CreateFrame, "Frame", name, UIParent, "PortraitFrameTemplate")
		if ok and made and type(made.NineSlice) == "table" then
			f = made
			if type(f.Bg) == "table" then f.Bg:SetColorTexture(BG[1], BG[2], BG[3], 0.97) end
			local pc = type(f.PortraitContainer) == "table" and f.PortraitContainer or nil
			local pic = (pc and pc.portrait) or (type(f.portrait) == "table" and f.portrait) or nil
			if not (f.SetPortraitToAsset and pcall(f.SetPortraitToAsset, f, ICON)) and pic then
				if not (SetPortraitToTexture and pcall(SetPortraitToTexture, pic, ICON)) then pic:SetTexture(ICON) end
			end
		end
	end
	if not f then
		f = CreateFrame("Frame", name, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
		local bg = f:CreateTexture(nil, "BACKGROUND", nil, -7)
		bg:SetPoint("TOPLEFT", 6, -21)
		bg:SetPoint("BOTTOMRIGHT", -2, 2)
		bg:SetColorTexture(BG[1], BG[2], BG[3], 0.97)
		local ok = NineSliceUtil and NineSliceUtil.ApplyLayoutByName
			and pcall(NineSliceUtil.ApplyLayoutByName, f, "ButtonFrameTemplateNoPortrait")
		if not ok and f.SetBackdrop then
			f:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 })
			f:SetBackdropBorderColor(0.6, 0.45, 0.15)
		end
		local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", 2, 1)
		f.CloseButton = close
	end
	f:SetSize(w, h)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	if f.SetTitle then
		pcall(f.SetTitle, f, "")
	end
	-- the portrait frame's metal is a frame over its own text: the title goes
	-- on a layer above it, left by the portrait as in Quest Assistant
	local holder = f
	if f.NineSlice then
		holder = CreateFrame("Frame", nil, f)
		holder:SetAllPoints()
		local over = f:GetFrameLevel() or 0
		for _, k in ipairs({ "NineSlice", "TitleContainer", "PortraitContainer" }) do
			local c = f[k]
			if type(c) == "table" and c.GetFrameLevel then over = math.max(over, c:GetFrameLevel() or 0) end
		end
		holder:SetFrameLevel(over + 2)
	end
	local title = Font(holder, "GameFontNormal")
	if holder ~= f then title:SetPoint("TOPLEFT", 62, -5) else title:SetPoint("TOP", 0, -5) end
	f.titleText = title
	f:Hide()
	return f
end

local function ScrollArea(f, top, bottom)
	local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 10, -top)
	scroll:SetPoint("BOTTOMRIGHT", -30, bottom or 10)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(1, 1)
	scroll:SetScrollChild(content)
	scroll:SetScript("OnSizeChanged", function(self, w) content:SetWidth(w) end)
	f.scroll, f.content, f.rows = scroll, content, {}
	return scroll, content
end

local function Row(f, i)
	local row = f.rows[i]
	if row then return row end
	row = CreateFrame("Button", nil, f.content)
	row:SetHeight(ROW_H)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.07)
	local sel = row:CreateTexture(nil, "BACKGROUND")
	sel:SetAllPoints()
	sel:SetColorTexture(1, 0.82, 0, 0.12)
	sel:Hide()
	row.sel = sel
	row.cells = {}
	f.rows[i] = row
	return row
end

local function HideRowsFrom(f, n)
	for i = n, #f.rows do f.rows[i]:Hide() end
end

-- The main table's rows: one set for each view, the other's hidden.
local function UsePool(kind)
	local pools = main.pools
	for k, pool in pairs(pools) do
		if k ~= kind then for _, row in ipairs(pool) do row:Hide() end end
	end
	main.rows = pools[kind]
	for _, bar in ipairs(main.partBars or {}) do bar:Hide() end
end

local VIEWS = { recipes = true, zones = true, farm = true, craft = true }
local function View() return VIEWS[RA.db.view] and RA.db.view or "recipes" end
local ITEM_VIEW = { farm = true, craft = true }
-- Farm and Craft keep their own tile: none chosen, every profession of
-- theirs. Craft is the crafting professions', Farm the gathering ones'
-- (user, 2026-12-13; Sell was the two over again, taken away)
local GATHERING = { [182] = true, [186] = true, [393] = true, [356] = true }
local function Chosen()
	if ITEM_VIEW[View()] then return RA.db.itemProf end
	return RA.db.prof
end

-- ------------------------------------------------------------ options
local function Options()
	local db = RA.db
	local skills = RA.Skills()
	local none = next(skills) == nil
	return {
		all = db.all or none,
		hideKnown = db.hideKnown,
		search = main and main.search and strtrim(main.search:GetText() or ""):lower() or nil,
	}, none
end
UI.Options = Options

-- ------------------------------------------------------------ sorting
-- By the column chosen; at first the zones with most recipes to learn now
-- (user, 2026-12-13). Even: more for later, then the nearer, then by name.
-- The order: most to learn now first, then most for later (user,
-- 2026-12-13). A click on a column's head sorts by it until you log out;
-- it is not kept, so the order is this one every time you come back.
local sortBy = { key = "now", desc = true }
local function SortZones()
	local s = sortBy
	local key, desc = s.key, s.desc
	local function v(z)
		if key == "zone" then return z.name end
		if key == "vendors" then return #z.vendors end
		if key == "dist" then return z.yards or math.huge end
		if key == "level" then return z.minLevel or (desc and -1 or math.huge) end
		return z[key] or 0
	end
	table.sort(zones, function(a, b)
		local va, vb = v(a), v(b)
		if va ~= vb then
			if desc then return va > vb end
			return va < vb
		end
		if key ~= "later" and a.later ~= b.later then return a.later > b.later end
		local da, db = a.yards or math.huge, b.yards or math.huge
		if da ~= db then return da < db end
		return a.name < b.name
	end)
end

-- A row's tooltip against its window's right edge, level with the row
-- (user, 2026-12-20: on the row's right it lay over the scroll bar).
local function RowTip(row)
	local win = row
	while win:GetParent() and win:GetParent() ~= UIParent do win = win:GetParent() end
	GameTooltip:SetOwner(row, "ANCHOR_NONE")
	GameTooltip:ClearAllPoints()
	local top, wtop = row:GetTop(), win:GetTop()
	local dy = (top and wtop) and (top - wtop) or 0
	local k = win:GetEffectiveScale() / GameTooltip:GetEffectiveScale()
	GameTooltip:SetPoint("TOPLEFT", win, "TOPRIGHT", 2 * k, dy * k)
end

-- ------------------------------------------------------------ the list beside
local function RecipeTip(row)
	local r = row.recipe
	RowTip(row)
	if r.recipe.teach then GameTooltip:SetItemByID(r.recipe.teach) else GameTooltip:SetSpellByID(r.spell) end
	local c = RA.STATUS_COLOR[r.status]
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(RA.StatusText(r), c[1], c[2], c[3], true)
	local copper, _, favor = RA.Price(r.recipe)
	if favor then
		GameTooltip:AddLine(L.COST_FAVOR:format(favor, RA.Label("MERCHANTS_FAVOR")), 1, 1, 1)
	elseif copper then
		GameTooltip:AddLine(L.COST_LINE:format(UI.Money(copper)), 1, 1, 1)
	end
	GameTooltip:AddLine(L.RECIPE_SHIFT, 0.5, 0.5, 0.5)
	GameTooltip:Show()
end

local function LinkRecipe(r)
	local link
	local teach = r.recipe.teach
	local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if teach and getInfo then link = select(2, getInfo(teach)) end
	if not link then
		link = (C_Spell and C_Spell.GetSpellLink and C_Spell.GetSpellLink(r.spell))
			or (GetSpellLink and GetSpellLink(r.spell))
	end
	if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
end

local function VendorTip(row)
	local v = row.vendor
	RowTip(row)
	GameTooltip:AddLine(v.name, 1, 0.82, 0)
	GameTooltip:AddLine(("%s %.1f, %.1f"):format(v.area or RA.ZoneName(v.map) or "", v.x, v.y), 1, 1, 1)
	if v.yards then GameTooltip:AddLine(RA.Distance(v.yards), 0.8, 0.8, 0.8) end
	GameTooltip:AddLine(L.VENDOR_CLICK, 0.5, 0.8, 1)
	GameTooltip:Show()
end

-- ------------------------------------------------------------ ranks
local ORANGE = { 1, 0.6, 0.2 }

-- Who gives the rank: "Book: Old Man Heming", "Trainer: ...", a quest's name.
local function RankWho(rank)
	local who = rank.where and rank.where.name
	if rank.kind == "quest" then
		local q = L.RANK_QUEST_FROM:format(rank.quest or "?")
		return who and (q .. ": " .. who) or q
	end
	local label = rank.kind == "vendor" and L.RANK_VENDOR or L.RANK_TRAINER
	return who and (label .. ": " .. who) or label
end

-- Where: "Stranglethorn Vale 27.4, 77.0 · 14.6 km" (or the continent).
local function RankWhere(rank, withZone)
	local w = rank.where
	if not w then return "" end
	local text = ("%.1f, %.1f"):format(w.x, w.y)
	if withZone and w.zone then text = w.zone .. " " .. text end
	if w.yards then return text .. " · " .. RA.Distance(w.yards) end
	return w.continent and (text .. " · " .. w.continent) or text
end

-- The rank's lines in a tooltip.
local function RankTip(tip, rank, prof)
	local c = rank.capped and ORANGE or { 1, 1, 1 }
	tip:AddLine(L.RANK_NEXT:format(rank.name, rank.cap), c[1], c[2], c[3])
	tip:AddLine(RankWho(rank), 0.9, 0.9, 0.9)
	if rank.where then tip:AddLine(RankWhere(rank, true), 0.7, 0.7, 0.7) end
	if not rank.ready then
		-- only what is missing (user, 2026-12-13: no "level 0")
		local skill, level = RA.Skills()[prof], UnitLevel("player") or 0
		local needSkill = (rank.recipe.skill or 0) > (skill and skill.rank or 0) and rank.recipe.skill
		local needLevel = (rank.recipe.level or 0) > level and rank.recipe.level
		local name = RA.ProfessionName(prof)
		local text = needSkill and needLevel and L.RANK_NEEDS:format(name, needSkill, needLevel)
			or needSkill and L.RANK_NEEDS_SKILL:format(name, needSkill)
			or needLevel and L.RANK_NEEDS_LEVEL:format(needLevel)
		if text then tip:AddLine(text, 1, 0.25, 0.25) end
	elseif rank.capped then
		tip:AddLine(L.RANK_CAPPED, ORANGE[1], ORANGE[2], ORANGE[3], true)
	end
end

local function RankWaypoint(rank)
	local w = rank and rank.where
	if w then RA.Waypoint(w.map, w.x, w.y, w.name) end
end

-- ------------------------------------------------------------ the grid
-- Quest Assistant's table look (user, 2026-12-13, its "Quests for you"
-- shown): a line under each row, lines on the column borders, every other
-- row a shade lighter, the head a darker band.
local LINE = { 0.6, 0.45, 0.15, 0.45 }
local HEAD_BG = { 0.45, 0.32, 0.08, 0.6 }
local BAND_BG = { 0.45, 0.32, 0.08, 0.35 }

-- Lines on a row (or head) at these x (from its left) and its right edge,
-- one under it; made once, moved each fill.
local function Grid(f, xs)
	if type(f.lines) ~= "table" then
		f.under = f:CreateTexture(nil, "BORDER")
		f.under:SetColorTexture(unpack(LINE))
		f.under:SetHeight(1)
		f.under:SetPoint("BOTTOMLEFT")
		f.under:SetPoint("BOTTOMRIGHT")
		f.edge = f:CreateTexture(nil, "BORDER")
		f.edge:SetColorTexture(unpack(LINE))
		f.edge:SetWidth(1)
		f.edge:SetPoint("TOPRIGHT")
		f.edge:SetPoint("BOTTOMRIGHT")
		f.lines = {}
	end
	for i, x in ipairs(xs) do
		local l = f.lines[i]
		if not l then
			l = f:CreateTexture(nil, "BORDER")
			l:SetColorTexture(unpack(LINE))
			l:SetWidth(1)
			f.lines[i] = l
		end
		l:ClearAllPoints()
		l:SetPoint("TOPLEFT", x, 0)
		l:SetPoint("BOTTOMLEFT", x, 0)
		l:Show()
	end
	for i = #xs + 1, #f.lines do f.lines[i]:Hide() end
end

-- A row's lighter shade (every other row) and its band (a section's head).
local function Shade(row, stripe, band)
	if type(row.bandBg) ~= "table" then
		row.stripe = row:CreateTexture(nil, "BACKGROUND", nil, 1)
		row.stripe:SetAllPoints()
		row.stripe:SetColorTexture(1, 1, 1, 0.06)
		row.bandBg = row:CreateTexture(nil, "BACKGROUND", nil, 2)
		row.bandBg:SetAllPoints()
		row.bandBg:SetColorTexture(unpack(BAND_BG))
	end
	row.bandBg:SetColorTexture(unpack(band == "head" and HEAD_BG or BAND_BG))
	row.stripe:SetShown(stripe and not band)
	row.bandBg:SetShown(band and true or false)
end

-- ------------------------------------------------------------ fitted columns
-- Each column as wide as its widest text, its head's included (user,
-- 2026-12-13: "no empty canvases"); what is left of the width to fill goes
-- to the first column, the names. Every text starts PAD into its column,
-- left-aligned, its head above it.
local PAD = 6
-- Free text (names, who gives a rank) starts at the column's left; the
-- columns of short, same-shaped values (levels, skills, counts, coordinates,
-- distances) hold them in their middle, their heads too (user, 2026-12-13:
-- digits at the left of a wide column look like a hole).
local LEFT_KEYS = { from = true, zone = true }
local function Centred(i, key) return i > 1 and not LEFT_KEYS[key] end

local function TextW(fs)
	if not fs then return 0 end
	local t = fs:GetText()
	if not t or t == "" then return 0 end
	local w = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
	return tonumber(w) or 0
end

local function Cell(row, key)
	local fs = row.cells[key]
	if not fs then
		fs = Font(row, "GameFontHighlightSmall")
		row.cells[key] = fs
	end
	return fs
end

-- A row made empty for the next fill.
local function Reset(row)
	for _, fs in pairs(row.cells) do
		fs:SetFontObject("GameFontHighlightSmall")
		fs:SetText("")
		fs:SetTextColor(0.85, 0.85, 0.85)
		fs:SetWidth(0)
	end
	if type(row.ico) == "table" then row.ico:Hide() end
	row.indent, row.span, row.head = PAD, nil, nil
end

local function Put(row, key, text, font, r, g, b)
	local fs = Cell(row, key)
	if font then fs:SetFontObject(font) end
	fs:SetText(text or "")
	if r then fs:SetTextColor(r, g, b) end
	return fs
end

-- An icon at x; the name starts after it.
local function Icon(row, tex, x, size)
	if type(row.ico) ~= "table" then row.ico = row:CreateTexture(nil, "ARTWORK") end
	row.ico:ClearAllPoints()
	row.ico:SetSize(size, size)
	row.ico:SetPoint("LEFT", x, 0)
	row.ico:SetTexture(tex)
	row.ico:Show()
	row.indent = x + size + 5
end

-- Lays out rows of one column set: keys, in order (the first the names); to
-- fill total (nil: as wide as the texts). A row with span set is one text
-- across. extra: key -> a head's text, measured only. Returns the width,
-- each column's x (in order and by key) and width.
local SHRINK_MIN = 60
local function Fit(rows, keys, total, extra)
	-- a column with nothing in it but its head goes (user, 2026-12-13: an
	-- empty Where pushed Distance out of the table)
	local all = keys
	keys = {}
	for i, key in ipairs(all) do
		local filled = i == 1 or (extra and #rows == 0)
		for _, row in ipairs(rows) do
			if filled then break end
			if not row.head and not row.span and TextW(row.cells[key]) > 0 then filled = true end
		end
		if filled then keys[#keys + 1] = key end
	end
	local w = {}
	for i, key in ipairs(keys) do
		local m = extra and extra[key] and (TextW(extra[key]) + 2 * PAD) or 0
		for _, row in ipairs(rows) do
			if not row.span then
				local tw = TextW(row.cells[key])
				if tw > 0 then m = math.max(m, tw + (i == 1 and row.indent or PAD) + PAD) end
			end
		end
		w[key] = math.ceil(math.max(m, 2 * PAD))
	end
	local sum, spanW = 0, 0
	for _, key in ipairs(keys) do sum = sum + w[key] end
	-- too wide for the table: the free text gives way (who gives a rank,
	-- then the names), cut short with dots
	if total and sum > total then
		for _, key in ipairs({ "from", keys[1] }) do
			if w[key] and sum > total then
				local give = math.min(sum - total, w[key] - SHRINK_MIN)
				if give > 0 then w[key], sum = w[key] - give, sum - give end
			end
		end
	end
	for _, row in ipairs(rows) do
		if row.span then spanW = math.max(spanW, math.ceil(TextW(row.cells[keys[1]]) + row.indent + PAD)) end
	end
	local want = math.max(total or 0, spanW)
	-- room to spare: shared by every column alike, not all to the first
	-- (user, 2026-12-13: the Rank and Recipe columns stretched "like
	-- sausages")
	if want > sum then
		local spare, n = want - sum, #keys
		local each = math.floor(spare / n)
		for i, key in ipairs(keys) do
			w[key] = w[key] + each + (i == 1 and (spare - each * n) or 0)
		end
		sum = want
	end
	local xs, at, x = {}, {}, 0
	for i, key in ipairs(keys) do
		xs[i], at[key] = x, x
		x = x + w[key]
	end
	for _, row in ipairs(rows) do
		local used = {}
		for i, key in ipairs(keys) do
			local fs = row.cells[key]
			if fs then
				used[key] = true
				fs:ClearAllPoints()
				-- held at both edges: held at one point, this client ignores the
				-- justification (user, 2026-12-13: centred counts sat on the line)
				if i == 1 then
					fs:SetPoint("LEFT", row, "LEFT", row.indent, 0)
					fs:SetPoint("RIGHT", row, "LEFT", row.span and (sum - PAD) or (w[key] - 2), 0)
					fs:SetJustifyH("LEFT")
					fs:Show()
				elseif Centred(i, key) then
					fs:SetPoint("LEFT", row, "LEFT", at[key] + 2, 0)
					fs:SetPoint("RIGHT", row, "LEFT", at[key] + w[key] - 2, 0)
					fs:SetJustifyH("CENTER")
					fs:SetShown(not row.span)
				else
					fs:SetPoint("LEFT", row, "LEFT", at[key] + PAD, 0)
					fs:SetPoint("RIGHT", row, "LEFT", at[key] + w[key] - 2, 0)
					fs:SetJustifyH("LEFT")
					fs:SetShown(not row.span)
				end
			end
		end
		for key, fs in pairs(row.cells) do
			if not used[key] then fs:Hide() end
		end
		if row.span then Grid(row, {}) else Grid(row, xs) end
	end
	return sum, xs, at, w, keys
end

local function Coords(x, y) return ("%.1f, %.1f"):format(x, y) end

-- copper with the coins' icons, as the game's tooltips (user, 2026-12-13)
local COIN = "|TInterface\\MoneyFrame\\UI-%sIcon:0:0:2:0|t"
local function Money(c)
	local g, sv, cu = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
	local parts = {}
	if g > 0 then parts[#parts + 1] = g .. COIN:format("Gold") end
	if sv > 0 then parts[#parts + 1] = sv .. COIN:format("Silver") end
	if cu > 0 or #parts == 0 then parts[#parts + 1] = cu .. COIN:format("Copper") end
	return table.concat(parts, " ")
end
UI.Money = Money

-- A recipe's cost for its cell: in coins, or in Merchant's Favor.
local function PutCost(row, key, recipe)
	local copper, _, favor = RA.Price(recipe)
	if favor then Put(row, key, L.COST_FAVOR_SHORT:format(favor), nil, 0.6, 0.8, 1)
	elseif copper then Put(row, key, Money(copper), nil, 1, 1, 1) end
end

-- The distance; else, dim, the continent's name (dash: a dash instead, where
-- it would stand on many rows: user, 2026-12-13, "not Kalimdor ten times").
local function PutDist(row, key, yards, continent, dash)
	if yards then
		Put(row, key, RA.Distance(yards), nil, 1, 1, 1)
	elseif continent then
		-- the continent's name, not a dash (user, 2026-12-13: "write its name at least")
		Put(row, key, continent, nil, 0.6, 0.6, 0.6)
	end
end

-- The level a recipe asks for (RA.UseLevel): red above yours, else green
-- (user, 2026-12-13: a skill is one thing, the character's level another).
local function PutLevel(row, key, recipe)
	local lvl = RA.UseLevel(recipe)
	if not lvl then return end
	local low = lvl > (UnitLevel("player") or 0)
	Put(row, key, lvl, nil, low and 1 or 0.25, low and 0.25 or 1, 0.25)
end

local function LevelText(z)
	if not z.minLevel then return "" end
	return z.minLevel == z.maxLevel and tostring(z.minLevel) or (z.minLevel .. "-" .. z.maxLevel)
end

-- your level against the zone's: red above you, grey below, else yellow
local function LevelColor(z)
	local lvl = UnitLevel("player") or 0
	if lvl < z.minLevel then return 1, 0.25, 0.25 end
	if lvl > z.maxLevel then return 0.55, 0.55, 0.55 end
	return 1, 1, 0.3
end

-- ------------------------------------------------------------ the list
-- Beside the table. By zone: a section per profession (user, 2026-12-13:
-- "not a heap"): its next rank, its vendors and their recipes. By recipe:
-- its zones under their continents, and their vendors. Each column holds one
-- kind of thing only, so the eye runs down it.
local LIST_HEAD = 20
local byRecipe = false

-- The list's column names: by zone, by a bought recipe, by a dropped one.
local LIST_HEADS = {
	zone = { keys = { "name", "skill", "lvl", "where", "dist" },
		words = { name = "LIST_COL_NAME", skill = "LIST_COL_SKILL", lvl = "RCOL_LEVEL", where = "LIST_COL_WHERE",
			dist = "LIST_COL_DIST" } },
	vendor = { keys = { "name", "lvl", "where", "dist" },
		words = { name = "LIST_COL_VENDOR", lvl = "LIST_COL_ZONE_LEVEL", where = "LIST_COL_WHERE", dist = "LIST_COL_DIST" } },
	drop = { keys = { "name", "lvl", "rate", "where", "dist" },
		words = { name = "LIST_COL_MOB", lvl = "RCOL_LEVEL", rate = "RCOL_CHANCE",
			where = "LIST_COL_WHERE", dist = "LIST_COL_DIST" } },
}
local function ListWords(kind)
	if not (list and list.headBand) then return end
	local h, def = list.headBand, LIST_HEADS[kind]
	Reset(h)
	list.keys = def.keys
	for key, word in pairs(def.words) do Put(h, key, L[word], "GameFontNormal", 1, 0.82, 0) end
	h.head = true
end


local function NextRow(n, y, h, band)
	local row = Row(list, n)
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", 0, -y)
	row:SetPoint("RIGHT", list.content, "RIGHT")
	row:SetHeight(h)
	row.sel:Hide()
	row.vendor, row.recipe = nil, nil
	row:SetScript("OnEnter", nil)
	row:SetScript("OnLeave", nil)
	row:SetScript("OnClick", nil)
	Reset(row)
	Shade(row, n % 2 == 0, band)
	row:Show()
	return row
end

-- The list as wide as its columns (its head's words included).
local function FitList(n, y)
	local rows = { list.headBand }
	for i = 1, n do rows[#rows + 1] = list.rows[i] end
	local sum = Fit(rows, list.keys)
	-- narrower than the window's least: the columns share the room, no bare
	-- band beside them (user, 2026-12-13: "what is this emptiness")
	if sum + 40 < 240 then sum = Fit(rows, list.keys, 200) end
	list.headBand:SetWidth(sum)
	list:SetWidth(math.max(sum + 40, 240))
	HideRowsFrom(list, n + 1)
	list.content:SetHeight(math.max(1, y))
end

-- The zone's recipes by profession: { { prof, name, vendors = { { v, recipes } } } },
-- your professions first, then by name.
local function Sections(zone)
	local byProf, out = {}, {}
	for _, v in ipairs(zone.vendors) do
		local mine = {}
		for _, r in ipairs(v.recipes) do
			local sec = byProf[r.prof]
			if not sec then
				sec = { prof = r.prof, name = RA.ProfessionName(r.prof), vendors = {} }
				byProf[r.prof] = sec
				out[#out + 1] = sec
			end
			if not mine[r.prof] then
				mine[r.prof] = { v = v, recipes = {} }
				sec.vendors[#sec.vendors + 1] = mine[r.prof]
			end
			table.insert(mine[r.prof].recipes, r)
		end
	end
	local skills = RA.Skills()
	table.sort(out, function(a, b)
		local ka, kb = skills[a.prof] ~= nil, skills[b.prof] ~= nil
		if ka ~= kb then return ka end
		return a.name < b.name
	end)
	return out
end

local function VendorRow(n, y, v, zoneName, indent, continent)
	local row = NextRow(n, y, ROW_H)
	row.indent = indent
	local name = v.name
	if v.area and v.area ~= zoneName then name = name .. "  |cff999999" .. v.area .. "|r" end
	Put(row, "name", name, "GameFontNormalSmall", 1, 0.82, 0)
	Put(row, "where", Coords(v.x, v.y))
	PutDist(row, "dist", v.yards, continent)   -- another continent: its name (user, 2026-12-13)
	row.vendor = v
	row:SetScript("OnEnter", VendorTip)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row:SetScript("OnClick", function() RA.Waypoint(v.map, v.x, v.y, v.name) end)
	return row
end

local function FillList()
	if not list then return end
	local zone
	for _, z in ipairs(zones) do if z.map == selected then zone = z break end end
	list.titleText:SetText(zone and zone.name or "")
	local n, y = 0, 0
	if zone then
		for _, sec in ipairs(Sections(zone)) do
			-- the profession: a band; only recipes here, the ranks are in the
			-- main window (user, 2026-12-13)
			n = n + 1
			local head = NextRow(n, y, ROW_H, true)
			Icon(head, RA.ProfessionIcon(sec.prof), 4, 16)
			Put(head, "name", sec.name, "GameFontHighlightSmall", 1, 1, 1)
			y = y + ROW_H
			for _, entry in ipairs(sec.vendors) do
				-- the vendor: where it stands
				n = n + 1
				VendorRow(n, y, entry.v, zone.name, 10, zone.continent)
				y = y + ROW_H
				-- its recipes of this profession: the skill each needs
				for _, r in ipairs(entry.recipes) do
					n = n + 1
					local rr = NextRow(n, y, ROW_H)
					Icon(rr, RA.RecipeIcon(r), 22, 14)
					local col = RA.STATUS_COLOR[r.status]
					Put(rr, "name", r.name, nil, col[1], col[2], col[3])
					Put(rr, "skill", r.recipe.skill or "", nil, col[1], col[2], col[3])
					PutLevel(rr, "lvl", r.recipe)
					rr.recipe = r
					rr:SetScript("OnEnter", RecipeTip)
					rr:SetScript("OnLeave", GameTooltip_Hide)
					rr:SetScript("OnClick", function(self)
						if IsShiftKeyDown() then LinkRecipe(self.recipe) end
					end)
					y = y + ROW_H
				end
			end
		end
	end
	FitList(n, y)
	list:SetShown(zone ~= nil)
end

-- ------------------------------------------------------------ the zones table
local function ZoneKeys()
	local keys = {}
	for _, col in ipairs(COLUMNS) do
		-- Known away while known recipes are hidden: it is always empty then
		if not (col.key == "known" and RA.db.hideKnown) then keys[#keys + 1] = col.key end
	end
	return keys
end

local function Select(map)
	selected = map
	for _, row in ipairs(main.rows) do
		row.sel:SetShown(row:IsShown() and type(row.zone) == "table" and map ~= nil and row.zone.map == map or false)
	end
	FillList()
end

local function FillTable()
	UsePool("zones")
	local keys = ZoneKeys()
	local rows = {}
	for i, zone in ipairs(zones) do
		local row = Row(main, i)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
		row:SetPoint("RIGHT", main.content, "RIGHT")
		row:SetHeight(ROW_H)
		row.rec = nil
		Reset(row)
		Shade(row, i % 2 == 0)
		Put(row, "zone", zone.here and (zone.name .. "  |cff40ff40(" .. L.HERE .. ")|r") or zone.name, nil, 1, 0.82, 0)
		if zone.minLevel then Put(row, "level", LevelText(zone), nil, LevelColor(zone)) end
		Put(row, "vendors", #zone.vendors)
		Put(row, "now", zone.now > 0 and zone.now or "", nil, 0.25, 1, 0.25)
		Put(row, "later", zone.later > 0 and zone.later or "", nil, 1, 0.25, 0.25)
		Put(row, "known", zone.known > 0 and zone.known or "", nil, 0.6, 0.6, 0.6)
		PutDist(row, "dist", zone.yards, zone.continent, true)
		row.zone = zone
		row:SetScript("OnClick", function(self) Select(self.zone.map) end)
		if not zone.yards and zone.continent then
			row:SetScript("OnEnter", function(self)
				RowTip(self)
				GameTooltip:AddLine(self.zone.name, 1, 0.82, 0)
				GameTooltip:AddLine(L.ON_CONTINENT_ZONE:format(self.zone.continent), 0.8, 0.8, 0.8)
				GameTooltip:Show()
			end)
			row:SetScript("OnLeave", GameTooltip_Hide)
		else
			row:SetScript("OnEnter", nil)
			row:SetScript("OnLeave", nil)
		end
		row:Show()
		rows[i] = row
	end
	HideRowsFrom(main, #rows + 1)
	local heads = {}
	for key, head in pairs(main.heads) do heads[key] = head.fs end
	Need((Fit(rows, keys, nil, heads)))
	local _, xs, at, w, used = Fit(rows, keys, innerW, heads)
	for _, head in pairs(main.heads) do head:Hide() end
	for i, key in ipairs(used) do
		local head = main.heads[key]
		head:ClearAllPoints()
		head:SetPoint("TOPLEFT", main.headBand, "TOPLEFT", at[key], 0)
		head:SetWidth(w[key])
		head.fs:ClearAllPoints()
		head.fs:SetPoint("RIGHT", -2, 0)
		if Centred(i, key) then
			head.fs:SetPoint("LEFT", 2, 0)
			head.fs:SetJustifyH("CENTER")
		else
			head.fs:SetPoint("LEFT", PAD, 0)
			head.fs:SetJustifyH("LEFT")
		end
		head:Show()
	end
	Grid(main.headBand, xs)
	main.content:SetHeight(math.max(1, #rows * ROW_H))
	main.empty:ClearAllPoints()
	-- under the heads, wherever the trainers' table above put them (user,
	-- 2026-12-24: it was drawn over that table's row)
	main.empty:SetPoint("TOP", main.scroll, "TOP", 0, -16)
	main.empty:SetText(L.NOTHING)
	main.empty:SetShown(#rows == 0)
end

-- ------------------------------------------------------------ the recipes view
-- One profession: its ranks still ahead, all of them, with who gives each
-- (user, 2026-12-13: "a rank is no recipe: a head of its own"); then its
-- recipes, each once, from the lowest skill to the highest. A click on a
-- recipe: the vendors who sell it, beside. Each part with its own head, in
-- the head's larger font, and its own columns.
local RANK_KEYS = { "name", "skill", "up", "from", "zone", "where", "dist" }
local RECIPE_KEYS = { "name", "skill", "lvl", "cost", "zone", "vendors", "where", "dist" }
local DROP_KEYS = { "name", "skill", "lvl", "mobs" }
local QUEST_KEYS = { "name", "skill", "lvl", "from", "zone", "where", "dist" }
local RANK_WORD = { [1] = "ELITE", [2] = "RARE_ELITE", [3] = "BOSS", [4] = "RARE" }

-- a mob's levels against yours: red well above you, grey well below
local function MobLevelColor(lo, hi)
	local lvl = UnitLevel("player") or 0
	if lo > lvl + 2 then return 1, 0.25, 0.25 end
	if hi < lvl - 5 then return 0.55, 0.55, 0.55 end
	return 1, 1, 0.3
end

local recipes, chosenRecipe = {}, nil
local dropRecs, chosenDrop = {}, false   -- the recipes that drop; the chosen one is one of them
local FillRecipeList

local function MainRow(i, y, h, stripe, band)
	local row = Row(main, i)
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", 0, -y)
	row:SetPoint("RIGHT", main.content, "RIGHT")
	row:SetHeight(h)
	row.sel:Hide()
	row.zone, row.rec, row.recipe, row.isDrop, row.out = nil, nil, nil, nil, nil
	row:EnableMouseWheel(false)
	row:SetScript("OnMouseWheel", nil)
	row:SetScript("OnEnter", nil)
	row:SetScript("OnLeave", nil)
	row:SetScript("OnClick", nil)
	Reset(row)
	Shade(row, stripe, band)
	row:Show()
	return row
end

local function HeadRow(i, y, words)
	local row = MainRow(i, y, ROW_H + 2, false, "head")
	row.head = true
	for key, word in pairs(words) do Put(row, key, word, "GameFontNormal", 1, 0.82, 0) end
	return row
end

-- ------------------------------------------------------------ Farm, Craft
-- An item per row (user, 2026-12-13): what your gathering professions bring
-- in (Farm), your recipes by what they gain (Craft); each with how many
-- you have; prices from Auctionator, moves from Auction House Assistant,
-- each when that addon is on.
local FARM_KEYS = { "name", "price", "trend", "have", "mobs" }
local CRAFT_KEYS = { "name", "cost", "sale", "profit", "trend", "have" }

-- sort: { key = the column sorted by, set = fn(key) } makes the heads
-- clickable, the sorted one white
local function FillItems(kind, keys, heads, list, cells, click, sort)
	UsePool(kind)
	local n, y, rows = 0, 0, {}
	if #list > 0 then
		n = 1
		local head = HeadRow(n, y, heads)
		rows[1] = head
		y = y + ROW_H + 2
		if sort then
			if sort.key then Put(head, sort.key, heads[sort.key], "GameFontNormal", 1, 1, 1) end
			-- the column under the cursor: the last whose left edge is left of it
			head:SetScript("OnClick", function(self)
				local x = GetCursorPosition() / self:GetEffectiveScale()
				local pick, at
				for _, key in ipairs(keys) do
					local left = Cell(self, key):GetLeft()
					if left and left - 4 <= x and (not at or left > at) then pick, at = key, left end
				end
				if pick then sort.set(pick) end
			end)
		else
			head:SetScript("OnClick", nil)
		end
	end
	local R = ns.Reagents
	for k, e in ipairs(list) do
		n = n + 1
		local row = MainRow(n, y, ROW_H, k % 2 == 0)
		Put(row, "name", R.ItemLabel(e.item))
		for key, cell in pairs(cells(e)) do
			if type(cell) == "table" then Put(row, key, cell[1], nil, cell[2], cell[3], cell[4])
			elseif cell ~= "" then Put(row, key, cell) end
		end
		row:SetScript("OnEnter", function(self)
			RowTip(self)
			if GameTooltip.SetItemByID then GameTooltip:SetItemByID(e.item) end
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", GameTooltip_Hide)
		if click then row:SetScript("OnClick", function() click(e) end) end
		rows[#rows + 1] = row
		y = y + ROW_H
	end
	if #rows > 0 then Need((Fit(rows, keys))) Fit(rows, keys, innerW) end
	HideRowsFrom(main, n + 1)
	main.content:SetHeight(math.max(1, y))
	main.empty:ClearAllPoints()
	main.empty:SetPoint("TOP", 0, -TOP - 40)
	-- nothing to list: nothing said (no line of ours unasked)
	main.empty:Hide()
end

local function Money(v) return v and ns.Reagents.Coins(v) or "" end
local function Gain(v)
	if not v then return "" end
	if v >= 0 then return { ns.Reagents.Coins(v), 0.25, 1, 0.25 } end
	return { "-" .. ns.Reagents.Coins(-v), 1, 0.4, 0.4 }
end

-- the Farm tab's column, as on the map's list: a click sorts, again the
-- other way; numbers start high, names at A
local farmSort = {}
local function FillFarm()
	local R = ns.Reagents
	local list = R and R.FarmList and R.FarmList(RA.db.itemProf) or {}
	if R and R.SortItems then R.SortItems(list, farmSort.key, farmSort.desc) end
	FillItems("farm", FARM_KEYS, { name = L.FCOL_REAGENT, price = L.FCOL_PRICE, trend = L.FCOL_TREND,
		have = L.SCOL_HAVE, mobs = L.FCOL_MOBS }, list, function(e)
		return { price = Money(e.price), trend = R.TrendText(e.trend), have = e.have > 0 and tostring(e.have) or "",
			mobs = #e.mobs > 0 and tostring(#e.mobs) or "" }
	end, function(e) R.Go(e.item) end, { key = farmSort.key, set = function(key)
		if farmSort.key == key then farmSort.desc = not farmSort.desc
		else farmSort.key, farmSort.desc = key, key ~= "name" end
		UI.Refresh()
	end })
end

local function FillCraft()
	local R = ns.Reagents
	local list = R and R.CraftList and R.CraftList(RA.db.itemProf) or {}
	FillItems("craft", CRAFT_KEYS, { name = L.RCOL_RECIPE, cost = L.CCOL_COST, sale = L.CCOL_SALE,
		profit = L.CCOL_PROFIT, trend = L.FCOL_TREND, have = L.SCOL_HAVE }, list, function(e)
		return { cost = Money(e.cost), sale = Money(e.sale), profit = Gain(e.profit), trend = R.TrendText(e.trend),
			have = (e.have or 0) > 0 and tostring(e.have) or "" }
	end)
end

local function ChooseRecipe(spell, isDrop)
	chosenRecipe, chosenDrop = spell, isDrop and true or false
	for _, row in ipairs(main.rows) do
		row.sel:SetShown(row:IsShown() and type(row.rec) == "table" and spell ~= nil and row.rec.spell == spell
			and (row.isDrop or false) == chosenDrop or false)
	end
	FillRecipeList()
end

-- The window beside opens only on a click on a row (user, 2026-12-24: it came
-- up by itself in Recipes and in Zones). Nothing chosen: it is closed, and no
-- refresh opens it. So on opening, on another tab or profession, on its cross.
local function Unchoose()
	selected, chosenRecipe, chosenDrop = nil, nil, false
	if list then list:Hide() end
	for _, row in ipairs(main and main.rows or {}) do if row.sel then row.sel:Hide() end end
end

-- ------------------------------------------------------------ parts that scroll
-- The Recipes tab's parts (Trainer, Recipe, Quest, Drop) show PART_ROWS rows at
-- most; the wheel over one moves its rows, at its end the window (user,
-- 2026-12-21). The ranks over the zones table: BOX_ROWS.
local PART_ROWS, PART_STEP, BOX_ROWS = 10, 3, 5
local partOff, partsByKey, lastFill = {}, {}, nil
local PartWheel -- below FillRecipes

-- A part of count rows from y = top, most of them shown at once.
local function NewPart(key, count, top, most)
	local over = math.max(0, count - most)
	local off = math.min(math.max(partOff[key] or 0, 0), over)
	partOff[key] = off
	local pt = { key = key, count = count, off = off, over = over, top = top, most = most }
	partsByKey[key] = pt
	return pt
end
local function Shown(pt, k) return k > pt.off and k <= pt.off + pt.most end
local function RowY(pt, k) return pt.top + (Shown(pt, k) and (k - pt.off - 1) or 0) * ROW_H end
local function Wheel(pt, row)
	if pt.over == 0 then return end
	row:EnableMouseWheel(true)
	row:SetScript("OnMouseWheel", function(_, delta) PartWheel(pt.key, delta) end)
end
local function AddRow(pt, row, k)
	row.out = not Shown(pt, k)
	Wheel(pt, row)
end
local function Bottom(pt) return pt.top + math.min(pt.count, pt.most) * ROW_H end

-- A thin bar at a part's right edge: where its rows shown stand among all.
-- owner: whose content the rows are on (the window, the zones view's box).
local function PartBars(parts, owner)
	owner.partBars = owner.partBars or {}
	local used = 0
	for _, pt in ipairs(parts) do
		if pt.over > 0 then
			used = used + 1
			local bar = owner.partBars[used]
			if not bar then
				bar = CreateFrame("Frame", nil, owner.content)
				bar:SetWidth(4)
				bar.track = bar:CreateTexture(nil, "OVERLAY")
				bar.track:SetAllPoints()
				bar.track:SetColorTexture(0, 0, 0, 0.45)
				bar.thumb = bar:CreateTexture(nil, "OVERLAY", nil, 1)
				bar.thumb:SetColorTexture(1, 0.82, 0, 0.7)
				owner.partBars[used] = bar
			end
			bar:SetFrameLevel(owner.content:GetFrameLevel() + 20) -- over the rows
			local h = pt.most * ROW_H
			bar:ClearAllPoints()
			bar:SetPoint("TOPRIGHT", owner.content, "TOPRIGHT", -1, -pt.top)
			bar:SetHeight(h)
			local th = math.max(10, math.floor(h * pt.most / pt.count))
			local ty = math.floor((h - th) * pt.off / pt.over)
			bar.thumb:ClearAllPoints()
			bar.thumb:SetPoint("TOPLEFT", 0, -ty)
			bar.thumb:SetPoint("TOPRIGHT", 0, -ty)
			bar.thumb:SetHeight(th)
			bar:Show()
		end
	end
	for i = used + 1, #owner.partBars do owner.partBars[i]:Hide() end
end

-- The profession's ranks still ahead: a head, then a row for each one who
-- gives it, the nearest first: the zone, where there and how far (user,
-- 2026-12-13). make(i, y, h, stripe, band) gives a row; in both views.
-- fold: the Recipes tab's part, its head folds it on a click (user,
-- 2026-12-21: every part there), with how many recipes the trainer
-- teaches you now: "- Trainer (5 now)"; shown for those alone too.
-- Returns the last row's number, the y under it, the rows, the ranks, the part.
local function RankRows(make, prof, n, y, fold)
	local rows = {}
	local ranks = prof and RA.Ranks(prof) or {}
	local now = fold and RA.TrainerNow and RA.TrainerNow(prof) or 0
	if #ranks == 0 and now == 0 then return n, y, rows, ranks end
	n = n + 1
	local head = make(n, y, ROW_H + 2, false, "head")
	head.head = true
	local shut = fold and RA.db.rankShut
	local title = L.RHEAD_RANKS
	if fold then
		title = (shut and "+ " or "- ") .. (now > 0 and L.RHEAD_RANKS_N:format(now) or L.RHEAD_RANKS)
	end
	for key, word in pairs({ name = title, up = L.RCOL_UPTO, skill = L.RCOL_SKILL, from = L.RCOL_FROM,
		zone = L.COL_ZONE, where = L.LIST_COL_WHERE, dist = L.LIST_COL_DIST }) do
		Put(head, key, word, "GameFontNormal", 1, 0.82, 0)
	end
	if fold then
		head:SetScript("OnClick", function()
			RA.db.rankShut = not RA.db.rankShut
			UI.Refresh()
		end)
	end
	rows[#rows + 1] = head
	y = y + ROW_H + 2
	local lines = {}
	for _, rank in ipairs(shut and {} or ranks) do
		local sources = RA.RankSources(rank)
		for i = 1, math.max(1, #sources) do   -- nobody known: the rank alone
			lines[#lines + 1] = setmetatable({ where = sources[i] }, { __index = rank })
		end
	end
	local pt = NewPart((fold and "ranks:" or "box:") .. tostring(prof), #lines, y, fold and PART_ROWS or BOX_ROWS)
	Wheel(pt, head)
	for k, rank in ipairs(lines) do
		n = n + 1
		local row = make(n, RowY(pt, k), ROW_H, k % 2 == 0)
		AddRow(pt, row, k)
		local col = rank.capped and ORANGE or { 1, 1, 1 }
		Put(row, "name", rank.name, nil, col[1], col[2], col[3])
		Put(row, "up", rank.cap)
		Put(row, "skill", rank.recipe.skill or "")
		if rank.ready then row.cells.skill:SetTextColor(0.25, 1, 0.25) else row.cells.skill:SetTextColor(1, 0.25, 0.25) end
		Put(row, "from", RankWho(rank))
		local w = rank.where
		if w then
			if w.zone then Put(row, "zone", w.zone) end
			Put(row, "where", Coords(w.x, w.y))
			PutDist(row, "dist", w.yards, w.continent, true)
		end
		row:SetScript("OnEnter", function(self)
			RowTip(self)
			RankTip(GameTooltip, rank, prof)
			if w then GameTooltip:AddLine(L.RANK_CLICK, 0.5, 0.8, 1) end
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", GameTooltip_Hide)
		row:SetScript("OnClick", function() RankWaypoint(rank) end)
		rows[#rows + 1] = row
	end
	return n, Bottom(pt), rows, ranks, pt
end

-- The zones view: the ranks over the zones table, in a box of their own
-- (the table's heads stay fixed under it). Returns the box's height.
local FillRankBox
function FillRankBox(prof)
	local box = main.rankBox
	for _, bar in ipairs(box.partBars or {}) do bar:Hide() end
	local function make(i, y, h, stripe, band)
		local row = Row(box, i)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -y)
		row:SetPoint("RIGHT", box, "RIGHT")
		row:SetHeight(h)
		row.sel:Hide()
		row.zone, row.rec, row.recipe, row.isDrop, row.out = nil, nil, nil, nil, nil
		row:EnableMouseWheel(false)
		row:SetScript("OnMouseWheel", nil)
		row:SetScript("OnEnter", nil)
		row:SetScript("OnLeave", nil)
		row:SetScript("OnClick", nil)
		Reset(row)
		Shade(row, stripe, band)
		row:Show()
		return row
	end
	local n, y, rows, _, pt = RankRows(make, prof, 0, 0)
	HideRowsFrom(box, n + 1)
	if #rows == 0 then box:Hide() return 0 end
	Need((Fit(rows, RANK_KEYS)))
	Fit(rows, RANK_KEYS, innerW)
	for _, row in ipairs(rows) do
		if row.out then row:Hide() end
	end
	pt.again = function() FillRankBox(prof) end
	PartBars({ pt }, box)
	box:SetHeight(y)
	box:Show()
	return y + 8
end

local function FillRecipes(prof, drops, quests)
	UsePool("recipes")
	lastFill = { prof, drops, quests }
	local n, y = 0, 0
	local rankRows, recipeRows, dropRows, questRows = {}, {}, {}, {}
	-- Trainer, Recipe, Quest, Drop: at most PART_ROWS rows each, the rest
	-- scrolled to inside the part (user, 2026-12-21); the column widths go by all.
	local parts = {}
	local function Part(name, count, top)
		local pt = NewPart(tostring(prof) .. ":" .. name, count, top, PART_ROWS)
		parts[#parts + 1] = pt
		return pt
	end
	partsByKey = {}
	local ranks
	n, y, rankRows, ranks, parts[1] = RankRows(MainRow, prof, n, y, true)
	if #rankRows > 0 then y = y + 8 end
	local recipeShut = RA.db.recipeShut
	if #recipes > 0 then
		n = n + 1
		local head = HeadRow(n, y, { name = (recipeShut and "+ " or "- ") .. L.RHEAD_RECIPE_N:format(#recipes),
			skill = L.RCOL_SKILL, lvl = L.RCOL_LEVEL, cost = L.RCOL_COST,
			zone = L.RCOL_NEAREST_ZONE, vendors = L.RCOL_VENDORS, where = L.LIST_COL_WHERE, dist = L.RCOL_NEAREST })
		head:SetScript("OnClick", function()
			RA.db.recipeShut = not RA.db.recipeShut
			UI.Refresh()
		end)
		recipeRows[#recipeRows + 1] = head
		y = y + ROW_H + 2
	end
	local rp = Part("recipes", recipeShut and 0 or #recipes, y)
	if recipeRows[1] then Wheel(rp, recipeRows[1]) end
	for k, rec in ipairs(recipeShut and {} or recipes) do
		n = n + 1
		local row = MainRow(n, RowY(rp, k), ROW_H, k % 2 == 0)
		AddRow(rp, row, k)
		Icon(row, RA.RecipeIcon(rec), 4, 14)
		local col = RA.STATUS_COLOR[rec.status]
		Put(row, "name", rec.name, nil, col[1], col[2], col[3])
		Put(row, "skill", rec.recipe.skill or "", nil, col[1], col[2], col[3])
		PutLevel(row, "lvl", rec.recipe)
		PutCost(row, "cost", rec.recipe)
		Put(row, "vendors", rec.count)
		-- the nearest vendor's zone and place, on another continent too (user,
		-- 2026-12-13: "coordinates everywhere"); the zones come nearest first
		local nearZ = rec.zones and rec.zones[1]
		local nearV = rec.nearV or (nearZ and nearZ.vendors[1])
		if nearZ then Put(row, "zone", nearZ.name) end
		if nearV and nearV.x then Put(row, "where", Coords(nearV.x, nearV.y)) end
		PutDist(row, "dist", rec.yards, rec.continent, true)
		row.rec = rec
		row.recipe = rec
		row:SetScript("OnEnter", function(self)
			RecipeTip(self)
			if not self.rec.yards and self.rec.continent then
				GameTooltip:AddLine(L.ON_CONTINENT:format(self.rec.continent), 0.8, 0.8, 0.8)
			end
			GameTooltip:AddLine(L.RECIPE_CLICK, 0.5, 0.8, 1)
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", GameTooltip_Hide)
		row:SetScript("OnClick", function(self)
			if IsShiftKeyDown() then LinkRecipe(self.rec) return end
			ChooseRecipe(self.rec.spell)
		end)
		recipeRows[#recipeRows + 1] = row
	end
	y = Bottom(rp)
	local emptyY = y
	-- the recipes only a quest gives (user, 2026-12-21: they were nowhere),
	-- a part that folds as the drops; the quest and who gives it, where;
	-- a click puts a waypoint on the giver
	if quests and #quests > 0 then
		local shut = RA.db.questShut
		if #recipeRows > 0 or #rankRows > 0 then y = y + 8 end
		n = n + 1
		local head = HeadRow(n, y, { name = (shut and "+ " or "- ") .. L.RHEAD_QUEST:format(#quests),
			skill = L.RCOL_SKILL, lvl = L.RCOL_LEVEL, from = L.RCOL_FROM, zone = L.COL_ZONE,
			where = L.LIST_COL_WHERE, dist = L.LIST_COL_DIST })
		head:SetScript("OnClick", function()
			RA.db.questShut = not RA.db.questShut
			UI.Refresh()
		end)
		questRows[#questRows + 1] = head
		y = y + ROW_H + 2
		local qp = Part("quests", shut and 0 or #quests, y)
		Wheel(qp, head)
		for k, rec in ipairs(shut and {} or quests) do
			n = n + 1
			local row = MainRow(n, RowY(qp, k), ROW_H, k % 2 == 0)
			AddRow(qp, row, k)
			Icon(row, RA.RecipeIcon(rec), 4, 14)
			local col = RA.STATUS_COLOR[rec.status]
			Put(row, "name", rec.name, nil, col[1], col[2], col[3])
			Put(row, "skill", rec.recipe.skill or "", nil, col[1], col[2], col[3])
			-- the level you need: to take the quest, or to use what it makes
			local lvl = math.max(RA.UseLevel(rec.recipe) or 0, rec.level or 0)
			if lvl > 1 then
				local low = lvl > (UnitLevel("player") or 0)
				Put(row, "lvl", lvl, nil, low and 1 or 0.25, low and 0.25 or 1, 0.25)
			end
			Put(row, "from", RankWho({ kind = "quest", quest = rec.quest, where = rec.where }))
			local w = rec.where
			if w then
				if w.zone then Put(row, "zone", w.zone) end
				Put(row, "where", Coords(w.x, w.y))
				PutDist(row, "dist", w.yards, w.continent, true)
			end
			row.rec, row.recipe, row.isDrop = rec, rec, "quest"
			row:SetScript("OnEnter", function(self)
				RecipeTip(self)
				if self.rec.where then GameTooltip:AddLine(L.RANK_CLICK, 0.5, 0.8, 1) end
				GameTooltip:Show()
			end)
			row:SetScript("OnLeave", GameTooltip_Hide)
			row:SetScript("OnClick", function(self)
				if IsShiftKeyDown() then LinkRecipe(self.recipe) return end
				RankWaypoint(self.rec)
			end)
			questRows[#questRows + 1] = row
		end
		y = Bottom(qp)
	end
	-- the recipes that drop (from Questie, when it is installed), a part that
	-- folds at its head; a click on one shows beside the zones it drops in
	-- and their mobs, as a bought recipe shows its vendors (user, 2026-12-13)
	if drops and #drops > 0 then
		local shut = RA.db.dropShut
		if #recipeRows > 0 or #rankRows > 0 or #questRows > 0 then y = y + 8 end
		n = n + 1
		local head = HeadRow(n, y, { name = (shut and "+ " or "- ") .. L.RHEAD_DROP:format(#drops), skill = L.RCOL_SKILL,
			lvl = L.RCOL_LEVEL,
			mobs = L.RCOL_MOBS })
		head:SetScript("OnClick", function()
			RA.db.dropShut = not RA.db.dropShut
			UI.Refresh()
		end)
		dropRows[#dropRows + 1] = head
		y = y + ROW_H + 2
		local dp = Part("drops", shut and 0 or #drops, y)
		Wheel(dp, head)
		for k, rec in ipairs(shut and {} or drops) do
			n = n + 1
			local row = MainRow(n, RowY(dp, k), ROW_H, k % 2 == 0)
			AddRow(dp, row, k)
			Icon(row, RA.RecipeIcon(rec), 4, 14)
			local col = RA.STATUS_COLOR[rec.status]
			Put(row, "name", rec.name, nil, col[1], col[2], col[3])
			Put(row, "skill", rec.recipe.skill or "", nil, col[1], col[2], col[3])
			PutLevel(row, "lvl", rec.recipe)
			Put(row, "mobs", rec.mobs)
			row.rec, row.recipe, row.isDrop = rec, rec, true
			row:SetScript("OnEnter", function(self)
				RecipeTip(self)
				GameTooltip:AddLine(L.DROP_CLICK, 0.5, 0.8, 1)
				GameTooltip:Show()
			end)
			row:SetScript("OnLeave", GameTooltip_Hide)
			row:SetScript("OnClick", function(self)
				if IsShiftKeyDown() then LinkRecipe(self.recipe) return end
				ChooseRecipe(self.rec.spell, true)
			end)
			dropRows[#dropRows + 1] = row
		end
		y = Bottom(dp)
	end
	if #rankRows > 0 then Need((Fit(rankRows, RANK_KEYS))) Fit(rankRows, RANK_KEYS, innerW) end
	if #recipeRows > 0 then Need((Fit(recipeRows, RECIPE_KEYS))) Fit(recipeRows, RECIPE_KEYS, innerW) end
	if #dropRows > 0 then Need((Fit(dropRows, DROP_KEYS))) Fit(dropRows, DROP_KEYS, innerW) end
	if #questRows > 0 then Need((Fit(questRows, QUEST_KEYS))) Fit(questRows, QUEST_KEYS, innerW) end
	HideRowsFrom(main, n + 1)
	for i = 1, n do
		local row = main.rows[i]
		if row and row.out then row:Hide() end
	end
	PartBars(parts, main)
	main.content:SetHeight(math.max(1, y))
	main.empty:ClearAllPoints()
	main.empty:SetPoint("TOP", 0, -(TOP + emptyY + 16))
	main.empty:SetText(#ranks > 0 and L.TILE_NONE or L.NOTHING)
	main.empty:SetShown(#recipes == 0 and not (drops and #drops > 0) and not (quests and #quests > 0))
end

function PartWheel(key, delta)
	local pt = partsByKey[key]
	if not pt then return end
	local off = math.min(math.max(pt.off - delta * PART_STEP, 0), pt.over)
	if off == pt.off then
		-- at its end: the window goes on
		local sc = main.scroll
		local fn = sc and sc:GetScript("OnMouseWheel")
		if fn then
			fn(sc, delta)
		elseif sc then
			local range = sc:GetVerticalScrollRange() or 0
			sc:SetVerticalScroll(math.min(math.max(sc:GetVerticalScroll() - delta * 3 * ROW_H, 0), range))
		end
		return
	end
	partOff[key] = off
	if pt.again then pt.again() return end
	if not lastFill then return end
	FillRecipes(lastFill[1], lastFill[2], lastFill[3])
	for _, row in ipairs(main.rows) do
		row.sel:SetShown(row:IsShown() and type(row.rec) == "table" and chosenRecipe ~= nil and row.rec.spell == chosenRecipe
			and (row.isDrop or false) == chosenDrop or false)
	end
end

-- Beside: the chosen recipe, then by continent (yours first) each zone that
-- sells it (its levels, how far) and there its vendors (where each stands).
local FillDropList
function FillRecipeList()
	if not list then return end
	if chosenDrop then return FillDropList() end
	ListWords("vendor")
	local rec
	for _, r in ipairs(recipes) do if r.spell == chosenRecipe then rec = r break end end
	list.titleText:SetText(rec and rec.name or "")
	local n, y = 0, 0
	if rec then
		n = n + 1
		local head = NextRow(n, y, ROW_H, true)
		Icon(head, RA.RecipeIcon(rec), 4, 16)
		local col = RA.STATUS_COLOR[rec.status]
		head.span = true
		Put(head, "name", rec.name, "GameFontHighlightSmall", col[1], col[2], col[3])
		head.recipe = rec
		head:SetScript("OnEnter", RecipeTip)
		head:SetScript("OnLeave", GameTooltip_Hide)
		head:SetScript("OnClick", function(self) if IsShiftKeyDown() then LinkRecipe(self.recipe) end end)
		y = y + ROW_H
		-- by continent, each named once with its zones under it (user,
		-- 2026-12-13): yours first (its zones nearest first), then the others
		local groups, order = {}, {}
		local mine = RA.ContinentName and RA.PlayerZone() and RA.ContinentName(RA.PlayerZone())
		for _, z in ipairs(rec.zones) do
			local k = z.zone.continent or (z.yards and mine) or "?"
			if not groups[k] then
				groups[k] = { here = false, zones = {} }
				order[#order + 1] = k
			end
			if z.yards then groups[k].here = true end
			table.insert(groups[k].zones, z)
		end
		local at = {}
		for i, k in ipairs(order) do at[k] = i end
		table.sort(order, function(a, b)
			if groups[a].here ~= groups[b].here then return groups[a].here end
			return at[a] < at[b]
		end)
		for _, k in ipairs(order) do
			n = n + 1
			local cr = NextRow(n, y, ROW_H)
			cr.span = true
			Put(cr, "name", k ~= "?" and k or L.ELSEWHERE, "GameFontHighlightSmall", 0.55, 0.75, 1)
			y = y + ROW_H
			for _, z in ipairs(groups[k].zones) do
				local zone = z.zone
				n = n + 1
				local zr = NextRow(n, y, ROW_H)
				zr.indent = 18
				Put(zr, "name", zone.here and (zone.name .. "  |cff40ff40(" .. L.HERE .. ")|r") or zone.name, nil, 1, 1, 1)
				if zone.minLevel then Put(zr, "lvl", LevelText(zone), nil, LevelColor(zone)) end
				PutDist(zr, "dist", z.yards)
				y = y + ROW_H
				for _, v in ipairs(z.vendors) do
					n = n + 1
					VendorRow(n, y, v, zone.name, 30, zone.continent)
					y = y + ROW_H
				end
			end
		end
	end
	FitList(n, y)
	list:SetShown(rec ~= nil)
end


-- A dropped recipe's mobs on the map: where each spawns, every point, not
-- one (user, 2026-12-13: "an area, if Questie has an area"); the waypoint
-- at the nearest.
local function ShowMobs(title, mobs, map, x, y, name)
	local dots = {}
	for _, mob in ipairs(mobs) do
		local lv = mob.lo > 0 and (mob.lo == mob.hi and tostring(mob.lo) or (mob.lo .. "-" .. mob.hi)) or nil
		for _, p in ipairs(mob.spawns or {}) do dots[#dots + 1] = { p[1], p[2], p[3], mob.name, lv } end
	end
	if ns.ReagentMap and ns.ReagentMap.ShowDots then ns.ReagentMap.ShowDots(title, "drop", dots) end
	RA.Waypoint(map, x, y, name)
end

-- Beside, for a recipe that drops: by continent (yours first) the zones it
-- drops in (their levels, how many kinds of mob, how far), and under each
-- its mobs (levels, the chance where known, the nearest spawn).
function FillDropList()
	ListWords("drop")
	local rec
	for _, r in ipairs(dropRecs) do if r.spell == chosenRecipe then rec = r break end end
	list.titleText:SetText(rec and rec.name or "")
	local n, y = 0, 0
	if rec then
		n = n + 1
		local head = NextRow(n, y, ROW_H, true)
		Icon(head, RA.RecipeIcon(rec), 4, 16)
		local col = RA.STATUS_COLOR[rec.status]
		head.span = true
		Put(head, "name", rec.name, "GameFontHighlightSmall", col[1], col[2], col[3])
		head.recipe = rec
		head:SetScript("OnEnter", RecipeTip)
		head:SetScript("OnLeave", GameTooltip_Hide)
		head:SetScript("OnClick", function(self) if IsShiftKeyDown() then LinkRecipe(self.recipe) end end)
		y = y + ROW_H
		local groups, order = {}, {}
		local mine = RA.ContinentName and RA.PlayerZone() and RA.ContinentName(RA.PlayerZone())
		for _, zone in ipairs(RA.DropPlaces(rec.recipe.teach)) do
			local k = zone.continent or (zone.yards and mine) or "?"
			if not groups[k] then
				groups[k] = { here = false, zones = {} }
				order[#order + 1] = k
			end
			if zone.yards then groups[k].here = true end
			table.insert(groups[k].zones, zone)
		end
		local at = {}
		for i, k in ipairs(order) do at[k] = i end
		table.sort(order, function(a, b)
			if groups[a].here ~= groups[b].here then return groups[a].here end
			return at[a] < at[b]
		end)
		for _, k in ipairs(order) do
			n = n + 1
			local cr = NextRow(n, y, ROW_H)
			cr.span = true
			Put(cr, "name", k ~= "?" and k or L.ELSEWHERE, "GameFontHighlightSmall", 0.55, 0.75, 1)
			y = y + ROW_H
			for _, zone in ipairs(groups[k].zones) do
				n = n + 1
				local zr = NextRow(n, y, ROW_H)
				zr.indent = 18
				Put(zr, "name", zone.here and (zone.name .. "  |cff40ff40(" .. L.HERE .. ")|r") or zone.name, nil, 1, 1, 1)
				if zone.minLevel then Put(zr, "lvl", LevelText(zone), nil, LevelColor(zone)) end
				PutDist(zr, "dist", zone.yards)
				local first = zone.mobs[1]
				if first and first.map then
					zr:SetScript("OnClick", function()
						ShowMobs(rec.name, zone.mobs, first.map, first.x, first.y, first.name)
					end)
				end
				y = y + ROW_H
				for _, mob in ipairs(zone.mobs) do
					n = n + 1
					local mr = NextRow(n, y, ROW_H)
					mr.indent = 30
					local word = RANK_WORD[mob.rank]
					local name = word and (mob.name .. "  |cff999999(" .. L["MOB_" .. word] .. ")|r") or mob.name
					Put(mr, "name", name, "GameFontNormalSmall", 1, 0.45, 0.35)
					if mob.lo > 0 then
						Put(mr, "lvl", mob.lo == mob.hi and tostring(mob.lo) or (mob.lo .. "-" .. mob.hi), nil,
							MobLevelColor(mob.lo, mob.hi))
					else
						Put(mr, "lvl", "?", nil, 0.6, 0.6, 0.6)   -- QuestieDB has no level for it
					end
					if mob.rate then Put(mr, "rate", ns.Reagents.Percent(mob.rate)) end
					if mob.yards then Put(mr, "where", Coords(mob.x, mob.y)) end
					PutDist(mr, "dist", mob.yards)
					if mob.map then
						mr:SetScript("OnClick", function() ShowMobs(rec.name, { mob }, mob.map, mob.x, mob.y, mob.name) end)
					end
					y = y + ROW_H
				end
			end
		end
	end
	FitList(n, y)
	list:SetShown(rec ~= nil)
end

-- ------------------------------------------------------------ profession tiles
-- Your professions as tiles above the table (user, 2026-12-13): the first
-- row your main ones (two at most), the second the three secondary ones.
-- Each: icon, name, your skill, how many recipes to learn now (green) and
-- later (red). A click shows only that profession in the table and the
-- list; a click on the chosen one shows all of them again.
local SECONDARY = { 185, 129, 356 }   -- Cooking, First Aid, Fishing
local IS_SECONDARY = { [185] = true, [129] = true, [356] = true }
-- the name and skill above a thin line, what you can learn under it (user,
-- 2026-12-13: the counts under the main things, the tiles narrower)
local TILE_H, TILE_GAP = 54, 6
local TILES_TOP = 58
local tiles = {}

-- recipes to learn now / later by profession, each recipe once
local function TileStats(all)
	local stats, seen = {}, {}
	for _, zone in ipairs(all) do
		for _, v in ipairs(zone.vendors) do
			for _, r in ipairs(v.recipes) do
				if not seen[r.spell] and r.status ~= "known" then
					seen[r.spell] = true
					local s = stats[r.prof] or { now = 0, later = 0 }
					stats[r.prof] = s
					if r.status == "now" then s.now = s.now + 1 else s.later = s.later + 1 end
				end
			end
		end
	end
	return stats
end

-- Can the tile be chosen: recipes to buy, or a rank to learn, in every view
-- (user, 2026-12-13: Herbalism and Fishing were grey in Zones, though
-- Journeyman and Expert are still to learn there)
local function TileLive(prof, stats)
	if not prof then return false end
	-- Farm: your gathering professions; Craft: the others you have
	if ITEM_VIEW[View()] then
		return RA.Skills()[prof] ~= nil and (GATHERING[prof] or false) == (View() == "farm")
	end
	local s = stats[prof]
	if s and s.now + s.later > 0 then return true end
	return RA.NextRank(prof) ~= nil
end

-- your main professions, by name, two at most
local function Primaries()
	local out = {}
	for id in pairs(RA.Skills()) do
		if not IS_SECONDARY[id] then out[#out + 1] = id end
	end
	table.sort(out, function(a, b) return RA.ProfessionName(a) < RA.ProfessionName(b) end)
	while #out > 2 do table.remove(out) end
	return out
end

local function TileTip(self)
	GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
	local skill = self.prof and RA.Skills()[self.prof]
	GameTooltip:AddLine(self.prof and RA.ProfessionName(self.prof) or L.PROF_NONE, 1, 0.82, 0)
	if self.prof then
		GameTooltip:AddLine(skill and L.PROF_SKILL:format(skill.rank, skill.maxRank) or L.PROF_NONE, 0.8, 0.8, 0.8)
		local s = self.stats
		if s and (s.now + s.later) > 0 then
			-- what the numbers count, said (user, 2026-12-13: "4 — of what?")
			if s.now > 0 then
				GameTooltip:AddLine(s.now == 1 and L.TILE_NOW_1 or L.TILE_NOW:format(s.now), 0.25, 1, 0.25, true)
			end
			if s.later > 0 then
				GameTooltip:AddLine(s.later == 1 and L.TILE_LATER_1 or L.TILE_LATER:format(s.later), 1, 0.25, 0.25, true)
			end
		else
			GameTooltip:AddLine(L.TILE_NONE, 0.6, 0.6, 0.6)
		end
		if self.rank then
			GameTooltip:AddLine(" ")
			RankTip(GameTooltip, self.rank, self.prof)
		end
		if self.live and not (View() == "recipes" and RA.db.prof == self.prof) then
			local all = View() == "zones" and RA.db.prof == self.prof
			GameTooltip:AddLine(all and L.TILE_CLICK_ALL or L.TILE_CLICK, 0.5, 0.8, 1, true)
		end
	end
	GameTooltip:Show()
end

local function Tile(i)
	local t = tiles[i]
	if t then return t end
	t = CreateFrame("Button", nil, main)
	t:SetHeight(TILE_H)
	local bg = t:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0, 0, 0, 0.35)
	t.bg = bg
	local edge = t:CreateTexture(nil, "BORDER")
	edge:SetPoint("TOPLEFT", -1, 1)
	edge:SetPoint("BOTTOMRIGHT", 1, -1)
	edge:SetColorTexture(0.6, 0.45, 0.15, 0.5)
	t.edge = edge
	bg:SetDrawLayer("BORDER", 1)
	local hl = t:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.08)
	t.hl = hl
	t.icon = t:CreateTexture(nil, "ARTWORK")
	t.icon:SetSize(26, 26)
	t.icon:SetPoint("TOPLEFT", 5, -5)
	t.name = Font(t, "GameFontNormal")
	t.name:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 7, 0)
	t.skill = Font(t, "GameFontHighlightSmall", 0.75, 0.75, 0.75)
	t.skill:SetPoint("BOTTOMLEFT", t.icon, "BOTTOMRIGHT", 7, 0)
	t.name:SetPoint("RIGHT", -6, 0)
	local line = t:CreateTexture(nil, "ARTWORK")
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", 6, -36)
	line:SetPoint("TOPRIGHT", -6, -36)
	line:SetColorTexture(0.6, 0.45, 0.15, 0.6)
	t.line = line
	-- the counts said with their words (user, 2026-12-13: two bare numbers
	-- "look like random numbers")
	-- now always on the left, later always at the same place right of it,
	-- also when one of them is not there (user, 2026-12-13)
	t.count = Font(t, "GameFontHighlightSmall")
	t.count:SetPoint("BOTTOMLEFT", 8, 5)
	t.count2 = Font(t, "GameFontHighlightSmall")
	t.count2:SetPoint("BOTTOMLEFT", 62, 5)
	t:SetScript("OnEnter", TileTip)
	t:SetScript("OnLeave", GameTooltip_Hide)
	t:SetScript("OnClick", function(self)
		if not (self.prof and self.live) then return end
		Unchoose()
		if View() == "recipes" then RA.db.prof = self.prof
		elseif ITEM_VIEW[View()] then RA.db.itemProf = (RA.db.itemProf ~= self.prof) and self.prof or nil
		else RA.db.prof = (RA.db.prof ~= self.prof) and self.prof or nil end
		UI.Refresh()
		if GameTooltip:GetOwner() == self then TileTip(self) end
	end)
	tiles[i] = t
	return t
end

-- All in one row, the main professions first (user, 2026-12-13: "not these
-- stretched sausages, all five in one row"); each no narrower than this.
local TILE_MIN = 104
local function FillTiles(stats)
	local skills = RA.Skills()
	local ids = {}
	for _, id in ipairs(Primaries()) do ids[#ids + 1] = id end
	if #ids == 0 then ids[1] = false end   -- no main profession: one empty tile
	for _, id in ipairs(SECONDARY) do ids[#ids + 1] = id end
	Need(#ids * TILE_MIN + TILE_GAP * (#ids - 1))
	local width = innerW
	local rows = { ids }
	local i = 0
	for r, ids in ipairs(rows) do
		local n = #ids
		local w = (width - TILE_GAP * (n - 1)) / n
		for k, prof in ipairs(ids) do
			i = i + 1
			local t = Tile(i)
			t:ClearAllPoints()
			t:SetPoint("TOPLEFT", 20 + (k - 1) * (w + TILE_GAP), -(TILES_TOP + (r - 1) * (TILE_H + TILE_GAP)))
			t:SetWidth(w)
			t.prof = prof or nil
			local s = prof and stats[prof] or { now = 0, later = 0 }
			t.stats = s
			local skill = prof and skills[prof]
			local chosen = prof and Chosen() == prof
			t.icon:SetTexture(prof and RA.ProfessionIcon(prof) or nil)
			t.icon:SetShown(prof and true or false)
			t.name:SetText(prof and RA.ProfessionName(prof) or L.PROF_NONE)
			t.skill:SetText(skill and ("%d / %d"):format(skill.rank, skill.maxRank) or (prof and L.PROF_NONE or ""))
			local rank = prof and RA.NextRank(prof)
			t.rank = rank
			if rank and rank.capped then t.skill:SetTextColor(ORANGE[1], ORANGE[2], ORANGE[3])
			else t.skill:SetTextColor(0.75, 0.75, 0.75) end
			local function said(n, color, word)
				return n > 0 and (color .. n .. "|r |cff999999" .. word:lower() .. "|r") or ""
			end
			local now, later = said(s.now, "|cff40ff40", L.COL_NOW), said(s.later, "|cffff4040", L.COL_LATER)
			t.count:SetText(now)
			t.count2:SetText(later)
			-- nothing to learn: no line either, the name and skill in the
			-- tile's middle (user, 2026-12-13)
			local any = now ~= "" or later ~= ""
			t.line:SetShown(any)
			-- the icon with its two lines in the tile's middle, and the counts'
			-- pair too: now and later at the same places in every tile, as
			-- the tiles are as wide (user, 2026-12-13: "centre the texts")
			local function TW(fs)
				local v = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
				return tonumber(v) or 0
			end
			local avail = w - 12
			local block = math.min(avail, 26 + 7 + math.max(TW(t.name), TW(t.skill)))
			local x = 6 + math.floor((avail - block) / 2)
			t.icon:ClearAllPoints()
			if any then t.icon:SetPoint("TOPLEFT", x, -5) else t.icon:SetPoint("LEFT", x, 0) end
			local PAIR, LATER_AT = 110, 54
			local cx = math.max(6, math.floor((w - PAIR) / 2))
			t.count:ClearAllPoints()
			t.count:SetPoint("BOTTOMLEFT", cx, 5)
			t.count2:ClearAllPoints()
			t.count2:SetPoint("BOTTOMLEFT", cx + LATER_AT, 5)
			-- no recipe to buy: a dim tile that takes no click (user, 2026-12-13:
			-- "an empty list makes no sense"); its tooltip still tells the rank
			local live = TileLive(prof, stats)
			t.live = live
			t.hl:SetShown(live)
			t:SetAlpha(live and 1 or 0.45)
			t.name:SetTextColor(1, chosen and 1 or 0.82, chosen and 1 or 0)
			-- the chosen one dark with a gold edge, its words readable (user,
			-- 2026-12-13: a gold fill made them unreadable)
			if chosen then
				t.bg:SetColorTexture(0.06, 0.05, 0.02, 0.9)
				t.edge:SetColorTexture(1, 0.82, 0, 1)
			else
				t.bg:SetColorTexture(0, 0, 0, 0.35)
				t.edge:SetColorTexture(0.6, 0.45, 0.15, 0.5)
			end
			t:Show()
		end
	end
	for j = i + 1, #tiles do tiles[j]:Hide() end
end

-- The tables' width set to what they asked for (not narrower than the
-- window was made, nor wider than the screen leaves beside the list):
-- true when it changed.
local function Widen(need)
	local most = (UIParent and UIParent:GetWidth() or 1600) - ((list and list:GetWidth()) or LIST_W) - 120
	local w = math.floor(math.max(MAIN_W - 40, math.min(need, math.max(MAIN_W - 40, most))) + 0.5)
	if w == innerW then return false end
	innerW = w
	main:SetWidth(w + 40)
	main.headBand:SetWidth(w)
	main.rankBox:SetWidth(w)
	return true
end

-- The width is the widest of every profession's tables in both views, so
-- it does not jump from tile to tile (user, 2026-12-13): measured when the
-- window opens and when the data changes; measuring fills the tables only.
local RefreshOnce
local measured, measuring, widest = false, false, 0
local gen, statsFor, statsNow = 0, nil, nil   -- gen: one more at each change of the data
local function MeasureAll()
	local keepProf, keepView = RA.db.prof, RA.db.view
	measuring = true
	needW = 0
	local profs = {}
	for _, id in ipairs(Primaries()) do profs[#profs + 1] = id end
	for _, id in ipairs(SECONDARY) do profs[#profs + 1] = id end
	for _, view in ipairs({ "recipes", "zones" }) do
		RA.db.view = view
		for _, id in ipairs(profs) do
			RA.db.prof = id
			pcall(RefreshOnce)
		end
		if view == "zones" then RA.db.prof = nil pcall(RefreshOnce) end
	end
	for _, view in ipairs({ "farm", "craft" }) do
		RA.db.view = view
		pcall(RefreshOnce)
	end
	measuring = false
	RA.db.prof, RA.db.view = keepProf, keepView
	widest = needW
end

local perf   -- "/recipes perf": each refresh's time and memory, in the chat
function UI.Refresh()
	if not (main and main:IsShown()) then return end
	local t0, m0 = perf and debugprofilestop(), perf and collectgarbage("count")
	UI.RefreshNow()
	if perf then
		print(("|cffffd100Professions Assistant|r refresh %.1f ms, %.0f KB"):format(debugprofilestop() - t0,
			collectgarbage("count") - m0))
	end
end
function UI.TogglePerf() perf = not perf return perf end
function UI.RefreshNow()
	if not measured then
		measured = true
		MeasureAll()
	end
	needW = 0
	RefreshOnce()
	-- grown or shrunk: once more, everything laid out at the new width
	if Widen(math.max(needW, widest)) then
		needW = 0
		RefreshOnce()
	end
end
function UI.Remeasure() measured = false end

function RefreshOnce()
	if not (main and main:IsShown()) then return end
	local opts, none = Options()
	local view = View()
	for k, tab in pairs(main.tabs) do tab:SetOn(k == view) end
	UI.ListHead(view)
	main.headBand:SetShown(view == "zones")
	local boxH = view == "zones" and FillRankBox(RA.db.prof) or 0
	if view ~= "zones" then main.rankBox:Hide() end
	main.headBand:ClearAllPoints()
	main.headBand:SetPoint("TOPLEFT", 10, -TOP - boxH + 1)
	main.scroll:SetPoint("TOPLEFT", 10, -(view == "zones" and TOP + boxH + 22 or TOP))
	-- the tiles count every profession's recipes, learned or not: counted
	-- again only when the data or the search changed, not on each move
	local statsKey = gen .. "|" .. (opts.search or "")
	if statsKey ~= statsFor then
		statsFor = statsKey
		statsNow = TileStats(RA.BuildZones({ all = true, hideKnown = true, search = opts.search }))
	end
	local stats = statsNow
	local s = RA.db.prof and stats[RA.db.prof]
	if not ITEM_VIEW[view] and RA.db.prof and not TileLive(RA.db.prof, stats) then RA.db.prof = nil end
	if ITEM_VIEW[view] and RA.db.itemProf and not TileLive(RA.db.itemProf, stats) then RA.db.itemProf = nil end
	-- the recipes view always shows one profession: the first with recipes
	if view == "recipes" and not RA.db.prof then
		local order = {}
		for _, id in ipairs(Primaries()) do order[#order + 1] = id end
		for _, id in ipairs(SECONDARY) do order[#order + 1] = id end
		for _, id in ipairs(order) do
			local st = stats[id]
			if st and st.now + st.later > 0 then RA.db.prof = id break end
		end
		if not RA.db.prof then
			for _, id in ipairs(order) do if TileLive(id, stats) then RA.db.prof = id break end end
		end
	end
	FillTiles(stats)
	if view == "farm" or view == "craft" then
		if list then list:Hide() end
		if view == "farm" then FillFarm() else FillCraft() end
		return
	end
	local prof = RA.db.prof
	if view == "recipes" then
		zones = prof and RA.BuildZones({ all = opts.all or not RA.Skills()[prof], hideKnown = opts.hideKnown,
			search = opts.search, prof = prof }) or {}
		recipes = RA.RecipesFrom(zones)
		local drops = prof and RA.DropRecipes({ prof = prof, hideKnown = opts.hideKnown, search = opts.search })
		dropRecs = drops or {}
		local quests = prof and RA.QuestRecipes({ prof = prof, hideKnown = opts.hideKnown, search = opts.search })
		FillRecipes(prof, drops, quests)
		if measuring then return end
		-- the one you clicked no longer listed: none
		local found
		for _, r in ipairs(chosenDrop and dropRecs or recipes) do
			if r.spell == chosenRecipe then found = true end
		end
		if not found then chosenRecipe, chosenDrop = nil, false end
		ChooseRecipe(chosenRecipe, chosenDrop)
		if ns.Pins then ns.Pins.Refresh() end
		return
	end
	if prof then
		local one = { all = opts.all or not RA.Skills()[prof], hideKnown = opts.hideKnown,
			search = opts.search, prof = prof }
		zones = RA.BuildZones(one)
	else
		zones = RA.BuildZones(opts)
	end
	SortZones()
	FillTable()
	if measuring then return end
	local found
	for _, z in ipairs(zones) do if z.map == selected then found = true break end end
	if not found then selected = nil end
	Select(selected)
	if ns.Pins then ns.Pins.Refresh() end
end

-- The list's column names: by zone (vendor, recipe / skill / where) or by
-- recipe (vendor / the zone's level / where).
function UI.ListHead(view)
	byRecipe = view == "recipes"
	ListWords(byRecipe and "vendor" or "zone")
end

-- ------------------------------------------------------------ options, from here and the Options page
local optionListeners = {}
function UI.OnOption(fn) optionListeners[#optionListeners + 1] = fn end

function UI.SetOption(key, value)
	RA.db[key] = value
	for _, fn in ipairs(optionListeners) do fn(key, value) end
	if key == "mapPins" then
		if ns.Pins then ns.Pins.Refresh() end
	elseif key ~= "hideMinimap" then
		UI.Refresh()
	end
end

function UI.ResetPosition()
	RA.db.pos = nil
	if main then
		main:ClearAllPoints()
		main:SetPoint("CENTER", -LIST_W / 2, 40)
	end
end

-- ------------------------------------------------------------ building
local function Build()
	main = Window("RecipeAssistantFrame", MAIN_W, MAIN_H, true)
	main.titleText:SetText(RA.TITLE)
	Movable(main)
	local pos = RA.db.pos
	if type(pos) == "table" then main:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
	else main:SetPoint("CENTER", -LIST_W / 2, 40) end
	tinsert(UISpecialFrames, "RecipeAssistantFrame")

	-- the gear: the Options page
	-- the brown cogwheel, as Quest Assistant's (user, 2026-12-13: not the
	-- yellow one)
	local gear = CreateFrame("Button", nil, main)
	gear:SetSize(16, 16)
	gear:SetPoint("TOPRIGHT", -13, -31)
	local gi = gear:CreateTexture(nil, "ARTWORK")
	gi:SetAllPoints(gear)
	if not (gi.SetAtlas and pcall(gi.SetAtlas, gi, "OptionsIcon-Brown", false)) then
		gi:SetTexture("Interface\\Buttons\\UI-OptionsButton")
	end
	gi:SetAlpha(0.8)
	gear:SetScript("OnClick", function() if ns.Options then ns.Options.Open() end end)
	gear:SetScript("OnEnter", function(self)
		gi:SetAlpha(1)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(SETTINGS or "Settings", 1, 1, 1)
		GameTooltip:Show()
	end)
	gear:SetScript("OnLeave", function() gi:SetAlpha(0.8) GameTooltip:Hide() end)

	-- no subtitle, no boxes here: the boxes are on the Options page, and
	-- they ran into the tabs (user, 2026-12-13)

	local ok, search = pcall(CreateFrame, "EditBox", nil, main, "SearchBoxTemplate")
	if not ok then search = CreateFrame("EditBox", nil, main, "InputBoxTemplate") end
	search:SetHeight(20)
	search:SetPoint("TOPLEFT", 20, -112)
	search:SetPoint("RIGHT", -16, 0)
	search:SetAutoFocus(false)
	search:HookScript("OnTextChanged", function() UI.Refresh() end)
	search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	main.search = search

	-- the zones table's heads, on their band: click to sort
	local band = CreateFrame("Frame", nil, main)
	band:SetSize(MAIN_W - 40, 20)
	band:SetPoint("TOPLEFT", 10, -TOP + 1)
	local bandBg = band:CreateTexture(nil, "BACKGROUND")
	bandBg:SetAllPoints()
	bandBg:SetColorTexture(unpack(HEAD_BG))
	main.headBand = band
	-- the ranks over the zones table (FillRankBox)
	local rankBox = CreateFrame("Frame", nil, main)
	rankBox:SetSize(MAIN_W - 40, 1)
	rankBox:SetPoint("TOPLEFT", 10, -TOP + 1)
	rankBox.content, rankBox.rows = rankBox, {}
	rankBox:Hide()
	main.rankBox = rankBox
	main.heads = {}
	for _, col in ipairs(COLUMNS) do
		local head = CreateFrame("Button", nil, band)
		head:SetHeight(20)
		local fs = Font(head, "GameFontNormal")
		fs:SetPoint("LEFT", PAD, 0)
		fs:SetText(col.title)
		head.fs = fs
		main.heads[col.key] = head
		local hl = head:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetColorTexture(1, 1, 1, 0.08)
		head:SetScript("OnClick", function()
			local s = sortBy
			if s.key == col.key then s.desc = not s.desc
			else s.key, s.desc = col.key, (col.key ~= "zone" and col.key ~= "dist" and col.key ~= "level") end
			UI.Refresh()
		end)
		head:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(col.title, 1, 0.82, 0)
			if col.tip then GameTooltip:AddLine(col.tip, 1, 1, 1, true) end
			GameTooltip:AddLine(L.SORT_TIP, 0.5, 0.8, 1, true)
			GameTooltip:Show()
		end)
		head:SetScript("OnLeave", GameTooltip_Hide)
	end

	-- the tabs: the game's own red buttons, the chosen one held down, in the
	-- middle (user, 2026-12-13: the same as Quest Assistant's Zones,
	-- Dungeons, in the game's style, centred).
	-- In two pairs (user, 2026-12-20: easy to mix up): "Learn" before
	-- Recipes, Zones (which recipes, where to buy them), "Earn" before Farm,
	-- Craft (what is worth gathering or making for gold), a line between.
	main.tabs = {}
	local TAB_W, TAB_H = 84, 22
	local GROUP_GAP, CAP_GAP = 24, 6
	local GROUPS = {
		{ L.TABS_LEARN, { { "recipes", L.TAB_RECIPES }, { "zones", L.TAB_ZONES } } },
		{ L.TABS_EARN, { { "farm", L.TAB_FARM }, { "craft", L.TAB_CRAFT } } },
	}
	local caps, tabsW = {}, 0
	for gi, g in ipairs(GROUPS) do
		local cap = Font(main, "GameFontNormal")
		cap:SetText(g[1])
		caps[gi] = cap
		tabsW = tabsW + (gi > 1 and GROUP_GAP or 0) + math.ceil(cap:GetStringWidth()) + CAP_GAP
			+ #g[2] * TAB_W + (#g[2] - 1) * 2
	end
	local x = -math.floor(tabsW / 2)
	for gi, g in ipairs(GROUPS) do
		if gi > 1 then
			local line = main:CreateTexture(nil, "ARTWORK")
			line:SetColorTexture(1, 0.82, 0, 0.35)
			line:SetSize(1, TAB_H)
			line:SetPoint("TOPLEFT", main, "TOP", x + math.floor(GROUP_GAP / 2), -28)
			x = x + GROUP_GAP
		end
		local cap = caps[gi]
		cap:SetPoint("LEFT", main, "TOP", x, -28 - TAB_H / 2)
		x = x + math.ceil(cap:GetStringWidth()) + CAP_GAP
		for ti, t in ipairs(g[2]) do
			local tab = CreateFrame("Button", nil, main, "UIPanelButtonTemplate")
			tab:SetSize(TAB_W, TAB_H)
			tab:SetText(t[2])
			tab:SetPoint("TOPLEFT", main, "TOP", x, -28)
			x = x + TAB_W + (ti < #g[2] and 2 or 0)
			local fs = tab:GetFontString()
			function tab.SetOn(_, on)
				tab:SetButtonState(on and "PUSHED" or "NORMAL", on)
				if fs then fs:SetTextColor(1, on and 1 or 0.82, on and 1 or 0) end
			end
			tab:SetScript("OnClick", function()
				Unchoose()
				RA.db.view = t[1]
				UI.Refresh()
			end)
			main.tabs[t[1]] = tab
		end
	end

	ScrollArea(main, TOP + 22, 12)
	main.pools = { zones = main.rows, recipes = {}, farm = {}, craft = {} }
	local empty = Font(main, "GameFontDisable")
	empty:SetPoint("TOP", 0, -TOP - 40)
	empty:SetText(L.NOTHING)
	empty:Hide()
	main.empty = empty

	list = Window("RecipeAssistantList", LIST_W, MAIN_H, false)
	list:SetPoint("TOPLEFT", main, "TOPRIGHT", -2, 0)
	list:SetFrameStrata("HIGH")
	list:EnableMouse(true)
	local lh = CreateFrame("Frame", nil, list)
	lh:SetSize(LIST_W - 40, LIST_HEAD)
	lh:SetPoint("TOPLEFT", 10, -28)
	local lhBg = lh:CreateTexture(nil, "BACKGROUND")
	lhBg:SetAllPoints()
	lhBg:SetColorTexture(unpack(HEAD_BG))
	lh.cells = {}
	list.headBand = lh
	ScrollArea(list, 28 + LIST_HEAD, 12)
	if list.CloseButton then list.CloseButton:SetScript("OnClick", Unchoose) end

	main:SetScript("OnShow", function()
		measured = false
		Unchoose()
		UI.Refresh()
	end)
	main:SetScript("OnHide", function() if list then list:Hide() end end)

	-- the distances as they were when opened: nothing counted anew by itself;
	-- opened again, they are again (user, 2026-12-13)
end

function UI.Toggle()
	if ns.turnedOff then ns.Options.Open() return end -- turned off: where to turn it on
	if not main then Build() end
	if main:IsShown() then main:Hide() else main:Show() end
end

-- the data changed (skills, recipes, zone): again, a moment later
local pending
RA.OnChange(function(event)
	-- an item's data come: the open window left as drawn; it is there when
	-- the window opens next (user, 2026-12-13: "show once, then hang still")
	if event == "GET_ITEM_INFO_RECEIVED" then return end
	if pending then return end
	pending = true
	C_Timer.After(0.3, function()
		pending = nil
		measured = false
		gen = gen + 1
		UI.Refresh()
		if ns.Pins then ns.Pins.Refresh() end
	end)
end)

function UI.IsShown() return main and main:IsShown() or false end

-- The key binding (Bindings.xml) calls this.
function RecipeAssistant_Toggle() UI.Toggle() end

-- "/recipes" or "/professions": the window; "/recipes options": the Options page.
SLASH_RECIPEASSISTANT1 = "/recipes"
SLASH_RECIPEASSISTANT2 = "/recipeassistant"
SLASH_RECIPEASSISTANT3 = "/professions"
SLASH_RECIPEASSISTANT4 = "/professionsassistant"
SlashCmdList.RECIPEASSISTANT = function(msg)
	msg = strtrim(msg or ""):lower()
	if (msg == "options" or msg == "config" or msg == "settings") and ns.Options then
		ns.Options.Open()
	elseif msg == "perf" then
		print("|cffffd100Professions Assistant|r perf " .. (UI.TogglePerf() and "on" or "off"))
	else
		UI.Toggle()
	end
end
