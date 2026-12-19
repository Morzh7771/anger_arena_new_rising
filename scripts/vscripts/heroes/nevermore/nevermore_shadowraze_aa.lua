-- Shadowraze 7.42 на Lua (2026-12-19): три рейза SF (nevermore_shadowraze1/2/3_aa).
-- Как в доте: удар по кругу shadowraze_radius на shadowraze_range перед героем, урон
-- shadowraze_damage + damage_per_soul за душу Necromastery + stack_bonus_damage за стак
-- дебаффа Shadowraze на цели (стак после удара, длительность duration обновляется).
-- Шард: movement_speed_debuff % замедления за стак, -cooldown_reduction_on_hero_hit с КД за героя.
-- Урон от ловкости - modifier_aa_stat_scaling (AA_STAT_SCALING.nevermore_shadowraze*_aa).
-- Талант 25 (special_bonus_unique_nevermore_raze_procsattacks): вместо "рейз наносит урон от атаки" -
-- при атаке attack_raze_chance % шанс бесплатно ударить рейзом под целью (рейз, чья дальность
-- ближе всего к расстоянию до цели, его текущего уровня). Модификатор - внутренний у рейза 1.

LinkLuaModifier("modifier_nevermore_shadowraze_debuff_aa", "heroes/nevermore/nevermore_shadowraze_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_nevermore_shadowraze_proc_aa", "heroes/nevermore/nevermore_shadowraze_aa", LUA_MODIFIER_MOTION_NONE)

local RAZES = { "nevermore_shadowraze1_aa", "nevermore_shadowraze2_aa", "nevermore_shadowraze3_aa" }
local FX_RAZE = "particles/units/heroes/hero_nevermore/nevermore_shadowraze.vpcf"
local FX_DEBUFF = "particles/units/heroes/hero_nevermore/nevermore_shadowraze_debuff.vpcf"
local SOUND = "Hero_Nevermore.Shadowraze"
local DEBUFF = "modifier_nevermore_shadowraze_debuff_aa"

-- удар рейзом в точке; from_proc - от таланта (без КД-бонуса шарда)
local function RazeAt(ability, pos, from_proc)
	local caster = ability:GetCaster()
	local radius = ability:GetSpecialValueFor("shadowraze_radius")
	local base = ability:GetSpecialValueFor("shadowraze_damage")
	local per_stack = ability:GetSpecialValueFor("stack_bonus_damage")
	local duration = ability:GetSpecialValueFor("duration")

	local souls = 0
	local necro = caster:FindModifierByName("modifier_nevermore_necromastery")
	if necro then souls = necro:GetStackCount() end
	base = base + souls * ability:GetSpecialValueFor("damage_per_soul")

	local fx = ParticleManager:CreateParticle(FX_RAZE, PATTACH_WORLDORIGIN, nil)
	ParticleManager:SetParticleControl(fx, 0, pos)
	ParticleManager:SetParticleControl(fx, 1, Vector(radius, 1, 1))
	ParticleManager:ReleaseParticleIndex(fx)
	EmitSoundOnLocationWithCaster(pos, SOUND, caster)

	local heroes_hit = 0
	local enemies = FindUnitsInRadius(caster:GetTeamNumber(), pos, nil, radius,
		DOTA_UNIT_TARGET_TEAM_ENEMY, DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC,
		DOTA_UNIT_TARGET_FLAG_NONE, FIND_ANY_ORDER, false)

	for _, enemy in ipairs(enemies) do
		local debuff = enemy:FindModifierByName(DEBUFF)
		local stacks = debuff and debuff:GetStackCount() or 0

		ApplyDamage({
			victim = enemy,
			attacker = caster,
			damage = base + stacks * per_stack,
			damage_type = ability:GetAbilityDamageType(),
			ability = ability,
		})

		if not enemy:IsNull() and enemy:IsAlive() then
			debuff = enemy:AddNewModifier(caster, ability, DEBUFF, { duration = duration * (1 - enemy:GetStatusResistance()) })
			if debuff then debuff:SetStackCount(stacks + 1) end
		end

		if enemy:IsRealHero() then heroes_hit = heroes_hit + 1 end
	end

	local cdr = ability:GetSpecialValueFor("cooldown_reduction_on_hero_hit")
	if not from_proc and cdr > 0 and heroes_hit > 0 then
		local left = ability:GetCooldownTimeRemaining() - cdr * heroes_hit
		ability:EndCooldown()
		if left > 0 then ability:StartCooldown(left) end
	end
