require("lib/combat/attack_potency")
require('items.funcs.cleave')
require("lib/combat/attack_proc_bonus")
DOTA_DAMAGE_FLAG_TRISULA = 524288

local forbidden_modifiers = {
	--"modifier_pangolier_swashbuckle_stunned",
	--"modifier_pangolier_swashbuckle",
	--"modifier_pangolier_swashbuckle_attack",
	--"modifier_monkey_king_boundless_strike_crit",
}

LinkLuaModifier( "modifier_item_trisula", "items/item_trisula.lua", LUA_MODIFIER_MOTION_NONE )
--Abilities
if item_trisula == nil then
	item_trisula = class({})
end
function item_trisula:Precache(context)
	PrecacheResource("particle", "particles/econ/items/faceless_void/faceless_void_weapon_bfury/faceless_void_weapon_bfury_cleave.vpcf", context)
end

function item_trisula:GetIntrinsicModifierName()
	return "modifier_item_trisula"
end

function item_trisula:OnSpellStart()
	local target   = self:GetCursorPosition()

	if target then
		GridNav:DestroyTreesAroundPoint(target, self:GetSpecialValueFor("chop_tree_radius"), true)
	end
end

function item_trisula:GetAOERadius()
	return self:GetSpecialValueFor("chop_tree_radius")
end
---------------------------------------------------------------------
--Modifiers
if modifier_item_trisula == nil then
	modifier_item_trisula = class({})
end
function modifier_item_trisula:IsDebuff() return false end
function modifier_item_trisula:IsHidden() return true end
function modifier_item_trisula:IsPurgable() return false end

function modifier_item_trisula:OnCreated(params)
	self.bonus_all_stats 				= self:GetAbility():GetSpecialValueFor("bonus_all_stats")
	self.bonus_attack_speed 			= self:GetAbility():GetSpecialValueFor("bonus_attack_speed")
	self.bonus_status_res 				= self:GetAbility():GetSpecialValueFor("bonus_status_res") 
	self.bonus_mana_regen_amp 			= self:GetAbility():GetSpecialValueFor("bonus_mana_regen_amp")
	self.bonus_ms 						= self:GetAbility():GetSpecialValueFor("bonus_ms")
	self.bonus_spell_amp 				= self:GetAbility():GetSpecialValueFor("bonus_spell_amp")
	self.bonus_spell_lifesteal_amp_pct 	= self:GetAbility():GetSpecialValueFor("bonus_spell_lifesteal_amp_pct")
	self.bonus_heal_amp_pct 			= self:GetAbility():GetSpecialValueFor("bonus_heal_amp_pct")
	self.bonus_cast_time				= self:GetAbility():GetSpecialValueFor("bonus_cast_time")

	
	self.cleave_damage_creep 			= self:GetAbility():GetSpecialValueFor('cleave_damage_creep')
	self.cleave_damage_hero 			= self:GetAbility():GetSpecialValueFor('cleave_damage_hero')
	self.cleave_range 					= self:GetAbility():GetSpecialValueFor('cleave_range')
	self.cleave_damage_illusion 		= self:GetAbility():GetSpecialValueFor('cleave_damage_illusion')
	self.cleave_illusion_pure 			= self:GetAbility():GetSpecialValueFor('cleave_illusion_pure')

	if IsServer() then
	end
end
function modifier_item_trisula:OnRefresh(params)
	if IsServer() then
	end
end
function modifier_item_trisula:OnDestroy()
	if IsServer() then
	end
end

function modifier_item_trisula:OnAttackLanded(params)
	if params.attacker ~= self:GetParent() then return end
	if not IsServer() then return end
	if params.damage_flags and Util:testflag(params.damage_flags, DOTA_DAMAGE_FLAG_TRISULA) then return end

	local caster = params.attacker
	local target = params.target
	local radius = self.cleave_range

	if not caster or not target then return end
	if not params.ranged_attack and caster:IsRangedAttacker() then return end
	-- иллюзии сплэшат с действенностью атаки (Manta 35% и т.п.), см. AttackPotency

	if not IsValidEntity(caster) or not IsValidEntity(target) then return end
	if not target:IsCreep() and not target:IsHero() then return end

	for _, modifier_name in pairs(forbidden_modifiers) do
		if caster:HasModifier(modifier_name) then return end
	end

	local potency = AttackPotency:Get(caster, params)
	if potency <= 0 then return end
	-- original_damage без проков ProcAttack (Fury Swipes) - добавляем их, см. lib/combat/attack_proc_bonus.lua
	local base_damage = params.original_damage + AttackProcBonus:Take(caster, target)
	local team = caster:GetTeamNumber()
	local position = target:GetAbsOrigin()

	local units_in_radius = FindUnitsInRadius(
			team,
			position,
			nil,
			radius,
			DOTA_UNIT_TARGET_TEAM_ENEMY,
			DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_CREEP,
			DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES,
			0,
			false)

	if not units_in_radius then return end

	-- партикл клива: у толпы иллюзий (PL) по одной цели не спавним дубль чаще раза
	-- в 0.1 с - урон клива считается как раньше, на каждый удар
	local now = GameRules:GetGameTime()
	if not caster:IsIllusion() or not target.aa_trisula_fx_time or now - target.aa_trisula_fx_time >= 0.1 or now < target.aa_trisula_fx_time then
		target.aa_trisula_fx_time = now
		CreateParticleForCleave("particles/econ/items/faceless_void/faceless_void_weapon_bfury/faceless_void_weapon_bfury_cleave.vpcf", radius, target)
	end
	local cleave_physical_pierce = self:GetAbility():GetSpecialValueFor('cleave_physical_pierce')

    -- отладочный print убран: горячий путь (каждый удар/лечение)

	for _,x in pairs(units_in_radius) do
		-- основная цель уже получила удар; каждый юнит в радиусе получает клив ровно один раз
		if x ~= target then
			local result_armor = x:GetPhysicalArmorValue(false) / 100 * (100 - cleave_physical_pierce)
			local dmg_ref = base_damage * Util:ArmorDamageReductionByNumber(result_armor) * potency
			local pct = 0
			if x:IsIllusion() then
				pct = self.cleave_damage_illusion
			elseif x:IsHero() then
				pct = self.cleave_damage_hero
			elseif x:IsCreep() then
				pct = self.cleave_damage_creep
			end
			if pct > 0 then
				ApplyDamage({ victim = x,
							  attacker = caster,
							  damage = dmg_ref / 100 * pct,
							  damage_type = DAMAGE_TYPE_PHYSICAL,
							  damage_flags = DOTA_DAMAGE_FLAG_IGNORES_PHYSICAL_ARMOR + DOTA_DAMAGE_FLAG_TRISULA,
							  ability = params.ability })
			end
		end
	end

	--'particles/units/heroes/hero_sven/sven_spell_great_cleave.vpcf'
