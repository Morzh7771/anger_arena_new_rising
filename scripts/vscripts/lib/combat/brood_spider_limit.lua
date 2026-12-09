if not IsServer() then return end

--[[
	Лимит паучков Broodmother (2026-11-28): не больше MAX_SPIDERS спайдерлингов и
	спайдеритов одного хозяина одновременно. Появился 21-й - умирает самый старый.

	Без лимита Brood за минуту фарма набирала 40-60 пауков: каждый - юнит с ИИ,
	поиском цели и модификаторами, это заметно грузило серверный тик.
	Подключается из lib/combat/summon_power.lua.
]]

require('lib/combat/summon_utils')

BroodSpiderLimit = BroodSpiderLimit or {}

BroodSpiderLimit.MAX_SPIDERS = 20

local SPIDER_NAMES = {
	["npc_dota_broodmother_spiderling"] = true,
	["npc_dota_broodmother_spiderite"] = true,
}

local SPEED_CAP_MODIFIER = "modifier_brood_spider_speed_cap"

-- Новые пауки копятся и разбираются раз в кадр (2026-11-29): при массовом
-- призыве (десятки пауков за кадр) список хозяина чистится один раз, а не
-- на каждого паука.
BroodSpiderLimit.queue = BroodSpiderLimit.queue or {}

function BroodSpiderLimit:Add(unit)
	if not unit or unit:IsNull() or not unit:IsAlive() then return end

	-- в паутине лимит скорости снят - паукам свой потолок 900
	if not unit:HasModifier(SPEED_CAP_MODIFIER) then
		unit:AddNewModifier(unit, nil, SPEED_CAP_MODIFIER, {})
	end

	if not unit.aa_spider_born then
		self.born_seq = (self.born_seq or 0) + 1
		unit.aa_spider_born = self.born_seq
	end

	self.queue[#self.queue + 1] = unit
	if self.flushing then return end
	self.flushing = true

	Timers:CreateTimer(FrameTime(), function()
		self.flushing = nil
		local queue = self.queue
		self.queue = {}
		self:Flush(queue)
		return nil
	end)
end

-- лишнего паука убираем тихо: без модели на кадр смерти, без рэгдолла/партикла
local function KillQuietly(spider)
	if spider:IsNull() or not spider:IsAlive() then return end
	spider:AddNoDraw()
	spider:ForceKill(false)
end

-- Все живые пауки хозяина берутся с карты, а не из своего списка (2026-11-29):
-- раньше паук, у которого при разборе ещё не было хозяина, выпадал из учёта,
-- и умирали не самые старые. Возраст - метка aa_spider_born (без метки = самый старый).
local function Age(spider)
	return spider.aa_spider_born or -1
end

function BroodSpiderLimit:Flush(queue)
	local heroes, retry = {}, {}

	for _, unit in ipairs(queue) do
		if not unit:IsNull() and unit:IsAlive() then
			local hero = SummonUtils:GetOwnerHero(unit)

			if hero and not hero:IsNull() then
				heroes[hero] = true
			elseif (unit.aa_spider_tries or 0) < 10 then
				unit.aa_spider_tries = (unit.aa_spider_tries or 0) + 1
				retry[#retry + 1] = unit
			end
		end
	end

	for hero, _ in pairs(heroes) do
		local alive = {}
		local units = FindUnitsInRadius(hero:GetTeamNumber(), Vector(0, 0, 0), nil, FIND_UNITS_EVERYWHERE,
			DOTA_UNIT_TARGET_TEAM_FRIENDLY, DOTA_UNIT_TARGET_BASIC,
			DOTA_UNIT_TARGET_FLAG_INVULNERABLE + DOTA_UNIT_TARGET_FLAG_OUT_OF_WORLD + DOTA_UNIT_TARGET_FLAG_NOT_ILLUSIONS,
			FIND_ANY_ORDER, false)

		for _, spider in ipairs(units) do
			if SPIDER_NAMES[spider:GetUnitName()] and spider:IsAlive()
				and SummonUtils:GetOwnerHero(spider) == hero then
				alive[#alive + 1] = spider
			end
		end

		local extra = #alive - self.MAX_SPIDERS

		if extra > 0 then
			table.sort(alive, function(a, b)
				local ta, tb = Age(a), Age(b)
				if ta ~= tb then return ta < tb end
				return a:entindex() < b:entindex()
			end)

			for index = 1, extra do KillQuietly(alive[index]) end
		end
	end

	for _, unit in ipairs(retry) do self:Add(unit) end
end

if not BroodSpiderLimit.listening then
	BroodSpiderLimit.listening = true

	ListenToGameEvent("npc_spawned", function(event)
		local unit = event.entindex and EntIndexToHScript(event.entindex)

		if not unit or unit:IsNull() or not unit.GetUnitName then return end
		if not SPIDER_NAMES[unit:GetUnitName()] then return end
		if unit:IsIllusion() then return end

		-- хозяина движок ставит после создания юнита: Add разбирает очередь
		-- кадром позже, хозяин к тому времени уже есть
		BroodSpiderLimit:Add(unit)
	end, nil)
end