end

local function MakeRaze(name)
	local ab = class({})

	function ab:OnSpellStart()
		local caster = self:GetCaster()
		local fwd = caster:GetForwardVector()
		local pos = caster:GetAbsOrigin() + fwd * self:GetSpecialValueFor("shadowraze_range")
		pos = GetGroundPosition(pos, caster)
		RazeAt(self, pos, false)
	end

	return ab
end

nevermore_shadowraze1_aa = MakeRaze(RAZES[1])
nevermore_shadowraze2_aa = MakeRaze(RAZES[2])
nevermore_shadowraze3_aa = MakeRaze(RAZES[3])

function nevermore_shadowraze1_aa:GetIntrinsicModifierName() return "modifier_nevermore_shadowraze_proc_aa" end

-- ------------------------------------------------------------------ дебафф Shadowraze
modifier_nevermore_shadowraze_debuff_aa = class({})

function modifier_nevermore_shadowraze_debuff_aa:IsDebuff() return true end
function modifier_nevermore_shadowraze_debuff_aa:IsPurgable() return true end
function modifier_nevermore_shadowraze_debuff_aa:GetTexture() return "nevermore_shadowraze1" end
function modifier_nevermore_shadowraze_debuff_aa:GetEffectName() return FX_DEBUFF end
function modifier_nevermore_shadowraze_debuff_aa:GetEffectAttachType() return PATTACH_ABSORIGIN_FOLLOW end

function modifier_nevermore_shadowraze_debuff_aa:DeclareFunctions()
	return { MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE, MODIFIER_PROPERTY_TOOLTIP }
end

function modifier_nevermore_shadowraze_debuff_aa:GetModifierMoveSpeedBonus_Percentage()
	local ab = self:GetAbility()
	if not ab or ab:IsNull() then return 0 end
	return -ab:GetSpecialValueFor("movement_speed_debuff") * self:GetStackCount()
end

function modifier_nevermore_shadowraze_debuff_aa:OnTooltip()
	local ab = self:GetAbility()
	if not ab or ab:IsNull() then return 0 end
	return ab:GetSpecialValueFor("stack_bonus_damage") * self:GetStackCount()
end

-- ------------------------------------------------------------------ талант: рейз при атаке
modifier_nevermore_shadowraze_proc_aa = class({})

function modifier_nevermore_shadowraze_proc_aa:IsHidden() return true end
function modifier_nevermore_shadowraze_proc_aa:IsPurgable() return false end
function modifier_nevermore_shadowraze_proc_aa:RemoveOnDeath() return false end

function modifier_nevermore_shadowraze_proc_aa:DeclareFunctions()
	return { MODIFIER_EVENT_ON_ATTACK_LANDED }
end

function modifier_nevermore_shadowraze_proc_aa:OnAttackLanded(params)
	if not IsServer() then return end
	local parent = self:GetParent()
	if params.attacker ~= parent or parent:IsIllusion() or parent:PassivesDisabled() then return end
	local target = params.target
	if not target or target:IsNull() or target:IsBuilding() or target:IsOther()
		or target:GetTeamNumber() == parent:GetTeamNumber() then return end

	local ability = self:GetAbility()
	if not ability or ability:IsNull() then return end
	local chance = ability:GetSpecialValueFor("attack_raze_chance")
	if chance <= 0 or not RollPseudoRandomPercentage(chance, DOTA_PSEUDO_RANDOM_CUSTOM_GAME_1, parent) then return end

	-- рейз, чья дальность ближе всего к расстоянию до цели
	local dist = (target:GetAbsOrigin() - parent:GetAbsOrigin()):Length2D()
	local best, best_diff
	for _, name in ipairs(RAZES) do
		local raze = parent:FindAbilityByName(name)
		if raze and raze:GetLevel() > 0 then
			local diff = math.abs(raze:GetSpecialValueFor("shadowraze_range") - dist)
			if not best or diff < best_diff then best, best_diff = raze, diff end
		end
	end
	if not best then return end

	RazeAt(best, target:GetAbsOrigin(), true)
end
