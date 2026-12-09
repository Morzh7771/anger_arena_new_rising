require("lib/combat/attack_potency")
require("items.funcs.iron_talon")
LinkLuaModifier("modifier_item_ranged_cleave", "items/item_ranged_cleave", LUA_MODIFIER_MOTION_NONE)

-- Twin Quiver (mini) -> Specialist's Array -> Hydra's Breath: один класс на все уровни.
item_ranged_cleave = class({
	GetIntrinsicModifierName = function (self) return "modifier_item_ranged_cleave" end,
})
item_ranged_cleave2 = item_ranged_cleave
item_ranged_cleave_mini = item_ranged_cleave

-- Рубка дерева, как у топорика, из которого собрана вся цепочка.
function item_ranged_cleave:OnSpellStart()
	IronTalon:OnSpellStart(self)
end

function item_ranged_cleave:CastFilterResultTarget(target)
	return IronTalon:CastFilterResultTarget(self, target)
end

-- Попадание сплит-стрелы: физический урон, без проков и эффектов атаки.
-- Урон берётся из очереди по цели, а не из ExtraData: OnProjectileHit_ExtraData
-- у item_lua не срабатывал (стрела летела, урона не было). Обычный
-- OnProjectileHit у предметов работает (Corrosion, Greater Crit, Harpoon).
function item_ranged_cleave:OnProjectileHit(target, location)
	if not target or target:IsNull() then return true end
	local idx = target:entindex()
	local queue = self.split_queue and self.split_queue[idx]
	if not queue then return true end
	local now = GameRules:GetGameTime()
	local damage
	while #queue > 0 do
		local e = table.remove(queue, 1)
		if now - e.t <= 5 then damage = e.dmg break end
	end
	if #queue == 0 then self.split_queue[idx] = nil end
	if not damage or not target:IsAlive() then return true end
	local caster = self:GetCaster()
	if not caster or caster:IsNull() or target:IsAttackImmune() then return true end
	ApplyDamage({
		victim = target, attacker = caster, damage = damage,
		damage_type = DAMAGE_TYPE_PHYSICAL, ability = self,
		damage_flags = DOTA_DAMAGE_FLAG_NO_SPELL_AMPLIFICATION,
	})
	return true
end


modifier_item_ranged_cleave = class({
	IsDebuff = function (self) return false end,
	IsHidden = function (self) return true end,
	IsPurgable = function (self) return false end,
	GetAttributes = function (self) return MODIFIER_ATTRIBUTE_PERMANENT + MODIFIER_ATTRIBUTE_IGNORE_INVULNERABLE end,
	DeclareFunctions = function (self) return {
		MODIFIER_PROPERTY_STATS_STRENGTH_BONUS,
		MODIFIER_PROPERTY_STATS_AGILITY_BONUS,
		MODIFIER_PROPERTY_PREATTACK_BONUS_DAMAGE,
		MODIFIER_PROPERTY_ATTACK_RANGE_BONUS_UNIQUE,
		MODIFIER_EVENT_ON_ATTACK,
		MODIFIER_PROPERTY_PROCATTACK_BONUS_DAMAGE_PHYSICAL,
		MODIFIER_PROPERTY_STATS_INTELLECT_BONUS,
	} end,
	GetModifierBonusStats_Intellect = function (self) return self:GetAbility():GetSpecialValueFor("bonus_int") end,
	-- бонус топорика по не-героям (цепочка собрана из Quelling Blade)
	GetModifierProcAttack_BonusDamage_Physical = function (self, keys)
		if not IsServer() then return end
		local ability = self:GetAbility()
		local t = keys.target
		if not ability or not t or t:IsHero() or t:IsOther() or t:IsBuilding() or t:GetTeamNumber() == self:GetParent():GetTeamNumber() then return end
		local bonus = ability:GetSpecialValueFor("quelling_bonus") + self:GetParent():GetAverageTrueAttackDamage(self:GetParent()) * ability:GetSpecialValueFor("quelling_bonus_pct") / 100
		if self:GetParent():IsRangedAttacker() then bonus = bonus * ability:GetSpecialValueFor("quelling_bonus_ranged_coef") / 100 end
		return bonus
	end,
	GetModifierBonusStats_Agility = function (self) return self:GetAbility():GetSpecialValueFor("bonus_agi") end,
	GetModifierBonusStats_Strength = function (self) return self:GetAbility():GetSpecialValueFor("bonus_str") end,
	GetModifierPreAttack_BonusDamage = function (self) return self:GetAbility():GetSpecialValueFor("bonus_dmg") end,
	GetModifierAttackRangeBonusUnique = function (self)
		if self:GetParent():IsRangedAttacker() then
			return self:GetAbility():GetSpecialValueFor("bonus_range")
		else
			return 0
		end
	end,
})


-- Сплит-выстрел - НЕ атака: свой снаряд с моделью стрелы героя и физический
-- урон по прилёту (split_shot_damage% от урона атаки, броня цели учитывается).
-- Раньше доп. цели били через PerformAttack, и модификаторы атаки (Burning Spear,
-- Glaives of Wisdom и т.п.) платили HP/ману за каждую доп. цель - даже с
-- выключенным автокастом, - а эффект при этом не накладывали.
function modifier_item_ranged_cleave:OnAttack(keys)
	if not IsServer() then return end
	local parent = self:GetParent()
	local ability = self:GetAbility()
	if keys.attacker ~= parent or not ability or not parent:IsRangedAttacker() then return end
	local main = keys.target
	if not main or main:GetTeamNumber() == parent:GetTeamNumber() or keys.no_attack_cooldown then return end
	if main:IsBuilding() or main:IsOther() then return end

	-- действенность атаки (иллюзии со своей, см. AttackPotency)
	local potency = AttackPotency:Get(parent, keys)
	if potency <= 0 then return end
	local damage = parent:GetAverageTrueAttackDamage(nil) * ability:GetSpecialValueFor("split_shot_damage") / 100 * potency
	if damage <= 0 then return end

	local enemies = FindUnitsInRadius(parent:GetTeamNumber(), main:GetAbsOrigin(), nil,
		ability:GetSpecialValueFor("radius"), DOTA_UNIT_TARGET_TEAM_ENEMY,
		DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_CREEP,
		DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES + DOTA_UNIT_TARGET_FLAG_NO_INVIS + DOTA_UNIT_TARGET_FLAG_NOT_ATTACK_IMMUNE,
		FIND_CLOSEST, false)

	local effect = parent:GetRangedProjectileName()
	if not effect or effect == "" then effect = "particles/base_attacks/ranged_hero.vpcf" end
	local max_target = ability:GetSpecialValueFor("max_target")
	local count = 0

	for _, enemy in ipairs(enemies) do
		if count >= max_target then break end
		if enemy ~= main then
			ability.split_queue = ability.split_queue or {}
			local idx = enemy:entindex()
			ability.split_queue[idx] = ability.split_queue[idx] or {}
			table.insert(ability.split_queue[idx], { dmg = damage, t = GameRules:GetGameTime() })
			ProjectileManager:CreateTrackingProjectile({
				Target = enemy,
				Source = parent,
				Ability = ability,
				EffectName = effect,
				iMoveSpeed = parent:GetProjectileSpeed(),
				bDodgeable = true,
				bProvidesVision = false,
				iSourceAttachment = DOTA_PROJECTILE_ATTACHMENT_ATTACK_1,
			})
			count = count + 1
		end
	end
end
