require('lib/timers')
require('lib/ai/ai_helpers')
require('lib/ai/ai_actions')

SimpleAI = SimpleAI or class({})

-- тик простоя: никого в зоне и босс стоит на точке спавна
local IDLE_TICK = 0.3

-- Агр: враг зашёл в baseAoi босса - бой начинается через AGGRO_DELAY сек
-- (или сразу, если босса ударили). В бою цели ищутся по всему питу
-- (круг поводка вокруг точки спавна, lib/boss/modifier_boss_leash.lua), а не
-- в baseAoi вокруг самого босса. Раньше босс видел только baseAoi (800)
-- от себя, а урон получал во всём пите (1000): герой на 850-1000 бил его,
-- а босс стоял дома АФК (баг-споты Void, Ursa, Necrophos, Doom).
local AGGRO_DELAY = 2
local PIT_RANGE   = 1000  -- = LEASH в modifier_boss_leash.lua

function SimpleAI:Targets(caster, spawnPos)
	local team = caster:GetTeamNumber()
	local now = GameRules:GetGameTime()

	if not self.aggroAt then
		local near = AIHelpers:GetEnemiesNear(caster, caster:GetAbsOrigin(), team, self.baseAoi)
		local hit = caster.aa_ai_hit

		if #near == 0 and not hit then
			self.seenAt = nil
			return near
		end

		self.seenAt = self.seenAt or now
		if not hit and now - self.seenAt < AGGRO_DELAY then return {} end

		self.aggroAt = now
	end

	local list = AIHelpers:GetEnemiesNear(caster, spawnPos, team, math.max(PIT_RANGE, self.baseAoi))

	if #list == 0 then
		self.aggroAt = nil
		self.seenAt = nil
		caster.aa_ai_hit = nil
		return list
	end

	-- ближайший к боссу первым (Attack бьёт первого)
	local pos = caster:GetAbsOrigin()
	table.sort(list, function(a, b)
		return (a:GetAbsOrigin() - pos):Length2D() < (b:GetAbsOrigin() - pos):Length2D()
	end)

	return list
end

function SimpleAI:OnTick()
	if not self:IsValid() then return nil end
	
	if not self:CanThink() then return self.tickTime end

	-- Свой канал (Dismember, еда Пуджа) не трогаем: Attack делает Stop() и
	-- сбивал его на первом же тике. Канал телепорта ротации - тоже.
	local unit = self.unit
	if unit:IsChanneling() or unit:HasModifier("modifier_boss_rotation") then return self.tickTime end

	-- поводок ведёт босса домой (lib/boss/modifier_boss_leash.lua)
	if unit.aa_leash_returning then return self.tickTime end

	local spawnPos = self.spawnPos
	local caster = self.unit

	if spawnPos == nil then
		spawnPos = caster:GetAbsOrigin()
		self.spawnPos = spawnPos 
	end

	local enemies = self:Targets(caster, spawnPos)

	-- в бою радиус - весь пит: по нему же Attack/ForceBack отпускают цель
	local range = self.aggroAt and math.max(PIT_RANGE, self.baseAoi) or self.baseAoi

	-- Босс один дома и рядом никого: все действия свелись бы к Back, который
	-- у точки спавна ничего не делает. Такой простой опрашиваем реже, чем бой
	-- (0.1 с x все боссы весь матч были главной статьёй Lua в [AA.perf]).
	-- Полное здоровье и без стана: часть способностей (Interception, Heal)
	-- срабатывает по здоровью и без врагов, их тик не трогаем.
	if #enemies == 0 and not self.seenAt and caster:GetHealth() >= caster:GetMaxHealth() and not caster:IsStunned()
		and (caster:GetAbsOrigin() - spawnPos):Length() <= 50 then
		return math.max(self.tickTime, IDLE_TICK)
	end

	for _, action in pairs(self.actions) do

		if action:Do(enemies, spawnPos, range) then
			return self.tickTime
		end
	end

	return self.tickTime
end 

function SimpleAI:IsValid()
	local unit = self.unit

	if not unit or unit:IsNull() or not unit:IsAlive() or unit:IsDominated() or unit:IsIllusion() then return false end

	return true
end

function SimpleAI:CanThink()
	for _, action in pairs(self.actions) do
		if action:ForbiddenThink() then return false end
	end

	return true
end

-- сколько секунд босс уже в бою (0 - не в бою)
function SimpleAI:CombatTime()
	if not self.aggroAt then return 0 end
	return GameRules:GetGameTime() - self.aggroAt
end

function SimpleAI:Make( unit, tickTime, aoi, actions)
	local ai = SimpleAI() 

	ai.baseAoi 	= aoi
	ai.tickTime = tickTime
	ai.unit 	= unit
	ai.actions  = actions

	-- спавнер боссов двигает точку возврата при ротации (lib/boss/boss_spawner.lua)
	unit.aa_simple_ai = ai

	Timers:CreateTimer(ai.tickTime, function() return ai:OnTick() end )
end
