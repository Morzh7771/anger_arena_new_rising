--[[
	Black Hole Энигмы на Lua - как в доте 7.42, но % макс. ХП жертвы (аганим)
	получает половину Spell Amp (Util:Damage, pct_max_hp).

	Канал (AbilityChannelTime) в точке: враги в radius (герои и крипы, сквозь иммунитет
	к дебаффам) оглушены и медленно затягиваются к центру по спирали
	(pull_speed, pull_rotate_speed). Новые враги, вошедшие в зону во время канала, тоже ловятся.
	Урон: чистый, damage в секунду (+special_bonus_unique_enigma_6), тики tick_rate (0.1 -
	как у ванили, 10 инстансов в секунду). Урон от суммы атрибутов добавляет колбэк
	DamageFromAll в lib/combat/percent_damage.lua на каждый инстанс с inflictor = Black Hole.
	Обзор vision_radius в точке на время канала.
	Аганим: + scepter_pct_damage % макс. ХП в секунду пойманным (тем же вызовом урона на тик),
	враги в scepter_radius вне зоны без прерывания тянутся к центру со скоростью scepter_drag_speed.
	Шарда у Black Hole в 7.42 нет.
	Модификаторы названы ванильно (modifier_enigma_black_hole_pull_aa / _scepter) - ванильные тултипы.
]]

