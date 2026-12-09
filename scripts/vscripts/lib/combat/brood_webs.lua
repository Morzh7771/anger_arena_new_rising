if not IsServer() then return end

--[[
	Удаление паутин Broodmother игрока при смене героя (2026-11-29): после
	репика паутины оставались на карте без хозяина-Brood и продолжали давать
	свои эффекты (и мешали кэмпам). Вызывается из всех путей смены героя:
	lib/pick/hero_change.lua, items/item_repick*.lua, чит-команда.
]]

local WEB_NAME = "npc_dota_broodmother_web"

local function OwnedBy(unit, playerid)
	if unit.GetPlayerOwnerID and unit:GetPlayerOwnerID() == playerid then return true end

	local owner = unit:GetOwner()
	if owner and not owner:IsNull() and owner.GetPlayerID and owner:GetPlayerID() == playerid then
		return true
	end

	return false
end

function RemoveBroodWebs(playerid)
	if playerid == nil or playerid < 0 then return end

	local found = {}

	-- паутина неуязвима и может быть не в мире для поиска: оба способа
	local team = PlayerResource:GetTeam(playerid)
	local units = FindUnitsInRadius(team, Vector(0, 0, 0), nil, FIND_UNITS_EVERYWHERE,
		DOTA_UNIT_TARGET_TEAM_FRIENDLY, DOTA_UNIT_TARGET_ALL,
		DOTA_UNIT_TARGET_FLAG_INVULNERABLE + DOTA_UNIT_TARGET_FLAG_OUT_OF_WORLD,
		FIND_ANY_ORDER, false)

	for _, unit in ipairs(units) do
		if unit:GetUnitName() == WEB_NAME then found[unit] = true end
	end

	for _, unit in ipairs(Entities:FindAllByClassname(WEB_NAME)) do found[unit] = true end

	for unit, _ in pairs(found) do
		if not unit:IsNull() and OwnedBy(unit, playerid) then UTIL_Remove(unit) end
	end
end
