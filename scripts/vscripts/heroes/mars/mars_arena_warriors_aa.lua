-- Mars, Arena of Blood (2026-12-15): внутри арены появляются бойцы.
-- Бойцов 1 + 1 за каждые warrior_level_step уровней Mars. Каждый бьёт раз в секунду на
-- warrior_damage_pct% урона атаки Mars, скорость бега warrior_movespeed, арену не покидает.
-- Сама арена ванильная; скрытая способность в слоте героя ловит её каст постоянным модификатором.

mars_arena_warriors_aa = class({})

LinkLuaModifier("modifier_mars_arena_warriors_aa", "heroes/mars/mars_arena_warriors_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_mars_arena_warrior_aa_unit", "heroes/mars/mars_arena_warriors_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_mars_arena_regen_aa", "heroes/mars/mars_arena_warriors_aa", LUA_MODIFIER_MOTION_NONE)

-- Талант 25 уровня special_bonus_unique_mars_arena_of_blood_hp_regen (2026-12-16): союзники внутри
-- арены восстанавливают regen_pct% макс. здоровья в секунду (в доте было +180 регена числом)
local REGEN_TALENT = "special_bonus_unique_mars_arena_of_blood_hp_regen"

local UNIT = "npc_aa_mars_arena_warrior"

function mars_arena_warriors_aa:GetIntrinsicModifierName() return "modifier_mars_arena_warriors_aa" end

function mars_arena_warriors_aa:Precache(context)
	PrecacheResource("model", "models/heroes/mars/mars_soldier.vmdl", context)
end

--------------------------------------------------------------------------------

modifier_mars_arena_warriors_aa = class({})

local M = modifier_mars_arena_warriors_aa

function M:IsHidden() return true end
function M:IsPurgable() return false end
function M:RemoveOnDeath() return false end

function M:DeclareFunctions()
	return { MODIFIER_EVENT_ON_ABILITY_FULLY_CAST, MODIFIER_PROPERTY_OVERRIDE_ABILITY_SPECIAL, MODIFIER_PROPERTY_OVERRIDE_ABILITY_SPECIAL_VALUE }
end

-- подсказка Arena of Blood: arena_fighters = 1 + 1 за каждые warrior_level_step уровней Mars (как у врождёнок)
local function FighterCount(mars, ab)
	return 1 + math.floor(mars:GetLevel() / math.max(1, ab:GetSpecialValueFor("warrior_level_step")))
end

function M:GetModifierOverrideAbilitySpecial(p)
	if p.ability and p.ability:GetAbilityName() == "mars_arena_of_blood" and p.ability_special_value == "arena_fighters" then return 1 end
	return 0
end

function M:GetModifierOverrideAbilitySpecialValue(p)
	return FighterCount(self:GetParent(), self:GetAbility())
end

function M:OnAbilityFullyCast(params)
	if not IsServer() then return end
	local mars = self:GetParent()
	if params.unit ~= mars or not params.ability or params.ability:GetAbilityName() ~= "mars_arena_of_blood" then return end
	if mars:IsIllusion() then return end

	local arena, ab = params.ability, self:GetAbility()
	local center = GetGroundPosition(arena:GetCursorPosition(), nil)
	local radius = arena:GetSpecialValueFor("radius")
	local duration = arena:GetSpecialValueFor("duration")
	local delay = arena:GetSpecialValueFor("formation_time")
	local count = FighterCount(mars, ab)

	local talent = mars:FindAbilityByName(REGEN_TALENT)
	if talent and talent:GetLevel() > 0 then
		local pct = talent:GetSpecialValueFor("regen_pct")
		local t = 0
		Timers:CreateTimer(delay, function()
			if mars:IsNull() or t > duration then return end
			t = t + 0.25
			local allies = FindUnitsInRadius(mars:GetTeamNumber(), center, nil, radius, DOTA_UNIT_TARGET_TEAM_FRIENDLY,
				DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC, DOTA_UNIT_TARGET_FLAG_INVULNERABLE, FIND_ANY_ORDER, false)
			for _, a in ipairs(allies) do
				a:AddNewModifier(mars, talent, "modifier_mars_arena_regen_aa", { duration = 0.35, pct = pct })
			end
			return 0.25
		end)
	end

	Timers:CreateTimer(delay, function()
		if mars:IsNull() then return end
		for i = 1, count do
			local pos = center + RandomVector(RandomFloat(0, radius * 0.6))
			local u = CreateUnitByName(UNIT, pos, true, mars, mars, mars:GetTeamNumber())
			if u then
				FindClearSpaceForUnit(u, pos, true)
				u:AddNewModifier(mars, ab, "modifier_mars_arena_warrior_aa_unit", {
					duration = duration, cx = center.x, cy = center.y, cz = center.z, radius = radius,
				})
			end
		end
	end)
