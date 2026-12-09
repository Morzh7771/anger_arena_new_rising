--[[
 Creep Spawner System. Causer - CryDeS

 UPDATED:
 1) Random respawn per spawner after FULL camp clear:
    - When the last creep on a camp dies -> schedule next spawn in random time [30..60] seconds
    - When timer fires:
        * if camp is BLOCKED (hero/ward/unit inside trigger) -> DO NOT SPAWN, schedule AGAIN [30..60]
        * if camp is UNBLOCKED -> spawn

 2) Camp stacking system (WAVE-BASED):
    - Each spawned pack is a "wave" (waveId).
    - waveCount (stack count) = number of ACTIVE waves (wave alive > 0).
      Wave stays active as long as at least 1 creep of that wave is alive.
    - Проверка стака одна на все лагеря и идёт по отметке минуты (:00), как в доте,
      а не по личному таймеру лагеря. Условия на лагерь с живыми крипами и waveCount < 3:
        * в боксе стоит посторонний (герой, вард, чужой/задоминированный крип) -> не спавним;
        * бокс пуст, крипы лагеря отведены -> стак ГАРАНТИРОВАННО (ручной пулл);
        * крипы лагеря стоят дома -> ролл 25% на автостак.
    - If waveCount == 3 -> stacking stops.
    - If any wave dies completely -> waveCount decreases -> stacking can resume.

 3) CAMP BLOCKED STATUS:
    - blocked = в spawnbox есть живой ПОСТОРОННИЙ юнит (hero/ward/allowed "other"/чужой крип)
    - собственные живые крипы лагеря блокировкой НЕ считаются: раньше считались, из-за чего
      автостак не срабатывал вообще никогда - лагерь с крипами дома всегда был "заблокирован"
]]

CreepSpawner = CreepSpawner or class({})

LinkLuaModifier("modifier_dominate_protection", 'lib/spawners/modifier_dominate_protection', LUA_MODIFIER_MOTION_NONE)

require("lib/timers")
require("lib/spawners/camp_respawn_ring")
require("lib/spawners/spawn_budget")
require("lib/spawners/camp_evolution")

local DEBUG = IsInToolsMode()
local FORCE_DEBUG = false
local CONFIG_PATH = "scripts/npc/creep_spawners.kv"
local CHANCE_ELITE = 10

local CREEP_SPAWN_TIME = 60 -- kept for compatibility
local CREEP_RANDOM_OFFSET = 50
-- радиус круга, по которому расставляются крипы одной волны
local CREEP_SPAWN_RING = 120

-- Раньше шаг был 0.005, а тик Timers - 0.01, то есть задержки 0.005/0.010/0.015
-- схлопывались в один-два кадра и весь пак создавался разом.
local SPAWN_DELAY_PER_UNIT = 0.03
local SPAWN_DELAY_LIMIT = 0.4

-- Разброс между ЛАГЕРЯМИ.
--
-- Стак катится на отметке минуты сразу по всем 50 лагерям, и раньше все они
-- лезли в CreateUnitByName в одном и том же окне 0.25 с: полторы сотни
-- созданий юнитов за четверть секунды. CreateUnitByName - один из самых
-- дорогих вызовов в Lua-API доты (сущность, модель, KV, FindClearSpace на
-- забитом лагере), отсюда и пила в кадре.
--
-- Само решение "стакать или нет" и проверка бокса как были на отметке минуты,
-- так и остались. Разъезжается только момент создания юнитов, на глаз это
-- незаметно.
local SPAWN_CAMP_SPREAD = 1.0

-- per-spawner respawn delay after full clear
local RESPAWN_MIN = 30
local RESPAWN_MAX = 60

-- stacking config
local STACK_INTERVAL = 60
local STACK_CHANCE = 25
-- шанс автостака растёт: каждые STACK_CHANCE_STEP_MIN минут матча +STACK_CHANCE_STEP
-- (25% -> на 25-й мин 45%, на 50-й 65%, на 75-й 85%, дальше 100%)
local STACK_CHANCE_STEP_MIN = 25
local STACK_CHANCE_STEP = 20
local STACK_CHANCE_MAX = 100
local STACK_MAX = 3
local STACK_TICK_TIMER = "CreepSpawnerStackTick"

