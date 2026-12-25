-- Professions Assistant: loaded first. A Lua error from this addon's files is also
-- printed in the chat, red, once each: the game's error popups are off on
-- Forever, so a broken load was invisible (user, 2026-12-13: no minimap
-- button, no Options page, and no word why).
local ADDON = ...   -- its folder, in every error of its files
local errors, shown = {}, {}
local prev = geterrorhandler and geterrorhandler()

local function Say(s)
	if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffff4040Professions Assistant error:|r " .. s) end
end

if seterrorhandler then
	seterrorhandler(function(msg, ...)
		local s = tostring(msg)
		if s:find(ADDON, 1, true) and not shown[s] then
			shown[s] = true
			errors[#errors + 1] = s
			pcall(Say, s)
		end
		if prev then return prev(msg, ...) end
	end)
end

-- Errors from loading time again once the chat is surely up.
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
-- the game blocked one of our calls (user, 2026-12-13: a popup naming no
-- function): which, in the chat
f:RegisterEvent("ADDON_ACTION_BLOCKED")
f:RegisterEvent("ADDON_ACTION_FORBIDDEN")
f:SetScript("OnEvent", function(_, event, addon, func)
	if event == "PLAYER_LOGIN" then
		for _, s in ipairs(errors) do Say(s) end
	elseif addon == ADDON then
		Say(event .. ": " .. tostring(func) .. (InCombatLockdown and InCombatLockdown() and " (in combat)" or ""))
	end
end)
