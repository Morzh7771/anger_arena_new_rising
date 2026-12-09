-- Ringmaster: Impalement Arts на Lua (2026-12-02). Причина переписки: кровотечение
-- в % макс. ХП жертвы должно получать половину Spell Amp (Util:Damage, pct_max_hp).
-- Кит 7.42:
--  * кинжал летит в точку (dagger_speed, dagger_width, dagger_vision, дальность = дальность каста),
--    бьёт первого врага (героя/крипа, не магимунного);
--  * удар: damage_impact магического урона, замедление slow_percent% на slow_duration,
--    кровотечение bleed_duration: героям bleed_health_pct% макс. ХП в секунду, крипам
--    bleed_creep_dps в секунду, тик tick_interval;
--  * заряды AbilityCharges / AbilityChargeRestoreTime - движок;
--  * таланты (через AbilityValues): _dagger_impact_damage, _dagger_bleed_and_slow_duration,
--    _dagger_charge, _dagger_penetrates (dagger_pass_through - кинжал проходит сквозь N целей);
--  * очищается (SpellDispellableType YES).
-- Колбэк урона от интеллекта (lib/combat/percent_damage.lua) срабатывает на каждый инстанс
-- с inflictor = эта способность: удар + каждый тик (bleed_duration / tick_interval).

ringmaster_impalement = class({})

LinkLuaModifier("modifier_ringmaster_impalement_bleed_aa", "heroes/ringmaster/ringmaster_impalement", LUA_MODIFIER_MOTION_NONE)

local DAGGER = "particles/units/heroes/hero_ringmaster/ringmaster_wheel_dagger.vpcf"
local IMPACT = "particles/units/heroes/hero_ringmaster/ringmaster_dagger_target_impact.vpcf"
local BLEED = "particles/units/heroes/hero_ringmaster/ringmaster_dagger_target_bleed.vpcf"
-- кинжал, воткнутый в цель (висит, пока идёт кровотечение)
local STUCK = "particles/units/heroes/hero_ringmaster/ringmaster_dagger_target_model.vpcf"

function ringmaster_impalement:Precache(context)
	PrecacheResource("particle", DAGGER, context)
	PrecacheResource("particle", IMPACT, context)
	PrecacheResource("particle", BLEED, context)
	PrecacheResource("particle", STUCK, context)
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_ringmaster.vsndevts", context)
end

function ringmaster_impalement:OnSpellStart()
	local caster = self:GetCaster()
	local origin = caster:GetAbsOrigin()
	local point = self:GetCursorPosition()
	local dir = point - origin
	dir.z = 0
	if dir:Length2D() < 1 then dir = caster:GetForwardVector() end

	self:LaunchDagger(origin, dir, self:GetCastRange(point, nil) + caster:GetCastRangeBonus())

	caster:EmitSound("Hero_RingMaster.Impalement.Cast")
end

-- Запуск одного кинжала из точки origin в направлении dir на дальность range.
-- Вызывается и из Escape Act (аганим: кинжалы во все стороны при открытии коробки).
-- Удар/кровотечение - те же, что у обычного броска (OnProjectileHitHandle ниже).
function ringmaster_impalement:LaunchDagger(origin, dir, range)
	local caster = self:GetCaster()
	dir = Vector(dir.x, dir.y, 0)
	if dir:Length2D() < 0.01 then dir = caster:GetForwardVector() end
	dir = dir:Normalized()
	local width = self:GetSpecialValueFor("dagger_width")

	local id = ProjectileManager:CreateLinearProjectile({
		Ability = self,
		EffectName = DAGGER,
		vSpawnOrigin = origin,
		fDistance = range,
		fStartRadius = width,
		fEndRadius = width,
		Source = caster,
		bHasFrontalCone = false,
		iUnitTargetTeam = DOTA_UNIT_TARGET_TEAM_ENEMY,
		iUnitTargetType = DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC,
		iUnitTargetFlags = DOTA_UNIT_TARGET_FLAG_NONE,
		vVelocity = dir * self:GetSpecialValueFor("dagger_speed"),
		bProvidesVision = true,
		iVisionRadius = self:GetSpecialValueFor("dagger_vision"),
		iVisionTeamNumber = caster:GetTeamNumber(),
	})
	-- сколько целей ещё может пробить кинжал (талант); хранится тут, ExtraData между попаданиями не сохраняется
	self.daggers = self.daggers or {}
	self.daggers[id] = 1 + self:GetSpecialValueFor("dagger_pass_through")
end

