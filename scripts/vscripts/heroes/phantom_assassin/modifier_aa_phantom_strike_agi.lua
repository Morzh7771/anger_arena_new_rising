-- Phantom Assassin: Phantom Strike даёт bonus_agility_pct% ловкости на время баффа (1.11f).
-- Вешает lib/combat/attack_pct_bonus.lua по касту. Бонус считается от ловкости на момент каста
-- и хранится в стаках (клиент видит то же число).

modifier_aa_phantom_strike_agi = class({})

function modifier_aa_phantom_strike_agi:IsHidden() return true end
function modifier_aa_phantom_strike_agi:IsPurgable() return true end

function modifier_aa_phantom_strike_agi:OnCreated()
	if not IsServer() then return end
	local ab = self:GetAbility()
	if not ab then return end
	self:SetStackCount(0)
	local agi = self:GetParent():GetAgility()
	self:SetStackCount(math.floor(agi * ab:GetSpecialValueFor("bonus_agility_pct") / 100))
end

function modifier_aa_phantom_strike_agi:OnRefresh() self:OnCreated() end

function modifier_aa_phantom_strike_agi:DeclareFunctions()
	return { MODIFIER_PROPERTY_STATS_AGILITY_BONUS }
end

function modifier_aa_phantom_strike_agi:GetModifierBonusStats_Agility()
	return self:GetStackCount()
end
