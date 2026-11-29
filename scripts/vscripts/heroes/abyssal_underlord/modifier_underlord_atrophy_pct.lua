-- Талант Underlord special_bonus_unique_abyssal_underlord_atrophy_pct:
-- каждый стак Atrophy Aura (счётчик бонусного урона на иконке) даёт ещё
-- value% базового урона. Вешает Special_bonus_base_aa:OnAbilityLearned.

modifier_underlord_atrophy_pct = class({})

local COUNTER = "modifier_abyssal_underlord_atrophy_aura_dmg_buff_counter"
local TALENT = "special_bonus_unique_abyssal_underlord_atrophy_pct"

function modifier_underlord_atrophy_pct:IsHidden() return true end
function modifier_underlord_atrophy_pct:IsPurgable() return false end
function modifier_underlord_atrophy_pct:RemoveOnDeath() return false end
function modifier_underlord_atrophy_pct:GetAttributes() return MODIFIER_ATTRIBUTE_PERMANENT end

function modifier_underlord_atrophy_pct:OnCreated()
	local talent = self:GetParent():FindAbilityByName(TALENT)
	self.pct = talent and talent:GetSpecialValueFor("value") or 0
end

function modifier_underlord_atrophy_pct:OnRefresh()
	self:OnCreated()
end

function modifier_underlord_atrophy_pct:DeclareFunctions()
	return { MODIFIER_PROPERTY_BASEDAMAGEOUTGOING_PERCENTAGE }
end

function modifier_underlord_atrophy_pct:GetModifierBaseDamageOutgoing_Percentage()
	local parent = self:GetParent()
	if parent:PassivesDisabled() then return 0 end
	return parent:GetModifierStackCount(COUNTER, parent) * (self.pct or 0)
end
