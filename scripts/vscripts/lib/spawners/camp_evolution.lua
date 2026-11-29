if not IsServer() then return end

-- Эволюция лагерей (как ваканы в доте), 2026-11-29.
-- Лагеря с "evolve" "1" в creep_spawners.kv (эншенты на хайграундах над и под
-- малыми кемпами: *_SPAWNER_ANCIENT_1..4) стартуют малым кемпом и после каждой
-- дуэли растут на ступень: easy -> normal -> hard -> ancient, дальше не растут.
--   * лагерь пустой / зафармлен - следующий спавн (и стаки) уже новой ступени;
--   * в лагере стоят крипы - они через EVOLVE_DELAY после дуэли заменяются на
--     крипов новой ступени: столько же, состав случайный, % здоровья и элита
--     сохраняются, учёт волн и стака не трогается (юниты не умирают).
-- Награда и статы - по типу ступени из creep_stats.kv (CreepLeveling смотрит
-- spawner_info.spawner_type). Иконка миникарты меняется вместе с крипами.
CampEvolution = CampEvolution or {}

local STAGES = { "easy", "normal", "hard", "ancient" }
local EVOLVE_DELAY = 120

function CampEvolution:IsEvolving(spawner_info)
	return spawner_info and spawner_info.evolve
end

function CampEvolution:StageType(stage)
	return STAGES[math.max(1, math.min(#STAGES, stage or 1))]
end

-- вызывается из CreepSpawner:_parseSpawners для лагеря с evolve
function CampEvolution:SetupSpawner(spawner_info)
	spawner_info.evolve = true
	spawner_info.evo_stage = 1
	spawner_info.spawner_type = STAGES[1]
end

-- duelCycle - номер пройденной дуэли (DuelController:GetDuelCycle). Первая дуэль
-- (на 1:30) не в счёт, как у тиров нейтралок: ступень = номер дуэли, 2-я дуэль -> normal
function CampEvolution:OnDuelEnd(duelCycle)
	if not CreepSpawner or not CreepSpawner._spawnerInfoByName then return end

	local target = math.min(#STAGES, math.max(1, tonumber(duelCycle) or 1))

	for name, info in pairs(CreepSpawner._spawnerInfoByName) do
		if info.evolve and info.evo_stage < target then
			info.evo_stage = target
			info.spawner_type = STAGES[info.evo_stage]

			if CreepSpawner:_GetCampPopulation(name) > 0 then
				-- стоящие крипы растут позже; таймер на лагерь один
				Timers:RemoveTimer("CampEvolution_" .. name)
				Timers:CreateTimer("CampEvolution_" .. name, {
					useGameTime = true,
					endTime = EVOLVE_DELAY,
					callback = function()
						local ok, err = pcall(self._EvolveCamp, self, name)
						if not ok then print("[CampEvolution] " .. tostring(err)) end
						return nil
					end,
				})
			else
				self:_SetIcon(name, info.spawner_type)
			end
		end
	end
end

-- имя крипа ступени: первый в волне - командир (если у ступени они есть)
local function PickName(stageType, isFirst)
	local pool = CreepSpawner.CAMP_POOLS and CreepSpawner.CAMP_POOLS[stageType]
	if not pool then return nil end

	local list = (isFirst and #pool.leaders > 0) and pool.leaders or pool.helpers
	return list[RandomInt(1, #list)]
end

function CampEvolution:_EvolveCamp(name)
	local info = CreepSpawner._spawnerInfoByName[name]
	if not info then return end

	local stage = info.evo_stage
	local stageType = info.spawner_type
	local leaderTaken = {}

	-- живые крипы лагеря старой ступени
	local olds = {}
	for entindex, meta in pairs(CreepSpawner._unitMetaByEntindex) do
		if meta.spawnerName == name then
			local unit = EntIndexToHScript(entindex)
			if unit and not unit:IsNull() and unit:IsAlive() and (unit._aa_evo_stage or 0) < stage then
				table.insert(olds, unit)
			end
		end
	end

	for _, unit in ipairs(olds) do
		local hpPct = unit:GetHealth() / math.max(1, unit:GetMaxHealth())
		local rec = CreepSpawner:HibernateUnit(unit)

		if rec then
			local wave = rec.meta.waveId
			rec.name = PickName(stageType, not leaderTaken[wave]) or rec.name
			leaderTaken[wave] = true
			rec.fresh = true

			unit:RemoveSelf()

			local creep = CreepSpawner:RestoreHibernatedUnit(rec)
			if creep and hpPct < 1 then
				creep:SetHealth(math.max(1, creep:GetMaxHealth() * hpPct))
			end
		end
	end

	-- спящие без юнитов (lib/spawners/camp_sleep.lua): правим записи на месте,
	-- те же таблицы лежат и в очереди на возврат
	local camp = CampSleep and CampSleep._camps and CampSleep._camps[name]
	if camp and camp.hibernated then
		for _, rec in ipairs(camp.hibernated) do
			local wave = rec.meta and rec.meta.waveId or 0
			rec.name = PickName(stageType, not leaderTaken[wave]) or rec.name
			leaderTaken[wave] = true
			rec.fresh = true
		end
	end

	self:_SetIcon(name, stageType)
end

function CampEvolution:_SetIcon(name, stageType)
	if MinimapSpots and MinimapSpots.SetCampIcon then
		MinimapSpots:SetCampIcon(name, stageType)
	end
end
