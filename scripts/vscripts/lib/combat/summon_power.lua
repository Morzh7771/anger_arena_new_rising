if not IsServer() then return end

--[[
	Бафф суммонов от характеристик хозяина (modifier_summon_power).
	Коэффициенты - scripts/npc/summon_power.kv, кто получает - SummonUtils:IsPowerTarget.

	Основной путь - способность summon_power_passive в файлах юнитов героев
	(scripts/npc/heroes/*/unit.txt): движок сам вешает модификатор при создании
	юнита, без таймеров и обходов карты.

	Здесь - запасной путь для суммонов, которых нет в файлах героев
	(предметы, крипы с подчинением при спавне и т.п.): при появлении юнита
	пробуем выдать бафф несколько кадров, пока у него не появится хозяин.
]]

require('lib/combat/summon_utils')
require('lib/combat/brood_spider_limit') -- не больше 20 пауков Broodmother

SummonPower = SummonPower or {}

local MODIFIER = "modifier_summon_power"

-- ---------------------------------------------------------------- доли хозяина
-- Бонусы modifier_summon_power ДЕЛЯТСЯ на число живых суммонов хозяина
-- (2026-11-28): один суммон получает 100%, десять - по 1/10. Умер суммон -
-- остальные сразу пересчитываются и забирают его долю (ХП с сохранением
-- процента здоровья). Все бонусы делятся линейно (броня - плоское число, её
-- доля тоже плоская). ХП делится только между теми, кому ХП положено (без
-- зомби Андаинга, змеек Шамана и т.п. - modifier.no_health).
--
-- Статы героя опрашивает ОДИН таймер на хозяина раз в update_interval, а не
-- каждый суммон сам: при 20 пауках это 1 опрос вместо 20.

local CONFIG

local function Num(key)
	if not CONFIG then
		local kv = LoadKeyValues("scripts/npc/summon_power.kv") or {}
		CONFIG = kv.summon_power or kv
	end

	return tonumber(CONFIG[key]) or 0
end

-- groups[hero] = { members = { [modifier] = true }, timer = name }
SummonPower.groups = SummonPower.groups or {}

local function IsLiveMember(mod)
	if not mod or mod:IsNull() then return false end

	local parent = mod:GetParent()
	return parent ~= nil and not parent:IsNull() and parent:IsAlive()
end

function SummonPower:Register(hero, mod)
	if not hero or hero:IsNull() or not mod then return end

	local group = self.groups[hero]

	if not group then
		group = { members = {} }
		self.groups[hero] = group
	end

	group.members[mod] = true
	self:_ScheduleRecalc(hero, group)
	self:_StartGroupTimer(hero, group)
end

-- Пересчёт долей батчем (2026-11-29): при перепризыве пауков за кадр
-- появлялись/умирали десятки суммонов, и каждый Register сразу пересчитывал
-- ВСЕХ суммонов хозяина - N^2 ApplyShare, CalculateGenericBonuses и пакетов
-- клиентам. Теперь любые изменения состава за RECALC_DELAY сливаются в один
-- пересчёт на хозяина.
SummonPower.RECALC_DELAY = 0.15

function SummonPower:_ScheduleRecalc(hero, group)
	if group.pending then return end
	group.pending = true

	Timers:CreateTimer(self.RECALC_DELAY, function()
		group.pending = nil
		if hero:IsNull() or self.groups[hero] ~= group then return nil end
		self:RecalculateGroup(hero)
		return nil
	end)
end

function SummonPower:Unregister(hero, mod)
	local group = hero and self.groups[hero]
	if not group then return end

	group.members[mod] = nil

	-- в кадр смерти юнит ещё числится живым - пересчёт позже, один на всех
	self:_ScheduleRecalc(hero, group)
end

function SummonPower:_StartGroupTimer(hero, group)
	if group.timer then return end

	local interval = Num("update_interval")
	if interval <= 0 then interval = 1 end

	group.timer = DoUniqueString("summon_power_group")

	Timers:CreateTimer(group.timer, {
		endTime = interval,
		callback = function()
			if self.groups[hero] ~= group then return nil end

			if hero:IsNull() or not self:RecalculateGroup(hero) then
				-- суммонов не осталось - группа и таймер больше не нужны
				self.groups[hero] = nil
				group.timer = nil
				return nil
			end

			return interval
		end
	})
end

-- полные (неделённые) бонусы от статов героя - один опрос героя на всю группу
function SummonPower:GetFullValues(hero)
	local agi = hero:GetAgility()
	local str = hero:GetStrength()
	local int = hero:GetIntellect(false)

	local v = {
		armor = hero:GetPhysicalArmorValue(false) * Num("armor_pct") / 100,
		attack_speed = hero:GetIncreasedAttackSpeed(false) * 100 * Num("attack_speed_pct") / 100,
		move_speed = agi * Num("move_speed_per_agi"),
		pierce = math.min(agi * Num("armor_pierce_per_agi"), Num("armor_pierce_max")),
		damage = hero:GetAverageTrueAttackDamage(nil) * Num("damage_pct") / 100 + int * Num("damage_per_int"),
		health = hero:GetMaxHealth() * Num("health_pct") / 100,
		resist = math.min(str * Num("damage_resist_per_str"), Num("damage_resist_max")),
		magic_resist = math.min(int * Num("magic_resist_per_int"), Num("magic_resist_max")),
	}

	-- Vladmir's Pact (1.11f): плоские бонусы x summon_power_pct%; процентные (пробитие брони, резисты)
	-- тоже растут, но не выше своих пределов - пределы Pact не поднимает
	local pact = hero:FindModifierByName("modifier_item_ristuls_devotion_2")
	local item = pact and pact:GetAbility()
	if item and not item:IsNull() then
		local mult = item:GetSpecialValueFor("summon_power_pct") / 100
		if mult > 0 then
			for key, value in pairs(v) do v[key] = value * mult end
			v.pierce = math.min(v.pierce, Num("armor_pierce_max"))
			v.resist = math.min(v.resist, Num("damage_resist_max"))
			v.magic_resist = math.min(v.magic_resist, Num("magic_resist_max"))
		end
	end

	return v
end

-- процентные бонусы - не делятся между суммонами (1.11f)
local NOT_SHARED = { pierce = true, resist = true, magic_resist = true }

-- бруёлинги Brewmaster (Primal Split): каждый считается отдельно, без деления
local function IsSoloMember(mod)
	if mod.aa_solo == nil then
		local parent = mod:GetParent()
		local name = parent and not parent:IsNull() and parent:GetUnitName() or ""
		mod.aa_solo = string.find(name, "npc_dota_brewmaster_", 1, true) == 1
	end

	return mod.aa_solo
end

local MEMBER_MULT = {} -- 1.11f: x1.25 для Plague Ward убран, вместо него подняты базовые статы вардов
local function MemberMult(mod)
	if mod.aa_mult == nil then
		local parent = mod:GetParent()
		local name = parent and not parent:IsNull() and parent:GetUnitName() or ""
		mod.aa_mult = 1
		for prefix, m in pairs(MEMBER_MULT) do
			if string.find(name, prefix, 1, true) == 1 then mod.aa_mult = m end
		end
	end
	return mod.aa_mult
end

-- пересчитать доли всех суммонов хозяина; false - живых суммонов нет
function SummonPower:RecalculateGroup(hero)
	local group = self.groups[hero]
	if not group or not hero or hero:IsNull() then return false end

	local count, hp_count, alive, kept = 0, 0, 0, 0

	-- (2026-12-19) из группы выкидываем только уничтоженные модификаторы. Юнит, который
	-- временно "не жив" (Cosmic Horror Bex и т.п.), остаётся в группе: раньше его выкидывали
	-- навсегда (поиск хозяина у него уже остановлен), и он до конца жизни носил долю из момента
	-- выпадения - +146 ХП и 3% пробития против +856 и 38.5% у свежих малых.
	-- Умерший юнит снимает модификатор сам (RemoveOnDeath -> Unregister).
	for mod, _ in pairs(group.members) do
		local parent = mod and not mod:IsNull() and mod:GetParent()
		if not parent or parent:IsNull() then
			group.members[mod] = nil
		else
			kept = kept + 1
		end
	end

	for mod, _ in pairs(group.members) do
		if IsLiveMember(mod) then
			alive = alive + 1
			-- бруёлинги Brewmaster (1.11f) не делят бафф: каждый получает полный
			if not IsSoloMember(mod) then
				count = count + 1
				if not mod.no_health then hp_count = hp_count + 1 end
			end
		end
	end

	if kept == 0 then return false end
	if alive == 0 then return true end

	local full = self:GetFullValues(hero)
	local share, solo = {}, {}

	-- проценты (пробитие брони, резисты) не делятся (1.11f): капы уже применены
	-- к полному значению, каждый суммон получает его целиком
	for key, value in pairs(full) do
		share[key] = (NOT_SHARED[key] or count == 0) and value or value / count
		solo[key] = value
	end

	local hp_share = hp_count > 0 and full.health / hp_count or 0

	for mod, _ in pairs(group.members) do
		if not IsLiveMember(mod) then
			-- пропуск: долю получит на следующем пересчёте, когда снова будет жив
		elseif IsSoloMember(mod) then
			solo.health = mod.no_health and 0 or full.health
			mod:ApplyShare(solo)
		else
			share.health = mod.no_health and 0 or hp_share
			local mult = MemberMult(mod)
			if mult ~= 1 then
				local scaled = {}
				for key, value in pairs(share) do scaled[key] = value * mult end
				mod:ApplyShare(scaled)
			else
				mod:ApplyShare(share)
			end
		end
	end

	return true
end

function SummonPower:TryApply(unit)
	if not unit or unit:IsNull() then return true end
	if unit:HasModifier(MODIFIER) then return true end
	if not SummonUtils:IsPowerTarget(unit) then return false end

	local hero = SummonUtils:GetOwnerHero(unit)

	if not hero or hero:IsNull() then return false end

	unit:AddNewModifier(hero, nil, MODIFIER, {})

	-- видимая пассивка с коэффициентами, как у суммонов из файлов героев. Бафф
	-- уже висит - её собственный не создаётся (summon_power_passive.lua)
	if not unit:HasAbility("summon_power_passive") then
		local ability = unit:AddAbility("summon_power_passive")
		if ability then ability:SetLevel(1) end
	end

	return true
end

-- Выдать бафф сразу или ждать, пока у юнита появится хозяин (до 10 кадров).
-- Для крипов, которых приручили (Chen, Enchantress, Dominator), когда их
-- уже не спавнили: npc_spawned для них не приходит.
function SummonPower:ApplyWhenReady(unit)
	if SummonPower:TryApply(unit) then return end

	local tries = 0

	Timers:CreateTimer(FrameTime(), function()
		if SummonPower:TryApply(unit) then return nil end

		tries = tries + 1
		if tries >= 10 then return nil end

		return FrameTime()
	end)
end

if not SummonPower.listening then
	SummonPower.listening = true

	ListenToGameEvent("npc_spawned", function(event)
		local unit = event.entindex and EntIndexToHScript(event.entindex)

		if not unit or unit:IsNull() then return end
		-- нейтральные крипы лагерей хозяина не имеют: раньше на каждый спавн крипа шло до
		-- 10 попыток по кадру (~1500 вызовов в минуту). Приручённых ловит SweepDominated.
		if unit:GetTeamNumber() == DOTA_TEAM_NEUTRALS then return end
		if unit.IsRealHero and unit:IsRealHero()
			and string.find(unit:GetUnitName() or "", "npc_dota_lone_druid_bear", 1, true) ~= 1 then return end
		if unit:HasModifier(MODIFIER) then return end

		if SummonPower:TryApply(unit) then return end

		local tries = 0

		Timers:CreateTimer(FrameTime(), function()
			if SummonPower:TryApply(unit) then return nil end

			tries = tries + 1
			if tries >= 10 then return nil end

			return FrameTime()
		end)
	end, nil)
end

-- Приручённые Enchantress (enchantress_enchant) и Chen не всегда проходят через
-- событие доминации: раз в секунду проверяем доминированных юнитов сами.
-- Бафф получает только тот, кому он положен (IsPowerTarget), остальных пропускаем.
SummonPower.SWEEP_INTERVAL = 1

function SummonPower:SweepDominated()
	-- Без DOTA_TEAM_NEUTRALS (2026-11-28): задоминированный крип переходит в команду
	-- хозяина, а поиск по нейтралам каждую секунду перебирал все ~400 крипов лагерей
	for _, team in ipairs({ DOTA_TEAM_GOODGUYS, DOTA_TEAM_BADGUYS }) do
		local units = FindUnitsInRadius(team, Vector(0, 0, 0), nil, FIND_UNITS_EVERYWHERE,
			DOTA_UNIT_TARGET_TEAM_FRIENDLY, DOTA_UNIT_TARGET_ALL, -- свои у каждой команды: без тройного прохода по всем юнитам
			DOTA_UNIT_TARGET_FLAG_NOT_ILLUSIONS, FIND_ANY_ORDER, false)

		for _, unit in ipairs(units) do
			if unit:IsDominated() and not unit:HasModifier(MODIFIER) then
				self:ApplyWhenReady(unit)
			end
		end
	end
end

if not SummonPower.sweeping then
	SummonPower.sweeping = true

	Timers:CreateTimer(SummonPower.SWEEP_INTERVAL, function()
		SummonPower:SweepDominated()
		return SummonPower.SWEEP_INTERVAL
	end)
end
