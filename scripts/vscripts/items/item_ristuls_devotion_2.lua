-- Vladmir's Pact (1.11f): Vladmir's Offering 2 + Boss Soul.
-- Пассивно: аура Vladmir's Offering (числа 3-го уровня) и Summon Power владельца
-- x summon_power_pct% (lib/combat/summon_power.lua смотрит modifier_item_ristuls_devotion_2).
-- Активно: active_duration сек суммоны владельца получают на
-- summon_damage_reduction% меньше урона и лечат владельца на summon_heal_pct%
-- нанесённого ими урона.

LinkLuaModifier("modifier_item_ristuls_devotion_2", "items/item_ristuls_devotion_2", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_item_ristuls_devotion_2_aura", "items/item_ristuls_devotion_2", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_item_ristuls_devotion_2_pact", "items/item_ristuls_devotion_2", LUA_MODIFIER_MOTION_NONE)

if IsServer() then require('lib/combat/summon_utils') end

item_ristuls_devotion_2 = class({
	GetIntrinsicModifierName = function(self) return "modifier_item_ristuls_devotion_2" end,
})

function item_ristuls_devotion_2:Precache(context)
	PrecacheResource("particle", "particles/generic_gameplay/generic_lifesteal.vpcf", context)
	PrecacheResource("particle", "particles/units/heroes/hero_bloodseeker/bloodseeker_bloodrage.vpcf", context)
	PrecacheResource("particle", "particles/items3_fx/octarine_core_lifesteal.vpcf", context)
end

-- на медведе LD (и любом не-герое) своих суммонов нет: активка не работает.
-- Summon Power x1.5 и так смотрит только предмет на самом герое (lib/combat/summon_power.lua)
function item_ristuls_devotion_2:CastFilterResult()
	local caster = self:GetCaster()
	if caster and not caster:IsRealHero() then return UF_FAIL_CUSTOM end
	return UF_SUCCESS
end

function item_ristuls_devotion_2:GetCustomCastError()
	return "#dota_hud_error_ristuls_devotion_2_hero_only"
end

function item_ristuls_devotion_2:OnSpellStart()
	if not self:GetCaster():IsRealHero() then return end
	local caster = self:GetCaster()
	local duration = self:GetSpecialValueFor("active_duration")

	for _, summon in ipairs(SummonUtils:FindSummons(caster)) do
		if summon:IsAlive() then
			summon:AddNewModifier(caster, self, "modifier_item_ristuls_devotion_2_pact", { duration = duration })
		end
	end

	caster:EmitSound("DOTA_Item.Satanic.Activate")
end

-- владелец: статы + источник ауры
modifier_item_ristuls_devotion_2 = class({
	IsHidden = function(self) return true end,
	IsPurgable = function(self) return false end,
	RemoveOnDeath = function(self) return false end,
	GetAttributes = function(self) return MODIFIER_ATTRIBUTE_MULTIPLE end,

	IsAura = function(self) return not self:GetParent():IsIllusion() end,
	GetModifierAura = function(self) return "modifier_item_ristuls_devotion_2_aura" end,
	GetAuraRadius = function(self) return self:GetAbility() and self:GetAbility():GetSpecialValueFor("aura_radius") or 1200 end,
	GetAuraSearchTeam = function(self) return DOTA_UNIT_TARGET_TEAM_FRIENDLY end,
	GetAuraSearchType = function(self) return DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC end,

	DeclareFunctions = function(self)
		return { MODIFIER_PROPERTY_PHYSICAL_ARMOR_BONUS, MODIFIER_PROPERTY_MANA_REGEN_CONSTANT }
	end,
	GetModifierPhysicalArmorBonus = function(self) return self:GetAbility() and self:GetAbility():GetSpecialValueFor("armor") or 0 end,
	GetModifierConstantManaRegen = function(self) return self:GetAbility() and self:GetAbility():GetSpecialValueFor("mana_regen") or 0 end,
})

