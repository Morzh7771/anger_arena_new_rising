--------------------------------------------------------------------------------
abaddon_aphotic_shield_lua = class({})
LinkLuaModifier( "modifier_abaddon_aphotic_shield_lua", "heroes/abaddon/abaddon_aphotic_shield_lua", LUA_MODIFIER_MOTION_NONE )

--------------------------------------------------------------------------------
-- Init Abilities
function abaddon_aphotic_shield_lua:Precache( context )
	PrecacheResource( "soundfile", "soundevents/game_sounds_heroes/game_sounds_abaddon.vsndevts", context )
	PrecacheResource( "particle", "particles/units/heroes/hero_abaddon/abaddon_aphotic_shield.vpcf", context )
	PrecacheResource( "particle", "particles/units/heroes/hero_abaddon/abaddon_aphotic_shield_hit.vpcf", context )
	PrecacheResource( "particle", "particles/units/heroes/hero_abaddon/abaddon_aphotic_shield_explosion.vpcf", context )
end

--------------------------------------------------------------------------------
-- Ability Start
function abaddon_aphotic_shield_lua:OnSpellStart()
	-- unit identifier
	local caster = self:GetCaster()
	local target = self:GetCursorTarget()

	-- load data
	local duration = self:GetSpecialValueFor( "duration" )

	-- destroy old one
	local modifier = target:FindModifierByNameAndCaster( "modifier_abaddon_aphotic_shield_lua", caster)
	if modifier then
		modifier:Destroy()
	end

	-- add modifier
	target:AddNewModifier(
		caster,
		self,
		"modifier_abaddon_aphotic_shield_lua",
		{duration = duration}
	)

	-- purge
	target:Purge( false, true, false, true, true)
end

modifier_abaddon_aphotic_shield_lua = class({
    IsHidden = function () return false end,
    IsDebuff = function () return false end,
    IsPurgable = function () return true end,
    GetModifierConstantHealthRegen = function (self) return self:GetAbility():GetSpecialValueFor( "regen" ) end,
})

function modifier_abaddon_aphotic_shield_lua:OnCreated( kv )
	self.caster = self:GetCaster()
	self.parent = self:GetParent()

	-- references
	self.barrier = self:GetAbility():GetSpecialValueFor( "damage_absorb" ) + self:GetCaster():GetMaxHealth() * self:GetAbility():GetSpecialValueFor( "damage_absorb_pct" ) / 100
	self.radius = self:GetAbility():GetSpecialValueFor( "radius" )

	if not IsServer() then return end

	self.max_shield = self.barrier
	self.current_shield = self.barrier

	-- send init data from server to client
	self:SetHasCustomTransmitterData( true )

	-- precache damage
	self.damageTable = {
		-- victim = target,
		attacker = self:GetParent(),
		damage = self.barrier,
		damage_type = self:GetAbility():GetAbilityDamageType(),
		ability = self:GetAbility(), --Optional.
	}

	-- Play effects
	self:PlayEffects()
end

function modifier_abaddon_aphotic_shield_lua:OnDestroy()
	if not IsServer() then return end

	-- find units in radius
	local enemies = FindUnitsInRadius(
		self.caster:GetTeamNumber(),	-- int, your team number
		self.parent:GetOrigin(),	-- point, center point
		nil,	-- handle, cacheUnit. (not known)
		self.radius,	-- float, radius. or use FIND_UNITS_EVERYWHERE
		DOTA_UNIT_TARGET_TEAM_ENEMY,	-- int, team filter
		DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC,	-- int, type filter
		0,	-- int, flag filter
		0,	-- int, order filter
		false	-- bool, can grow cache
	)

	for _,enemy in pairs(enemies) do
		-- apply damage
		self.damageTable.victim = enemy
		ApplyDamage( self.damageTable )
	end

	-- взрыв щита (2026-11-22): урон был, а партикла не было - взрыв не читался
	local fx = ParticleManager:CreateParticle("particles/units/heroes/hero_abaddon/abaddon_aphotic_shield_explosion.vpcf", PATTACH_ABSORIGIN_FOLLOW, self.parent)
	ParticleManager:SetParticleControl(fx, 0, self.parent:GetAbsOrigin())
	ParticleManager:ReleaseParticleIndex(fx)

	-- Play effects
	StopSoundOn("Hero_Abaddon.AphoticShield.Loop", self.parent)
	EmitSoundOn("Hero_Abaddon.AphoticShield.Destroy", self.parent)
end

--------------------------------------------------------------------------------
-- Transmitter data
function modifier_abaddon_aphotic_shield_lua:AddCustomTransmitterData()
	-- on server
	local data = {
		max_shield = self.max_shield,
		current_shield = self.current_shield
	}

	return data
end

function modifier_abaddon_aphotic_shield_lua:HandleCustomTransmitterData( data )
	-- on client
	self.max_shield = data.max_shield
	self.current_shield = data.current_shield
