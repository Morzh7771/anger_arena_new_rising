-- Venomancer: Noxious Plague на Lua (2026-12-02). Кит 7.42:
-- снаряд (projectile_speed) -> impact_damage (плоский, полный Spell Amp) + неснимаемый дебафф на debuff_duration:
-- замедление movement_slow%, урон damage_per_second% макс. ХП цели в секунду тиками damage_tick_rate
-- (через Util:Damage pct_max_hp - половинный Spell Amp по правилу мода).
-- Когда дебафф заканчивается по любой причине (в т.ч. смерть), чума и все остальные дебаффы Venomancer
-- с цели разлетаются снарядами на врагов в debuff_radius. Разлёт повторяется spread_count раз (поколения).
-- Дебаффы разлёта: фиксированная длительность (debuff_duration * debuff_time_transfer%), без учёта
-- сопротивления эффектам. Разлёты после первого наносят impact_damage, уменьшенный на impact_damage_reduce%.
-- Аганим: перезарядка -35 (AbilityCooldown в KV), -mres_reduce% сопротивления магии у заражённых,
-- разлёты от героев наносят полный урон при попадании (impact_damage_reduce =0).

venomancer_noxious_plague = class({})

LinkLuaModifier("modifier_venomancer_noxious_plague_aa", "heroes/venomancer/venomancer_noxious_plague", LUA_MODIFIER_MOTION_NONE)

local MOD = "modifier_venomancer_noxious_plague_aa"
local FX_PROJECTILE = "particles/units/heroes/hero_venomancer/venomancer_noxious_plague_projectile.vpcf"
local FX_PRIMARY = "particles/units/heroes/hero_venomancer/venomancer_noxious_contagion_buff.vpcf"
local FX_SECONDARY = "particles/units/heroes/hero_venomancer/venomancer_noxious_contagion_buff_secondary.vpcf"
local FX_SPREAD = "particles/units/heroes/hero_venomancer/venomancer_noxious_plague_spread.vpcf"

function venomancer_noxious_plague:Precache(context)
	PrecacheResource("particle", FX_PROJECTILE, context)
	PrecacheResource("particle", FX_PRIMARY, context)
	PrecacheResource("particle", FX_SECONDARY, context)
	PrecacheResource("particle", FX_SPREAD, context)
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_venomancer.vsndevts", context)
end

function venomancer_noxious_plague:LaunchPlague(source, target, data)
	ProjectileManager:CreateTrackingProjectile({
		Target = target,
		Source = source,
		Ability = self,
		EffectName = FX_PROJECTILE,
		iMoveSpeed = self:GetSpecialValueFor("projectile_speed"),
		bDodgeable = false,
		bProvidesVision = false,
		iSourceAttachment = DOTA_PROJECTILE_ATTACHMENT_HITLOCATION,
		ExtraData = data,
	})
end

function venomancer_noxious_plague:OnSpellStart()
	local caster = self:GetCaster()
	local target = self:GetCursorTarget()
	if not target or target:IsNull() then return end
	caster:EmitSound("Hero_Venomancer.NoxiousPlague.Cast")
	self.spread_debuffs = self.spread_debuffs or {}
	self:LaunchPlague(caster, target, { gen = 0, src_hero = 1 })
end

function venomancer_noxious_plague:OnProjectileHit_ExtraData(target, location, data)
	if not target or target:IsNull() or not target:IsAlive() then return true end
	local caster = self:GetCaster()
	local gen = tonumber(data.gen) or 0

	if gen == 0 then
		if target:TriggerSpellAbsorb(self) then return true end
	else
		-- врага могли заразить другим снарядом этой же волны
		if target:HasModifier(MOD) then return true end
		if target:IsMagicImmune() then return true end
	end

	target:EmitSound("Hero_Venomancer.NoxiousPlague.Target")

	-- урон при попадании: первый разлёт и основная цель - полный, дальше уменьшен
	local impact = self:GetSpecialValueFor("impact_damage")
	if gen >= 2 then
		local reduce = 100
		if tonumber(data.src_hero) == 1 then reduce = self:GetSpecialValueFor("impact_damage_reduce") end
		impact = impact * math.max(0, 100 - reduce) / 100
	end
	if impact > 0 then
		Util:Damage({ victim = target, attacker = caster, ability = self, type = self:GetAbilityDamageType(), flat = impact })
	end
	if not target:IsAlive() then return true end

	local duration = self:GetSpecialValueFor("debuff_duration")
	if gen == 0 then
		target:AddNewModifier(caster, self, MOD, { duration = duration, gen = 0 })
	else
		duration = duration * self:GetSpecialValueFor("debuff_time_transfer") / 100
		local mod = target:AddNewModifier(caster, self, MOD, { duration = duration, gen = gen })
		if mod then mod:SetDuration(duration, true) end

		-- остальные дебаффы Venomancer, снятые с источника разлёта
		local list = self.spread_debuffs and self.spread_debuffs[tonumber(data.pack) or -1]
		if list then
			for _, d in ipairs(list) do
				if d.ability and not d.ability:IsNull() and d.remaining > 0 then
					local m = target:AddNewModifier(caster, d.ability, d.name, { duration = d.remaining })
					if m then m:SetDuration(d.remaining, true) end
				end
			end
		end
	end
	return true
