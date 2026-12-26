-- Professions Assistant: the profession window's list and its Filter menu.
--
-- The menu gets the recipes' colours, by the chance of a skill-up: orange,
-- yellow, green (user, 2026-12-26), and red: not learned yet. None ticked: all
-- of them. The game's "Has skill up" is out, the colours say more. The game
-- builds its list as always; what is not of a ticked colour is taken out of it
-- after, and what is left sorted by the skill it needs (ReagentCost.lua).
--
-- The recipes you can learn yet stand among the known ones, red, sorted as
-- they are (user, 2026-12-26). Up to the skill your rank goes to; a search
-- finds those above it too. A click opens it as any other, by the game itself.
-- Before each name the skill the recipe needs, and the game's skill-up arrow.
local _, ns = ...
local RA, L = ns.RA, ns.L

-- What is ticked, kept for the character: { orange = true, ... }
local function Ticked() return RA.db.skillColors end

local function Any() return next(Ticked()) ~= nil end

-- The game's difficulties by our names; a recipe of no other is grey.
local ORDER = { "orange", "yellow", "green", "red" }
local function NameOf(difficulty)
	local D = Enum.TradeskillRelativeDifficulty
	return (difficulty == D.Optimal and "orange") or (difficulty == D.Medium and "yellow")
		or (difficulty == D.Easy and "green") or nil
end

-- Out of the list's tree: the known recipes of other colours, then the headings
-- left with no recipe under them. The game's own spacing rows stay. Returns
-- whether any recipe is left.
local function Prune(node)
	local children, left = node:GetNodes(), false
	for i = #children, 1, -1 do
		local child = children[i]
		local data = child:GetData()
		local keep
		if data.recipeInfo then
			local name = NameOf(data.recipeInfo.relativeDifficulty)
			keep = name ~= nil and Ticked()[name] == true
		elseif data.categoryInfo then
			keep = Prune(child)
		end
		if keep then
			left = true
		elseif keep ~= nil then
			node:Remove(child, true)   -- true: the list is redrawn once, below
		end
	end
	return left
end

-- The game's own filters that an unlearned recipe can't be asked about; the
-- Slots it can, below.
local function GameFilters()
	local C = C_TradeSkillUI
	return C.GetOnlyShowMakeableRecipes() or C.GetOnlyShowSkillUpRecipes() or C.GetOnlyShowFirstCraftRecipes()
end

-- The menu's Slots for what a recipe makes (user, 2026-12-26: one unticked hid
-- all the red ones). The game tells only their names: a slot's own, or the
-- item's kind; what is not worn is Created Items.
local SLOTS = {
	INVTYPE_HEAD = { "HEADSLOT" }, INVTYPE_NECK = { "NECKSLOT" }, INVTYPE_SHOULDER = { "SHOULDERSLOT" },
	INVTYPE_BODY = { "SHIRTSLOT" }, INVTYPE_CHEST = { "CHESTSLOT" }, INVTYPE_ROBE = { "CHESTSLOT" },
	INVTYPE_WAIST = { "WAISTSLOT" }, INVTYPE_LEGS = { "LEGSSLOT" }, INVTYPE_FEET = { "FEETSLOT" },
	INVTYPE_WRIST = { "WRISTSLOT" }, INVTYPE_HAND = { "HANDSSLOT" }, INVTYPE_CLOAK = { "BACKSLOT" },
	INVTYPE_FINGER = { "FINGER0SLOT" }, INVTYPE_TRINKET = { "TRINKET0SLOT" }, INVTYPE_TABARD = { "TABARDSLOT" },
	INVTYPE_WEAPON = { "MAINHANDSLOT", "SECONDARYHANDSLOT" }, INVTYPE_2HWEAPON = { "MAINHANDSLOT" },
	INVTYPE_WEAPONMAINHAND = { "MAINHANDSLOT" }, INVTYPE_WEAPONOFFHAND = { "SECONDARYHANDSLOT" },
	INVTYPE_SHIELD = { "SECONDARYHANDSLOT" }, INVTYPE_HOLDABLE = { "SECONDARYHANDSLOT" },
	INVTYPE_RANGED = { "RANGEDSLOT" }, INVTYPE_RANGEDRIGHT = { "RANGEDSLOT" }, INVTYPE_THROWN = { "RANGEDSLOT" },
	INVTYPE_AMMO = { "AMMOSLOT" }, INVTYPE_BAG = { "BAGSLOT" },
}
for _, kind in ipairs({ "", "INVTYPE_NON_EQUIP", "INVTYPE_NON_EQUIP_IGNORE" }) do SLOTS[kind] = { "NONEQUIPSLOT" } end