end

function modifier_item_trisula:DeclareFunctions()
	return {
		MODIFIER_PROPERTY_ATTACK_RANGE_BONUS_UNIQUE,
		MODIFIER_PROPERTY_STATUS_RESISTANCE,
		MODIFIER_PROPERTY_STATS_STRENGTH_BONUS,
		MODIFIER_PROPERTY_STATS_AGILITY_BONUS,
		MODIFIER_PROPERTY_STATS_INTELLECT_BONUS,
		MODIFIER_PROPERTY_ATTACKSPEED_BONUS_CONSTANT,
		MODIFIER_PROPERTY_SPELL_AMPLIFY_PERCENTAGE,
		MODIFIER_PROPERTY_SPELL_LIFESTEAL_AMPLIFY_PERCENTAGE ,
		MODIFIER_PROPERTY_HP_REGEN_AMPLIFY_PERCENTAGE,
		MODIFIER_PROPERTY_MP_REGEN_AMPLIFY_PERCENTAGE,
		MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE,
		MODIFIER_EVENT_ON_ATTACK_LANDED,
		MODIFIER_PROPERTY_BASEATTACK_BONUSDAMAGE,
		MODIFIER_PROPERTY_CASTTIME_PERCENTAGE,
		MODIFIER_PROPERTY_SLOW_RESISTANCE_STACKING,
		MODIFIER_PROPERTY_MANACOST_PERCENTAGE_STACKING,
		MODIFIER_PROPERTY_PROCATTACK_BONUS_DAMAGE_PHYSICAL,
	}
end
function modifier_item_trisula:GetModifierPercentageCasttime()
	return self.bonus_cast_time
end
function modifier_item_trisula:GetModifierStatusResistance()
	return self.bonus_status_res
end
function modifier_item_trisula:GetModifierBonusStats_Strength()
	return self.bonus_all_stats
end
function modifier_item_trisula:GetModifierBonusStats_Agility()
	return self.bonus_all_stats
end
function modifier_item_trisula:GetModifierBonusStats_Intellect()
	return self.bonus_all_stats
end
function modifier_item_trisula:GetModifierAttackSpeedBonus_Constant()
	return self.bonus_attack_speed
end
function modifier_item_trisula:GetModifierSpellAmplify_Percentage()
	return self.bonus_spell_amp
end
function modifier_item_trisula:GetModifierSpellLifestealRegenAmplify_Percentage()
	return  self.bonus_spell_lifesteal_amp_pct
end
function modifier_item_trisula:GetModifierHPRegenAmplify_Percentage()
	return  self.bonus_heal_amp_pct
end
function modifier_item_trisula:GetModifierMPRegenAmplify_Percentage()
	return self.bonus_mana_regen_amp
end
function modifier_item_trisula:GetModifierMoveSpeedBonus_Percentage()
	return self.bonus_ms
end
function modifier_item_trisula:GetModifierBaseAttack_BonusDamage()
	return self.bonus_damage
end
function modifier_item_trisula:GetModifierAttackRangeBonusUnique()
	if self:GetParent():IsRangedAttacker() then
		return self:GetAbility():GetSpecialValueFor("bonus_range")
	else
		return 0
	end
end


-- Бонус топорика по не-героям: Тризула собрана из War Fury / Hydra's Breath, в которых есть Quelling Blade.
function modifier_item_trisula:GetModifierProcAttack_BonusDamage_Physical(keys)
	if not IsServer() then return end
	local ability = self:GetAbility()
	local t = keys.target
	if not ability or not t or t:IsHero() or t:IsOther() or t:IsBuilding() or t:GetTeamNumber() == self:GetParent():GetTeamNumber() then return end
	local bonus = ability:GetSpecialValueFor("quelling_bonus") + self:GetParent():GetAverageTrueAttackDamage(self:GetParent()) * ability:GetSpecialValueFor("quelling_bonus_pct") / 100
	if self:GetParent():IsRangedAttacker() then bonus = bonus * ability:GetSpecialValueFor("quelling_bonus_ranged_coef") / 100 end
	return bonus
end

function modifier_item_trisula:GetModifierSlowResistance_Stacking()
	return self:GetAbility() and self:GetAbility():GetSpecialValueFor("bonus_slow_resistance") or 0
end
function modifier_item_trisula:GetModifierPercentageManacostStacking()
	return self:GetAbility() and self:GetAbility():GetSpecialValueFor("bonus_manacost_reduction") or 0
end
