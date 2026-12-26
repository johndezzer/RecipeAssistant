-- Professions Assistant: prices in the profession window (user, 2026-12-26).
-- Right of the reagents a bordered table, what each adds to the cost of a
-- craft: one's price, how many it takes, both together, and at the foot the
-- sum. Priced by Auctionator's To Craft rule, whose line it replaces. No price
-- known (To Craft counts it as nothing): grey dashes. Under the name of what
-- is made: what a vendor pays for one, and the auction's prices, as the item's
-- tooltip has them. In the list of recipes, at the right of each: what one
-- craft costs, the same sum, the cheapest first (sorted from SkillFilter.lua,
-- each time the game has built its list).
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
local function One(api, item)
	local okV, vendor = pcall(api.GetVendorPriceByItemID, CALLER, item)
	local okA, auction = pcall(api.GetAuctionPriceByItemID, CALLER, item)
	vendor, auction = okV and vendor or nil, okA and auction or nil
	if vendor and auction and vendor > auction then return auction end
	return vendor or auction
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
-- the second where this table goes: none then.
local ROWS = 4
local LEFT, RIGHT = 157, 321   -- the table's edges, from a reagent row's left one
local PAD = 5                  -- from a column's edge to its text
local HEAD_H, FOOT_H = 24, 20
local OVER = 2.5               -- the game's reagent rows overlap by twice this
local GAP = 8                  -- between the prices under the name

-- Auctionator's To Craft line: gone when the table says the sum, else as
-- Auctionator wrote it. Its Search button, there with the auction house open,
-- makes room for the table's foot. No profit anywhere here, so its Profit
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
		frame.SearchButton:SetPoint("TOPRIGHT", 0, summed and -17 or 6)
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

local function Sum(form)
	local ok, cost = pcall(function()
		local schematic = C_TradeSkillUI.GetRecipeSchematic(form:GetRecipeInfo().recipeID, false, form:GetCurrentRecipeLevel())
		return Auctionator.CraftingInfo.CalculateCraftCost(schematic, form:GetTransaction())
	end)
	return ok and type(cost) == "number" and Money(cost) or nil
end

-- The table's frame, its lines (made as needed, used again) and its texts.
local box, costCell, hideCosts
local lines, used = {}, 0
local function Line(side)   -- side: the size that is one pixel
	used = used + 1
	local line = lines[used]
	if not line then
		line = box:CreateTexture(nil, "BORDER")
		line:SetColorTexture(0.5, 0.4, 0.22)
		lines[used] = line
	end
	line:ClearAllPoints()
	PixelUtil[side](line, 1, 1)
	line:Show()
	return line
end
local function Across(to, point, y)
	local line = Line("SetHeight")
	line:SetPoint("LEFT", to, point, LEFT, y)
	line:SetPoint("RIGHT", to, point, RIGHT, y)
end
local function Down(x, bottom)
	local line = Line("SetWidth")
	line:SetPoint("TOP", box, "TOPLEFT", x - LEFT, 0)
	line:SetPoint("BOTTOM", box, "BOTTOMLEFT", x - LEFT, bottom)
end

local function Box(form)
	box = CreateFrame("Frame", nil, form)
	box:Hide()
	costCell, hideCosts = Cells(box)
	-- the game's own font has no №, its Russian one, in every client, does
	local count = costCell(0, 2, HEAD, "")
	local _, size, flags = count:GetFont()
	if count:SetFont("Fonts\\FRIZQT___CYR.TTF", size, flags) == false then L.SCOL_COUNT = "#" end
	local function Shade(alpha)
		local shade = box:CreateTexture(nil, "BACKGROUND")
		shade:SetColorTexture(0, 0, 0, alpha)
		return shade
	end
	Shade(0.3):SetAllPoints()
	local head, foot = Shade(0.35), Shade(0.35)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(HEAD_H)
	foot:SetPoint("BOTTOMLEFT")
	foot:SetPoint("BOTTOMRIGHT")
	foot:SetHeight(FOOT_H)
end

