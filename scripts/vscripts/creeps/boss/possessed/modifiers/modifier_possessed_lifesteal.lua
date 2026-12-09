-- Possessed (Дум): вампиризм от любого своего урона (атаки, скиллы, огонь) -
-- лечится на LIFESTEAL_PCT% от урона, прошедшего по цели (после брони/резистов).
-- Вешается в possessed_ai.lua:Spawn.

local LIFESTEAL_PCT = 50

modifier_possessed_lifesteal = class({})

function modifier_possessed_lifesteal:IsHidden()     return false end
function modifier_possessed_lifesteal:IsPurgable()   return false end
function modifier_possessed_lifesteal:RemoveOnDeath() return false end
function modifier_possessed_lifesteal:GetTexture()   return "doom_bringer_devour" end

function modifier_possessed_lifesteal:DeclareFunctions()
	return { MODIFIER_EVENT_ON_TAKEDAMAGE, MODIFIER_PROPERTY_TOOLTIP }
end

function modifier_possessed_lifesteal:OnTooltip() return LIFESTEAL_PCT end

function modifier_possessed_lifesteal:OnTakeDamage(params)
	if not IsServer() then return end
	local parent = self:GetParent()
	if params.attacker ~= parent or params.unit == parent then return end
	if not parent:IsAlive() or (params.damage or 0) <= 0 then return end
	-- по иллюзиям и зданиям не лечимся
	local t = params.unit
	if not t or t:IsNull() or t:IsIllusion() or t:IsBuilding() then return end

	local heal = params.damage * LIFESTEAL_PCT / 100
	parent:Heal(heal, parent)
	if params.damage_category == DOTA_DAMAGE_CATEGORY_ATTACK then
		ParticleManager:ReleaseParticleIndex(ParticleManager:CreateParticle("particles/generic_gameplay/generic_lifesteal.vpcf", PATTACH_ABSORIGIN_FOLLOW, parent))
	end
end