-- аура Владимира
modifier_item_ristuls_devotion_2_aura = class({
	IsHidden = function(self) return false end,
	IsPurgable = function(self) return false end,
	IsDebuff = function(self) return false end,
	GetTexture = function(self) return "item_ristuls_devotion_2" end,

	OnCreated = function(self)
		local ab = self:GetAbility()
		if not ab then return end
		self.armor = ab:GetSpecialValueFor("armor_aura")
		self.mana = ab:GetSpecialValueFor("mana_regen_aura")
		self.lifesteal = ab:GetSpecialValueFor("lifesteal_aura")
		-- по крипам как у всех лайфстилов атаки в доте: 60% (DOTA_ATTACK_LIFESTEAL_CREEP_FACTOR)
		self.lifesteal_creeps = self.lifesteal * 0.6
		self.damage = ab:GetSpecialValueFor("damage_aura")
	end,

	DeclareFunctions = function(self)
		return {
			MODIFIER_PROPERTY_PHYSICAL_ARMOR_BONUS,
			MODIFIER_PROPERTY_MANA_REGEN_CONSTANT,
			MODIFIER_PROPERTY_BASEDAMAGEOUTGOING_PERCENTAGE,
			MODIFIER_PROPERTY_TOOLTIP,
			MODIFIER_EVENT_ON_TAKEDAMAGE,
		}
	end,
	GetModifierPhysicalArmorBonus = function(self) return self.armor or 0 end,
	GetModifierConstantManaRegen = function(self) return self.mana or 0 end,
	GetModifierBaseDamageOutgoing_Percentage = function(self) return self.damage or 0 end,
	OnTooltip = function(self) return self.lifesteal or 0 end,
})

function modifier_item_ristuls_devotion_2_aura:OnTakeDamage(params)
	if not IsServer() then return end
	local parent = self:GetParent()
	if params.attacker ~= parent or params.inflictor then return end
	if params.damage_category ~= nil and params.damage_category ~= DOTA_DAMAGE_CATEGORY_ATTACK then return end
	local victim = params.unit
	if not victim or victim:IsBuilding() or victim:IsOther() or victim:GetTeamNumber() == parent:GetTeamNumber() then return end

	local pct = (victim:IsHero() or victim:IsConsideredHero()) and self.lifesteal or self.lifesteal_creeps
	local heal = params.damage * (pct or 0) / 100
	if heal <= 0 then return end

	parent:HealWithParams(heal, self:GetAbility(), true, true, parent, false)
	local fx = ParticleManager:CreateParticle("particles/generic_gameplay/generic_lifesteal.vpcf", PATTACH_ABSORIGIN_FOLLOW, parent)
	ParticleManager:ReleaseParticleIndex(fx)
end

-- активка на суммоне
modifier_item_ristuls_devotion_2_pact = class({
	IsHidden = function(self) return false end,
	IsPurgable = function(self) return false end,
	IsDebuff = function(self) return false end,
	GetTexture = function(self) return "item_ristuls_devotion_2" end,
	GetEffectName = function(self) return "particles/units/heroes/hero_bloodseeker/bloodseeker_bloodrage.vpcf" end,
	GetEffectAttachType = function(self) return PATTACH_ABSORIGIN_FOLLOW end,

	OnCreated = function(self)
		local ab = self:GetAbility()
		self.reduction = ab and ab:GetSpecialValueFor("summon_damage_reduction") or 0
		self.heal = ab and ab:GetSpecialValueFor("summon_heal_pct") or 0
	end,

	DeclareFunctions = function(self)
		return { MODIFIER_PROPERTY_INCOMING_DAMAGE_PERCENTAGE, MODIFIER_PROPERTY_TOOLTIP, MODIFIER_PROPERTY_TOOLTIP2, MODIFIER_EVENT_ON_TAKEDAMAGE }
	end,
	GetModifierIncomingDamage_Percentage = function(self) return -(self.reduction or 0) end,
	OnTooltip = function(self) return self.reduction or 0 end,
	OnTooltip2 = function(self) return self.heal or 0 end,
})

function modifier_item_ristuls_devotion_2_pact:OnTakeDamage(params)
	if not IsServer() then return end
	if params.attacker ~= self:GetParent() then return end
	local victim = params.unit
	if not victim or victim:GetTeamNumber() == self:GetParent():GetTeamNumber() then return end

	local owner = self:GetCaster()
	if not owner or owner:IsNull() or not owner:IsAlive() then return end

	local heal = params.damage * (self.heal or 0) / 100
	if heal <= 0 then return end
	owner:HealWithParams(heal, self:GetAbility(), false, true, self:GetParent(), false)
	local fx = ParticleManager:CreateParticle("particles/items3_fx/octarine_core_lifesteal.vpcf", PATTACH_ABSORIGIN_FOLLOW, owner)
	ParticleManager:ReleaseParticleIndex(fx)
end