local function Table(form)
	if not box then Box(form) end
	box:Hide()
	local api = Api()
	if not (api and form.reagentSlots and form:GetRecipeInfo()) then return end
	local slots = form:GetSlotsByReagentType(Enum.CraftingReagentType.Basic)
	if not slots or #slots == 0 or #slots > ROWS then return end

	hideCosts()
	for i = 1, used do lines[i]:Hide() end
	used = 0
	local first, last = slots[1], slots[#slots]
	local rows = { { costCell(0, 1, HEAD, L.FCOL_PRICE), costCell(0, 2, HEAD, L.SCOL_COUNT), costCell(0, 3, HEAD, L.SCOL_TOTAL),
		to = first, point = "TOPLEFT", y = HEAD_H / 2 - OVER, head = true } }
	local known
	for i, slot in ipairs(slots) do
		local schematic = slot:GetReagentSlotSchematic()
		local need = schematic and schematic.quantityRequired or 0
		if need > 0 then
			local one = SlotPrice(api, slot, schematic)
			known = known or one
			rows[#rows + 1] = {
				costCell(i, 1, SMALL, one and Money(one) or DASH),
				costCell(i, 2, SMALL, need),
				costCell(i, 3, SMALL, one and Money(one * need) or DASH),
				to = slot, point = "LEFT", y = 0,
			}
		end
	end
	if #rows == 1 then return end
	local sum = Sum(form)
	rows[#rows + 1] = { costCell(9, 1, HEAD, L.SCOL_TOTAL), nil, costCell(9, 3, SMALL, known and sum or DASH),
		to = last, point = "BOTTOMLEFT", y = OVER - FOOT_H / 2, foot = true }

	-- as wide as their texts, what is left of the table shared out
	local wide = { 0, 0, 0 }
	for _, row in ipairs(rows) do
		for c = 1, 3 do
			if row[c] then wide[c] = math.max(wide[c], row[c]:GetStringWidth()) end
		end
	end
	local room = RIGHT - LEFT - 6 * PAD
	local all = wide[1] + wide[2] + wide[3]
	local scale = math.min(1, room / all)
	local more = (room - all * scale) / 3 + 2 * PAD
	local one = LEFT + wide[1] * scale + more   -- the lines between the columns
	local two = one + wide[2] * scale + more
	for _, row in ipairs(rows) do
		for c = 1, 3 do
			if row[c] then row[c]:SetTextScale(scale) end
		end
		if row[2] then row[2]:SetPoint("CENTER", row.to, row.point, (one + two) / 2, row.y) end
		if row.head then   -- each over the middle of its column
			row[1]:SetPoint("CENTER", row.to, row.point, (LEFT + one) / 2, row.y)
			row[3]:SetPoint("CENTER", row.to, row.point, (two + RIGHT) / 2, row.y)
		else
			if row.foot then
				row[1]:SetPoint("LEFT", row.to, row.point, LEFT + PAD, row.y)
			else
				row[1]:SetPoint("RIGHT", row.to, row.point, one - PAD, row.y)
			end
			row[3]:SetPoint("RIGHT", row.to, row.point, RIGHT - PAD, row.y)
		end
	end

	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", first, "TOPLEFT", LEFT, HEAD_H - OVER)
	box:SetPoint("BOTTOMRIGHT", last, "BOTTOMLEFT", RIGHT, OVER - FOOT_H)
	Across(first, "TOPLEFT", HEAD_H - OVER)
	for _, slot in ipairs(slots) do Across(slot, "TOPLEFT", -OVER) end
	Across(last, "BOTTOMLEFT", OVER)
	Across(last, "BOTTOMLEFT", OVER - FOOT_H)
	Down(LEFT, 0)
	Down(one, FOOT_H)   -- not through the foot: its word needs the room
	Down(two, 0)
	Down(RIGHT, 0)
	box:Show()
	summed = sum ~= nil
end

local function Costs(form)
	summed = false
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
	if not (made and made.hyperlink) then return end
	local vendor, low, median = Prices(api, made.hyperlink)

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
	-- under what the recipe requires (an anvil), when it says so there
	local above = form.RequiredTools:IsShown() and form.RequiredTools or form.OutputText
	for i, row in ipairs(rows) do
		local y = -4 - (i - 1) * 14
		row[1]:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, y)
		row[2]:SetPoint("TOPRIGHT", above, "BOTTOMLEFT", wide[1] + GAP + wide[2], y)
		if row[3] then row[3]:SetPoint("TOPRIGHT", above, "BOTTOMLEFT", wide[1] + 2 * GAP + wide[2] + wide[3], y) end
	end