end

--------------------------------------------------------------------------------
-- Боец: неуязвим, сам выбирает цель внутри арены, урон = доля атаки Mars

modifier_mars_arena_warrior_aa_unit = class({})

local W = modifier_mars_arena_warrior_aa_unit

function W:IsHidden() return true end
function W:IsPurgable() return false end

function W:CheckState()
	return {
		[MODIFIER_STATE_INVULNERABLE] = true,
		[MODIFIER_STATE_NO_HEALTH_BAR] = true,
		[MODIFIER_STATE_NO_UNIT_COLLISION] = true,
		[MODIFIER_STATE_UNSELECTABLE] = true,
		[MODIFIER_STATE_COMMAND_RESTRICTED] = true,
	}
end

function W:DeclareFunctions()
	return {
		MODIFIER_PROPERTY_MOVESPEED_ABSOLUTE,
		MODIFIER_PROPERTY_FIXED_ATTACK_RATE,
	}
end

function W:GetModifierMoveSpeed_Absolute() return self.ms or 400 end
function W:GetModifierFixedAttackRate() return 1 end

function W:OnCreated(kv)
	self.ms = self:GetAbility():GetSpecialValueFor("warrior_movespeed")
	if not IsServer() then return end
	self.center = Vector(kv.cx, kv.cy, kv.cz)
	self.radius = kv.radius
	self.pct = self:GetAbility():GetSpecialValueFor("warrior_damage_pct") / 100
	self:OnIntervalThink()
	self:StartIntervalThink(0.1)
end

function W:OnIntervalThink()
	local u, mars = self:GetParent(), self:GetCaster()
	if mars:IsNull() then self:Destroy() return end

	-- урон каждый тик: атака Mars могла вырасти
	local dmg = math.floor(mars:GetAverageTrueAttackDamage(nil) * self.pct)
	u:SetBaseDamageMin(dmg)
	u:SetBaseDamageMax(dmg)

	-- арену не покидает: вышел за край - обратно к краю
	local off = u:GetAbsOrigin() - self.center
	off.z = 0
	local lim = self.radius - 60
	if off:Length2D() > lim then
		FindClearSpaceForUnit(u, self.center + off:Normalized() * lim, false)
	end

	local tgt = u:GetAttackTarget()
	if tgt and not tgt:IsNull() and tgt:IsAlive() and (tgt:GetAbsOrigin() - self.center):Length2D() <= self.radius then return end

	local enemies = FindUnitsInRadius(u:GetTeamNumber(), self.center, nil, self.radius, DOTA_UNIT_TARGET_TEAM_ENEMY,
		DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC, DOTA_UNIT_TARGET_FLAG_NO_INVIS + DOTA_UNIT_TARGET_FLAG_FOW_VISIBLE,
		FIND_CLOSEST, false)
	-- герои в приоритете
	local pick
	for _, e in ipairs(enemies) do
		if e:IsRealHero() then pick = e break end
	end
	pick = pick or enemies[1]
	if pick then
		u:MoveToTargetToAttack(pick)
	else
		u:Stop()
	end
end

function W:OnDestroy()
	if not IsServer() then return end
	local u = self:GetParent()
	if u and not u:IsNull() then
		u:ForceKill(false)
		UTIL_Remove(u)
	end
end

--------------------------------------------------------------------------------
-- Реген внутри арены (талант): % макс. здоровья в секунду

modifier_mars_arena_regen_aa = class({})

local R = modifier_mars_arena_regen_aa

function R:IsPurgable() return false end
function R:GetTexture() return "mars_arena_of_blood" end
function R:OnCreated(kv) if IsServer() then self:SetStackCount(kv.pct or 0) end end
function R:OnRefresh(kv) self:OnCreated(kv) end
function R:DeclareFunctions() return { MODIFIER_PROPERTY_HEALTH_REGEN_PERCENTAGE, MODIFIER_PROPERTY_TOOLTIP } end
function R:GetModifierHealthRegenPercentage() return self:GetStackCount() end
function R:OnTooltip() return self:GetStackCount() end
