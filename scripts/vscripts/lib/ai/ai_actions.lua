SimpleAIActions = SimpleAIActions or class({})

----------------------------------------------------------------------------------------------------
-- 							Ability [ cast ability ]
----------------------------------------------------------------------------------------------------

SimpleAIActions.Ability = SimpleAIActions.Ability or class({})

local Ability = SimpleAIActions.Ability

function Ability:Make(caster, ability, cast)
	local res = Ability()

	res.caster 	= caster
	res.ability = ability
	res.cast 	= cast

	res.id = "Ability" .. ability:GetName()

	return res
end

function Ability:ForbiddenThink()
	return self.ability:IsInAbilityPhase()
end

function Ability:Do(aoiEnemies, spawnPos, aoiRange)
	local ability = self.ability

	if ability:GetCooldownTimeRemaining() ~= 0 then return false end

	local caster = self.caster

	if caster:IsSilenced() then return false end

	return self.cast(caster, ability, aoiEnemies)
end

----------------------------------------------------------------------------------------------------
-- 							Attack [ find unit in AOI and attack ]
----------------------------------------------------------------------------------------------------

SimpleAIActions.Attack = SimpleAIActions.Attack or class({})

local Attack = SimpleAIActions.Attack

function Attack:Make(caster)
	local res = Attack()
	
	res.caster 	 = caster
	res.id = "Attack"

	return res
end

-- Цель, по которой босс STUCK_TIME сек не попал ни разу (сова на дереве,
-- птица Huntress за обрывом, неатакуемый жук Weaver), уходит в игнор на
-- SKIP_TIME - босс бьёт следующую. Раньше он стоял на такой цели вечно.
-- Приказ без Stop() и только при смене цели: Stop() каждый тик сбивал замах.
local STUCK_TIME   = 2.5
local SKIP_TIME    = 6
local REORDER_TIME = 1

function Attack:Usable(t, now)
	if not t or t:IsNull() or not t:IsAlive() then return false end
	if t:IsInvulnerable() or t:IsOutOfGame() or t:IsAttackImmune() then return false end
	local skip = self.skip[t]
	return not (skip and skip > now)
end

function Attack:Do(aoiEnemies, spawnPos, aoiRange)
	local caster = self.caster
	local now = GameRules:GetGameTime()
	self.skip = self.skip or setmetatable({}, { __mode = "k" })

	-- присосавшийся жук Weaver (The Swarm) - первым (lib/boss/modifier_boss_mechanics.lua)
	local target
	local swarm = caster.aa_swarm
	if self:Usable(swarm, now) then target = swarm end

	if not target then
		for _, u in ipairs(aoiEnemies) do
			if self:Usable(u, now) and (u:GetAbsOrigin() - spawnPos):Length2D() <= aoiRange then
				target = u
				break
			end
		end
	end

	if not target then
		self.target = nil
		return false
	end

	-- контроль не даёт бить - таймер застревания не копим
	if caster:IsStunned() or caster:IsRooted() or caster:IsDisarmed() or caster:IsHexed() then
		self.orderAt = now
	end

	if target ~= self.target then
		self.target = target
		self.orderAt = now
		caster:MoveToTargetToAttack(target)
		return true
	end

	local hitAt = math.max(self.orderAt or now, caster.aa_last_hit_at or 0)
	if now - hitAt > STUCK_TIME then
		self.skip[target] = now + SKIP_TIME
		self.target = nil
		return self:Do(aoiEnemies, spawnPos, aoiRange)
	end

	if caster:GetAttackTarget() ~= target and now - (self.reorderAt or 0) > REORDER_TIME then
		self.reorderAt = now
		caster:MoveToTargetToAttack(target)
	end

	return true
end

function Attack:ForbiddenThink()
	return false
end

----------------------------------------------------------------------------------------------------
-- 								Back [ back to spawn point ]
----------------------------------------------------------------------------------------------------

SimpleAIActions.Back = SimpleAIActions.Back or class({})
local Back = SimpleAIActions.Back

function Back:Make(caster)
	local res = Back()

	res.caster = caster
	res.id = "BacktoSpawn"

	return res
end

function Back:Do(aoiEnemies, spawnPos, aoiRange)
	local caster = self.caster

	if (caster:GetAbsOrigin() - spawnPos):Length() > 50 then
		caster:Stop()
		caster:MoveToPosition(spawnPos)
	end

	return true
end

function Back:ForbiddenThink()
	return false
end

----------------------------------------------------------------------------------------------------
-- 						 ForceBack [ back to spawn point if too big range ]
----------------------------------------------------------------------------------------------------

SimpleAIActions.ForceBack = SimpleAIActions.ForceBack or class({})

local ForceBack = SimpleAIActions.ForceBack

function ForceBack:Make(caster)
	local res = ForceBack()
	
	res.subact = Back:Make(caster)
	res.id = "ForceBackToSpawn"

	return res
end

function ForceBack:Do(aoiEnemies, spawnPos, aoiRange)
	local caster = self.subact.caster

	if (caster:GetAbsOrigin() - spawnPos):Length() > aoiRange + 50 then
		return self.subact:Do(aoiEnemies, spawnPos, aoiRange)
	end

	return false
end

function ForceBack:ForbiddenThink()
	return false
end