end

-- What a recipe not opened takes: its reagents' slots, kept; nil: not known.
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

-- The list's tree, the cheapest craft first (user, 2026-12-26): the recipes
-- under a heading, and the headings by the cheapest under each. Unknown costs
-- last. What the game keeps apart stays apart and in its order: favourites,
-- spacing rows, the unlearned. Returns whether anything moved.
local function SortNode(api, node)
	local children, key, part, moved = node:GetNodes(), {}, 0, false
	local least, last = math.huge, nil
	for i, child in ipairs(children) do
		local data, cost, kind = child:GetData(), nil, i
		if data.recipeInfo then
			cost, kind = CraftCost(api, data.recipeInfo), "recipe"
		elseif data.categoryInfo then
			local inside
			cost, inside = SortNode(api, child)
			moved, kind = moved or inside, "heading" .. tostring(data.group)
		end
		if kind ~= last then part, last = part + 1, kind end
		key[child] = { part, cost or math.huge, i }
		least = math.min(least, cost or math.huge)
	end
	table.sort(children, function(a, b)
		a, b = key[a], key[b]
		for n = 1, 3 do
			if a[n] ~= b[n] then return a[n] < b[n] end
		end
		return false
	end)
	for i, child in ipairs(children) do
		if key[child][3] ~= i then moved = true end
	end
	return least, moved
end
function ns.SortByCost(root)
	local api = Api()
	if not (api and Professions and Professions.GetHighestLearnedRecipe) then return false end
	return (select(2, SortNode(api, root)))
end

-- The list's rows, used again for other recipes as it scrolls: their price
-- texts. The name gives way to its price, cut short as the game cuts it.
local prices = setmetatable({}, { __mode = "k" })
local LABEL, EDGE = 21, 5   -- the name's left; from the price to the row's right
local function Fit(row)
	local price = prices[row]
	if not (price and price:IsShown()) then return end
	local lock = row.LockedIcon:IsShown() and row.LockedIcon:GetWidth() or 0
	local count = row.Count:IsShown() and row.Count:GetStringWidth() or 0
	price:ClearAllPoints()
	price:SetPoint("RIGHT", -EDGE - lock, 0)
	local room = row:GetWidth() - LABEL - count - price:GetStringWidth() - GAP - EDGE - lock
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
		if row.SetCraftableCount then hooksecurefunc(row, "SetCraftableCount", Fit) end
	end
	local api = Api()
	local cost, unknown
	if api then cost, unknown = CraftCost(api, info) end
	price:SetText(cost and Money(cost) or unknown and DASH or "")
	price:SetShown(cost ~= nil or unknown == true)
	Fit(row)
end

local function AttachList()
	local box = ProfessionsFrame.CraftingPage.RecipeList and ProfessionsFrame.CraftingPage.RecipeList.ScrollBox
	if not (box and box.ForEachFrame and ScrollUtil and ScrollUtil.AddInitializedFrameCallback
		and Professions and Professions.GetHighestLearnedRecipe) then return end
	local function All()
		local provider = box:GetDataProvider()
		if provider and provider.GetRootNode and ns.SortByCost(provider:GetRootNode()) then provider:Invalidate() end
		box:ForEachFrame(function(row, node) RowPrice(row, node) end)
	end
	ScrollUtil.AddInitializedFrameCallback(box, function(_, row, node) RowPrice(row, node) end, prices)
	if box:GetView() then All() end
	return box, All
end

local function Attach()
	local form = ProfessionsFrame and ProfessionsFrame.CraftingPage and ProfessionsFrame.CraftingPage.SchematicForm
	if not (form and form.Init and form.GetSlotsByReagentType and form.RegisterCallback) then return end
	local function Again() Costs(form) Made(form) end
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
