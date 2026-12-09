-- 1.11f: Terrorblade в Metamorphosis получает +bonus_attack_damage_pct % к урону атаки.
-- Висит на Terrorblade и его иллюзиях постоянно (вешает lib/economy/hero_farm.lua),
-- работает, пока на юните ванильный modifier_terrorblade_metamorphosis.
modifier_aa_terrorblade_meta_damage = class({})

function modifier_aa_terrorblade_meta_damage:IsHidden() return true end
function modifier_aa_terrorblade_meta_damage:IsPurgable() return false end
function modifier_aa_terrorblade_meta_damage:RemoveOnDeath() return false end

function modifier_aa_terrorblade_meta_damage:DeclareFunctions()
	return { MODIFIER_PROPERTY_DAMAGEOUTGOING_PERCENTAGE }
end

function modifier_aa_terrorblade_meta_damage:GetModifierDamageOutgoing_Percentage()
	local parent = self:GetParent()
	if not parent:HasModifier("modifier_terrorblade_metamorphosis") then return 0 end
	local ab = parent:FindAbilityByName("terrorblade_metamorphosis")
	if not ab or ab:GetLevel() < 1 then return 0 end
	return ab:GetSpecialValueFor("bonus_attack_damage_pct")
end
