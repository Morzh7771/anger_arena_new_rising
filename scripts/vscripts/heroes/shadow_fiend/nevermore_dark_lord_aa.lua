--[[
	Presence of the Dark Lord на Lua (1.11f). Имя ванильное: тултипы и таланты дотовские.
	Аура на врагов в presence_radius (только видимых команде SF):
	  броня: presence_armor_reduction (плоско) + presence_armor_reduction_pct % от брони цели;
	  сопротивление магии: presence_magic_resistance_reduction %.
	Отключается Break. Счётчик убийств (bonus_armor_per_stack) у нас 0 - не переносим.
]]

LinkLuaModifier("modifier_nevermore_dark_lord_aa", "heroes/shadow_fiend/nevermore_dark_lord_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_nevermore_dark_lord_aa_debuff", "heroes/shadow_fiend/nevermore_dark_lord_aa", LUA_MODIFIER_MOTION_NONE)

nevermore_dark_lord = nevermore_dark_lord or class({})

function nevermore_dark_lord:GetIntrinsicModifierName()
	return "modifier_nevermore_dark_lord_aa"
end

function nevermore_dark_lord:GetCastRange()
	return self:GetSpecialValueFor("presence_radius")
end

--------------------------------------------------------------------------------
modifier_nevermore_dark_lord_aa = class({})

function modifier_nevermore_dark_lord_aa:IsHidden() return true end
function modifier_nevermore_dark_lord_aa:IsPurgable() return false end
function modifier_nevermore_dark_lord_aa:RemoveOnDeath() return false end

function modifier_nevermore_dark_lord_aa:IsAura()
	local parent = self:GetParent()
	return not parent:PassivesDisabled() and not parent:IsIllusion()
end

function modifier_nevermore_dark_lord_aa:GetModifierAura() return "modifier_nevermore_dark_lord_aa_debuff" end
function modifier_nevermore_dark_lord_aa:GetAuraSearchTeam() return DOTA_UNIT_TARGET_TEAM_ENEMY end
function modifier_nevermore_dark_lord_aa:GetAuraSearchType() return DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC end
function modifier_nevermore_dark_lord_aa:GetAuraSearchFlags() return DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES end

function modifier_nevermore_dark_lord_aa:GetAuraRadius()
	local ab = self:GetAbility()
	return ab and ab:GetSpecialValueFor("presence_radius") or 0
end

function modifier_nevermore_dark_lord_aa:GetAuraEntityReject(unit)
	return not unit:CanEntityBeSeenByMyTeam(self:GetParent())
end

--------------------------------------------------------------------------------
modifier_nevermore_dark_lord_aa_debuff = class({})

function modifier_nevermore_dark_lord_aa_debuff:IsDebuff() return true end
function modifier_nevermore_dark_lord_aa_debuff:IsPurgable() return false end
function modifier_nevermore_dark_lord_aa_debuff:GetTexture() return "nevermore_dark_lord" end

function modifier_nevermore_dark_lord_aa_debuff:OnCreated()
	self.armor = 0
	self:Update()
	if IsServer() then self:StartIntervalThink(0.5) end
end

function modifier_nevermore_dark_lord_aa_debuff:OnRefresh()
	self:Update()
end

function modifier_nevermore_dark_lord_aa_debuff:OnIntervalThink()
	self:Update()
end

function modifier_nevermore_dark_lord_aa_debuff:Update()
	local ab = self:GetAbility()
	if not ab or ab:IsNull() then return end
	self.flat = ab:GetSpecialValueFor("presence_armor_reduction")
	self.pct = ab:GetSpecialValueFor("presence_armor_reduction_pct")
	self.mres = ab:GetSpecialValueFor("presence_magic_resistance_reduction")
	if not IsServer() then return end
	-- броня цели без нашего снижения
	local base = self:GetParent():GetPhysicalArmorValue(false) - (self.armor or 0)
	self.armor = self.flat - math.max(0, base) * self.pct / 100
	self:SetStackCount(math.floor(-self.armor * 10 + 0.5))
end

function modifier_nevermore_dark_lord_aa_debuff:DeclareFunctions()
	return {
		MODIFIER_PROPERTY_PHYSICAL_ARMOR_BONUS,
		MODIFIER_PROPERTY_MAGICAL_RESISTANCE_BONUS,
	}
end

function modifier_nevermore_dark_lord_aa_debuff:GetModifierPhysicalArmorBonus()
	-- клиент берёт число из стаков (одна десятая)
	return -self:GetStackCount() / 10
end

function modifier_nevermore_dark_lord_aa_debuff:GetModifierMagicalResistanceBonus()
	return self.mres or 0
end
