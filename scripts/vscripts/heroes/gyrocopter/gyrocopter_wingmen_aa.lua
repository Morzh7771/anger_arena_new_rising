-- Gyrocopter, аганим (2026-12-15), по сувениру Wingman's Badge из ивента Dark Carnival:
-- каждый удар Call Down присылает вингмена - маленький Gyrocopter пролетает над местом удара
-- по направлению каста и, пока летит, стреляет Rocket Barrage по врагам в barrage_radius.
-- Вингменов столько же, сколько ударов у Call Down (total_strikes: 2 на 1 уровне ... 8 на 7),
-- поэтому их число растёт с уровнем ульты. Ракеты: rocket_damage текущего уровня Rocket Barrage
-- x wingman_damage_pct%, rockets_per_second в секунду; без прокачанного Rocket Barrage не стреляют.
-- Скрытая способность в слоте героя: её постоянный модификатор ждёт каст Call Down.

gyrocopter_wingmen_aa = class({})

LinkLuaModifier("modifier_gyrocopter_wingmen_aa", "heroes/gyrocopter/gyrocopter_wingmen_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_gyrocopter_wingman_aa_unit", "heroes/gyrocopter/gyrocopter_wingmen_aa", LUA_MODIFIER_MOTION_NONE)

local UNIT = "npc_aa_gyrocopter_wingman"
local FX_ROCKET = "particles/units/heroes/hero_gyrocopter/gyro_rocket_barrage.vpcf"

function gyrocopter_wingmen_aa:GetIntrinsicModifierName() return "modifier_gyrocopter_wingmen_aa" end

function gyrocopter_wingmen_aa:Precache(context)
	PrecacheResource("particle", FX_ROCKET, context)
	PrecacheResource("model", "models/heroes/gyro/gyro.vmdl", context)
end

--------------------------------------------------------------------------------

modifier_gyrocopter_wingmen_aa = class({})

local M = modifier_gyrocopter_wingmen_aa

function M:IsHidden() return true end
function M:IsPurgable() return false end
function M:RemoveOnDeath() return false end

function M:DeclareFunctions() return { MODIFIER_EVENT_ON_ABILITY_FULLY_CAST } end

function M:OnAbilityFullyCast(params)
	if not IsServer() then return end
	local hero = self:GetParent()
	if params.unit ~= hero or not params.ability or params.ability:GetAbilityName() ~= "gyrocopter_call_down" then return end
	if not hero:HasScepter() or hero:IsIllusion() then return end

	local cd, ab = params.ability, self:GetAbility()
	local point = cd:GetCursorPosition()
	local dir = point - hero:GetAbsOrigin()
	dir.z = 0
	dir = dir:Length2D() > 1 and dir:Normalized() or hero:GetForwardVector()

	local count = math.max(1, cd:GetSpecialValueFor("total_strikes"))
	local first = cd:GetSpecialValueFor("missile_delay_tooltip")
	local step = cd:GetSpecialValueFor("strike_delay")
	local sep = cd:GetSpecialValueFor("strike_separation")

	for i = 1, count do
		-- удары Call Down идут по линии от точки каста; вингмен проходит через свой удар
		local center = point + dir * sep * (i - 1)
		Timers:CreateTimer(math.max(0, first - 1 + step * (i - 1)), function()
			if hero:IsNull() then return end
			self:Launch(hero, ab, center, dir)
		end)
	end
end

function M:Launch(hero, ab, center, dir)
	local half = ab:GetSpecialValueFor("flight_distance") / 2
	local side = Vector(-dir.y, dir.x, 0) * RandomFloat(-200, 200)
	local from = center - dir * half + side
	local unit = CreateUnitByName(UNIT, from, false, hero, hero, hero:GetTeamNumber())
	if not unit then return end
	unit:SetForwardVector(dir)
	unit:AddNewModifier(hero, ab, "modifier_gyrocopter_wingman_aa_unit", {
		dx = dir.x, dy = dir.y, dist = half * 2,
	})
end

--------------------------------------------------------------------------------
-- Сам вингмен: летит прямо, неуязвим, без полоски здоровья, стреляет ракетами

modifier_gyrocopter_wingman_aa_unit = class({})

local W = modifier_gyrocopter_wingman_aa_unit

function W:IsHidden() return true end
function W:IsPurgable() return false end

function W:CheckState()
	return {
		[MODIFIER_STATE_INVULNERABLE] = true,
		[MODIFIER_STATE_NO_HEALTH_BAR] = true,
		[MODIFIER_STATE_NO_UNIT_COLLISION] = true,
		[MODIFIER_STATE_NOT_ON_MINIMAP] = true,
		[MODIFIER_STATE_UNSELECTABLE] = true,
		[MODIFIER_STATE_FLYING] = true,
		[MODIFIER_STATE_DISARMED] = true,
	}
end

function W:DeclareFunctions() return { MODIFIER_PROPERTY_VISUAL_Z_DELTA } end
function W:GetVisualZDelta() return 150 end

function W:OnCreated(kv)
	if not IsServer() then return end
	local ab = self:GetAbility()
	self.dir = Vector(kv.dx, kv.dy, 0)
	self.left = kv.dist
	self.speed = ab:GetSpecialValueFor("flight_speed")
	self.radius = ab:GetSpecialValueFor("barrage_radius")
	self.pct = ab:GetSpecialValueFor("wingman_damage_pct") / 100
	self.fire = 0
	self:StartIntervalThink(FrameTime())
	self:GetParent():EmitSound("Hero_Gyrocopter.Rocket_Barrage")
end

function W:OnIntervalThink()
	local u, hero = self:GetParent(), self:GetCaster()
	local dt = FrameTime()
	local step = self.speed * dt
	self.left = self.left - step
	u:SetAbsOrigin(GetGroundPosition(u:GetAbsOrigin() + self.dir * step, u))
	if self.left <= 0 or hero:IsNull() then
		u:StopSound("Hero_Gyrocopter.Rocket_Barrage")
		u:ForceKill(false)
		UTIL_Remove(u)
		return
	end

	local barrage = hero:FindAbilityByName("gyrocopter_rocket_barrage")
	if not barrage or barrage:GetLevel() < 1 then return end
	local rate = math.max(1, barrage:GetSpecialValueFor("rockets_per_second"))
	self.fire = self.fire + dt
	if self.fire < 1 / rate then return end
	self.fire = self.fire - 1 / rate

	local enemies = FindUnitsInRadius(hero:GetTeamNumber(), u:GetAbsOrigin(), nil, self.radius, DOTA_UNIT_TARGET_TEAM_ENEMY,
		DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC, DOTA_UNIT_TARGET_FLAG_NONE, FIND_ANY_ORDER, false)
	local e = enemies[RandomInt(1, math.max(1, #enemies))]
	if not e then return end

	local fx = ParticleManager:CreateParticle(FX_ROCKET, PATTACH_ABSORIGIN_FOLLOW, u)
	ParticleManager:SetParticleControlEnt(fx, 0, u, PATTACH_POINT_FOLLOW, RandomInt(0, 1) == 0 and "attach_attack1" or "attach_attack2", u:GetAbsOrigin(), true)
	ParticleManager:SetParticleControlEnt(fx, 1, e, PATTACH_POINT_FOLLOW, "attach_hitloc", e:GetAbsOrigin(), true)
	ParticleManager:ReleaseParticleIndex(fx)

	ApplyDamage({ victim = e, attacker = hero, ability = barrage, damage_type = DAMAGE_TYPE_MAGICAL,
		damage = barrage:GetSpecialValueFor("rocket_damage") * self.pct })
end