LinkLuaModifier("modifier_enigma_black_hole_thinker_aa", "heroes/enigma/enigma_black_hole", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_enigma_black_hole_pull_aa", "heroes/enigma/enigma_black_hole", LUA_MODIFIER_MOTION_HORIZONTAL)
LinkLuaModifier("modifier_enigma_black_hole_pull_scepter_aa", "heroes/enigma/enigma_black_hole", LUA_MODIFIER_MOTION_HORIZONTAL)

local TARGET_TYPE = DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC
local TARGET_FLAGS = DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES

enigma_black_hole = enigma_black_hole or class({})

function enigma_black_hole:GetAOERadius()
	return self:GetSpecialValueFor("radius")
end

function enigma_black_hole:OnSpellStart()
	local caster = self:GetCaster()
	local point = self:GetCursorPosition()
	self:EndThinker()
	EmitSoundOn("Hero_Enigma.BlackHole.Cast", caster)
	self.thinker = CreateModifierThinker(caster, self, "modifier_enigma_black_hole_thinker_aa",
		{ duration = self:GetChannelTime() + 0.1 }, point, caster:GetTeamNumber(), false)
end

function enigma_black_hole:OnChannelFinish(interrupted)
	self:EndThinker()
end

function enigma_black_hole:EndThinker()
	local t = self.thinker
	self.thinker = nil
	if t and not t:IsNull() then
		local m = t:FindModifierByName("modifier_enigma_black_hole_thinker_aa")
		if m then m:Destroy() else UTIL_Remove(t) end
	end
end

--------------------------------------------------------------------------------
-- Центр дыры: поиск, урон, затягивание
modifier_enigma_black_hole_thinker_aa = modifier_enigma_black_hole_thinker_aa or class({})

function modifier_enigma_black_hole_thinker_aa:IsHidden() return true end
function modifier_enigma_black_hole_thinker_aa:IsPurgable() return false end

function modifier_enigma_black_hole_thinker_aa:OnCreated()
	if not IsServer() then return end
	local ab = self:GetAbility()
	local parent = self:GetParent()
	local caster = self:GetCaster()
	self.center = parent:GetAbsOrigin()
	self.radius = ab:GetSpecialValueFor("radius")
	self.damage = ab:GetSpecialValueFor("damage")
	self.tick = ab:GetSpecialValueFor("tick_rate")
	if self.tick <= 0 then self.tick = 0.1 end
	self.scepter = caster:HasScepter()
	self.pct = self.scepter and ab:GetSpecialValueFor("scepter_pct_damage") or 0
	self.scepter_radius = self.scepter and ab:GetSpecialValueFor("scepter_radius") or 0
	self.caught = {}

	local fx = ParticleManager:CreateParticle("particles/units/heroes/hero_enigma/enigma_blackhole.vpcf", PATTACH_WORLDORIGIN, nil)
	ParticleManager:SetParticleControl(fx, 0, self.center)
	ParticleManager:SetParticleControl(fx, 1, Vector(self.radius, self.radius, 0))
	self:AddParticle(fx, false, false, -1, false, false)
	if self.scepter then
		local sfx = ParticleManager:CreateParticle("particles/units/heroes/hero_enigma/enigma_black_hole_scepter.vpcf", PATTACH_WORLDORIGIN, nil)
		ParticleManager:SetParticleControl(sfx, 0, self.center)
		ParticleManager:SetParticleControl(sfx, 1, Vector(self.scepter_radius, self.scepter_radius, 0))
		self:AddParticle(sfx, false, false, -1, false, false)
	end
	EmitSoundOn("Hero_Enigma.Black_Hole", parent)
	AddFOWViewer(caster:GetTeamNumber(), self.center, ab:GetSpecialValueFor("vision_radius"), self:GetRemainingTime(), false)

	self:Catch()
	self:StartIntervalThink(self.tick)
end

function modifier_enigma_black_hole_thinker_aa:Catch()
	local caster = self:GetCaster()
	local ab = self:GetAbility()
	local team = caster:GetTeamNumber()
	local units = FindUnitsInRadius(team, self.center, nil, self.radius, DOTA_UNIT_TARGET_TEAM_ENEMY,
		TARGET_TYPE, TARGET_FLAGS, FIND_ANY_ORDER, false)
	for _, u in pairs(units) do
		if not self.caught[u] then
			u:RemoveModifierByName("modifier_enigma_black_hole_pull_scepter_aa")
			local m = u:AddNewModifier(caster, ab, "modifier_enigma_black_hole_pull_aa", { x = self.center.x, y = self.center.y })
			if m then self.caught[u] = m end
		end
	end
	if self.scepter then
		local far = FindUnitsInRadius(team, self.center, nil, self.scepter_radius, DOTA_UNIT_TARGET_TEAM_ENEMY,
			TARGET_TYPE, TARGET_FLAGS, FIND_ANY_ORDER, false)
		for _, u in pairs(far) do
			if not self.caught[u] then
				local m = u:FindModifierByName("modifier_enigma_black_hole_pull_scepter_aa")
				if m and m:GetAbility() == ab then
					m:SetDuration(self.tick * 2, false)
				else
					u:AddNewModifier(caster, ab, "modifier_enigma_black_hole_pull_scepter_aa",
						{ duration = self.tick * 2, x = self.center.x, y = self.center.y })
				end
			end
		end
	end
end

function modifier_enigma_black_hole_thinker_aa:OnIntervalThink()
	local caster = self:GetCaster()
	local ab = self:GetAbility()
	if not ab or ab:IsNull() or not caster or caster:IsNull() then self:Destroy() return end
	self:Catch()
	-- один вызов урона на пойманного за тик: плоский + % макс. ХП (аганим)
	for u, m in pairs(self.caught) do
		if u:IsNull() or m:IsNull() or not u:IsAlive() then
			self.caught[u] = nil
		else
			Util:Damage({ victim = u, attacker = caster, ability = ab, type = DAMAGE_TYPE_PURE,
				flat = self.damage, pct_max_hp = self.pct, mult = self.tick })
		end
	end
end

function modifier_enigma_black_hole_thinker_aa:OnDestroy()
	if not IsServer() then return end
	local parent = self:GetParent()
	StopSoundOn("Hero_Enigma.Black_Hole", parent)
	EmitSoundOnLocationWithCaster(self.center, "Hero_Enigma.Black_Hole.Stop", self:GetCaster())
	for u, m in pairs(self.caught) do
		if not m:IsNull() then m:Destroy() end
	end
	self.caught = {}
	local ab = self:GetAbility()
	if ab and not ab:IsNull() and ab.thinker == parent then ab.thinker = nil end
	if parent and not parent:IsNull() then UTIL_Remove(parent) end
end

--------------------------------------------------------------------------------
-- Общее затягивание по спирали
-- Force Staff / Hurricane Pike не выталкивают из дыры (как в доте): наш контроллер движения
-- с наивысшим приоритетом, чужие толчки снимаются, а если движение всё же перехватили -
-- возвращаем его себе в следующем кадре.
local PUSH_MODIFIERS = {
	"modifier_item_forcestaff_active",
	"modifier_item_hurricane_pike_active",
	"modifier_item_hurricane_pike_aa_active",
	"modifier_item_hurricane_pike_aa_enemy",
}

local function StripPushes(me)
	for _, name in ipairs(PUSH_MODIFIERS) do
		if me:HasModifier(name) then me:RemoveModifierByName(name) end
	end
end

local function PullStep(mod, me, dt, speed, rotate)
	local pos = me:GetAbsOrigin()
	local offset = pos - mod.center
	offset.z = 0
	local dist = offset:Length2D()
	StripPushes(me)
	if dist < 1 then return end
	local ang = rotate * dt
	local c, s = math.cos(ang), math.sin(ang)
	offset = Vector(offset.x * c - offset.y * s, offset.x * s + offset.y * c, 0)
	local new_dist = math.max(0, dist - speed * dt)
	offset = offset:Normalized() * new_dist
	local np = mod.center + offset
	np.z = GetGroundHeight(np, me)
	me:SetAbsOrigin(np)
end

local function PullInterrupted(mod)
	if mod.reclaiming then return end
	mod.reclaiming = true
	Timers:CreateTimer(0, function()
		if mod:IsNull() then return end
		mod.reclaiming = false
		StripPushes(mod:GetParent())
		if mod:ApplyHorizontalMotionController() then mod.no_motion = nil end
	end)
end

local function PullCreated(mod, kv)
	mod.center = Vector(kv.x or 0, kv.y or 0, 0)
	if not mod:ApplyHorizontalMotionController() then
		mod.no_motion = true
	end
end

local function PullDestroy(mod)
	local me = mod:GetParent()
	me:RemoveHorizontalMotionController(mod)
	FindClearSpaceForUnit(me, me:GetAbsOrigin(), true)
end

--------------------------------------------------------------------------------
-- Пойманный в дыру: оглушение, затягивание к центру
modifier_enigma_black_hole_pull_aa = modifier_enigma_black_hole_pull_aa or class({})

function modifier_enigma_black_hole_pull_aa:IsDebuff() return true end
function modifier_enigma_black_hole_pull_aa:IsStunDebuff() return true end
function modifier_enigma_black_hole_pull_aa:IsPurgable() return false end
function modifier_enigma_black_hole_pull_aa:GetAttributes() return MODIFIER_ATTRIBUTE_IGNORE_INVULNERABLE end

function modifier_enigma_black_hole_pull_aa:OnCreated(kv)
	local ab = self:GetAbility()
	self.speed = ab and ab:GetSpecialValueFor("pull_speed") or 0
	self.rotate = ab and ab:GetSpecialValueFor("pull_rotate_speed") or 0
	if IsServer() then PullCreated(self, kv) end
end

function modifier_enigma_black_hole_pull_aa:UpdateHorizontalMotion(me, dt)
	PullStep(self, me, dt, self.speed, self.rotate)
end

function modifier_enigma_black_hole_pull_aa:OnHorizontalMotionInterrupted() if IsServer() then PullInterrupted(self) end end
function modifier_enigma_black_hole_pull_aa:GetPriority() return DOTA_MOTION_CONTROLLER_PRIORITY_HIGHEST end

function modifier_enigma_black_hole_pull_aa:OnDestroy()
	if IsServer() then PullDestroy(self) end
end

function modifier_enigma_black_hole_pull_aa:CheckState()
	return { [MODIFIER_STATE_STUNNED] = true }
end

function modifier_enigma_black_hole_pull_aa:DeclareFunctions()
	return { MODIFIER_PROPERTY_OVERRIDE_ANIMATION }
end

function modifier_enigma_black_hole_pull_aa:GetOverrideAnimation() return ACT_DOTA_FLAIL end

--------------------------------------------------------------------------------
-- Аганим: тянет к центру без прерывания
modifier_enigma_black_hole_pull_scepter_aa = modifier_enigma_black_hole_pull_scepter_aa or class({})

function modifier_enigma_black_hole_pull_scepter_aa:IsDebuff() return true end
function modifier_enigma_black_hole_pull_scepter_aa:IsPurgable() return false end

function modifier_enigma_black_hole_pull_scepter_aa:OnCreated(kv)
	local ab = self:GetAbility()
	self.speed = ab and ab:GetSpecialValueFor("scepter_drag_speed") or 0
	self.rotate = ab and ab:GetSpecialValueFor("scepter_pull_rotate_speed") or 0
	if IsServer() then
		PullCreated(self, kv)
		local fx = ParticleManager:CreateParticle("particles/units/heroes/hero_enigma/enigma_black_hole_scepter_pull_debuff.vpcf", PATTACH_ABSORIGIN_FOLLOW, self:GetParent())
		ParticleManager:SetParticleControl(fx, 1, self.center)
		self:AddParticle(fx, false, false, -1, false, false)
	end
end

function modifier_enigma_black_hole_pull_scepter_aa:UpdateHorizontalMotion(me, dt)
	PullStep(self, me, dt, self.speed, self.rotate)
end

function modifier_enigma_black_hole_pull_scepter_aa:OnHorizontalMotionInterrupted() if IsServer() then PullInterrupted(self) end end
function modifier_enigma_black_hole_pull_scepter_aa:GetPriority() return DOTA_MOTION_CONTROLLER_PRIORITY_HIGHEST end

function modifier_enigma_black_hole_pull_scepter_aa:OnDestroy()
	if IsServer() then PullDestroy(self) end
end
