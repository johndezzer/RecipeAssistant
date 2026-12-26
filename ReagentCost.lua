-- Professions Assistant: prices in the profession window (user, 2026-12-26).
-- Right of the reagents a table, no borders (they were too much, user), what
-- each adds to the cost of a craft: one's price and that of all it takes (how
-- many, the game says beside its name: user, 2026-12-26), and at the foot the
-- sum. Priced by Auctionator's To Craft rule, whose line it replaces. No price
-- known (To Craft counts it as nothing): grey dashes. Under the name of what
-- is made: what a vendor pays for one, and the auction's prices, as the item's
-- tooltip has them; and when the auction house was last scanned. In the list
-- of recipes, at the right of each: what one craft costs, the same sum, or
-- what it brings (the Filter menu's choice); by the skill they need (sorted
-- from SkillFilter.lua, each time the game has built its list). Under a
-- recipe's reagents and a line: where to get it.
local _, ns = ...
local RA, L = ns.RA, ns.L

local CALLER = "ProfessionsAssistant"
local DASH = "|cff808080-|r"
local SMALL, HEAD = "GameFontHighlightSmall", "GameFontNormalSmall"

local function Api() return Auctionator and Auctionator.API and Auctionator.API.v1 end

-- Two digits of copper after silver, so that the coins stand under each other.
local function Money(copper)
	copper = math.floor(copper + 0.5)
	local U = Auctionator.Utilities
	if U and U.CreatePaddedMoneyString then return U.CreatePaddedMoneyString(copper) end
	return GetMoneyString(copper, true)
end

-- To Craft's rule (Auctionator, CraftingInfo): what a vendor asks, if one is
-- known to sell it, unless the auction is cheaper; else the auction's price.
local seen   -- while the list is sorted: each item's price asked for once
local function One(api, item)
	if seen and seen[item] ~= nil then return seen[item] or nil end
	local okV, vendor = pcall(api.GetVendorPriceByItemID, CALLER, item)
	local okA, auction = pcall(api.GetAuctionPriceByItemID, CALLER, item)
	vendor, auction = okV and vendor or nil, okA and auction or nil
	local price = vendor or auction
	if vendor and auction and vendor > auction then price = auction end
	if seen then seen[item] = price or false end
	return price
end

-- For a reagent's tooltip (Reagents.lua); nil: no price known, no Auctionator.
function RA.ReagentPrice(item)
	local api = Api()
	local price = api and One(api, item)
	return price and price > 0 and price or nil
end

-- Of several items that will do, the cheapest one's price; nil: none known.
local function Cheapest(api, schematic)
	local best
	for _, reagent in ipairs(schematic.reagents) do
		local price = reagent.itemID and One(api, reagent.itemID)
		if price and price > 0 and (not best or price < best) then best = price end
	end
	return best
end

-- A slot that takes any of several items: the one put in it, else the cheapest.
local function SlotPrice(api, slot, schematic)
	local put = slot.GetReagent and slot:GetReagent()
	if put and put.itemID then return One(api, put.itemID) end
	return Cheapest(api, schematic)
end

-- A table of texts, made as they are needed and used again: cell(row, column).
local function Cells(form)
	local all = {}
	local function Cell(row, column, font, text)
		local key = row * 10 + column
		local cell = all[key]
		if not cell then
			cell = form:CreateFontString(nil, "ARTWORK", font)
			cell:SetWordWrap(false)
			all[key] = cell
		end
		cell:SetTextScale(1)
		cell:SetText(text)
		cell:ClearAllPoints()
		cell:Show()
		return cell
	end
	return Cell, function() for _, cell in pairs(all) do cell:Hide() end end
end

-- The game puts up to four reagents under each other, more into two columns,
-- the second where this table goes: all in one column then (Arrange).
local ROWS = 4
local RIGHT = 321              -- the table's right edge, from a reagent row's left one
local NAME, NAME_W = 46, 108   -- a reagent's name in its row: from, and how wide the game has it
local PAD = 5                  -- from a column's edge to its text
local FOOT_H = 20
local OVER = 2.5               -- the game's reagent rows overlap by twice this
local BETWEEN = 16             -- between the table's two columns
local GAP = 8                  -- between the prices under the name
local PLACES = 3               -- where to get it: so many places,
local PLACE_H, UNDER = 17, 10  -- a row of them; over the line and under it
local BUTTON_H = 22            -- Auctionator's Search button, with the space over it

