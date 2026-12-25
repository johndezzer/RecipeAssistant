-- Copies the recipe database of What's Training? (by Sveng, MIT licence,
-- CurseForge project 324944) into this addon's
-- Data folder, as this addon's own files: Professions Assistant does not need
-- What's Training? installed. Run it again after What's Training? updates.
--
--   luajit tools/import_whatstraining.lua <AddOns folder>
--
-- Reads (Forever data, "Camelot" in What's Training?):
--   WhatsTraining/Crafting/Recipes/Camelot/*.lua          the recipe catalog
--   WhatsTraining/Crafting/RecipeSources/Index.lua        source extras
--   WhatsTraining_RecipeSources/Camelot/*.lua             NPCs, objects, sources
--   WhatsTraining_RecipeSources/Names/*.lua               localized names
-- Writes ProfessionsAssistant/Data/*.lua.

local addons = assert(arg[1], "usage: luajit import_whatstraining.lua <AddOns folder>"):gsub("[/\\]$", "")
local WT = addons .. "/WhatsTraining"
local RS = addons .. "/WhatsTraining_RecipeSources"
local OUT = addons .. "/ProfessionsAssistant/Data"

local function readXmlScripts(path)
	local f = assert(io.open(path, "rb"))
	local text = f:read("*a")
	f:close()
	local files = {}
	for file in text:gmatch('<Script file="([^"]+)"') do files[#files + 1] = file:gsub("\\", "/") end
	return files
end

-- Runs a data file in its own environment (globals land in env) with the
-- addon's (name, ns) arguments.
local function run(path, env, ns)
	local chunk = assert(loadfile(path))
	setfenv(chunk, env)
	chunk("WhatsTraining", ns)
end

-- Their files see only what data needs: no os, io, require or loadfile, so a
-- file of theirs cannot touch the machine (this runs unattended, daily).
local SAFE = {
	pairs = pairs, ipairs = ipairs, next = next, select = select, type = type,
	tostring = tostring, tonumber = tonumber, setmetatable = setmetatable,
	getmetatable = getmetatable, rawget = rawget, rawset = rawset, unpack = unpack,
	assert = assert, error = error, pcall = pcall,
	table = table, string = string, math = math,
	format = string.format, tinsert = table.insert, wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
}
local function baseEnv()
	return setmetatable({}, { __index = SAFE })
end

-- ------------------------------------------------------------ read
-- Faction names come in the catalog as ns.L.FACTION_<id>: kept as the key here,
-- the names themselves go to Factions.lua.
local catalogNs = { L = setmetatable({}, { __index = function(_, k) return k end }) }
for _, file in ipairs(readXmlScripts(WT .. "/Crafting/Recipes/Camelot/Recipes.xml")) do
	run(WT .. "/Crafting/Recipes/Camelot/" .. file, baseEnv(), catalogNs)
end
local catalog = assert(catalogNs.Recipes, "no recipe catalog")
-- reputation = { id, standing, "FACTION_id", ... } -> { {id, standing}, ... }
for _, list in pairs(catalog) do
	for _, recipe in ipairs(list) do
		local rep = recipe.reputation
		if rep then
			local pairsOut = {}
			for i = 1, #rep, 3 do pairsOut[#pairsOut + 1] = { rep[i], rep[i + 1] } end
			recipe.reputation = pairsOut
		end
	end
end

-- Faction and rank names, each locale (What's Training?'s fallbacks).
local LOCALES = { "enUS", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }
local factions, labels = {}, {}
for _, locale in ipairs(LOCALES) do
	local wt = { L = {}, locale = locale, isTBC = function() return false end }
	run(WT .. "/LocalizationFallbacks.lua", baseEnv(), wt)
	for k, v in pairs(wt.L) do
		local id = tonumber(k:match("^FACTION_(%d+)$"))
		if id then
			factions[id] = factions[id] or {}
			factions[id][locale] = v
		elseif k == "MERCHANTS_FAVOR" or k == "Journeyman" or k == "Expert" or k == "Artisan" then
			labels[k] = labels[k] or {}
			labels[k][locale] = v
		end
	end
end
-- a locale's name equal to English is only the fallback: dropped
for _, t in pairs(factions) do
	for locale, v in pairs(t) do if locale ~= "enUS" and v == t.enUS then t[locale] = nil end end
end
for _, t in pairs(labels) do
	for locale, v in pairs(t) do if locale ~= "enUS" and v == t.enUS then t[locale] = nil end end
end

local extrasNs = { RecipeSources = {} }
run(WT .. "/Crafting/RecipeSources/Index.lua", baseEnv(), extrasNs)
local extras = extrasNs.RecipeSources

local dataEnv = baseEnv()
local dataFiles = readXmlScripts(RS .. "/Camelot/Sources.xml")
for _, file in ipairs(dataFiles) do
	if not file:find("^Names/") then run(RS .. "/Camelot/" .. file, dataEnv, {}) end
end
local data = assert(rawget(dataEnv, "WhatsTraining_RecipeSourcesData"), "no source data")

local names = {}
for _, file in ipairs(readXmlScripts(RS .. "/Names/Names.xml")) do
	local locale = file:match("^(%a%a%a%a)%.lua$")
	local env = baseEnv()
	env.GetLocale = function() return locale end
	run(RS .. "/Names/" .. file, env, {})
	-- Forever's own names, added on top
	local extra = RS .. "/Camelot/Names/" .. file
	local probe = io.open(extra, "rb")
	if probe then
		probe:close()
		run(extra, env, {})
	end
	names[locale] = rawget(env, "WhatsTraining_RecipeSourcesNames")
end

-- ------------------------------------------------------------ write
local function isIdent(k) return type(k) == "string" and k:match("^[%a_][%w_]*$") end

local function sortedKeys(t)
	local keys = {}
	for k in pairs(t) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b)
		local ta, tb = type(a), type(b)
		if ta ~= tb then return ta < tb end
		return a < b
	end)
	return keys
end

local function value(v)
	local t = type(v)
	if t == "number" then
		if v == math.floor(v) and math.abs(v) < 2 ^ 53 then return ("%d"):format(v) end
		return ("%.14g"):format(v)
	elseif t == "string" then
		return ("%q"):format(v):gsub("\\\n", "\\n")
	elseif t == "boolean" then
		return tostring(v)
	elseif t == "table" then
		local parts, n = {}, #v
		for i = 1, n do parts[#parts + 1] = value(v[i]) end
		for _, k in ipairs(sortedKeys(v)) do
			if not (type(k) == "number" and k >= 1 and k <= n and k == math.floor(k)) then
				local key = isIdent(k) and k or ("[" .. value(k) .. "]")
				parts[#parts + 1] = key .. "=" .. value(v[k])
			end
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	error("cannot write a " .. t)
end

local HEADER = [[
-- Generated by tools/import_whatstraining.lua: do not edit.
-- Data from What's Training? by Sveng (MIT licence, see LICENSE-WhatsTraining.txt).
]]

local CHUNK = 400 -- statements per function (keeps each under the constant limits)

-- One file: ns[field] = { ... } built entry by entry, in chunks.
local function writeTable(file, field, t, guard)
	local out = { HEADER }
	if guard then out[#out + 1] = guard .. "\n" end
	out[#out + 1] = "local _, ns = ...\nlocal t = {}\nns." .. field .. " = t\n"
	local keys = sortedKeys(t)
	for i = 1, #keys, CHUNK do
		out[#out + 1] = "do local function fill()\n"
		for j = i, math.min(i + CHUNK - 1, #keys) do
			local k = keys[j]
			out[#out + 1] = ("t[%s]=%s\n"):format(value(k), value(t[k]))
		end
		out[#out + 1] = "end fill() end\n"
	end
	local f = assert(io.open(OUT .. "/" .. file, "wb"))
	f:write(table.concat(out))
	f:close()
	return #keys
end

local probe = io.open(OUT .. "/Names/Names.xml", "rb")
if probe then
	probe:close()
elseif package.config:sub(1, 1) == "\\" then
	os.execute(('mkdir "%s"'):format((OUT .. "/Names"):gsub("/", "\\")))
else
	os.execute(('mkdir -p "%s"'):format(OUT .. "/Names"))
end

local counts = {}
counts.recipes = 0
for _, list in pairs(catalog) do counts.recipes = counts.recipes + #list end
writeTable("Catalog.lua", "Catalog", catalog)
counts.sources = writeTable("Sources.lua", "Sources", data.sources)
counts.recipeSources = writeTable("RecipeSources.lua", "RecipeSources", data.recipes)
if data.itemNames then writeTable("ItemNames.lua", "ItemNames", data.itemNames) end
local extra = {}
for k, v in pairs(extras) do extra[k] = v end
writeTable("Extras.lua", "Extras", extra)
writeTable("Factions.lua", "Factions", factions)
writeTable("Labels.lua", "Labels", labels)
local names_xml = { '<Ui xmlns="http://www.blizzard.com/wow/ui/">\n' }
for _, locale in ipairs(sortedKeys(names)) do
	writeTable("Names/" .. locale .. ".lua", "Names", names[locale],
		('if GetLocale() ~= "%s" then return end'):format(locale))
	names_xml[#names_xml + 1] = ('    <Script file="%s.lua"/>\n'):format(locale)
end
names_xml[#names_xml + 1] = "</Ui>\n"
local f = assert(io.open(OUT .. "/Names/Names.xml", "wb"))
f:write(table.concat(names_xml))
f:close()

local vendorRecipes = 0
for _, facts in pairs(data.recipes) do if facts.vendors then vendorRecipes = vendorRecipes + 1 end end
print(("catalog %d recipes in %d professions; %d sources; %d recipes with sources, %d sold by vendors; names: %s")
	:format(counts.recipes, #sortedKeys(catalog), counts.sources, counts.recipeSources, vendorRecipes,
		table.concat(sortedKeys(names), " ")))