end

--------------------------------------------------------------------------------
-- Дебафф чумы (основная цель gen=0 и цели разлёта gen>=1)

modifier_venomancer_noxious_plague_aa = class({})

function modifier_venomancer_noxious_plague_aa:IsHidden() return false end
function modifier_venomancer_noxious_plague_aa:IsDebuff() return true end
function modifier_venomancer_noxious_plague_aa:IsPurgable() return false end
function modifier_venomancer_noxious_plague_aa:IsPurgeException() return false end
function modifier_venomancer_noxious_plague_aa:GetTexture() return "venomancer_noxious_plague" end

function modifier_venomancer_noxious_plague_aa:OnCreated(kv)
	local ability = self:GetAbility()
	if not ability then return end
	self.slow = ability:GetSpecialValueFor("movement_slow")
	self.mres = ability:GetSpecialValueFor("mres_reduce")
	if not IsServer() then return end

	self.gen = tonumber(kv.gen) or 0
	self.dps = ability:GetSpecialValueFor("damage_per_second")
	self.tick = ability:GetSpecialValueFor("damage_tick_rate")
	if self.tick <= 0 then self.tick = 0.25 end
	self:SetStackCount(self.gen)

	local parent = self:GetParent()
	local fx = ParticleManager:CreateParticle(self.gen == 0 and FX_PRIMARY or FX_SECONDARY, PATTACH_ABSORIGIN_FOLLOW, parent)
	self:AddParticle(fx, false, false, -1, false, false)

	self:StartIntervalThink(self.tick)
end

function modifier_venomancer_noxious_plague_aa:OnRefresh(kv)
	self:OnCreated(kv)
end

function modifier_venomancer_noxious_plague_aa:OnIntervalThink()
	local caster = self:GetCaster()
	local ability = self:GetAbility()
	if not caster or caster:IsNull() or not ability or ability:IsNull() then return end
	Util:Damage({
		victim = self:GetParent(),
		attacker = caster,
		ability = ability,
		type = ability:GetAbilityDamageType(),
		pct_max_hp = self.dps,
		mult = self.tick,
	})
end

function modifier_venomancer_noxious_plague_aa:OnDestroy()
	if not IsServer() then return end
	local parent = self:GetParent()
	local caster = self:GetCaster()
	local ability = self:GetAbility()
	if not parent or parent:IsNull() or not caster or caster:IsNull() or not ability or ability:IsNull() then return end
	if self.gen >= math.max(1, ability:GetSpecialValueFor("spread_count")) and self.gen > 0 then return end

	local origin = parent:GetAbsOrigin()
	local radius = ability:GetSpecialValueFor("debuff_radius")

	-- остальные дебаффы Venomancer на источнике - разлетаются вместе с чумой
	local list = {}
	for _, m in pairs(parent:FindAllModifiers()) do
		if m ~= self and not m:IsNull() and m:GetName() ~= MOD and m:GetCaster() == caster and m:IsDebuff() then
			local a = m:GetAbility()
			local remaining = m:GetRemainingTime()
			if a and remaining > 0 then
				table.insert(list, { name = m:GetName(), ability = a, remaining = remaining })
			end
		end
	end
	ability.spread_debuffs = ability.spread_debuffs or {}
	ability.spread_pack = ((ability.spread_pack or 0) % 1000) + 1
	local pack = ability.spread_pack
	ability.spread_debuffs[pack] = list

	local fx = ParticleManager:CreateParticle(FX_SPREAD, PATTACH_WORLDORIGIN, nil)
	ParticleManager:SetParticleControl(fx, 0, origin)
	ParticleManager:SetParticleControl(fx, 1, Vector(radius, radius, radius))
	ParticleManager:ReleaseParticleIndex(fx)

	local enemies = FindUnitsInRadius(caster:GetTeamNumber(), origin, nil, radius,
		ability:GetAbilityTargetTeam(), ability:GetAbilityTargetType(), DOTA_UNIT_TARGET_FLAG_NONE, FIND_ANY_ORDER, false)
	local data = { gen = self.gen + 1, src_hero = parent:IsHero() and 1 or 0, pack = pack }
	for _, e in ipairs(enemies) do
		if e ~= parent and not e:HasModifier(MOD) then
			ability:LaunchPlague(parent, e, data)
		end
	end
end

function modifier_venomancer_noxious_plague_aa:DeclareFunctions()
	return {
		MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE,
		MODIFIER_PROPERTY_MAGICAL_RESISTANCE_BONUS,
	}
end

function modifier_venomancer_noxious_plague_aa:GetModifierMoveSpeedBonus_Percentage() return -(self.slow or 0) end
function modifier_venomancer_noxious_plague_aa:GetModifierMagicalResistanceBonus() return -(self.mres or 0) end
