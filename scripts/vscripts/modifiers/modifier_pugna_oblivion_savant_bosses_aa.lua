-- Pugna, Oblivion Savant: усиление заклинаний за боссов, убитых командой Пугны
-- (в ваниле - за разрушенные башни, у нас башен нет). Остальное во врождёнке ванильное.
-- Вешается на героя с pugna_oblivion_savant при первом спавне (addon_game_mode OnNPCSpawned),
-- счёт команды - AA_TEAM_BOSS_KILLS из BossClass:OnDeath. Стаки = текущий % усиления.

modifier_pugna_oblivion_savant_bosses_aa = class({})

local M = modifier_pugna_oblivion_savant_bosses_aa

function M:IsHidden() return self:GetStackCount() <= 0 end
function M:IsPurgable() return false end
function M:RemoveOnDeath() return false end

function M:OnCreated()
	if not IsServer() then return end
	self:OnIntervalThink()
	self:StartIntervalThink(0.5)
end

function M:OnIntervalThink()
	local parent, ab = self:GetParent(), self:GetAbility()
	if not ab or ab:IsNull() then return end
	local kills = (AA_TEAM_BOSS_KILLS or {})[parent:GetTeamNumber()] or 0
	local pct = math.min(ab:GetSpecialValueFor("boss_spell_amp_max"), kills * ab:GetSpecialValueFor("boss_spell_amp"))
	if pct ~= self:GetStackCount() then self:SetStackCount(pct) end
end

function M:DeclareFunctions()
	return {
		MODIFIER_PROPERTY_SPELL_AMPLIFY_PERCENTAGE,
		MODIFIER_PROPERTY_OVERRIDE_ABILITY_SPECIAL,
		MODIFIER_PROPERTY_OVERRIDE_ABILITY_SPECIAL_VALUE,
	}
end

function M:GetModifierSpellAmplify_Percentage()
	return self:GetStackCount()
end

-- поле "%ДОП. УРОН ОТ ЗАКЛИНАНИЙ" во врождёнке показывает текущий бонус
function M:GetModifierOverrideAbilitySpecial(p)
	if p.ability == self:GetAbility() and p.ability_special_value == "spell_amp_tooltip" then return 1 end
	return 0
end

function M:GetModifierOverrideAbilitySpecialValue()
	return self:GetStackCount()
end