-- Which are ticked, by name; nil with all of them.
local function TickedSlots()
	local C = C_TradeSkillUI
	if not C.AreAnyInventorySlotsFiltered() then return end
	local ticked = {}
	for i = 1, C.GetAllFilterableInventorySlotsCount() do
		ticked[C.GetFilterableInventorySlotName(i) or ""] = not C.IsInventorySlotFiltered(i)
	end
	return ticked
end

-- Whether they let an item through. In doubt it stays.
local function SlotTicked(ticked, item)
	if not (ticked and item) then return true end
	local kind = select(4, C_Item.GetItemInfoInstant(item))
	if not SLOTS[kind or false] then return true end
	local own = ticked[_G[kind] or ""]
	local found = own ~= nil
	for _, slot in ipairs(SLOTS[kind]) do
		local on = ticked[_G[slot] or ""]
		if on then return true end
		found = found or on ~= nil
	end
	return own or not found
end

-- The window's profession as our data has it (its skill line).
local function SkillLine(info)
	for _, id in ipairs({ info.professionID or 0, info.parentProfessionID or 0 }) do
		if (ns.Catalog or {})[id] then return id end
	end
	for _, id in ipairs(RA.Professions) do
		if info.professionName and RA.ProfessionName(id) == info.professionName then return id end
	end
end

-- Into a node of the tree at a place, without the game sorting it again.
local function Put(node, data, index)
	local sort = node.sortComparator
	node.sortComparator = nil
	local new = node:InsertNodeAtIndex(data, index)
	node.sortComparator = sort
	return new
end

-- What the tree has: its recipes by id, its headings by category, and the
-- number the game gives those of known recipes. Favourites (category -1) are
-- the same recipes again.
local function Read(node, recipes, headings)
	local group
	for _, child in ipairs(node:GetNodes()) do
		local data = child:GetData()
		if data.recipeInfo then
			recipes[data.recipeInfo.recipeID] = true
		elseif data.categoryInfo and data.categoryInfo.categoryID ~= -1 then
			headings[data.categoryInfo.categoryID] = child
			group = Read(child, recipes, headings) or data.group or group
		end
	end
	return group
end

-- A heading the game left out, having no known recipe under it: made as the
-- game makes them, in its place among the others.
local LEARNED = 2   -- the game's number for the group, with no heading to ask
local function Heading(page, root, headings, group, id)
	local category = C_TradeSkillUI.GetCategoryInfo(id)
	if not category then return end
	category.group = group
	local parent = headings[category.parentCategoryID or 0] or root
	local nodes = parent:GetNodes()
	local index = #nodes + 1
	for i, node in ipairs(nodes) do
		local data = node:GetData()
		if not data.categoryInfo
			or data.group == group and (data.categoryInfo.uiOrder or 0) > (category.uiOrder or 0) then
			index = i
			break
		end
	end
	local heading = Put(parent, { categoryInfo = category, group = group }, index)
	Put(heading, { topPadding = true, order = -1 }, 1)
	Put(heading, { bottomPadding = true, order = 1 }, 2)
	local collapses = page.GetCollapses and page:GetCollapses()
	if collapses and collapses[id] then heading:SetCollapsed(true) end
	headings[id] = heading
	return heading
end

