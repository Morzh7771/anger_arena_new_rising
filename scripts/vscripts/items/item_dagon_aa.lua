-- Dagon 1-6 на Lua (item_dagon_0 = Dagon 1, item_dagon..item_dagon_5 = Dagon 2-6) (1.11f): как ванильный Dagon (урон по одной цели, статы,
-- бонус дальности), плюс лечение владельца на active_heal% нанесённого урона.
-- Dagon 7 (AoE) - items/item_dagon_custom.lua.

require("items/dagon_kills")
LinkLuaModifier("modifier_item_dagon_aa", "items/item_dagon_aa", LUA_MODIFIER_MOTION_NONE)

item_dagon_aa = class({
	GetIntrinsicModifierName = function(self) return "modifier_item_dagon_aa" end,
})

function item_dagon_aa:Precache(context)
	PrecacheResource("particle", "particles/items_fx/dagon.vpcf", context)
end

function item_dagon_aa:OnSpellStart()
	local caster = self:GetCaster()
	local target = self:GetCursorTarget()
	if not target then return end

	caster:EmitSound("DOTA_Item.Dagon.Activate")
	target:EmitSound("DOTA_Item.Dagon5.Target")

	local damage = self:GetSpecialValueFor("damage") * DagonKills:Mult(caster) -- заряды за убийства (items/dagon_kills.lua)

	local fx = ParticleManager:CreateParticle("particles/items_fx/dagon.vpcf", PATTACH_RENDERORIGIN_FOLLOW, caster)
	ParticleManager:SetParticleControlEnt(fx, 0, caster, PATTACH_POINT_FOLLOW, "attach_attack1", caster:GetAbsOrigin(), false)
	ParticleManager:SetParticleControlEnt(fx, 1, target, PATTACH_POINT_FOLLOW, "attach_hitloc", target:GetAbsOrigin(), false)
	ParticleManager:SetParticleControl(fx, 2, Vector(damage, 0, 0))
	ParticleManager:SetParticleControl(fx, 3, Vector(0.3, 0, 0))
	ParticleManager:ReleaseParticleIndex(fx)

	if target:TriggerSpellAbsorb(self) then return end

	DagonKills:OnHit(caster, target)
	local dealt = ApplyDamage({ attacker = caster, victim = target, ability = self, damage = damage, damage_type = DAMAGE_TYPE_MAGICAL })
	local heal = (dealt or 0) * self:GetSpecialValueFor("active_heal") / 100
	if heal > 0 then caster:Heal(heal, self) end
end

item_dagon_0 = item_dagon_aa
item_dagon = item_dagon_aa
item_dagon_2 = item_dagon_aa
item_dagon_3 = item_dagon_aa
item_dagon_4 = item_dagon_aa
item_dagon_5 = item_dagon_aa

modifier_item_dagon_aa = class({
	IsHidden = function(self) return true end,
	IsPurgable = function(self) return false end,
	RemoveOnDeath = function(self) return false end,
	GetAttributes = function(self) return MODIFIER_ATTRIBUTE_MULTIPLE end,

	DeclareFunctions = function(self)
		return {
			MODIFIER_PROPERTY_STATS_STRENGTH_BONUS,
			MODIFIER_PROPERTY_STATS_AGILITY_BONUS,
			MODIFIER_PROPERTY_STATS_INTELLECT_BONUS,
			MODIFIER_PROPERTY_HEALTH_BONUS,
			MODIFIER_PROPERTY_MANA_BONUS,
			MODIFIER_PROPERTY_CAST_RANGE_BONUS,
		}
	end,

	Value = function(self, key)
		local ab = self:GetAbility()
		return ab and not ab:IsNull() and ab:GetSpecialValueFor(key) or 0
	end,

	GetModifierBonusStats_Strength = function(self) return self:Value("bonus_all_stats") end,
	GetModifierBonusStats_Agility = function(self) return self:Value("bonus_all_stats") end,
	GetModifierBonusStats_Intellect = function(self) return self:Value("bonus_all_stats") end,
	GetModifierHealthBonus = function(self) return self:Value("bonus_health") end,
	GetModifierManaBonus = function(self) return self:Value("bonus_mana") end,
	GetModifierCastRangeBonus = function(self) return self:Value("cast_range_bonus") end,
})
