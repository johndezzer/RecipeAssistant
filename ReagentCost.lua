-- Professions Assistant: prices in the profession window (user, 2026-12-26).
-- Right of the reagents a bordered table, what each adds to the cost of a
-- craft: one's price, how many it takes, both together, at the foot the sum,
-- and under it what is left of it sold to a vendor or at auction. Priced by Auctionator's To Craft rule, whose line it replaces. No price
-- known (To Craft counts it as nothing): grey dashes. Under the name of what
-- is made: what a vendor pays for one, and the auction's prices, as the item's
-- tooltip has them.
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

-- A slot that takes any of several items: the one put in it, else the cheapest.
local function SlotPrice(api, slot, schematic)
	local put = slot.GetReagent and slot:GetReagent()
	if put and put.itemID then return One(api, put.itemID) end
	local best
	for _, reagent in ipairs(schematic.reagents) do
		local price = reagent.itemID and One(api, reagent.itemID)
		if price and price > 0 and (not best or price < best) then best = price end
	end
	return best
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

-- What the recipe makes, and how many at least; nil: no item (an enchant).
local function Output(form)
	if not (form.transaction and form:GetRecipeInfo()) then return end
	local made = C_TradeSkillUI.GetRecipeOutputItemData(form.transaction:GetRecipeID(),
		form.transaction:CreateCraftingReagentInfoTbl(), form.transaction:GetAllocationItemGUID())
	local least = form.recipeSchematic and form.recipeSchematic.quantityMin or 1
	return made and made.hyperlink, math.max(1, least)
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
-- makes room for the table's foot. Its Profit line is out: the table's own
-- two, or the same two under To Craft with no room for the table.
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
local feet = 0       -- rows at the table's foot, the sum's among them; 0: no sum
local under          -- without a table: the profits, as lines
local function ToCraft(frame)
	local words = AUCTIONATOR_L_TO_CRAFT_COLON
	if type(written) == "string" then
		local out = feet > 0 and type(words) == "string" and written:sub(1, #words) == words
		-- what else it says stays where it was, a line lower
		local rest = written:match("\n.*")
		local text = out and (rest and " " .. rest or "") or written
		frame.Total:SetText(under and text ~= "" and text .. under or text)
	end
	if frame.SearchButton then
		frame.SearchButton:ClearAllPoints()
		frame.SearchButton:SetPoint("TOPRIGHT", 0, feet > 0 and 3 - feet * FOOT_H or 6)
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
	return ok and type(cost) == "number" and cost or nil
end

-- What a craft leaves when all it makes is sold: to a vendor, and at the
-- auction's lowest price less the house's cut. A dash: a price is missing,
-- the item's or a reagent's (whole: none is), so any number would be wrong.
local AH_CUT = 0.95
local function Profits(api, form, sum, whole)
	local link, count = Output(form)
	if not link then return end   -- nothing to sell
	local vendor, low, median = Prices(api, link)
	local function Left(price, share)
		if not (price and sum and whole) then return DASH end
		local left = math.floor(price * count * share - sum + 0.5)
		return left < 0 and "|cffff2020-" .. Money(-left) .. "|r" or Money(left)
	end
	return Left(vendor, 1), Left(low or median, AH_CUT)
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
	local function Shade(alpha)
		local shade = box:CreateTexture(nil, "BACKGROUND")
		shade:SetColorTexture(0, 0, 0, alpha)
		return shade
	end
	Shade(0.3):SetAllPoints()
	local head = Shade(0.35)
	box.foot = Shade(0.35)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(HEAD_H)
	box.foot:SetPoint("BOTTOMLEFT")
	box.foot:SetPoint("BOTTOMRIGHT")
end

local function Table(form)
	if not box then Box(form) end
	box:Hide()
	local api = Api()
	if not (api and form.reagentSlots and form:GetRecipeInfo()) then return end
	local slots = form:GetSlotsByReagentType(Enum.CraftingReagentType.Basic)
	if not slots or #slots == 0 then return end
	if #slots > ROWS then
		local whole = true
		for _, slot in ipairs(slots) do
			local schematic = slot:GetReagentSlotSchematic()
			whole = whole and schematic and SlotPrice(api, slot, schematic) ~= nil
		end
		local vendor, auction = Profits(api, form, Sum(form), whole)
		if vendor then
			local line = "\n%s: " .. HIGHLIGHT_FONT_COLOR_CODE .. "%s|r"
			under = line:format(L.PROFIT_VENDOR, vendor) .. line:format(L.PROFIT_AUCTION, auction)
		end
		return
	end

	hideCosts()
	for i = 1, used do lines[i]:Hide() end
	used = 0
	local first, last = slots[1], slots[#slots]
	local rows = { { costCell(0, 1, HEAD, L.FCOL_PRICE), costCell(0, 2, HEAD, L.SCOL_COUNT), costCell(0, 3, HEAD, L.SCOL_TOTAL),
		to = first, point = "TOPLEFT", y = HEAD_H / 2 - OVER, head = true } }
	local known, whole = false, true
	for i, slot in ipairs(slots) do
		local schematic = slot:GetReagentSlotSchematic()
		local need = schematic and schematic.quantityRequired or 0
		if need > 0 then
			local one = SlotPrice(api, slot, schematic)
			known, whole = known or one ~= nil, whole and one ~= nil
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
	local foot = 0
	local function Foot(word, text)
		rows[#rows + 1] = { costCell(ROWS + 1 + foot, 1, HEAD, word), nil, costCell(ROWS + 1 + foot, 3, SMALL, text),
			to = last, point = "BOTTOMLEFT", y = OVER - FOOT_H * (foot + 0.5), foot = true }
		foot = foot + 1
	end
	Foot(L.SCOL_TOTAL, known and sum and Money(sum) or DASH)
	local vendor, auction = Profits(api, form, sum, whole)
	if vendor then
		Foot(L.PROFIT_VENDOR, vendor)
		Foot(L.PROFIT_AUCTION, auction)
	end

	-- as wide as their texts, what is left of the table shared out
	local wide, words = { 0, 0, 0 }, 0
	for _, row in ipairs(rows) do
		for c = 1, 3 do
			local width = row[c] and row[c]:GetStringWidth() or 0
			if row.foot and c == 1 then words = math.max(words, width) else wide[c] = math.max(wide[c], width) end
		end
	end
	-- the foot's words have the first two columns together
	wide[1] = math.max(wide[1], words - wide[2])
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
	box:SetPoint("BOTTOMRIGHT", last, "BOTTOMLEFT", RIGHT, OVER - FOOT_H * foot)
	box.foot:SetHeight(FOOT_H * foot)
	Across(first, "TOPLEFT", HEAD_H - OVER)
	for _, slot in ipairs(slots) do Across(slot, "TOPLEFT", -OVER) end
	for i = 0, foot do Across(last, "BOTTOMLEFT", OVER - FOOT_H * i) end
	Down(LEFT, 0)
	Down(one, FOOT_H * foot)   -- not through the foot: its words need the room
	Down(two, 0)
	Down(RIGHT, 0)
	box:Show()
	feet = sum and foot or 0
end

local function Costs(form)
	feet, under = 0, nil
	Table(form)
	local frame = CraftFrame()
	if frame then ToCraft(frame) end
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
	local link = api and form.OutputText:IsShown() and Output(form)
	if not link then return end
	local vendor, low, median = Prices(api, link)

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

local function Attach()
	local form = ProfessionsFrame and ProfessionsFrame.CraftingPage and ProfessionsFrame.CraftingPage.SchematicForm
	if not (form and form.Init and form.GetSlotsByReagentType and form.RegisterCallback) then return end
	local function Again() Costs(form) Made(form) end
	hooksecurefunc(form, "Init", Again)
	-- the made item's name and data came later than the recipe
	if form.UpdateOutputItem then hooksecurefunc(form, "UpdateOutputItem", Again) end
	form:RegisterCallback(ProfessionsRecipeSchematicFormMixin.Event.AllocationsModified, function() Costs(form) end, ns)
	-- a new scan of the auction house, with the window open
	local api = Api()
	if api and api.RegisterForDBUpdate then
		pcall(api.RegisterForDBUpdate, CALLER, function() if form:IsVisible() then Again() end end)
	end
end

-- Not reached with the addon turned off in its options (Core.lua).
RA.OnChange(function(event)
	if event ~= "PLAYER_LOGIN" then return end
	if EventUtil and EventUtil.ContinueOnAddOnLoaded then
		EventUtil.ContinueOnAddOnLoaded("Blizzard_Professions", Attach)
	end
end)
