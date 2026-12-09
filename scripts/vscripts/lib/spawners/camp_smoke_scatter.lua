--[[
	Фарм через смок (1.11f): вражеский герой под Smoke of Deceit подходит к лагерю -
	крипы лагеря разбегаются от него, а через SCATTER_TIME возвращаются на свои места.
	Лагеря берём из CampSleep._camps (lib/spawners/camp_sleep.lua), отдельного учёта нет.
	Один поиск героев в смоке на тик на всю карту.
]]

require('lib/timers')

CampSmokeScatter = CampSmokeScatter or {}

local TICK = 0.25
local TRIGGER_RADIUS = 450    -- герой в смоке ближе к центру лагеря - лагерь разбегается
local FLEE_DISTANCE = 600     -- насколько крипы отбегают от героя
local SCATTER_TIME = 3        -- через сколько секунд идут обратно
local CAMP_COOLDOWN = 6       -- лагерь не разбегается чаще (пока герой стоит в нём)

local SMOKE_MODIFIERS = { "modifier_smoke_of_deceit" }

local function IsSmoked(hero)
	for _, name in ipairs(SMOKE_MODIFIERS) do
		if hero:HasModifier(name) then return true end
	end

	return false
end

function CampSmokeScatter:_CollectSmoked()
	local list = {}
	local heroes = HeroList and HeroList:GetAllHeroes() or {}

	for _, hero in ipairs(heroes) do
		if hero and not hero:IsNull() and hero:IsAlive() and IsSmoked(hero) then
			list[#list + 1] = hero
		end
	end

	return list
end

function CampSmokeScatter:_Scatter(camp, hero, now)
	camp.smokeScatterUntil = now + CAMP_COOLDOWN

	local hpos = hero:GetAbsOrigin()

	for _, unit in pairs(camp.units or {}) do
		if unit and not unit:IsNull() and unit:IsAlive() and not unit:IsDominated()
			and unit:GetTeamNumber() == DOTA_TEAM_NEUTRALS then
			-- дом - где крип стоит, если он у лагеря; уведённого вернём в центр лагеря
			local home = unit.aa_smoke_home
			if not home then
				home = (unit:GetAbsOrigin() - camp.pos):Length2D() <= 400 and unit:GetAbsOrigin() or camp.pos
				unit.aa_smoke_home = home
			end

			local dir = unit:GetAbsOrigin() - hpos
			dir.z = 0
			if dir:Length2D() < 1 then dir = RandomVector(1) end
			local flee = unit:GetAbsOrigin() + dir:Normalized() * FLEE_DISTANCE

			unit:MoveToPosition(flee)

			Timers:CreateTimer(SCATTER_TIME, function()
				if unit:IsNull() or not unit:IsAlive() then return nil end
				-- если уже дерётся (его ударили) - не мешаем
				if unit:GetAggroTarget() then return nil end
				unit:MoveToPosition(unit.aa_smoke_home or home)
				return nil
			end)
		end
	end
end

function CampSmokeScatter:_Tick()
	if not CampSleep or not CampSleep._camps then return end

	local smoked = self:_CollectSmoked()
	if #smoked == 0 then return end

	local now = GameRules:GetGameTime()
	local r2 = TRIGGER_RADIUS * TRIGGER_RADIUS

	for _, camp in pairs(CampSleep._camps) do
		if camp.pos and not camp.hibernated and (camp.smokeScatterUntil or 0) <= now then
			for _, hero in ipairs(smoked) do
				local p = hero:GetAbsOrigin()
				local dx, dy = p.x - camp.pos.x, p.y - camp.pos.y

				if dx * dx + dy * dy <= r2 then
					self:_Scatter(camp, hero, now)
					break
				end
			end
		end
	end
end

if not CampSmokeScatter.started then
	CampSmokeScatter.started = true

	Timers:CreateTimer(TICK, function()
		local ok, err = pcall(CampSmokeScatter._Tick, CampSmokeScatter)
		if not ok then print("[CampSmokeScatter] " .. tostring(err)) end
		return TICK
	end)
end