end

--------------------------------------------------------------------------------
-- Modifier Effects
function modifier_abaddon_aphotic_shield_lua:DeclareFunctions()
	local funcs = {
		MODIFIER_PROPERTY_INCOMING_DAMAGE_CONSTANT,
        MODIFIER_PROPERTY_HEALTH_REGEN_CONSTANT 
	}

	return funcs
end

function modifier_abaddon_aphotic_shield_lua:GetModifierIncomingDamageConstant( params )
	if not IsServer() then
		-- shows max and current shield value on client
		if params.report_max then
			return self.max_shield
		else
			return self.current_shield
		end
	end

	-- play effects
	self:PlayEffects2()

	-- block based on damage
	local absorbed = math.min(params.damage, self.current_shield)
	-- отражённый урон (Blade Mail) шард не триггерит: щит -> урон -> отражение ->
	-- щит ... уходил в бесконечную рекурсию урона и валил сервер (1.11f)
	local flags = params.damage_flags or 0
	if bit.band(flags, DOTA_DAMAGE_FLAG_REFLECTION) == 0 then
		self:ShardDamage(absorbed)
	end

	if params.damage>self.current_shield then
		self:Destroy()
		return -self.current_shield
	else
		self.current_shield = self.current_shield-params.damage

		-- refresh shield on client using transmitter data
		self:SendBuffRefreshToClients()

		return -params.damage
	end
end

--------------------------------------------------------------------------------
-- Шард (как в доте): absorb_to_damage% поглощённого урона - врагам в absorb_damage_aoe вокруг цели
function modifier_abaddon_aphotic_shield_lua:ShardDamage(absorbed)
	local ability = self:GetAbility()
	if not ability or absorbed <= 0 then return end
	local pct = ability:GetSpecialValueFor("absorb_to_damage")
	local radius = ability:GetSpecialValueFor("absorb_damage_aoe")
	if pct <= 0 or radius <= 0 then return end
	local enemies = FindUnitsInRadius(self.caster:GetTeamNumber(), self.parent:GetOrigin(), nil, radius,
		DOTA_UNIT_TARGET_TEAM_ENEMY, DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC, 0, 0, false)
	local caster = self.caster
	local dtype = ability:GetAbilityDamageType()
	-- урон наносим вне расчёта входящего урона (следующим тиком): ApplyDamage прямо
	-- из GetModifierIncomingDamageConstant - урон внутри урона
	Timers:CreateTimer(0, function()
		if not caster or caster:IsNull() or ability:IsNull() then return nil end
		for _, enemy in pairs(enemies) do
			if enemy and not enemy:IsNull() and enemy:IsAlive() then
				ApplyDamage({ victim = enemy, attacker = caster, damage = absorbed * pct / 100,
					damage_type = dtype, ability = ability })
			end
		end
		return nil
	end)
end

--------------------------------------------------------------------------------
-- Graphics & Animations
function modifier_abaddon_aphotic_shield_lua:PlayEffects()
	-- Get Resources
	local particle_cast = "particles/units/heroes/hero_abaddon/abaddon_aphotic_shield.vpcf"

	-- Create Particle
	local effect_cast = ParticleManager:CreateParticle( particle_cast, PATTACH_POINT_FOLLOW, self.parent )
	ParticleManager:SetParticleControlEnt(
		effect_cast,
		0,
		self.parent,
		PATTACH_POINT_FOLLOW,
		"attach_hitloc",
		Vector(0,0,0), -- unknown
		true -- unknown, true
	)
	ParticleManager:SetParticleControl( effect_cast, 1, Vector(80,80,80) )

	-- buff particle
	self:AddParticle(
		effect_cast,
		false, -- bDestroyImmediately
		false, -- bStatusEffect
		-1, -- iPriority
		false, -- bHeroEffect
		false -- bOverheadEffect
	)

	-- Create Sound
	EmitSoundOn("Hero_Abaddon.AphoticShield.Cast", self.parent)
	EmitSoundOn("Hero_Abaddon.AphoticShield.Loop", self.parent)
end


function modifier_abaddon_aphotic_shield_lua:PlayEffects2()
	-- Get Resources
	local particle_cast = "particles/units/heroes/hero_abaddon/abaddon_aphotic_shield_hit.vpcf"

	-- Create Particle
	local effect_cast = ParticleManager:CreateParticle( particle_cast, PATTACH_POINT_FOLLOW, self.parent )
	ParticleManager:SetParticleControlEnt(
		effect_cast,
		0,
		self.parent,
		PATTACH_POINT_FOLLOW,
		"attach_hitloc",
		Vector(0,0,0), -- unknown
		true -- unknown, true
	)
	ParticleManager:SetParticleControl( effect_cast, 1, Vector(80,80,80) )
	ParticleManager:ReleaseParticleIndex( effect_cast )
end