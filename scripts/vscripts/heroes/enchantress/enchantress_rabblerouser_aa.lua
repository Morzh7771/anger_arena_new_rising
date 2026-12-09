-- Enchantress: Rabble-Rouser (врождённая) на Lua (1.11f).
-- Как в доте: нейтральные крипы и юниты под контролем Enchantress наносят вражеским героям
-- больше урона (damage_amp, растёт с уровнем героя). Отличия мода:
--   * рост под 100 уровней: damage_amp_per_level (2%) x уровень героя (200% на 100-м);
--   * по боссам мода - boss_pct% от усиления (в полсилы).
-- Ванильный движковый модификатор не используем: на Lua-модификатор с ванильным именем движок
-- подставляет свой C++, поэтому имена с _aa.

enchantress_rabblerouser_aa = class({})

LinkLuaModifier("modifier_enchantress_rabblerouser_aa", "heroes/enchantress/enchantress_rabblerouser_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_enchantress_rabblerouser_aa_debuff", "heroes/enchantress/enchantress_rabblerouser_aa", LUA_MODIFIER_MOTION_NONE)

function enchantress_rabblerouser_aa:GetIntrinsicModifierName()
	return "modifier_enchantress_rabblerouser_aa"
end

--------------------------------------------------------------------------------
-- аура на владельце: вешает дебафф всем вражеским героям и боссам на карте

modifier_enchantress_rabblerouser_aa = class({})
local aura = modifier_enchantress_rabblerouser_aa

function aura:IsHidden() return true end
function aura:IsPurgable() return false end
function aura:RemoveOnDeath() return false end

function aura:IsAura()
	local parent = self:GetParent()
	return not parent:PassivesDisabled() and not parent:IsIllusion()
end
function aura:GetModifierAura() return "modifier_enchantress_rabblerouser_aa_debuff" end
function aura:GetAuraRadius() return FIND_UNITS_EVERYWHERE end
function aura:GetAuraSearchTeam() return DOTA_UNIT_TARGET_TEAM_ENEMY end
function aura:GetAuraSearchType() return DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC end
function aura:GetAuraSearchFlags() return DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES + DOTA_UNIT_TARGET_FLAG_INVULNERABLE end
function aura:GetAuraEntityReject(unit)
	-- только герои и боссы мода
	return not (unit:IsHero() or unit.IsAngelArenaBoss)
end

--------------------------------------------------------------------------------
-- дебафф на враге: урон от нейтральных крипов и юнитов Enchantress выше

modifier_enchantress_rabblerouser_aa_debuff = class({})
local deb = modifier_enchantress_rabblerouser_aa_debuff

function deb:IsHidden() return false end
function deb:IsDebuff() return true end
function deb:IsPurgable() return false end
function deb:GetTexture() return "enchantress_rabblerouser" end

function deb:DeclareFunctions()
	return { MODIFIER_PROPERTY_INCOMING_DAMAGE_PERCENTAGE, MODIFIER_PROPERTY_TOOLTIP }
end

function deb:Amp()
	local ab = self:GetAbility()
	if not ab or ab:IsNull() then return 0 end
	local caster = self:GetCaster()
	local lvl = (caster and not caster:IsNull() and caster.GetLevel) and caster:GetLevel() or 1
	local amp = ab:GetSpecialValueFor("damage_amp_per_level") * lvl
	if self:GetParent().IsAngelArenaBoss then amp = amp * ab:GetSpecialValueFor("boss_pct") / 100 end
	return amp
end

function deb:OnTooltip() return self:Amp() end

function deb:GetModifierIncomingDamage_Percentage(params)
	if not IsServer() then return 0 end
	local attacker = params.attacker
	local caster = self:GetCaster()
	if not attacker or attacker:IsNull() or not caster or caster:IsNull() then return 0 end
	if attacker == caster or attacker:IsHero() then return 0 end

	-- нейтральный крип или юнит под контролем Enchantress
	local ok = attacker:GetTeamNumber() == DOTA_TEAM_NEUTRALS and not attacker.IsAngelArenaBoss
	if not ok and attacker:GetPlayerOwnerID() == caster:GetPlayerOwnerID() then ok = true end
	if not ok then return 0 end

	return self:Amp()
end