-------------------------------------------- СОСТАВ ЛАГЕРЕЙ --------------------------------------------------------
-- Состав пака катится заново на каждой волне. Число крипов = число строк в
-- creep_spawners.kv у лагеря (сами имена оттуда больше не используются).
-- Есть командиры - один из них всегда первый и всегда в одиночку, остальные
-- места - случайные помощники. Без командиров (малые лагеря) все места случайные.
local P = "npc_dota_neutral_"
local CAMP_POOLS = {
	easy = {
		leaders = {},
		helpers = {
			P.."gnoll_assassin", P.."ghost", P.."harpy_scout", P.."harpy_storm",
			P.."kobold", P.."kobold_tunneler", P.."kobold_taskmaster", P.."fel_beast",
			P.."forest_troll_berserker", P.."forest_troll_high_priest",
		},
	},
	normal = {
		leaders = {
			P.."ogre_mauler", P.."polar_furbolg_champion", P.."dark_troll_warlord",
			P.."odobenus_frostmage", P.."eimermole_foreman",
		},
		helpers = {
			P.."ogre_magi", P.."polar_furbolg_ursa_warrior", P.."dark_troll",
			P.."odobenus_footman", P.."satyr_soulstealer", P.."satyr_trickster",
			P.."radigull",
			P.."eimermole",
		},
	},
	hard = {
		leaders = {
			P.."alpha_wolf", P.."centaur_khan",
			P.."enraged_wildkin", P.."satyr_hellcaller",
		},
		helpers = {
			P.."giant_wolf", P.."centaur_outrunner", P.."wildkin", P.."mud_golem",
			P.."satyr_soulstealer", P.."ogre_magi", P.."eimermole",
		},
	},
	ancient = {
		leaders = {
			P.."black_dragon", P.."ice_shaman", P.."granite_golem",
			P.."big_thunder_lizard", P.."prowler_shaman",
			P.."ogre_seal",
		},
		helpers = {
			P.."black_drake", P.."frostbitten_golem", P.."rock_golem",
			P.."small_thunder_lizard", P.."prowler_acolyte",
			P.."ogre_seal_pup",
		},
	},
	necro = {
		leaders = { "npc_aa_creep_ghost_big", "npc_necronomicon_warrior_3" },
		helpers = {
			"npc_aa_creep_ghost_small_blue", "npc_aa_creep_ghost_small_red",
			"npc_aa_creep_ghost_small_green", "npc_necronomicon_archer_3",
		},
	},
}

-- пулы нужны эволюции лагерей (lib/spawners/camp_evolution.lua)
CreepSpawner.CAMP_POOLS = CAMP_POOLS

