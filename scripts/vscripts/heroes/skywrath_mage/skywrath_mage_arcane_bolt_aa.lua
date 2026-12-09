-- Skywrath Mage: Arcane Bolt (1.11f) - кит 7.42 на Lua.
-- Отличие от доты одно: урон от интеллекта (int_multiplier) не усиливается Spell Amp.
-- Поэтому урон двумя частями: bolt_damage (с усилением) + интеллект x int_multiplier (без усиления).
-- Шард: total_bolt_count болтов, следующие летят в случайных врагов в extra_bolt_search_radius
-- через secondary_bolt_interval. Талант _6: дальность и пробитие иммунитета к дебаффам.

skywrath_mage_arcane_bolt_aa = class({})

local BOLT_FX = "particles/units/heroes/hero_skywrath_mage/skywrath_mage_arcane_bolt.vpcf"

function skywrath_mage_arcane_bolt_aa:Precache(context)
	PrecacheResource("particle", BOLT_FX, context)
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_skywrath_mage.vsndevts", context)
end

function skywrath_mage_arcane_bolt_aa:GetCastRange()
	return self:GetSpecialValueFor("AbilityCastRange")
end

function skywrath_mage_arcane_bolt_aa:CastFilterResultTarget(target)
	local flags = DOTA_UNIT_TARGET_FLAG_NONE
	if self:GetSpecialValueFor("pierce_spell_immunity") > 0 then
		flags = DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES
	end
	return UnitFilter(target, DOTA_UNIT_TARGET_TEAM_ENEMY, DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC,
		flags, self:GetCaster():GetTeamNumber())
end

function skywrath_mage_arcane_bolt_aa:LaunchBolt(target)
	local caster = self:GetCaster()
	ProjectileManager:CreateTrackingProjectile({
		Target = target,
		Source = caster,
		Ability = self,
		EffectName = BOLT_FX,
		iMoveSpeed = self:GetSpecialValueFor("bolt_speed"),
		bDodgeable = false,
		bProvidesVision = true,
		iVisionRadius = self:GetSpecialValueFor("bolt_vision"),
		iVisionTeamNumber = caster:GetTeamNumber(),
		iSourceAttachment = DOTA_PROJECTILE_ATTACHMENT_ATTACK_1,
		-- урон фиксируем в момент выстрела, как в доте
		ExtraData = { int_damage = caster:GetIntellect(false) * self:GetSpecialValueFor("int_multiplier") },
	})
	caster:EmitSound("Hero_SkywrathMage.ArcaneBolt.Cast")
end

function skywrath_mage_arcane_bolt_aa:OnSpellStart()
	local caster = self:GetCaster()
	local target = self:GetCursorTarget()
	if not target then return end

	self:LaunchBolt(target)

	local extra = self:GetSpecialValueFor("total_bolt_count") - 1
	if extra <= 0 then return end

	local interval = self:GetSpecialValueFor("secondary_bolt_interval")
	local radius = self:GetSpecialValueFor("extra_bolt_search_radius")
	for i = 1, extra do
		Timers:CreateTimer(interval * i, function()
			if not caster or caster:IsNull() or not caster:IsAlive() then return end
			local flags = DOTA_UNIT_TARGET_FLAG_FOW_VISIBLE + DOTA_UNIT_TARGET_FLAG_NO_INVIS
			if self:GetSpecialValueFor("pierce_spell_immunity") > 0 then
				flags = flags + DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES
			end
			local enemies = FindUnitsInRadius(caster:GetTeamNumber(), caster:GetAbsOrigin(), nil, radius,
				DOTA_UNIT_TARGET_TEAM_ENEMY, DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC, flags,
				FIND_ANY_ORDER, false)
			if #enemies > 0 then self:LaunchBolt(enemies[RandomInt(1, #enemies)]) end
		end)
	end
end

function skywrath_mage_arcane_bolt_aa:OnProjectileHit_ExtraData(target, location, data)
	if not target or target:IsNull() then return true end
	local caster = self:GetCaster()

	-- видимость в точке попадания, как в доте
	AddFOWViewer(caster:GetTeamNumber(), target:GetAbsOrigin(), self:GetSpecialValueFor("bolt_vision"),
		self:GetSpecialValueFor("vision_duration"), false)

	if target:IsInvulnerable() then return true end
	if target:IsMagicImmune() and self:GetSpecialValueFor("pierce_spell_immunity") <= 0 then return true end

	target:EmitSound("Hero_SkywrathMage.ArcaneBolt.Impact")

	-- базовый урон: с Spell Amp
	Util:Damage({ victim = target, attacker = caster, ability = self, type = DAMAGE_TYPE_MAGICAL,
		flat = self:GetSpecialValueFor("bolt_damage") })
	-- урон от интеллекта (снят при касте): без Spell Amp
	local int_damage = (data and data.int_damage) or 0
	if int_damage > 0 and not target:IsNull() and target:IsAlive() then
		Util:Damage({ victim = target, attacker = caster, ability = self, type = DAMAGE_TYPE_MAGICAL,
			flat = int_damage, amp = "none" })
	end
	return true
end