-- Auctionator's To Craft line: gone when the table says the sum, else as
-- Auctionator wrote it. Its Search button, there with the auction house open,
-- goes under the table's foot. No profit anywhere here, so its Profit
-- line is out too (user, 2026-12-26).
local written        -- its lines, as it wrote them, without Profit
local function Read(frame)
	local text, profit = frame.Total:GetText(), AUCTIONATOR_L_PROFIT_COLON
	if type(text) ~= "string" or type(profit) ~= "string" then return text end
	local lines = {}
	for line in text:gmatch("[^\n]+") do
		if line:sub(1, #profit) ~= profit then lines[#lines + 1] = line end
	end
	return table.concat(lines, "\n")
end
local summed         -- the table shown has the sum
local box            -- the table's frame
-- What the game has under the reagents, an enchantment's item: its frame.
local function Extra(form)
	local extra = form.OptionalReagents
	return extra and extra:IsShown() and extra or nil
end
local function ToCraft(frame)
	local words = AUCTIONATOR_L_TO_CRAFT_COLON
	if type(written) == "string" then
		local out = summed and type(words) == "string" and written:sub(1, #words) == words
		-- what else it says stays where it was, a line lower
		local rest = written:match("\n.*")
		frame.Total:SetText(out and (rest and " " .. rest or "") or written)
	end
	if frame.SearchButton then
		frame.SearchButton:ClearAllPoints()
		if summed then   -- the table can be longer than the game's rows
			frame.SearchButton:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", -21, -4)
		else
			frame.SearchButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 6)
		end
	end
end

local hooked
local function CraftFrame()
	local frame = AuctionatorCraftingInfoProfessionsFrame
	if not (frame and frame.Total and frame.UpdateTotal) then return end
	if not hooked then
		hooked = true
		written = Read(frame)
		hooksecurefunc(frame, "UpdateTotal", function()
			written = Read(frame)
			ToCraft(frame)
		end)
	end
	return frame
end

-- When Auctionator last scanned the whole auction house, as text; nil: never.
-- It keeps the time of each of its ways to scan.
local function LastScan()
	local saved, last = Auctionator.SavedState, 0
	for _, way in ipairs({ "TimeOfLastBrowseScan", "TimeOfLastReplicateScan", "TimeOfLastGetAllScan" }) do
		local at = type(saved) == "table" and saved[way]
		if type(at) == "number" then last = math.max(last, at) end
	end
	return last > 0 and date("%d %b %H:%M", last) or nil
end

local function Sum(form)
	local ok, cost = pcall(function()
		local schematic = C_TradeSkillUI.GetRecipeSchematic(form:GetRecipeInfo().recipeID, false, form:GetCurrentRecipeLevel())
		return Auctionator.CraftingInfo.CalculateCraftCost(schematic, form:GetTransaction())
	end)
	return ok and type(cost) == "number" and Money(cost) or nil
end

-- All the reagents in one column, the table right of them (user, 2026-12-26:
-- "the Silver Bar below the fourth"), and all of the page over its Track
-- Recipe: more than four rows are made smaller, down to MANY while all the
-- places to get it are to fit, down to LEAST for one of them.
local MANY, LEAST = 0.8, 0.6
local ROOM = 318               -- from the first row to Track Recipe, as a rule
local size = 1                 -- the rows'
local lowest                   -- the first column's last row
local free                     -- how high the places to get it can be, with their line
local sized = setmetatable({}, { __mode = "k" })
local function Arrange(form, slots)
	size, lowest, free = 1, nil, nil
	local info = form:GetRecipeInfo()
	local n = slots and #slots or 0
	if n == 0 or not info then return end
	local movable = Api() and not info.isRecraft and form.Reagents
		and not (form.salvageSlot and form.salvageSlot:IsShown())
	lowest = slots[movable and n or math.min(ROWS, n)]

	local track, from = form.TrackRecipeCheckbox, form.Reagents and form.Reagents:GetTop()
	local to = track and track:IsShown() and track:GetTop()
	local room = from and to and from - 20 - to or ROOM
	local extra, craft = Extra(form), AuctionatorCraftingInfoProfessionsFrame
	room = room - 2 * OVER - (extra and 20 + extra:GetHeight() or FOOT_H - OVER)
	if not extra and craft and craft.SearchButton and craft:IsShown() and craft.SearchButton:IsShown() then room = room - BUTTON_H end
	local pitch = slots[1]:GetHeight() - 2 * OVER
	if not movable then
		free = room - math.min(ROWS, n) * pitch
		return
	end

	local list = RA.WhereFrom(info.recipeID, PLACES)
	local places = list[1].zone and #list or 0
	local function For(count) return (room - 2 * UNDER - (1 + count) * PLACE_H) / (n * pitch) end
	size = math.min(1, math.max(For(places), n > ROWS and MANY or 1))
	size = math.max(LEAST, math.min(size, For(math.min(places, 1))))
	free = room - n * pitch * size
	for i, slot in ipairs(slots) do
		if not sized[slot] then   -- the game uses it again: as it was
			sized[slot] = true
			hooksecurefunc(slot, "Init", function(self)
				self:SetScale(1)
				self.Name:SetWidth(NAME_W)
			end)
		end
		slot:SetScale(size)
		slot:ClearAllPoints()
		slot:SetPoint("TOPLEFT", form.Reagents, "TOPLEFT", 1 / size, -20 / size - (i - 1) * pitch)
	end
	if form.OptionalReagents then
		form.OptionalReagents:ClearAllPoints()
		if n > ROWS or size < 1 then
			form.OptionalReagents:SetPoint("TOPLEFT", lowest, "BOTTOMLEFT", -1, -20)
		else   -- the game's own place
			form.OptionalReagents:SetPoint("TOPLEFT", form.Reagents, "BOTTOMLEFT", 0, -20)
		end
	end
end

-- Behind the page's tables, barely darker than it (user, 2026-12-26).
local SHADE = 0.05
local function Shade(frame)
	local shade = frame:CreateTexture(nil, "BACKGROUND")
	shade:SetColorTexture(0, 0, 0, SHADE)
	return shade
end
local function Rule(frame)   -- a thin line across
	local line = frame:CreateTexture(nil, "BORDER")
	line:SetColorTexture(0.5, 0.4, 0.22)
	PixelUtil.SetHeight(line, 1, 1)
	return line
end

local costCell, hideCosts
local function Box(form)
	box = CreateFrame("Frame", nil, form)
	box:Hide()
	costCell, hideCosts = Cells(box)
	Shade(box):SetAllPoints()
	local line = Rule(box)   -- over the sum
	line:SetPoint("BOTTOMLEFT", 0, FOOT_H)
	line:SetPoint("BOTTOMRIGHT", 0, FOOT_H)
end

local function Table(form)
	if not box then Box(form) end
	box:Hide()
	local api = Api()
	if not (api and form.reagentSlots and form:GetRecipeInfo()) then return end
	local slots = form:GetSlotsByReagentType(Enum.CraftingReagentType.Basic)
	if not slots or #slots == 0 or lowest ~= slots[#slots] then return end
	local OVER = OVER * size

	hideCosts()
	local first, last = slots[1], slots[#slots]
	local rows, known = {}, nil   -- no names over the columns (user, 2026-12-26)
	for i, slot in ipairs(slots) do
		local schematic = slot:GetReagentSlotSchematic()
		local need = schematic and schematic.quantityRequired or 0
		if need > 0 then
			local one = SlotPrice(api, slot, schematic)
			known = known or one
			rows[#rows + 1] = {
				costCell(i, 1, SMALL, one and Money(one) or DASH),
				costCell(i, 2, SMALL, one and Money(one * need) or DASH),
				to = slot, point = "LEFT", y = 0,
			}
		end
	end
	if #rows == 0 then return end
	local sum = Sum(form)
	rows[#rows + 1] = { costCell(99, 1, HEAD, L.SCOL_TOTAL), costCell(99, 2, SMALL, known and sum or DASH),
		to = last, point = "BOTTOMLEFT", y = OVER - FOOT_H / 2, foot = true }

	-- each column as wide as its prices, side by side at the table's right; words
	-- at the table's left. Never made smaller, so that the words are the same with
	-- every recipe (user, 2026-12-26): it grows to the left instead, and names it
	-- would run into get narrower.
	local wide, long = { 0, 0 }, 0
	for _, row in ipairs(rows) do
		local one, all = row[1]:GetStringWidth(), row[2]:GetStringWidth()
		if row.foot then
			long = math.max(long, one + BETWEEN + all)
		else
			wide[1] = math.max(wide[1], one)
		end
		wide[2] = math.max(wide[2], all)
	end
	long = math.max(long, wide[1] + BETWEEN + wide[2])
	local left = RIGHT - 2 * PAD - long
	for _, row in ipairs(rows) do
		if row.foot then
			row[1]:SetPoint("LEFT", row.to, row.point, left + PAD, row.y)
		else
			row[1]:SetPoint("RIGHT", row.to, row.point, RIGHT - PAD - wide[2] - BETWEEN, row.y)
		end
		row[2]:SetPoint("RIGHT", row.to, row.point, RIGHT - PAD, row.y)
	end
	for _, slot in ipairs(slots) do
		slot.Name:SetWidth(math.min(NAME_W, left / size - NAME))
	end

	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", first, "TOPLEFT", left, -OVER)
	box:SetPoint("BOTTOMRIGHT", last, "BOTTOMLEFT", RIGHT, OVER - FOOT_H)
	box:Show()
	summed = sum ~= nil
end

local function Costs(form)
	summed = false
	Arrange(form, form.reagentSlots and form:GetSlotsByReagentType(Enum.CraftingReagentType.Basic))
	Table(form)
	local frame = CraftFrame()
	if frame then ToCraft(frame) end
end

-- What is made: the vendor's price; the auction's lowest, then the median.
-- With Auction House Assistant the two are of your last look in its Sell,
-- each less 1 copper, as in its tooltips; without it, or never looked at
-- there, the lowest of Auctionator's scan.
local function Prices(api, link)
	local info = { C_Item.GetItemInfo(link) }
	if #info == 0 then return end
	local U = Auctionator.Utilities
	local vendor = info[11]
	if not (type(vendor) == "number" and vendor > 0) then vendor = nil end
	if U and U.IsBound and U.IsBound(info) then return vendor end
	local ours, ok, median, low = AuctionHouseAssistant_Price ~= nil, nil, nil, nil
	if ours then ok, median, low = pcall(AuctionHouseAssistant_Price, nil, link) end
	if not ok then median, low = nil, nil end
	if not low then
		local okA, scanned = pcall(api.GetAuctionPriceByItemLink, CALLER, link)
		if okA and type(scanned) == "number" and scanned > 0 then
			low = ours and math.max(1, scanned - 1) or scanned
		end
	end
	return vendor, low, median
end

local function Word(key, english)
	local apply = Auctionator.Locales and Auctionator.Locales.Apply
	return apply and apply(key) or english
end

local madeCell, hideMade
local function Made(form)
	if not madeCell then madeCell, hideMade = Cells(form) end
	hideMade()
	local api = Api()
	if not (api and form.transaction and form:GetRecipeInfo() and form.OutputText:IsShown()) then return end
	local made = C_TradeSkillUI.GetRecipeOutputItemData(form.transaction:GetRecipeID(),
		form.transaction:CreateCraftingReagentInfoTbl(), form.transaction:GetAllocationItemGUID())
	local vendor, low, median
	if made and made.hyperlink then vendor, low, median = Prices(api, made.hyperlink) end

	local rows = {}
	if vendor then
		rows[1] = { madeCell(1, 1, HEAD, Word("VENDOR", "Vendor")), madeCell(1, 2, SMALL, Money(vendor)) }
	end
	if low or median then
		rows[#rows + 1] = { madeCell(2, 1, HEAD, Word("AUCTION", "Auction")), madeCell(2, 2, SMALL, low and Money(low) or DASH),
			median and madeCell(2, 3, SMALL, Money(median)) or nil }
	end
	local wide = { 0, 0, 0 }
	for _, row in ipairs(rows) do
		for c, cell in pairs(row) do wide[c] = math.max(wide[c], cell:GetStringWidth()) end
	end
	-- the prices' age, the last row (user, 2026-12-26): its time from the
	-- prices' left, wider than they are
	local scan = LastScan()
	if scan then
		local word, time = madeCell(3, 1, HEAD, L.LAST_SCAN), madeCell(3, 2, SMALL, scan)
		wide[1] = math.max(wide[1], word:GetStringWidth())
		rows[#rows + 1] = { word, time, scan = true }
	end
	-- under what the recipe requires (an anvil), when it says so there
	local above = form.RequiredTools:IsShown() and form.RequiredTools or form.OutputText
	for i, row in ipairs(rows) do
		local y = -4 - (i - 1) * 14
		row[1]:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, y)
		if row.scan then
			row[2]:SetPoint("TOPLEFT", above, "BOTTOMLEFT", wide[1] + GAP, y)
		else
			row[2]:SetPoint("TOPRIGHT", above, "BOTTOMLEFT", wide[1] + GAP + wide[2], y)
		end
		if row[3] then row[3]:SetPoint("TOPRIGHT", above, "BOTTOMLEFT", wide[1] + 2 * GAP + wide[2] + wide[3], y) end
	end
end

-- Where a recipe comes from, a known one too (user, 2026-12-26: "not to open
-- the other window for it"): under the reagents a line, then a table as the
-- one for prices, the nearest three. A click on one: a waypoint there. With no
-- place to name (it comes with the profession), only a line of text.
local SMALLEST = 0.8   -- of the texts' size; what is wider still is cut short
local where, whereCell, hideWhere
local function WhereBox(form)
	where = CreateFrame("Frame", nil, form)
	whereCell, hideWhere = Cells(where)
	where.rows = {}
	where.shade = Shade(where)
	where.shade:SetPoint("TOPLEFT", 0, -UNDER)
	where.shade:SetPoint("BOTTOMRIGHT")
	local line = Rule(where)   -- between the reagents and this
	line:SetPoint("TOPLEFT")
	line:SetPoint("TOPRIGHT")
	for i = 1, PLACES do
		local row = CreateFrame("Button", nil, where)
		row:SetHeight(PLACE_H)
		local light = row:CreateTexture(nil, "HIGHLIGHT")
		light:SetAllPoints()
		light:SetColorTexture(1, 0.82, 0, 0.12)
		row:SetScript("OnEnter", function(self)
			local p = self.place
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddLine(p.name, 1, 0.82, 0)
			if p.zone then GameTooltip:AddLine(p.zone, 1, 1, 1) end
			if p.x then GameTooltip:AddLine(L.VENDOR_CLICK, 0.5, 0.8, 1) end
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", function() GameTooltip:Hide() end)
		row:SetScript("OnClick", function(self)
			local p = self.place
			if p.x then RA.Waypoint(p.map, p.x, p.y, p.name) end
		end)
		where.rows[i] = row
	end
end

-- What it asks: a vendor's or trainer's price, a drop's chance.
local function Asks(place, recipe)
	if place.kind == "drop" then return place.rate and ns.Reagents.Percent(place.rate) or DASH end
	if place.kind ~= "vendor" and place.kind ~= "trainer" then return DASH end
	local copper, _, favor = RA.Price(recipe)
	if favor then return "|cff99ccff" .. L.COST_FAVOR_SHORT:format(favor) .. "|r" end
	return copper and copper > 0 and ns.UI.Money(copper) or DASH
end

-- The columns as wide as their texts at this scale, each with 2 to spare, and
-- all of them together. A font comes in whole sizes, so a text scaled down is
-- not always as much narrower: measured at its scale (user, 2026-12-26: "Comes
-- with the professi..."). plain: how wide each is at 1.
local function Widths(cells, scale, plain)
	local wide, all = {}, 0
	for r, row in ipairs(cells) do
		for c, cell in ipairs(row) do
			cell:SetTextScale(scale)
			local w = plain and plain[r][c] * scale * 1.05 or cell:GetStringWidth()
			wide[c] = math.max(wide[c] or 0, math.ceil(w) + 2)
		end
	end
	for _, w in ipairs(wide) do all = all + w end
	return wide, all
end

local function Where(form)
	if where then where:Hide() end
	local info = form:GetRecipeInfo()
	local recipe = info and not ProfessionsUtil.IsCraftingMinimized()
		and Professions.InLocalCraftingMode() and (RA.RecipeDetails(info.recipeID) or {})
	if not recipe then return end
	local list = {}
	for i, place in ipairs(RA.WhereFrom(info.recipeID, PLACES)) do   -- as many as there is room for
		if i > 1 and free and 2 * UNDER + (1 + i) * PLACE_H > free then break end
		list[i] = place
	end
	if not where then WhereBox(form) end
	hideWhere()

	-- the first column's name says who they are, when they all are the same
	local kinds, same, drops, placed = L.FROM_KINDS, true, true, false
	for _, place in ipairs(list) do
		placed = placed or place.zone ~= nil or place.x ~= nil
		same = same and place.kind == list[1].kind
		drops = drops and place.kind == "drop"
	end
	local texts = { { same and list[1].name and kinds[list[1].kind] or L.RCOL_FROM, drops and L.RCOL_CHANCE or L.RCOL_COST,
		L.COL_ZONE, L.LIST_COL_WHERE, L.LIST_COL_DIST } }
	for i, place in ipairs(list) do
		local kind = kinds[place.kind] or place.kind
		texts[i + 1] = { not place.name and kind or same and place.name or kind .. ": " .. place.name, Asks(place, recipe),
			place.zone or DASH, place.x and ("%.1f, %.1f"):format(place.x, place.y) or DASH,
			place.yards and RA.Distance(place.yards) or place.continent and "|cff999999" .. place.continent .. "|r" or DASH }
	end
	if not placed then   -- all in one text, no table
		local words = {}
		for i, place in ipairs(list) do
			words[i] = (kinds[place.kind] or place.kind) .. (place.name and ": " .. place.name or "")
		end
		texts = {}
		local cell = whereCell(1, 1, SMALL, table.concat(words, ", "))
		cell:SetJustifyH("LEFT")
		cell:SetWidth(RIGHT)
		cell:SetPoint("LEFT", where, "TOPLEFT", 0, -UNDER - PLACE_H / 2)
	end
	-- a column with nothing in it is left out (user, 2026-12-26); the names stay
	local cols, zone = {}, nil
	for c = 1, 5 do
		local filled = c == 1
		for r = 2, #texts do filled = filled or texts[r][c] ~= DASH end
		if filled then
			cols[#cols + 1] = c
			if c == 3 then zone = #cols end
		end
	end
	for r, row in ipairs(texts) do
		local kept = {}
		for i, c in ipairs(cols) do kept[i] = row[c] end
		texts[r] = kept
	end
	local cells, plain = {}, {}
	for r, row in ipairs(texts) do
		cells[r], plain[r] = {}, {}
		for c = 1, #cols do
			local cell = whereCell(r, c, r == 1 and HEAD or SMALL, row[c])
			cell:SetWidth(0)
			cell:SetJustifyH("LEFT")
			cells[r][c], plain[r][c] = cell, cell:GetStringWidth()
		end
	end
	-- where the client doesn't count the scale in a text's width, we do
	local first = cells[1] and cells[1][1]
	if first then
		first:SetTextScale(0.5)
		if first:GetStringWidth() < plain[1][1] * 0.8 then plain = nil end
	end
	local room, scale = RIGHT - 2 * #cols * PAD, 1
	local wide, all = Widths(cells, scale, plain)
	while all > room and scale > SMALLEST do
		scale = math.max(SMALLEST, scale - 0.02)
		wide, all = Widths(cells, scale, plain)
	end
	-- too wide even so: names and zones give way, each by its part of the two
	local over = math.max(0, all - room)
	if over > 0 then
		local names = wide[1] + (zone and wide[zone] or 0)
		wide[1] = wide[1] - over * wide[1] / names
		if zone then wide[zone] = wide[zone] - over * wide[zone] / names end
	end
	local more = math.max(0, room - all) / #cols

	-- under the first column's last reagent, the price table's foot, or what
	-- the game has under them, and under Auctionator's button or line where one
	-- is there
	local extra = Extra(form)
	local last = extra or lowest
	local top = -UNDER - (extra and 0 or last and FOOT_H - OVER or 65)
	local craft = AuctionatorCraftingInfoProfessionsFrame
	if craft and craft.SearchButton and craft:IsShown() and (not summed or craft.SearchButton:IsShown() and not extra) then top = top - BUTTON_H end
	where:ClearAllPoints()
	where:SetPoint("TOPLEFT", last or form.OutputIcon, "BOTTOMLEFT", 0, top)
	where:SetSize(RIGHT, UNDER + math.max(1, #texts) * PLACE_H)
	where.shade:SetShown(placed)
	for i, row in ipairs(where.rows) do
		row.place = list[i]
		row:SetShown(placed and list[i] ~= nil and list[i].name ~= nil)
		row:SetPoint("TOPLEFT", 0, -UNDER - i * PLACE_H)
		row:SetPoint("TOPRIGHT", 0, -UNDER - i * PLACE_H)
	end
	where:Show()
	if not placed then return end
	local x = 0
	for c = 1, #cols do
		for r = 1, #texts do
			local cell = cells[r][c]
			cell:SetWidth(wide[c] + more)
			cell:SetPoint("LEFT", where, "TOPLEFT", x + PAD, -UNDER - (r - 0.5) * PLACE_H)
		end
		x = x + wide[c] + more + 2 * PAD
	end
end

-- What a recipe not opened takes: its reagents' slots, kept; nil: not known.
-- With what it makes: item, and how many.
local taken = {}
local function Takes(recipe)
	local slots = taken[recipe]
	if slots then return slots end
	local ok, schematic = pcall(C_TradeSkillUI.GetRecipeSchematic, recipe, false)
	if not (ok and type(schematic) == "table") then return end
	slots = {}
	for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
		if slot.reagentType == Enum.CraftingReagentType.Basic and (slot.quantityRequired or 0) > 0 then
			slots[#slots + 1] = slot
		end
	end
	local least = schematic.quantityMin or 1
	slots.item, slots.made = schematic.outputItemID, (least + (schematic.quantityMax or least)) / 2
	taken[recipe] = slots
	return slots
end

-- What one craft of it costs; nil: it takes nothing, or (second value) a
-- reagent has no price, and the sum would be too low.
local function CraftCost(api, info)
	if info.isRecraft then return end
	local best = Professions.GetHighestLearnedRecipe(info) or info   -- the one the list names
	local sum
	for _, slot in ipairs(Takes(best.recipeID) or {}) do
		local one = Cheapest(api, slot)
		if not one then return nil, true end
		sum = (sum or 0) + one * slot.quantityRequired
	end
	return sum
end

-- What the list says at a recipe's right (user, 2026-12-26: "how much to craft,
-- how much you earn at the vendor, how much at the auction"), chosen in the
-- Filter menu (SkillFilter.lua): its cost; or what is left of it when all it
-- makes is sold, at the prices under its name, the auction house's 5% taken.
-- nil: nothing to say, or (second value) a price is not known, or nobody buys
-- it. Third: the cost.
local AH_CUT = 0.95
local loading = {}   -- items the game doesn't know yet, asked for once
local Loaded         -- the list anew when they are there
local function Value(api, info)
	local cost, unknown = CraftCost(api, info)
	local what = RA.db.listPrice
	if not cost or what ~= "vendor" and what ~= "auction" then return cost, unknown, cost end
	local best = Professions.GetHighestLearnedRecipe(info) or info
	local slots = Takes(best.recipeID)
	local item = slots.item
	if not item or item == 0 then
		local recipe = RA.RecipeDetails(best.recipeID)
		item = recipe and recipe.creates
	end
	if not item then return nil, true, cost end   -- an enchantment
	local link = select(2, C_Item.GetItemInfo(item))
	if not link then
		if not loading[item] and Item and Item.CreateFromItemID then
			loading[item] = true
			Item:CreateFromItemID(item):ContinueOnItemLoad(function() if Loaded then Loaded() end end)
		end
		return nil, true, cost
	end
	local vendor, auction = Prices(api, link)
	local sale = what == "vendor" and vendor or what == "auction" and auction and auction * AH_CUT
	if not sale then return nil, true, cost end
	return sale * slots.made - cost, nil, cost
end

-- How wide the list's prices are, all of them, so that their column is the same
-- under every heading; nil: no prices. Measured by the longest, its digits all
-- wide ones.
local priceWide, measure, Paint
local loss, gain   -- the greatest of the values, while the list is sorted
local function Wide()
	if not (measure and (loss or gain)) then return end
	local wide = 0
	for sign, value in pairs({ ["-"] = loss, [""] = gain }) do
		local digits = ("%d"):format(math.abs(value) + 0.5):gsub("%d", "8")
		measure:SetText(sign .. Money(tonumber(digits)))
		wide = math.max(wide, measure:GetStringWidth())
	end
	return math.ceil(wide)
end

-- The list's tree (user, 2026-12-26): the recipes under a heading by the skill
-- they need, which stands before each, of the same the cheapest craft first,
-- or the one that brings the most, as the list says;
-- the headings by the cheapest craft under each. Unknown skills and costs
-- last. What the game keeps apart stays apart and in its order: favourites,
-- spacing rows. The recipes to be learned (SkillFilter.lua) go among the known
-- ones. Returns whether anything moved.
local function SortNode(api, node)
	local children, key, part, moved = node:GetNodes(), {}, 0, false
	local least, last = math.huge, nil
	for i, child in ipairs(children) do
		local data, cost, kind, skill, value = child:GetData(), nil, i, 0, nil
		if data.recipeInfo then
			kind = "recipe"
			if api then
				local _
				value, _, cost = Value(api, data.recipeInfo)
				if value and value < 0 then loss = math.min(loss or 0, value)
				elseif value then gain = math.max(gain or 0, value) end
				if value and (RA.db.listPrice or "cost") ~= "cost" then value = -value end
			end
			local recipe = RA.RecipeDetails(data.recipeInfo.recipeID)
			skill = recipe and recipe.skill or math.huge
		elseif data.categoryInfo then
			local inside
			cost, inside = SortNode(api, child)
			value = cost
			moved, kind = moved or inside, "heading" .. tostring(data.group)
		end
		if kind ~= last then part, last = part + 1, kind end
		key[child] = { part, skill, value or math.huge, i }
		least = math.min(least, cost or math.huge)
	end
	table.sort(children, function(a, b)
		a, b = key[a], key[b]
		for n = 1, 4 do
			if a[n] ~= b[n] then return a[n] < b[n] end
		end
		return false
	end)
	for i, child in ipairs(children) do
		if key[child][4] ~= i then moved = true end
	end
	return least, moved
end
function ns.SortList(root)
	local api = Api()   -- none without Auctionator: no costs, by skill all the same
	if not (Professions and Professions.GetHighestLearnedRecipe) then return false end
	seen, loss, gain = {}, nil, nil
	local ok, _, moved = pcall(SortNode, api, root)
	seen = nil
	local wide = Wide()
	if wide ~= priceWide then
		priceWide = wide
		if Paint then Paint() end
	end
	if not ok then geterrorhandler()(_) end
	return ok and moved
end

-- The list's rows, used again for other recipes as it scrolls: columns, the
-- same under every heading: the skill with the arrow (SkillFilter.lua), the
-- name, the price. The name is cut short at the column's end, as the game cuts
-- it.
local prices = setmetatable({}, { __mode = "k" })
local LABEL, INSIDE = 30, 4    -- the name itself; from a text to its column's end
local function Fit(row)
	local price = prices[row]
	if not price then return end
	local edge = priceWide and priceWide + 2 * INSIDE or 0
	price:ClearAllPoints()
	price:SetPoint("RIGHT", -INSIDE, 0)
	local lock = 0
	if row.LockedIcon:IsShown() then   -- the game's lock at the row's end: at the name's
		lock = row.LockedIcon:GetWidth()
		row.LockedIcon:ClearAllPoints()
		row.LockedIcon:SetPoint("RIGHT", -edge, 0)
	end
	local count = row.Count:IsShown() and row.Count:GetStringWidth() or 0
	local room = row:GetWidth() - LABEL - count - lock - edge - INSIDE
	row.Label:SetWidth(0)   -- its whole width, to measure
	row.Label:SetWidth(math.max(1, math.min(room, row.Label:GetStringWidth())))
end

local function RowPrice(row, node)
	local info = node and node.GetData and node:GetData().recipeInfo
	if not (info and row.Label and row.Count and row.LockedIcon) then return end
	local price = prices[row]
	if not price then
		price = row:CreateFontString(nil, "OVERLAY", SMALL)
		price:SetDrawLayer("OVERLAY", 7)
		prices[row] = price
		row.Label:ClearAllPoints()
		row.Label:SetPoint("LEFT", LABEL, 0)
		if row.SetCraftableCount then hooksecurefunc(row, "SetCraftableCount", Fit) end
	end
	local api = Api()
	local value, unknown
	if api then value, unknown = Value(api, info) end
	local gain = (RA.db.listPrice or "cost") ~= "cost"
	value = value and (value < 0 and math.ceil(value - 0.5) or math.floor(value + 0.5))
	price:SetText(value and (value < 0 and "-" or "") .. Money(math.abs(value)) or unknown and DASH or "")
	if not (value and gain) then price:SetTextColor(1, 1, 1)
	elseif value < 0 then price:SetTextColor(1, 0.4, 0.4)
	else price:SetTextColor(0.25, 1, 0.25) end
	price:SetShown(value ~= nil or unknown == true)
	Fit(row)
end

local function AttachList()
	local box = ProfessionsFrame.CraftingPage.RecipeList and ProfessionsFrame.CraftingPage.RecipeList.ScrollBox
	if not (box and box.ForEachFrame and ScrollUtil and ScrollUtil.AddInitializedFrameCallback
		and Professions and Professions.GetHighestLearnedRecipe) then return end
	measure = box:CreateFontString(nil, "OVERLAY", SMALL)
	measure:Hide()
	function Paint() box:ForEachFrame(function(row, node) RowPrice(row, node) end) end
	local function All()
		local provider = box:GetDataProvider()
		if provider and provider.GetRootNode and ns.SortList(provider:GetRootNode()) then provider:Invalidate() end
		Paint()
	end
	ScrollUtil.AddInitializedFrameCallback(box, function(_, row, node) RowPrice(row, node) end, prices)
	if box:GetView() then All() end
	local function Again() if box:IsVisible() then All() end end
	-- the menu's choice (SkillFilter.lua): "cost", "vendor", "auction"; nil
	-- without Auctionator, there is nothing to choose then
	function ns.ListPrice(what)
		if what then
			RA.db.listPrice = what
			Again()
		end
		return Api() and (RA.db.listPrice or "cost") or nil
	end
	local soon
	function Loaded()   -- they come one by one
		if soon then return end
		soon = true
		C_Timer.After(0.3, function() soon = false Again() end)
	end
	return box, All
end

local function Attach()
	local form = ProfessionsFrame and ProfessionsFrame.CraftingPage and ProfessionsFrame.CraftingPage.SchematicForm
	if not (form and form.Init and form.GetSlotsByReagentType and form.RegisterCallback) then return end
	local button
	local function Again()
		Costs(form)
		Made(form)
		Where(form)
		-- Auctionator's Search button comes and goes with the auction house
		local craft = AuctionatorCraftingInfoProfessionsFrame
		if not button and craft and craft.SearchButton then
			button = craft.SearchButton
			local function Room() Costs(form) Where(form) end
			button:HookScript("OnShow", Room)
			button:HookScript("OnHide", Room)
		end
	end
	hooksecurefunc(form, "Init", Again)
	-- the made item's name and data came later than the recipe
	if form.UpdateOutputItem then hooksecurefunc(form, "UpdateOutputItem", function() Made(form) end) end
	form:RegisterCallback(ProfessionsRecipeSchematicFormMixin.Event.AllocationsModified, function() Costs(form) end, ns)
	-- a new scan of the auction house, with the window open
	local api = Api()
	local list, Rows = AttachList()
	if api and api.RegisterForDBUpdate then
		pcall(api.RegisterForDBUpdate, CALLER, function()
			if form:IsVisible() then Again() end
			if list and list:IsVisible() then Rows() end
		end)
	end
end

-- Not reached with the addon turned off in its options (Core.lua).
RA.OnChange(function(event)
	if event ~= "PLAYER_LOGIN" then return end
	if EventUtil and EventUtil.ContinueOnAddOnLoaded then
		EventUtil.ContinueOnAddOnLoaded("Blizzard_Professions", Attach)
	end
end)
