-- Slardar, бонус аганима (2026-12-15): каждая attacks_needed-я атака делает волну Slithereen Crush вокруг
-- Slardar без оглушения: урон crush_damage и замедление crush_extra_slow на
-- crush_extra_slow_duration сек. текущего уровня Slithereen Crush. Без прокачанного Crush волны нет.
-- Скрытая способность в слоте героя, постоянный модификатор считает атаки.

slardar_crush_wave_aa = class({})

LinkLuaModifier("modifier_slardar_crush_wave_aa", "heroes/slardar/slardar_crush_wave_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_slardar_crush_wave_aa_slow", "heroes/slardar/slardar_crush_wave_aa", LUA_MODIFIER_MOTION_NONE)

local FX = "particles/units/heroes/hero_slardar/slardar_crush.vpcf"

function slardar_crush_wave_aa:GetIntrinsicModifierName() return "modifier_slardar_crush_wave_aa" end

function slardar_crush_wave_aa:Precache(context)
	PrecacheResource("particle", FX, context)
end

--------------------------------------------------------------------------------

modifier_slardar_crush_wave_aa = class({})

local M = modifier_slardar_crush_wave_aa

function M:IsHidden() return not self:GetParent():HasScepter() end
function M:IsPurgable() return false end
function M:RemoveOnDeath() return false end
function M:GetTexture() return "slardar_slithereen_crush" end

function M:DeclareFunctions() return { MODIFIER_EVENT_ON_ATTACK_LANDED } end

function M:OnAttackLanded(params)
	if not IsServer() then return end
	local p = self:GetParent()
	if params.attacker ~= p or p:IsIllusion() or p:PassivesDisabled() or not p:HasScepter() then return end
	if not params.target or params.target:IsBuilding() or params.target:GetTeamNumber() == p:GetTeamNumber() then return end
	local crush = p:FindAbilityByName("slardar_slithereen_crush")
	if not crush or crush:GetLevel() < 1 then return end

	local need = self:GetAbility():GetSpecialValueFor("attacks_needed")
	local n = self:GetStackCount() + 1
	if n < need then self:SetStackCount(n) return end
	self:SetStackCount(0)

	local radius = crush:GetSpecialValueFor("crush_radius")
	local damage = crush:GetSpecialValueFor("crush_damage")
	local slow_time = crush:GetSpecialValueFor("crush_extra_slow_duration")

	local fx = ParticleManager:CreateParticle(FX, PATTACH_ABSORIGIN, p)
	ParticleManager:SetParticleControl(fx, 1, Vector(radius, radius, radius))
	ParticleManager:ReleaseParticleIndex(fx)
	p:EmitSound("Hero_Slardar.Slithereen_Crush")

	local enemies = FindUnitsInRadius(p:GetTeamNumber(), p:GetAbsOrigin(), nil, radius, DOTA_UNIT_TARGET_TEAM_ENEMY,
		DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC, DOTA_UNIT_TARGET_FLAG_NONE, FIND_ANY_ORDER, false)
	for _, e in pairs(enemies) do
		ApplyDamage({ victim = e, attacker = p, ability = crush, damage = damage, damage_type = DAMAGE_TYPE_PHYSICAL })
		e:AddNewModifier(p, crush, "modifier_slardar_crush_wave_aa_slow", { duration = slow_time * (1 - e:GetStatusResistance()) })
	end
end

--------------------------------------------------------------------------------

modifier_slardar_crush_wave_aa_slow = class({})

local S = modifier_slardar_crush_wave_aa_slow

function S:IsDebuff() return true end
function S:IsPurgable() return true end
function S:GetTexture() return "slardar_slithereen_crush" end
function S:OnCreated() self.slow = self:GetAbility() and self:GetAbility():GetSpecialValueFor("crush_extra_slow") or 0 end
function S:DeclareFunctions() return { MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE } end
function S:GetModifierMoveSpeedBonus_Percentage() return self.slow end
