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
	PrecacheResource("model", "models/heroes/gyro/gyro_head.vmdl", context)
	for _, m in ipairs({ "gyro_carnival_guns", "gyrocopter_goggles", "gyro_carnival_back", "gyro_carnival_propeller", "gyro_carnival_missile" }) do
		PrecacheResource("model", "models/items/gyrocopter/gyrocopter_dark_carnival/" .. m .. ".vmdl", context)
	end
end

--------------------------------------------------------------------------------

modifier_gyrocopter_wingmen_aa = class({})

local M = modifier_gyrocopter_wingmen_aa

function M:IsHidden() return true end
function M:IsPurgable() return false end
function M:RemoveOnDeath() return false end

function M:DeclareFunctions() return { MODIFIER_EVENT_ON_ABILITY_FULLY_CAST, MODIFIER_EVENT_ON_ORDER } end

-- точка каста берётся из приказа: GetCursorPosition к моменту каста бывает уже не та,
-- и вингмены летели по взгляду героя, а не по направлению скилла
function M:OnOrder(params)
	if not IsServer() or params.unit ~= self:GetParent() then return end
	if params.ability and not params.ability:IsNull() and params.ability:GetAbilityName() == "gyrocopter_call_down" and params.new_pos then
		self.order_pos = params.new_pos
	end
end

function M:OnAbilityFullyCast(params)
	if not IsServer() then return end
	local hero = self:GetParent()
	if params.unit ~= hero or not params.ability or params.ability:GetAbilityName() ~= "gyrocopter_call_down" then return end
	if not hero:HasScepter() or hero:IsIllusion() then return end

	local cd, ab = params.ability, self:GetAbility()
	local point = self.order_pos or cd:GetCursorPosition()
	self.order_pos = nil
	local dir = point - hero:GetAbsOrigin()
	dir.z = 0
	dir = dir:Length2D() > 1 and dir:Normalized() or hero:GetForwardVector()

	local count = math.max(1, cd:GetSpecialValueFor("total_strikes"))
	local sep = cd:GetSpecialValueFor("strike_separation")

	-- 2026-12-16: все вингмены вылетают сразу от Gyrocopter и летят в направлении каста
	-- через всю линию ударов Call Down (не меньше flight_distance) плотным кругом радиуса
	-- formation_radius, который вращается - так ракеты всех вингменов достают до одних целей
	local origin = hero:GetAbsOrigin()
	local reach = (point - origin):Length2D() + sep * (count - 1) + 300
	local dist = math.max(ab:GetSpecialValueFor("flight_distance"), reach)

	for i = 1, count do
		self:Launch(hero, ab, origin, dir, dist, 2 * math.pi * (i - 1) / count)
	end
end

function M:Launch(hero, ab, origin, dir, dist, angle)
	local unit = CreateUnitByName(UNIT, origin, false, hero, hero, hero:GetTeamNumber())
	if not unit then return end
	unit:SetForwardVector(dir)
	unit:AddNewModifier(hero, ab, "modifier_gyrocopter_wingman_aa_unit", {
		dx = dir.x, dy = dir.y, dist = dist, ox = origin.x, oy = origin.y, angle = angle,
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
	self.center = Vector(kv.ox, kv.oy, 0)
	self.angle = kv.angle or 0
	self.ring = ab:GetSpecialValueFor("formation_radius")
	self.spin = math.rad(ab:GetSpecialValueFor("formation_spin"))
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
	-- центр круга летит прямо, вингмен вращается вокруг него
	self.center = self.center + self.dir * step
	self.angle = self.angle + self.spin * dt
	local pos = self.center + Vector(math.cos(self.angle), math.sin(self.angle), 0) * self.ring
	u:SetAbsOrigin(GetGroundPosition(pos, u))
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
