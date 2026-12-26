-- Professions Assistant: the profession window's own Filter menu gets the
-- recipes' colours, by the chance of a skill-up: orange, yellow, green (user,
-- 2026-12-26). None ticked: the list as the game has it. The game builds its
-- list as always; what is not of a ticked colour is taken out of it after, and
-- what is left sorted by what a craft costs (ReagentCost.lua).
local _, ns = ...
local RA, L = ns.RA, ns.L

-- What is ticked, kept for the character: { orange = true, ... }
local function Ticked() return RA.db.skillColors end

local function Any() return next(Ticked()) ~= nil end

-- The game's difficulties by our names; a recipe of no other is grey.
local ORDER = { "orange", "yellow", "green" }
local function NameOf(difficulty)
	local D = Enum.TradeskillRelativeDifficulty
	return (difficulty == D.Optimal and "orange") or (difficulty == D.Medium and "yellow")
		or (difficulty == D.Easy and "green") or nil
end

-- Out of the list's tree: the recipes of other colours, then the headings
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

local lastProfession

local function AfterInit(page)
	local info = page.professionInfo
	local changed = info and info.professionID ~= lastProfession
	lastProfession = info and info.professionID
	local list = page.RecipeList
	local provider = list.ScrollBox:GetDataProvider()
	if not (provider and provider.GetRootNode) then return end
	local pruned = Any()
	local left = pruned and Prune(provider:GetRootNode())
	local sorted = ns.SortByCost and ns.SortByCost(provider:GetRootNode())
	if not (pruned or sorted) then return end
	provider:Invalidate()
	if pruned then list.NoResultsText:SetShown(not left) end
	-- A profession just opened shows its first recipe: the first one now. One
	-- opened at a recipe: the list goes to where that one is now.
	local open = info and info.openRecipeID
	if not (changed or open) then return end
	for _, node in provider:EnumerateEntireRange() do
		local recipe = node:GetData().recipeInfo
		if recipe and not recipe.isRecraft and (not open or recipe.recipeID == open) then
			list:SelectRecipe(recipe, open ~= nil)
			break
		end
	end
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

	hooksecurefunc(page, "Init", AfterInit)
	-- closed: opened again, even on the same profession, it starts anew
	hooksecurefunc(page, "Reset", function() lastProfession = nil end)

	local COLORS = { orange = DIFFICULT_DIFFICULTY_COLOR, yellow = FAIR_DIFFICULTY_COLOR, green = EASY_DIFFICULTY_COLOR }
	local TEXTS = { orange = L.FILTER_ORANGE, yellow = L.FILTER_YELLOW, green = L.FILTER_GREEN }
	local function IsTicked(name) return Ticked()[name] == true end
	local function Toggle(name)
		Ticked()[name] = not Ticked()[name] or nil
		Rebuild()
	end
	Menu.ModifyMenu("MENU_PROFESSIONS_FILTER", function(owner, root)
		if owner ~= dropdown or C_TradeSkillUI.IsTradeSkillGuild() then return end
		for i, name in ipairs(ORDER) do
			-- right under the game's "Has skill up", the menu's first line
			root:Insert(MenuUtil.CreateCheckbox(COLORS[name]:WrapTextInColorCode(TEXTS[name]), IsTicked, Toggle, name), i + 1)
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
