-- Professions Assistant: the minimap button, as other addons have theirs
-- (LibDataBroker + LibDBIcon, bundled in libs/): left-click the window,
-- right-click the Options page, drag it round the minimap. Minimap button
-- collectors and broker displays pick it up too.
local _, ns = ...
local RA, L = ns.RA, ns.L

local NAME = "ProfessionsAssistant"
local ICON = "Interface\\Icons\\Trade_BlackSmithing"

local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
local DBI = LibStub and LibStub("LibDBIcon-1.0", true)

local broker = LDB and LDB:NewDataObject(NAME, {
	type = "launcher",
	text = RA.TITLE,
	icon = ICON,
	OnClick = function(_, button)
		if button == "RightButton" then
			if ns.Options then ns.Options.Open() end
		else
			ns.UI.Toggle()
		end
	end,
	OnTooltipShow = function(tip)
		tip:AddLine(RA.TITLE, 1, 0.82, 0)
		tip:AddLine(L.MINIMAP_LEFT, 1, 1, 1)
		tip:AddLine(L.MINIMAP_RIGHT, 1, 1, 1)
		tip:AddLine(L.MINIMAP_DRAG, 0.6, 0.6, 0.6)
	end,
})

RA.OnChange(function(event)
	if event ~= "PLAYER_LOGIN" then return end
	RA.db.minimap = RA.db.minimap or {}
	RA.db.minimap.hide = nil   -- always there, no longer an option (user, 2026-12-24)
	-- LibDBIcon's own first place (225) is under another addon's button here
	-- (user, 2026-12-13: "no button"): a free one, up left, between others.
	RA.db.minimap.minimapPos = RA.db.minimap.minimapPos or 157
	if broker and DBI and not DBI:IsRegistered(NAME) then DBI:Register(NAME, broker, RA.db.minimap) end
end)