function ringmaster_impalement:OnProjectileHitHandle(target, location, id)
	self.daggers = self.daggers or {}
	if not target then self.daggers[id] = nil return true end
	if target:IsMagicImmune() or target:IsInvulnerable() then return false end

	local caster = self:GetCaster()

	Util:Damage({ victim = target, attacker = caster, ability = self, type = DAMAGE_TYPE_MAGICAL,
		flat = self:GetSpecialValueFor("damage_impact") })

	if not target:IsNull() and target:IsAlive() then
		target:AddNewModifier(caster, self, "modifier_ringmaster_impalement_bleed_aa",
			{ duration = self:GetSpecialValueFor("bleed_duration") })
	end

	local fx = ParticleManager:CreateParticle(IMPACT, PATTACH_ABSORIGIN_FOLLOW, target)
	ParticleManager:SetParticleControlEnt(fx, 0, target, PATTACH_POINT_FOLLOW, "attach_hitloc", target:GetAbsOrigin(), true)
	ParticleManager:ReleaseParticleIndex(fx)
	target:EmitSound(target:IsHero() and "Hero_RingMaster.Impalement.Target.Hero" or "Hero_RingMaster.Impalement.Target")

	-- талант: кинжал пробивает ещё dagger_pass_through целей
	local left = (self.daggers[id] or 1) - 1
	self.daggers[id] = left
	if left <= 0 then
		-- попал - кинжал исчезает (снаряд и его партикл)
		self.daggers[id] = nil
		ProjectileManager:DestroyLinearProjectile(id)
		return true
	end
	return false
end

--------------------------------------------------------------------------------
-- Кровотечение + короткое замедление

modifier_ringmaster_impalement_bleed_aa = class({})

function modifier_ringmaster_impalement_bleed_aa:IsDebuff() return true end
function modifier_ringmaster_impalement_bleed_aa:IsPurgable() return true end
function modifier_ringmaster_impalement_bleed_aa:GetTexture() return "ringmaster_impalement" end
function modifier_ringmaster_impalement_bleed_aa:GetEffectName() return BLEED end
function modifier_ringmaster_impalement_bleed_aa:GetEffectAttachType() return PATTACH_ABSORIGIN_FOLLOW end

function modifier_ringmaster_impalement_bleed_aa:OnCreated()
	self:Setup()
	if not IsServer() then return end
	local parent = self:GetParent()
	local fx = ParticleManager:CreateParticle(STUCK, PATTACH_POINT_FOLLOW, parent)
	ParticleManager:SetParticleControlEnt(fx, 0, parent, PATTACH_POINT_FOLLOW, "attach_hitloc", parent:GetAbsOrigin(), true)
	ParticleManager:SetParticleControlEnt(fx, 1, parent, PATTACH_POINT_FOLLOW, "attach_hitloc", parent:GetAbsOrigin(), true)
	self:AddParticle(fx, false, false, -1, false, false)
	self:StartIntervalThink(self.tick)
end

function modifier_ringmaster_impalement_bleed_aa:OnRefresh()
	self:Setup()
end

function modifier_ringmaster_impalement_bleed_aa:Setup()
	local ab = self:GetAbility()
	if not ab then return end
	self.slow = ab:GetSpecialValueFor("slow_percent")
	self.slow_until = GameRules:GetGameTime() + ab:GetSpecialValueFor("slow_duration")
	self.tick = math.max(0.1, ab:GetSpecialValueFor("tick_interval"))
	self.ticks_left = math.floor(self:GetDuration() / self.tick + 0.001)
	self.health_pct = ab:GetSpecialValueFor("bleed_health_pct")
	self.creep_dps = ab:GetSpecialValueFor("bleed_creep_dps")
end

function modifier_ringmaster_impalement_bleed_aa:DeclareFunctions()
	return { MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE }
end

function modifier_ringmaster_impalement_bleed_aa:GetModifierMoveSpeedBonus_Percentage()
	if self.slow_until and GameRules:GetGameTime() < self.slow_until then return -(self.slow or 0) end
	return 0
end

function modifier_ringmaster_impalement_bleed_aa:Bleed()
	if (self.ticks_left or 0) <= 0 then return end
	self.ticks_left = self.ticks_left - 1
	local caster, ab, parent = self:GetCaster(), self:GetAbility(), self:GetParent()
	if not caster or caster:IsNull() or not ab or ab:IsNull() or not parent:IsAlive() then return end
	-- героям % макс. ХП (половина Spell Amp), крипам плоский урон в секунду
	if parent:IsHero() or parent:IsConsideredHero() then
		Util:Damage({ victim = parent, attacker = caster, ability = ab, type = DAMAGE_TYPE_MAGICAL,
			pct_max_hp = self.health_pct, mult = self.tick })
	else
		Util:Damage({ victim = parent, attacker = caster, ability = ab, type = DAMAGE_TYPE_MAGICAL,
			flat = self.creep_dps, mult = self.tick })
	end
end

function modifier_ringmaster_impalement_bleed_aa:OnIntervalThink()
	self:Bleed()
end

-- последний тик совпадает с концом длительности: если модификатор истёк сам, добить недостающий
function modifier_ringmaster_impalement_bleed_aa:OnRemoved()
	if not IsServer() then return end
	if self:GetRemainingTime() <= 0.05 and (self.ticks_left or 0) > 0 then
		self.ticks_left = 1
		self:Bleed()
	end
end