local function AddFuture(page, root)
	local prof = SkillLine(page.professionInfo)
	if not prof then return false end
	local recipes, headings, added = {}, {}, false
	local group = Read(root, recipes, headings) or LEARNED
	local box = page.RecipeList.SearchBox
	local search = box:HasText() and box:GetText():lower() or nil
	local future, reach = RA.FutureRecipes(prof)
	local slots = TickedSlots()
	for i, entry in ipairs(future) do
		if not recipes[entry.spell] and (search or entry.skill <= reach) and SlotTicked(slots, entry.item) then
			local info = C_TradeSkillUI.GetRecipeInfo(entry.spell)
			local id = info and info.name and info.categoryID
			if id and not info.learned and (not search or info.name:lower():find(search, 1, true)) then
				local heading = headings[id] or Heading(page, root, headings, group, id)
				if heading then
					local nodes = heading:GetNodes()
					local last = nodes[#nodes]   -- the space under a heading's recipes stays last
					Put(heading, { recipeInfo = info, future = entry, order = i / (#future + 1) },
						last and last:GetData().bottomPadding and #nodes or #nodes + 1)
					added = true
				end
			end
		end
	end
	return added
end

-- Whether any was put in. The list is redrawn once after it, not at each.
local function Future(page, provider)
	if Any() and not Ticked().red or GameFilters() or C_TradeSkillUI.IsRuneforging() or C_TradeSkillUI.IsTradeSkillGuild()
		or not Professions.InLocalCraftingMode() then return false end
	local redraw = provider.Invalidate
	provider.Invalidate = function() end
	local ok, added = pcall(AddFuture, page, provider:GetRootNode())
	provider.Invalidate = redraw
	if not ok then geterrorhandler()(added) end
	return ok and added
end

-- Left of each name: the skill it needs, and the game's arrow with its tooltip,
-- the chance of a skill-up; the name in that chance's colour too, a future one
-- red (user, 2026-12-26: the arrow and the colour are hints, both stay).
local numbers, tints = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local RED = RA.STATUS_COLOR.skill
local COLORS = { orange = DIFFICULT_DIFFICULTY_COLOR, yellow = FAIR_DIFFICULTY_COLOR, green = EASY_DIFFICULTY_COLOR }
local SKILL, ARROW = 12, -2   -- the number's right edge; the arrow's frame, itself at its right
local function Tint(row)
	local color = tints[row]
	if not color then return end
	row.Label:SetVertexColor(unpack(color))
	row.Count:SetVertexColor(unpack(color))
end
local function Row(row, node)
	local data = node and node.GetData and node:GetData()
	local info = data and data.recipeInfo
	if not (info and row.Label and row.Count and row.SkillUps and row.SetLabelFontColors) then return end
	local number = numbers[row]
	if not number then
		number = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		number:SetPoint("RIGHT", row, "LEFT", SKILL, 0)
		numbers[row] = number
		-- more than one point at once: its count stood where our number is
		local points, icon = row.SkillUps.Text, row.SkillUps.Icon
		if points and icon then
			points:ClearAllPoints()
			points:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 3, -3)
			points:SetTextScale(0.8)
		end
		-- the game colours the name again as the mouse leaves it
		hooksecurefunc(row, "SetLabelFontColors", function(self, color)
			if color ~= HIGHLIGHT_FONT_COLOR then Tint(self) end
		end)
	end
	local recipe = RA.RecipeDetails(info.recipeID)
	local skill = recipe and recipe.skill or 0
	number:SetText(skill > 0 and skill or "")
	local name = NameOf(info.relativeDifficulty)
	local color = COLORS[name]
	tints[row] = data.future and RED or color and { color:GetRGB() } or nil
	if tints[row] then number:SetTextColor(unpack(tints[row])) else number:SetTextColor(0.5, 0.5, 0.5) end
	row:SetLabelFontColors(row:GetLabelColor())   -- the game's, then ours over it
	row.SkillUps:ClearAllPoints()
	row.SkillUps:SetPoint("LEFT", row, "LEFT", ARROW, name == "orange" and 1 or 0)
	if data.future then row.SkillUps:Hide() end
end

local lastProfession
local offset   -- how far the list was scrolled before the game built it anew

local function AfterInit(page)
	local info = page.professionInfo
	local changed = info and info.professionID ~= lastProfession
	lastProfession = info and info.professionID
	local list = page.RecipeList
	local provider = list.ScrollBox:GetDataProvider()
	if not (provider and provider.GetRootNode) then return end
	local pruned = Any()
	local left = pruned and Prune(provider:GetRootNode())
	local added = info and Future(page, provider)
	local sorted = ns.SortList and ns.SortList(provider:GetRootNode())
	if not (pruned or sorted or added) then return end
	provider:Invalidate()
	if pruned then list.NoResultsText:SetShown(not left) end
	if added then list.NoResultsText:Hide() end
	-- A profession just opened shows its first recipe: the first one now. One
	-- opened at a recipe: the list goes to where that one is now.
	local open = info and info.openRecipeID
	if not (changed or open) then
		if not added then return end
		-- the game's list was shorter without them, and may have gone up
		if offset and not list.SearchBox:HasText() then
			list.ScrollBox:ScrollToOffset(offset, ScrollBoxConstants.NoScrollInterpolation)
		end
	end
	-- a future one open: the game didn't find it in its list, or it is learned now
	local shown = page.SchematicForm:GetRecipeInfo()
	local again = not (changed or open) and shown and not shown.learned and shown.recipeID
	if not (changed or open or again) then return end
	local first   -- with only future ones in the list, the first of them
	for _, node in provider:EnumerateEntireRange() do
		local data = node:GetData()
		local recipe = data.recipeInfo
		if again then
			if recipe and recipe.recipeID == again then
				if data.future then list:SelectRecipe(recipe, false) else page:SelectRecipe(recipe) end
				return
			end
		elseif recipe and not recipe.isRecraft and (open and recipe.recipeID == open or not open and not data.future) then
			list:SelectRecipe(recipe, open ~= nil)
			return
		elseif data.future then
			first = first or recipe
		end
	end
	if first and changed and not open then list:SelectRecipe(first, false) end
end

local function Attach()
	local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
	local list = page and page.RecipeList
	local dropdown = list and list.FilterDropdown
	if not (dropdown and dropdown.ResetButton and page.Init and page.Reset and Menu and Menu.ModifyMenu) then return end

	local function Rebuild()
		if not (page:IsVisible() and page.professionInfo) then return end
		if C_TradeSkillUI.IsDataSourceChanging() then return end   -- the game rebuilds it by itself then
		page:Init(Professions.GetProfessionInfo())
	end

	-- called right before the list gets what it returns
	hooksecurefunc(Professions, "GenerateCraftingDataProvider", function()
		offset = list.ScrollBox:GetDataProvider() and list.ScrollBox:GetDerivedScrollOffset() or nil
	end)
	hooksecurefunc(page, "Init", AfterInit)
	if ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
		ScrollUtil.AddInitializedFrameCallback(list.ScrollBox, function(_, row, node) Row(row, node) end, numbers)
	end
	-- closed: opened again, even on the same profession, it starts anew
	hooksecurefunc(page, "Reset", function() lastProfession = nil end)

	-- the game's own menu, without its "Has skill up" (user, 2026-12-26)
	local C = C_TradeSkillUI
	if dropdown.SetupMenu and TRADESKILL_FILTER_HAS_SKILL_UP then
		dropdown:SetupMenu(function(owner, root)
			local but = setmetatable({}, { __index = function(_, key)
				local value = root[key]
				if type(value) ~= "function" then return value end
				return function(_, ...)
					if key == "CreateCheckbox" and (...) == TRADESKILL_FILTER_HAS_SKILL_UP then return end
					return value(root, ...)
				end
			end })
			Professions.SetupFilterMenu(owner, but)
		end)
		-- ticked before, it could not be unticked any more
		if C.GetOnlyShowSkillUpRecipes() then C.SetOnlyShowSkillUpRecipes(false) end
	end

	local WRAP = { orange = COLORS.orange, yellow = COLORS.yellow, green = COLORS.green, red = CreateColor(unpack(RED)) }
	local TEXTS = { orange = L.FILTER_ORANGE, yellow = L.FILTER_YELLOW, green = L.FILTER_GREEN, red = L.FILTER_RED }
	local function IsTicked(name) return Ticked()[name] == true end
	local function Toggle(name)
		Ticked()[name] = not Ticked()[name] or nil
		Rebuild()
	end
	Menu.ModifyMenu("MENU_PROFESSIONS_FILTER", function(owner, root)
		if owner ~= dropdown or C_TradeSkillUI.IsTradeSkillGuild() then return end
		for i, name in ipairs(ORDER) do
			root:Insert(MenuUtil.CreateCheckbox(WRAP[name]:WrapTextInColorCode(TEXTS[name]), IsTicked, Toggle, name), i)
		end
		-- what the list says at each recipe's right (ReagentCost.lua): no filter,
		-- so the red cross leaves it as it is
		if not (ns.ListPrice and ns.ListPrice()) then return end
		root:CreateDivider()
		for _, what in ipairs({ "cost", "vendor", "auction" }) do
			root:CreateRadio(L.LIST_PRICES[what], function(key) return ns.ListPrice() == key end,
				function(key) ns.ListPrice(key) end, what)
		end
	end)

	-- the red cross on the Filter button: there with a colour ticked, and it
	-- clears them too
	hooksecurefunc(dropdown, "ValidateResetState", function(self)
		if Any() then self.ResetButton:Show() end
	end)
	dropdown.ResetButton:HookScript("OnClick", function()
		if not Any() then return end
		wipe(Ticked())
		Rebuild()
	end)
	dropdown:ValidateResetState()
end

-- Not reached with the addon turned off in its options (Core.lua).
RA.OnChange(function(event)
	if event ~= "PLAYER_LOGIN" then return end
	if type(RA.db.skillColors) ~= "table" then RA.db.skillColors = {} end
	-- the game loads its window when it is first opened; a client with the
	-- old window never does
	if EventUtil and EventUtil.ContinueOnAddOnLoaded then
		EventUtil.ContinueOnAddOnLoaded("Blizzard_Professions", Attach)
	end
end)
