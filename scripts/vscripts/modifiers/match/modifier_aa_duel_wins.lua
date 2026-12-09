-- Legion Commander: за каждую победу в Duel +duel_win_phys_damage_pct% физического урона,
-- без лимита, навсегда (1.11f). Стаки = победы. Вешает lib/combat/attack_pct_bonus.lua на спавне.

modifier_aa_duel_wins = class({})

function modifier_aa_duel_wins:IsHidden() return self:GetStackCount() == 0 end
function modifier_aa_duel_wins:IsPurgable() return false end
function modifier_aa_duel_wins:RemoveOnDeath() return false end
function modifier_aa_duel_wins:GetAttributes() return MODIFIER_ATTRIBUTE_PERMANENT end
function modifier_aa_duel_wins:GetTexture() return "legion_commander_duel" end

-- победа = рост стаков ванильной награды modifier_legion_commander_duel_damage_boost
function modifier_aa_duel_wins:OnCreated()
	if not IsServer() then return end
	self.last = self:BoostStacks()
	self:StartIntervalThink(0.5)
end

function modifier_aa_duel_wins:BoostStacks()
	local m = self:GetParent():FindModifierByName("modifier_legion_commander_duel_damage_boost")
	return m and m:GetStackCount() or 0
end

function modifier_aa_duel_wins:OnIntervalThink()
	local now = self:BoostStacks()
	if now > self.last then self:IncrementStackCount() end
	self.last = now
end

function modifier_aa_duel_wins:DeclareFunctions()
	return { MODIFIER_PROPERTY_TOTALDAMAGEOUTGOING_PERCENTAGE, MODIFIER_PROPERTY_TOOLTIP }
end

function modifier_aa_duel_wins:Pct()
	local ab = self:GetParent():FindAbilityByName("legion_commander_duel")
	return (ab and ab:GetSpecialValueFor("duel_win_phys_damage_pct") or 5) * self:GetStackCount()
end

function modifier_aa_duel_wins:OnTooltip() return self:Pct() end

function modifier_aa_duel_wins:GetModifierTotalDamageOutgoing_Percentage(params)
	if params and params.damage_type == DAMAGE_TYPE_PHYSICAL then return self:Pct() end
	return 0
end