-- случайный состав волны на count мест
local function RollCampCreeps(spawnerType, count, fallback)
	local pool = CAMP_POOLS[spawnerType]
	if not pool or #pool.helpers == 0 then return fallback end

	local list = {}
	local first = 1
	if #pool.leaders > 0 then
		list[1] = pool.leaders[RandomInt(1, #pool.leaders)]
		first = 2
	end
	for i = first, count do
		list[i] = pool.helpers[RandomInt(1, #pool.helpers)]
	end
	return list
end

-------------------------------------------- HELPERS ----------------------------------------------------------------

local function TableCount(t)
	local c = 0
	for _, _ in pairs(t) do c = c + 1 end
	return c
end

function emptyFunc(...) end

-------------------------------------------- PUBLIC -----------------------------------------------------------------

function CreepSpawner:Init()
	self.onSpawnCallbacks = {}
	self.onDeathCallbacks = {}
	self.onCampClearCallbacks = {}

	self.spawnTime = CREEP_SPAWN_TIME
	self.spawnEnabled = true

	self.spawners, self.creepCount = self:_parseSpawners(CONFIG_PATH)

	if DEBUG then self.preacachedCount = 0 end

	-- "blocked" map via triggers (spawnbox style)
	-- _spawnerCounts[name][unit] = true if unit is inside the camp trigger
	self._spawnerCounts = self._spawnerCounts or {}

	-- total alive per camp
	self._spawnerAlive = self._spawnerAlive or {}

	-- крипы, которые уже запланированы к созданию, но ещё не появились:
	-- пока они в очереди, лагерь не должен считаться пустым
	self._spawnerPending = self._spawnerPending or {}

	-- respawn timer flags (avoid multiple timers)
	self._spawnerRespawnTimer = self._spawnerRespawnTimer or {}

	-- spawner_info lookup
	self._spawnerInfoByName = self._spawnerInfoByName or {}

	-- entindex -> { spawnerName=..., waveId=... }
	self._unitMetaByEntindex = self._unitMetaByEntindex or {}

	-- waves per spawner:
	-- _spawnerWaves[name] = { [waveId] = { alive=int, expected=int } }
	self._spawnerWaves = self._spawnerWaves or {}
	self._spawnerNextWaveId = self._spawnerNextWaveId or {}

	-- общий тик стака по отметке минуты
	self._stackTickerActive = false

	-- лагеря, у которых триггер на карте живой: видели там собственного крипа.
	-- Без этого у лагеря без триггера бокс всегда считался бы пустым и он
	-- стакался бы гарантированно каждую минуту
	self._spawnerBoxSeen = self._spawnerBoxSeen or {}

	self:StopSpawning()

	-- прекеш всех юнитов из пулов (каждый один раз)
	local precached = {}
	for _, pool in pairs(CAMP_POOLS) do
		for _, list in pairs({ pool.leaders, pool.helpers }) do
			for _, creepname in ipairs(list) do
				if not precached[creepname] then
					precached[creepname] = true
					PrecacheUnitByNameAsync(creepname, emptyFunc)
				end
			end
		end
	end

	for spawner_info, creeps in pairs(self.spawners) do
		for _, creepname in pairs(creeps) do
			if not precached[creepname] then
				precached[creepname] = true
				PrecacheUnitByNameAsync(creepname, emptyFunc)
			end
		end

		local name = spawner_info.name

		self._spawnerCounts[name] = self._spawnerCounts[name] or {}
		self._spawnerAlive[name] = self._spawnerAlive[name] or 0
		self._spawnerPending[name] = self._spawnerPending[name] or 0
		self._spawnerRespawnTimer[name] = self._spawnerRespawnTimer[name] or false

		self._spawnerInfoByName[name] = spawner_info

		self._spawnerWaves[name] = self._spawnerWaves[name] or {}
		self._spawnerNextWaveId[name] = self._spawnerNextWaveId[name] or 0
	end

	-- Listen for deaths of spawned creeps (registered once)
	if not self._deathListenerRegistered then
		self._deathListenerRegistered = true

		ListenToGameEvent("entity_killed", function(event)
			local entindex = event and event.entindex_killed
			if not entindex then return end

			local meta = self._unitMetaByEntindex[entindex]
			if not meta then return end

			local killed = EntIndexToHScript(entindex)
			local attacker = event.entindex_attacker and EntIndexToHScript(event.entindex_attacker)

			self:_OnCreepKilled(entindex, meta.spawnerName, meta.waveId, killed, attacker)
		end, nil)
	end
end

function CreepSpawner:StartSpawning()
	self:SpawnCreeps()
	self:_StartStackTicker()
end

function CreepSpawner:StopSpawning()
	Timers:RemoveTimer("CreepSpawner")
	Timers:RemoveTimer(STACK_TICK_TIMER)
	CampRespawnRing:StopAll()
	self._stackTickerActive = false

	if self.spawners then
		for spawner_info, _ in pairs(self.spawners) do
			local name = spawner_info.name
			Timers:RemoveTimer("CreepSpawnerRespawn_" .. name)
			self._spawnerRespawnTimer[name] = false
		end
	end
end

function CreepSpawner:SetEnable(bVal) self.spawnEnabled = bVal end
function CreepSpawner:GetEnable() return self.spawnEnabled end

-- initial spawn for camps that are empty
function CreepSpawner:SpawnCreeps()
	if not self.spawnEnabled then return end

	for spawner_info, _ in pairs(self.spawners) do
		local name = spawner_info.name
		if self:_GetCampPopulation(name) <= 0 then
			self:_SpawnFreshCamp(spawner_info)
		end
	end
end

function CreepSpawner:RegisterOnSpawnCallback(func) table.insert(self.onSpawnCallbacks, func) end
function CreepSpawner:UnregisterOnSpawnCallback(func) table.remove(self.onSpawnCallbacks, func) end

function CreepSpawner:RegisterOnDeathCallback(func) table.insert(self.onDeathCallbacks, func) end
function CreepSpawner:UnregisterOnDeathCallback(func) table.remove(self.onDeathCallbacks, func) end

-- дёргается один раз в момент, когда на кемпе умер последний крип
-- (именно на это событие вешается дроп безумрудов)
function CreepSpawner:RegisterOnCampClearCallback(func) table.insert(self.onCampClearCallbacks, func) end
function CreepSpawner:UnregisterOnCampClearCallback(func) table.remove(self.onCampClearCallbacks, func) end

-------------------------------------------- PRIVATE -----------------------------------------------------------------

function CreepSpawner:_parseSpawners(sSettingsFile)
	local temp = LoadKeyValues(sSettingsFile)
	local ret = {}

	local creepCount = 0

	for spawner_name, spawner_table in pairs(temp) do
		local entity = Entities:FindByName(nil, spawner_name)

		if not entity then
			print("Failed to parse point, there is not point on map, point =", spawner_name)
		else
			local spawner_info = {
				name = spawner_name,
				pos = entity:GetAbsOrigin(),
				direction = entity:GetForwardVector(),
				spawner_type = spawner_table["type"]
			}

			-- лагерь растёт после каждой дуэли (lib/spawners/camp_evolution.lua)
			if tonumber(spawner_table["evolve"] or 0) == 1 then
				CampEvolution:SetupSpawner(spawner_info)
			end

			local creeps = spawner_table["creeps"]
			ret[spawner_info] = creeps

			for _, _ in pairs(creeps) do
				creepCount = creepCount + 1
			end
		end
	end

	return ret, creepCount
end

function CreepSpawner:_notifyCallbackList(callback_list, arg_kv)
	for _, callback in pairs(callback_list) do
		xpcall(function()
			callback(arg_kv)
		end, function(msg)
			-- debug на боевом сервере nil: без проверки падал сам обработчик ошибки
			local trace = (debug and debug.traceback) and debug.traceback() or "[debug library недоступна]"
			print("Error notify callback in CreepSpawner:_notifyCallbacks + \n" .. tostring(msg) .. " traceback:\n" .. trace)
		end)
	end
end

-- принадлежит ли юнит этому лагерю прямо сейчас; у задоминированных мета
-- снимается в _OnDominated, поэтому они автоматически становятся посторонними
function CreepSpawner:_IsOwnCreep(spawnerName, unit)
	if not unit or unit:IsNull() or not unit.GetEntityIndex then return false end

	local meta = self._unitMetaByEntindex[unit:GetEntityIndex()]
	return meta ~= nil and meta.spawnerName == spawnerName
end

-- в боксе стоит посторонний живой юнит: герой, вард, чужой или задоминированный
-- крип. При таком спавнить нельзя ни стак, ни респавн
-- Служебные и невидимые юниты, которые никогда не блокируют лагерь (2026-11-28).
-- Раньше их касание триггера записывалось как "посторонний в боксе":
--   паутина Broodmother (npc_dota_broodmother_web / sticky_web) - юнит-невидимка
--     с иконкой паука; пока она висела на кемпе, кемп не спавнился;
--   пет-косметика (modifier_aa_cosmetic_pet) - после смерти хозяина прячется
--     AddNoDraw на месте смерти: невидимый, неуязвимый, нетаргетный "паучок"
--     стоял в кемпе, пока хозяин не воскреснет (или навсегда, если ушёл);
--   кастер косметики (modifier_aa_cosmetic_caster) - невидимка за героем;
--   иконки миникарты, даммики, тинкеры, всё вне игры (OUT_OF_GAME).
local IGNORED_BLOCKER_NAMES = {
	["npc_dota_broodmother_web"] = true,
	["npc_dota_broodmother_sticky_web"] = true,
}

local IGNORED_BLOCKER_MODIFIERS = {
	"modifier_hidden_from_map",
	"modifier_aa_cosmetic_pet",
	"modifier_aa_cosmetic_caster",
}

function CreepSpawner:_IsIgnoredBlocker(unit)
	if not unit or unit:IsNull() then return true end

	local name = unit.GetUnitName and unit:GetUnitName() or ""
	if IGNORED_BLOCKER_NAMES[name] then return true end
	if name:sub(1, 15) == "npc_aa_minimap_" then return true end
	if name:find("dummy", 1, true) or name:find("thinker", 1, true) then return true end

	if unit.GetClassname and unit:GetClassname() == "npc_dota_thinker" then return true end
	if unit.IsOutOfGame and unit:IsOutOfGame() then return true end

	if unit.HasModifier then
		for _, mod in ipairs(IGNORED_BLOCKER_MODIFIERS) do
			if unit:HasModifier(mod) then return true end
		end
	end

	return false
end

-- юнит реально стоит в боксе лагеря. Касание-выход (end_touch) движок не шлёт,
-- если юнита телепортировали (SetAbsOrigin, FollowEntity) или он ушёл в
-- состоянии без коллизии - запись в _spawnerCounts оставалась навсегда, и лагерь
-- больше не спавнился. Проверяем по габаритам самого триггера.
local BOX_MARGIN = 96

function CreepSpawner:_IsInsideBox(spawnerName, unit)
	local trigger = self._spawnerTriggers and self._spawnerTriggers[spawnerName]
	if not trigger or trigger:IsNull() or not trigger.GetBoundingMins then return true end

	local origin = trigger:GetAbsOrigin()
	local mins = origin + trigger:GetBoundingMins()
	local maxs = origin + trigger:GetBoundingMaxs()
	-- габаритов нет (пришёл не триггер, а точка) - не гадаем, считаем внутри
	if maxs.x - mins.x < 64 or maxs.y - mins.y < 64 then return true end

	local p = unit:GetAbsOrigin()

	return p.x >= mins.x - BOX_MARGIN and p.x <= maxs.x + BOX_MARGIN
		and p.y >= mins.y - BOX_MARGIN and p.y <= maxs.y + BOX_MARGIN
end

function CreepSpawner:_IsCampBlockedByOutsiders(spawnerName)
	local t = self._spawnerCounts[spawnerName]
	if not t then return false end

	local blocked = false

	for unit, _ in pairs(t) do
		if not unit or unit:IsNull() or not unit.IsAlive or not unit:IsAlive() then
			-- мёртвые и удалённые больше не нужны в учёте
			t[unit] = nil
		elseif not self:_IsOwnCreep(spawnerName, unit) and not self:_IsIgnoredBlocker(unit) then
			if self:_IsInsideBox(spawnerName, unit) then
				blocked = true
			else
				-- ушёл без end_touch - запись протухла
				t[unit] = nil
			end
		end
	end

	return blocked
end

-- крипы лагеря стоят дома. Если нет - значит их отвели, и стак гарантирован
function CreepSpawner:_HasOwnCreepsInBox(spawnerName)
	-- лагерь спит без юнитов - крипы "дома", просто их сейчас нет на карте
	if self._hibernatedCamps and self._hibernatedCamps[spawnerName] then return true end

	local t = self._spawnerCounts[spawnerName]
	if not t then return false end

	for unit, _ in pairs(t) do
		if unit and not unit:IsNull() and unit.IsAlive and unit:IsAlive() then
			if self:_IsOwnCreep(spawnerName, unit) then
				return true
			end
		end
	end
	return false
end

-- ---------------------------------------------------------------- спячка лагерей
-- Лагерь, рядом с которым долго никого нет, lib/spawners/camp_sleep.lua
-- убирает с карты: юниты удаляются, а учёт лагеря (живые, волны, стак)
-- остаётся как был. Когда кто-то подходит - крипы создаются заново.

-- лагерь сейчас без юнитов, но живой: для стака это "крипы стоят дома"
function CreepSpawner:SetCampHibernated(spawnerName, bVal)
	self._hibernatedCamps = self._hibernatedCamps or {}
	self._hibernatedCamps[spawnerName] = bVal and true or nil
end

-- снять юнита с учёта БЕЗ смерти: запоминаем всё нужное для возврата
function CreepSpawner:HibernateUnit(unit)
	if not unit or unit:IsNull() then return nil end

	local entindex = unit:GetEntityIndex()
	local meta = self._unitMetaByEntindex[entindex]
	if not meta then return nil end

	self._unitMetaByEntindex[entindex] = nil

	return {
		name        = unit:GetUnitName(),
		pos         = unit:GetAbsOrigin(),
		forward     = unit:GetForwardVector(),
		elite       = unit:HasModifier("modifier_creep_elite"),
		tier        = unit._aa_creep_tier,	-- тир, с которым крип стоял (CreepLeveling)
		evo_stage   = unit._aa_evo_stage,	-- ступень эволюции лагеря (CampEvolution)
		meta        = meta,
		spawner_info = unit.spawner_info,
	}
end

-- вернуть юнита из записи: тот же путь, что при обычном спавне, но счётчик
-- живых не трогаем - юнит из него и не уходил
function CreepSpawner:RestoreHibernatedUnit(rec)
	local spawner_info = rec.spawner_info or self._spawnerInfoByName[rec.meta.spawnerName]
	if not spawner_info then return nil end

	-- волну за время сна могли выбить (не должно, но на всякий случай)
	local waves = self._spawnerWaves[rec.meta.spawnerName]
	if not waves or not waves[rec.meta.waveId] then return nil end

	local creep = CreateUnitByName(rec.name, rec.pos, true, nil, nil, DOTA_TEAM_NEUTRALS)
	if not creep then return nil end
	FindClearSpaceForUnit(creep, creep:GetAbsOrigin(), true)
	ResolveNPCPositions(creep:GetAbsOrigin(), creep:GetHullRadius() * 2)

	creep:SetForwardVector(rec.forward)
	creep:Stop()

	self._unitMetaByEntindex[creep:GetEntityIndex()] = { spawnerName = rec.meta.spawnerName, waveId = rec.meta.waveId }

	creep:AddNewModifier(creep, nil, "modifier_dominate_protection", { duration = -1 })

	creep.spawner_info = spawner_info
	-- rec.fresh: крипа заменила эволюция лагеря - он новой ступени, без отставания тира
	creep._aa_evo_stage = rec.fresh and spawner_info.evo_stage or rec.evo_stage
	-- restored: крип стоял на незафармленном споте - CreepLeveling даёт ему тир ниже текущего
	self:_notifyCallbackList(self.onSpawnCallbacks, { creep = creep, spawner_info = spawner_info, elite = rec.elite, restored = not rec.fresh, prev_tier = rec.tier })

	return creep
end

-- Раньше с 25-й минуты кемп спавнился двойным паком, с 50-й тройным (+1 пак каждые 25 мин) -
-- к концу игры крипов на карте было в 2-3 раза больше, отсюда лаги. С 2026-11-14 пак всегда
-- один, а позднюю игру догоняет множитель награды: CreepLeveling.BountyTimeMult
-- (lib/spawners/creep_leveling.lua). Функцию оставили, на неё завязан учёт волн.
function CreepSpawner:_GetPackMultiplier()
	return 1
end

-- живые + те, что вот-вот появятся
function CreepSpawner:_GetCampPopulation(spawnerName)
	return (self._spawnerAlive[spawnerName] or 0) + (self._spawnerPending[spawnerName] or 0)
end

function CreepSpawner:_GetActiveWaveCount(spawnerName)
	local waves = self._spawnerWaves[spawnerName]
	if not waves then return 0 end

	local c = 0
	for _, w in pairs(waves) do
		if w and w.alive and w.alive > 0 then
			c = c + 1
		end
	end
	return c
end

function CreepSpawner:_ResetCampState(spawnerName)
	self._spawnerWaves[spawnerName] = {}
	self._spawnerAlive[spawnerName] = 0
	self._spawnerPending[spawnerName] = 0
end

-- сколько осталось до ближайшей отметки минуты
function CreepSpawner:_TimeToMinuteMark()
	local left = STACK_INTERVAL - (GameRules:GetDOTATime(false, false) % STACK_INTERVAL)

	if left <= 0 then left = STACK_INTERVAL end

	return left
end

-- Один таймер на все лагеря, срабатывает на отметке минуты
function CreepSpawner:_StartStackTicker()
	if self._stackTickerActive then return end

	self._stackTickerActive = true
	self._lastStackMinute = nil

	Timers:CreateTimer(STACK_TICK_TIMER, {
		useGameTime = true,
		endTime = self:_TimeToMinuteMark(),
		callback = function()
			-- при выключенном спавне (чит-команда) тик не глушим, а холостим:
			-- иначе после обратного включения будить его было бы некому
			if not self.spawnEnabled then
				return self:_TimeToMinuteMark()
			end

			-- таймер может проснуться на пару сотых раньше отметки, и тогда
			-- следующее срабатывание придёт почти сразу же. Минуту, которую уже
			-- отработали, второй раз не катаем
			local minute = math.floor((GameRules:GetDOTATime(false, false) + 0.5) / STACK_INTERVAL)

			if self._lastStackMinute ~= minute then
				self._lastStackMinute = minute
				self:_StackTick()
			end

			return self:_TimeToMinuteMark()
		end
	})
end

function CreepSpawner:_StackChance()
	local minutes = math.max(0, GameRules:GetDOTATime(false, false)) / 60
	local steps = math.floor(minutes / STACK_CHANCE_STEP_MIN)

	return math.min(STACK_CHANCE_MAX, STACK_CHANCE + steps * STACK_CHANCE_STEP)
end

function CreepSpawner:_StackTick()
	local chance = self:_StackChance()

	for spawner_info, _ in pairs(self.spawners) do
		local name = spawner_info.name

		local totalAlive = self:_GetCampPopulation(name)

		if totalAlive > 0
			and self:_GetActiveWaveCount(name) < STACK_MAX
			and not self:_IsCampBlockedByOutsiders(name)
		then
			-- крипов отвели из бокса -> стак гарантирован, как в доте;
			-- стоят дома -> обычный шанс автостака
			local pulled = self._spawnerBoxSeen[name] and not self:_HasOwnCreepsInBox(name)

			if pulled or RandomInt(1, 100) <= chance then
				self:_SpawnExtraWave(spawner_info)
			end
		end
	end
end

-- Respawn timer after full clear:
-- if blocked at fire moment -> schedule AGAIN 30..60 (no instant spawn)
function CreepSpawner:_ScheduleRespawn(spawner_info)
	local name = spawner_info.name

	if not self.spawnEnabled then return end
	if self._spawnerRespawnTimer[name] then return end

	self._spawnerRespawnTimer[name] = true
	local delay = RandomFloat(RESPAWN_MIN, RESPAWN_MAX)

	-- серый круг на точке кемпа, заполнится ровно к респавну
	CampRespawnRing:Start(name, spawner_info.pos, delay)

	Timers:CreateTimer("CreepSpawnerRespawn_" .. name, {
		useGameTime = true,
		endTime = delay,
		callback = function()
			self._spawnerRespawnTimer[name] = false

			-- респавна не будет - круг убрать, иначе висел до конца игры
			if not self.spawnEnabled then CampRespawnRing:Stop(name, true) return nil end
			if self:_GetCampPopulation(name) > 0 then CampRespawnRing:Stop(name) return nil end

			-- BLOCK CHECK HERE
			if self:_IsCampBlockedByOutsiders(name) then
				-- blocked -> re-roll new timer 30..60
				self:_ScheduleRespawn(spawner_info)
				return nil
			end

			-- unblocked -> spawn
			self:_SpawnFreshCamp(spawner_info)
			return nil
		end
	})
end

-- Creates wave record and returns waveId
function CreepSpawner:_CreateNewWave(spawner_info)
	local name = spawner_info.name
	self._spawnerNextWaveId[name] = (self._spawnerNextWaveId[name] or 0) + 1
	local waveId = self._spawnerNextWaveId[name]

	local creep_names = self.spawners[spawner_info]
	if not creep_names then return nil end

	local mult = self:_GetPackMultiplier()
	local baseCount = TableCount(creep_names)
	local expected = baseCount * mult

	self._spawnerWaves[name][waveId] = {
		alive = expected,
		expected = expected
	}

	return waveId
end

function CreepSpawner:_SpawnWaveUnits(spawner_info, waveId)
	local name = spawner_info.name
	local base_spawner_pos = spawner_info.pos
	local spawner_dir = spawner_info.direction

	local kv_names = self.spawners[spawner_info]
	if not kv_names then return end

	local kv_list = {}
	for _, n in pairs(kv_names) do kv_list[#kv_list + 1] = n end
	local creep_names = RollCampCreeps(spawner_info.spawner_type, #kv_list, kv_list)
	-- ступень, по которой катился состав: если дуэль кончится, пока пак в очереди,
	-- эволюция лагеря этих крипов потом заменит
	local evoStage = spawner_info.evo_stage

	local mult = self:_GetPackMultiplier()

	-- у каждого лагеря свой сдвиг, чтобы полсотни лагерей не создавали юнитов
	-- в один и тот же кадр
	local spawnDelay = RandomFloat(0.0, SPAWN_CAMP_SPREAD)

	-- Крипы встают по кругу вокруг точки лагеря, каждый на свой угол. Раньше
	-- брался случайный сдвиг до 50, и крипы появлялись друг в друге: застревали
	-- и не могли сдвинуться с места.
	local count = #creep_names
	local startAngle = RandomFloat(0, 2 * math.pi)

	for idx, creep_name in ipairs(creep_names) do
		local spawner_pos = base_spawner_pos
		if count > 1 then
			local angle = startAngle + (idx - 1) * 2 * math.pi / count
			spawner_pos = base_spawner_pos + Vector(math.cos(angle), math.sin(angle), 0) * CREEP_SPAWN_RING
		end

		spawnDelay = spawnDelay + SPAWN_DELAY_PER_UNIT
		if spawnDelay > SPAWN_CAMP_SPREAD + SPAWN_DELAY_LIMIT then
			spawnDelay = SPAWN_CAMP_SPREAD + SPAWN_DELAY_LIMIT
		end

		self._spawnerPending[name] = (self._spawnerPending[name] or 0) + mult

		-- кадр уже забит спавном других лагерей - встаём в общую очередь
		-- (lib/spawners/spawn_budget.lua); юнит пока числится в pending
		Timers:CreateTimer(spawnDelay, function() SpawnBudget:Run(function()
			self._spawnerPending[name] = math.max(0, (self._spawnerPending[name] or 0) - mult)

			if not self.spawnEnabled then return nil end

			for i = 1, mult do
				-- ролл на элиту свой у каждой копии: раньше флаг лежал снаружи
				-- цикла и после первой удачной прокрутки все остальные копии
				-- пака тоже становились элитой
				local elite = false

				local time_min = GameRules:GetDOTATime(false, false) / 60
				if time_min > 0.10 and RandomInt(0, 100) < CHANCE_ELITE then
					elite = true
				end

				local creep = CreateUnitByName(creep_name, spawner_pos, true, nil, nil, DOTA_TEAM_NEUTRALS)
				if not creep then
					print("Error handled, no unit with name", creep_name, " exists. Trying to spawn it on spawner ", name)
					return nil
				end

				-- вытолкнуть из других юнитов (соседи по лагерю, стак-волны)
				FindClearSpaceForUnit(creep, creep:GetAbsOrigin(), true)
				ResolveNPCPositions(creep:GetAbsOrigin(), creep:GetHullRadius() * 2)

				creep:SetForwardVector(spawner_dir)
				creep:Stop()

				self._spawnerAlive[name] = (self._spawnerAlive[name] or 0) + 1

				local idx = creep:GetEntityIndex()
				self._unitMetaByEntindex[idx] = { spawnerName = name, waveId = waveId }

				-- NOTE: comment if modifier missing in your project
				creep:AddNewModifier(creep, nil, "modifier_dominate_protection", { duration = -1 })

				creep.spawner_info = spawner_info
				creep._aa_evo_stage = evoStage
				self:_notifyCallbackList(self.onSpawnCallbacks, { creep = creep, spawner_info = spawner_info, elite = elite })
			end

			return nil
		end) end)
	end
end

function CreepSpawner:_SpawnFreshCamp(spawner_info)
	local name = spawner_info.name

	-- круг респавна своё отработал
	CampRespawnRing:Stop(name)

	-- reset camp state
	self:_ResetCampState(name)

	-- create and spawn first wave
	local waveId = self:_CreateNewWave(spawner_info)
	if not waveId then return end

	self:_SpawnWaveUnits(spawner_info, waveId)
end

function CreepSpawner:_SpawnExtraWave(spawner_info)
	local name = spawner_info.name

	local waveCount = self:_GetActiveWaveCount(name)
	if waveCount >= STACK_MAX then return end

	-- do not stack spawn while camp blocked
	if self:_IsCampBlockedByOutsiders(name) then return end

	local waveId = self:_CreateNewWave(spawner_info)
	if not waveId then return end

	self:_SpawnWaveUnits(spawner_info, waveId)
end

-- снимает юнита с учёта лагеря (смерть, доминирование - что угодно, после
-- чего юнит перестаёт быть крипом этого лагеря) и возвращает, сколько живых
-- крипов на лагере осталось
function CreepSpawner:_DetachUnit(entindex, spawnerName, waveId)
	self._unitMetaByEntindex[entindex] = nil

	-- total alive--
	local beforeTotal = self._spawnerAlive[spawnerName] or 0
	self._spawnerAlive[spawnerName] = math.max(0, beforeTotal - 1)

	-- wave alive--
	local waves = self._spawnerWaves[spawnerName]
	local w = waves and waves[waveId] or nil
	if w then
		w.alive = math.max(0, (w.alive or 0) - 1)

		if w.alive <= 0 then
			-- волна выбита целиком: waveCount падает, и стакать снова можно.
			-- Отдельного таймера будить не надо, общий тик сам увидит на :00
			waves[waveId] = nil
		end
	end

	return self._spawnerAlive[spawnerName] or 0
end

-- крипа задоминировали (хелм и прочее): лагерю он больше не принадлежит,
-- поэтому снимаем его с учёта. Безумруды за такое не падают - лагерь не
-- зачищен, - но респавн лагеря запускаем, как в доте
function CreepSpawner:_OnDominated(unit)
	if not unit or unit:IsNull() then return end

	local entindex = unit:GetEntityIndex()
	local meta = self._unitMetaByEntindex and self._unitMetaByEntindex[entindex]
	if not meta then return end

	local aliveLeft = self:_DetachUnit(entindex, meta.spawnerName, meta.waveId)

	unit.spawner_info = nil

	if aliveLeft <= 0 then
		self:_ResetCampState(meta.spawnerName)

		local spawner_info = self._spawnerInfoByName and self._spawnerInfoByName[meta.spawnerName]
		if spawner_info then
			self:_ScheduleRespawn(spawner_info)
		end
	end
end

function CreepSpawner:_OnCreepKilled(entindex, spawnerName, waveId, unit, attacker)
	self:_DetachUnit(entindex, spawnerName, waveId)

	-- позиция последнего убитого крипа - место, где падают безумруды
	local lastCreepPos

	if unit and not unit:IsNull() then
		lastCreepPos = unit:GetAbsOrigin()
	end

	-- callbacks
	if unit then
		self:_notifyCallbackList(self.onDeathCallbacks, { creep = unit, spawner_info = unit.spawner_info, attacker = attacker })
		unit.spawner_info = nil
	end

	-- if camp fully cleared -> schedule respawn
	if (self._spawnerAlive[spawnerName] or 0) <= 0 then
		self:_ResetCampState(spawnerName)

		local spawner_info = self._spawnerInfoByName and self._spawnerInfoByName[spawnerName]

		self:_notifyCallbackList(self.onCampClearCallbacks or {}, {
			spawner_name = spawnerName,
			spawner_info = spawner_info,
			pos = lastCreepPos or (spawner_info and spawner_info.pos),
			attacker = attacker,
		})

		if spawner_info then
			self:_ScheduleRespawn(spawner_info)
		end
	end
end

-------------------------------------------- TRIGGERS (spawnbox) -----------------------------------------------------

-- NOTE: these triggers must be placed/linked on map with correct names matching spawners
-- They maintain "blocked" state in self._spawnerCounts[spawnName].

local AvailableUnits = {
	["npc_dota_juggernaut_healing_ward"] = 1,
	["npc_dota_zeus_cloud"] = 1,
	["npc_dota_tusk_frozen_sigil1"] = 1,
	["npc_dota_tusk_frozen_sigil2"] = 1,
	["npc_dota_tusk_frozen_sigil3"] = 1,
	["npc_dota_tusk_frozen_sigil4"] = 1,
	["npc_dota_tusk_frozen_sigil5"] = 1,
	["npc_dota_tusk_frozen_sigil6"] = 1,
	["npc_dota_tusk_frozen_sigil7"] = 1,
	["npc_dota_observer_wards"] = 1,
	["npc_dota_sentry_wards"] = 1,
	["npc_dota_witch_doctor_death_ward"] = 1,
	["npc_dota_shadow_shaman_ward_1"] = 1,
	["npc_dota_shadow_shaman_ward_2"] = 1,
	["npc_dota_shadow_shaman_ward_3"] = 1,
	["npc_dota_shadow_shaman_ward_4"] = 1,
	["npc_dota_shadow_shaman_ward_5"] = 1,
	["npc_dota_shadow_shaman_ward_6"] = 1,
	["npc_dota_shadow_shaman_ward_7"] = 1,
	["npc_dota_venomancer_plague_ward_1"] = 1,
	["npc_dota_venomancer_plague_ward_2"] = 1,
	["npc_dota_venomancer_plague_ward_3"] = 1,
	["npc_dota_venomancer_plague_ward_4"] = 1,
	["npc_dota_venomancer_plague_ward_5"] = 1,
	["npc_dota_venomancer_plague_ward_6"] = 1,
	["npc_dota_venomancer_plague_ward_7"] = 1,
	["npc_dota_clinkz_skeleton_archer"] = 1,
	["npc_dota_unit_tombstone1"] = 1,
	["npc_dota_unit_tombstone2"] = 1,
	["npc_dota_unit_tombstone3"] = 1,
	["npc_dota_unit_tombstone4"] = 1,
	["npc_dota_unit_tombstone5"] = 1,
	["npc_dota_unit_tombstone6"] = 1,
	["npc_dota_unit_tombstone7"] = 1,
	["npc_dota_pugna_nether_ward_1"] = 1,
	["npc_dota_pugna_nether_ward_2"] = 1,
	["npc_dota_pugna_nether_ward_3"] = 1,
	["npc_dota_pugna_nether_ward_4"] = 1,
	["npc_dota_pugna_nether_ward_5"] = 1,
	["npc_dota_pugna_nether_ward_6"] = 1,
	["npc_dota_pugna_nether_ward_7"] = 1,
	["npc_dota_lich_ice_spire"] = 1,
	["npc_dota_rattletrap_cog"] = 1,
}

function CreepSpawner:_OnEnterTrigger(spawnName, trigger, box)
	if self._spawnerCounts[spawnName] == nil then return end
	self._spawnerCounts[spawnName][trigger] = true

	-- сам триггер лагеря: по его габаритам проверяем протухшие записи
	if box then
		self._spawnerTriggers = self._spawnerTriggers or {}
		self._spawnerTriggers[spawnName] = box
	end

	if self:_IsOwnCreep(spawnName, trigger) then
		self._spawnerBoxSeen[spawnName] = true
	end
end

function CreepSpawner:_OnLeaveTrigger(spawnName, trigger)
	if self._spawnerCounts[spawnName] == nil then return end
	self._spawnerCounts[spawnName][trigger] = nil
end

function creep_spawner_on_start_touch(trigger, data)
	if not trigger or not trigger.GetName then return end

	local spawnName = trigger:GetName()
	local activator = data.activator
	if not activator then return end

	-- невидимые юниты-иконки миникарты (lib/ui/minimap_spots.lua) стоят прямо в
	-- кемпе: без этого кемп считался занятым посторонним и не спавнился
	-- (по имени тоже: касание может прийти раньше, чем навесится модификатор)
	if activator.HasModifier and activator:HasModifier("modifier_hidden_from_map") then return end
	if activator.GetUnitName and activator:GetUnitName():sub(1, 15) == "npc_aa_minimap_" then return end

	if not activator.IsCreature or not activator.IsHero or not activator.IsCourier or not activator.IsOther then return end
	if activator:IsCourier() then return end

	local must = activator:IsCreature() or activator:IsCreep() or activator:IsHero() or activator:IsOther()
	if not must then return end

	if activator:IsOther() and not AvailableUnits[activator:GetUnitName()] then return end
	CreepSpawner:_OnEnterTrigger(spawnName, activator, trigger)
end

function creep_spawner_on_end_touch(trigger, data)
	if not trigger or not trigger.GetName then return end

	local spawnName = trigger:GetName()
	local activator = data.activator
	if not activator then return end

	-- невидимые юниты-иконки миникарты (lib/ui/minimap_spots.lua) стоят прямо в
	-- кемпе: без этого кемп считался занятым посторонним и не спавнился
	-- (по имени тоже: касание может прийти раньше, чем навесится модификатор)
	if activator.HasModifier and activator:HasModifier("modifier_hidden_from_map") then return end
	if activator.GetUnitName and activator:GetUnitName():sub(1, 15) == "npc_aa_minimap_" then return end

	if not activator.IsCreature or not activator.IsHero or not activator.IsCourier or not activator.IsCourier or not activator.IsOther then return end
	if activator:IsCourier() then return end

	local must = activator:IsCreature() or activator:IsCreep() or activator:IsHero() or activator:IsOther()
	if activator:IsOther() and not AvailableUnits[activator:GetUnitName()] then return end
	if not must then return end

	CreepSpawner:_OnLeaveTrigger(spawnName, activator)
end