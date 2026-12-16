-- Dawnbreaker: Starbreaker на Lua (2026-12-14). Работает как ванильный:
-- Dawnbreaker идёт вперёд со скоростью movement_speed (поворот к приказам движения не быстрее
-- turn_rate градусов в секунду), раз в duration сек делает удар (всего total_attacks); взмах: атакует всех врагов в swipe_radius
-- с +swipe_damage к урону и останавливает их (swipe_slow на sweep_stun_duration). Последний из
-- total_attacks ударов - удар молотом в smash_distance_from_hero перед собой: атака с +smash_damage
-- и оглушение smash_stun_duration, после него сам Dawnbreaker стоит self_stun_duration.
-- Прерывается оглушением, сглазом и таунтом.
-- Шард: каст быстрее (shard_cast_point), во время приёма невосприимчив к дебаффам и получает
-- immunity_resist% сопротивления магии, скорость не ниже своей минус shard_movement_penalty%.
-- Талант special_bonus_unique_dawnbreaker_starbreaker_proc_aa: proc_chance% шанс при атаке
-- Dawnbreaker запустить Starbreaker бесплатно (без кулдауна и маны). Атаки самого Starbreaker
-- (взмахи и удар молотом) его не запускают.

dawnbreaker_fire_wreath_aa = class({})

LinkLuaModifier("modifier_dawnbreaker_fire_wreath_aa", "heroes/dawnbreaker/dawnbreaker_fire_wreath_aa", LUA_MODIFIER_MOTION_HORIZONTAL)
LinkLuaModifier("modifier_dawnbreaker_fire_wreath_aa_slow", "heroes/dawnbreaker/dawnbreaker_fire_wreath_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_dawnbreaker_fire_wreath_aa_proc", "heroes/dawnbreaker/dawnbreaker_fire_wreath_aa", LUA_MODIFIER_MOTION_NONE)

local FX_SWEEP_CAST = "particles/units/heroes/hero_dawnbreaker/dawnbreaker_fire_wreath_sweep_cast.vpcf"
local FX_SWEEP = "particles/units/heroes/hero_dawnbreaker/dawnbreaker_fire_wreath_sweep.vpcf"
local FX_SMASH = "particles/units/heroes/hero_dawnbreaker/dawnbreaker_fire_wreath_smash.vpcf"
local TREE_RADIUS = 100

function dawnbreaker_fire_wreath_aa:Precache(context)
	PrecacheResource("particle", FX_SWEEP_CAST, context)
	PrecacheResource("particle", FX_SWEEP, context)
	PrecacheResource("particle", FX_SMASH, context)
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_dawnbreaker.vsndevts", context)
end

function dawnbreaker_fire_wreath_aa:GetIntrinsicModifierName()
	return "modifier_dawnbreaker_fire_wreath_aa_proc"
end

function dawnbreaker_fire_wreath_aa:GetCastPoint()
	if self:GetCaster():HasModifier("modifier_item_aghanims_shard") then
		return self:GetSpecialValueFor("shard_cast_point")
	end
	return self.BaseClass.GetCastPoint(self)
end

function dawnbreaker_fire_wreath_aa:OnSpellStart()
	local caster = self:GetCaster()
	local dir = self:GetCursorPosition() - caster:GetAbsOrigin()
	dir.z = 0
	if dir:Length2D() < 1 then dir = caster:GetForwardVector() end
	self:Start(dir:Normalized())
end

-- запуск приёма в направлении dir (каст или прок таланта)
function dawnbreaker_fire_wreath_aa:Start(dir, proc)
	local caster = self:GetCaster()
	caster:RemoveModifierByName("modifier_dawnbreaker_fire_wreath_aa")
	caster:AddNewModifier(caster, self, "modifier_dawnbreaker_fire_wreath_aa", { x = dir.x, y = dir.y, proc = proc and 1 or 0 })
end

--------------------------------------------------------------------------------
-- Приём (на Dawnbreaker)

modifier_dawnbreaker_fire_wreath_aa = class({})

local M = modifier_dawnbreaker_fire_wreath_aa

function M:IsHidden() return true end
function M:IsPurgable() return false end

function M:OnCreated(kv)
	self.proc = kv.proc == 1
	local ab = self:GetAbility()
	self.parent = self:GetParent()
	self.shard = self.parent:HasModifier("modifier_item_aghanims_shard")
	self.resist = self.shard and ab:GetSpecialValueFor("immunity_resist") or 0
	self.bonus = 0

	if not IsServer() then return end

	self.swipe_radius = ab:GetSpecialValueFor("swipe_radius")
	self.swipe_damage = ab:GetSpecialValueFor("swipe_damage")
	self.swipe_slow_time = ab:GetSpecialValueFor("sweep_stun_duration")
	self.smash_radius = ab:GetSpecialValueFor("smash_radius")
	self.smash_damage = ab:GetSpecialValueFor("smash_damage")
	self.smash_stun = ab:GetSpecialValueFor("smash_stun_duration")
	self.smash_distance = ab:GetSpecialValueFor("smash_distance_from_hero")
	self.self_stun = ab:GetSpecialValueFor("self_stun_duration")
	self.attacks = math.max(1, ab:GetSpecialValueFor("total_attacks"))
	-- duration - пауза между ударами (у нас 0.5); первый взмах сразу
	self.interval = math.max(0.1, ab:GetSpecialValueFor("duration"))
	self.speed = ab:GetSpecialValueFor("movement_speed")
	-- прок от таланта: вся серия (все удары этого уровня, последний - Smash) укладывается в
	-- proc_duration сек. на месте; больше ударов - чаще, но не дольше. Анимация вращения
	-- (в доте на серию duration_anim сек.) ускоряется под это время
	self.anim_rate = 1
	if self.proc then
		self.speed = 0
		local total = ab:GetSpecialValueFor("proc_duration")
		self.interval = math.max(0.03, total / math.max(1, self.attacks - 1))
		self.anim_rate = ab:GetSpecialValueFor("anim_duration") / math.max(0.1, total)
	end
	self.turn_rate = ab:GetSpecialValueFor("turn_rate")
	self.shard_penalty = ab:GetSpecialValueFor("shard_movement_penalty")

	self.forward = Vector(kv.x, kv.y, 0):Normalized()
	self.wanted = self.forward
	self.done = 0
	self.timer = 0

	self.parent:SetForwardVector(self.forward)
	-- вращение молотом на всю серию, как в доте; у сжатого прока быстрее
	self.parent:StartGestureWithPlaybackRate(ACT_DOTA_OVERRIDE_ABILITY_1, self.anim_rate)

	-- как в доте: во время приёма нельзя Celestial Hammer и Solar Guardian
	self.locked = {}
	for _, name in ipairs({ "dawnbreaker_celestial_hammer", "dawnbreaker_converge", "dawnbreaker_solar_guardian" }) do
		local other = self.parent:FindAbilityByName(name)
		if other and other:IsActivated() then
			other:SetActivated(false)
			table.insert(self.locked, other)
		end
	end

	self:ApplyHorizontalMotionController()

	-- первый взмах на первом тике (модификатор уже висит на герое, атака взмаха не даст прок таланта)
	self.timer = self.interval
	self:StartIntervalThink(FrameTime())
end

function M:OnIntervalThink()
	local p = self.parent
	-- прок от таланта контроль не прерывает (может начаться и в стане)
	if not p:IsAlive() or (not self.proc and (p:IsStunned() or p:IsHexed() or p:IsTaunted())) then
		print("[AA.starbreaker] прерван после удара", self.done, "стан", p:IsStunned(), "хекс", p:IsHexed(), "таунт", p:IsTaunted())
		self:Destroy()
		return
	end
	self:ApplyHorizontalMotionController()

	self.timer = self.timer + FrameTime()
	-- остаток не теряем, иначе на частых ударах прока серия растягивается на лишние кадры
	if self.timer >= self.interval then
		self.timer = self.timer - self.interval
		self:Hit()
	end
end

-- очередной удар: взмахи, последний - молотом
function M:Hit()
	if self:IsNull() then return end
	self.done = self.done + 1
	print("[AA.starbreaker] удар", self.done, "из", self.attacks)
	if self.done >= self.attacks then
		self:Smash()
		self:Destroy()
	else
		self:Swipe()
	end
end

function M:Swipe()
	local p, ab = self.parent, self:GetAbility()
	local enemies = FindUnitsInRadius(p:GetTeamNumber(), p:GetAbsOrigin(), nil, self.swipe_radius,
		DOTA_UNIT_TARGET_TEAM_ENEMY, DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC,
		DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES, FIND_ANY_ORDER, false)

	self.bonus = self.swipe_damage
	for _, e in pairs(enemies) do
		p:PerformAttack(e, true, true, true, true, false, false, true)
		if not e:IsDebuffImmune() then
			e:AddNewModifier(p, ab, "modifier_dawnbreaker_fire_wreath_aa_slow", { duration = self.swipe_slow_time * (1 - e:GetStatusResistance()) })
		end
	end
	self.bonus = 0

	local cast = ParticleManager:CreateParticle(FX_SWEEP_CAST, PATTACH_ABSORIGIN_FOLLOW, p)
	ParticleManager:ReleaseParticleIndex(cast)

	local fx = ParticleManager:CreateParticle(FX_SWEEP, PATTACH_ABSORIGIN_FOLLOW, p)
	ParticleManager:SetParticleControlEnt(fx, 1, p, PATTACH_POINT_FOLLOW, "attach_attack1", p:GetAbsOrigin(), true)
	ParticleManager:SetParticleControl(fx, 6, Vector(self.swipe_radius / 1.2, 0, 0))
	ParticleManager:SetParticleControlForward(fx, 0, RotatePosition(Vector(0, 0, 0), QAngle(0, -120, 0), self.forward))
	ParticleManager:ReleaseParticleIndex(fx)

	p:EmitSound("Hero_Dawnbreaker.Fire_Wreath.Sweep")
end

function M:Smash()
	local p, ab = self.parent, self:GetAbility()
	local center = p:GetAbsOrigin() + self.forward * self.smash_distance
	local enemies = FindUnitsInRadius(p:GetTeamNumber(), center, nil, self.smash_radius,
		DOTA_UNIT_TARGET_TEAM_ENEMY, DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC,
		DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES, FIND_ANY_ORDER, false)

	self.bonus = self.smash_damage
	for _, e in pairs(enemies) do
		p:PerformAttack(e, true, true, true, true, false, false, true)
		if not e:IsDebuffImmune() then
			-- Starbreaker от таланта врагов не оглушает
			if not self.proc then
				e:AddNewModifier(p, ab, "modifier_stunned", { duration = self.smash_stun * (1 - e:GetStatusResistance()) })
			end
		end
	end
	self.bonus = 0

	-- после удара молотом Dawnbreaker стоит; прок - нет, вращение сразу заканчивается
	if not self.proc then
		p:AddNewModifier(p, ab, "modifier_stunned", { duration = self.self_stun })
	end

	local fx = ParticleManager:CreateParticle(FX_SMASH, PATTACH_WORLDORIGIN, nil)
	ParticleManager:SetParticleControl(fx, 0, center)
	ParticleManager:ReleaseParticleIndex(fx)
	p:EmitSound("Hero_Dawnbreaker.Fire_Wreath.Smash")
end

function M:UpdateHorizontalMotion(me, dt)
	-- поворот к последнему приказу движения не быстрее turn_rate град/с
	local cur = math.deg(math.atan2(self.forward.y, self.forward.x))
	local want = math.deg(math.atan2(self.wanted.y, self.wanted.x))
	local diff = AngleDiff(want, cur)
	local step = self.turn_rate * dt
	if math.abs(diff) > step then diff = diff > 0 and step or -step end
	local a = math.rad(cur + diff)
	self.forward = Vector(math.cos(a), math.sin(a), 0)
	me:SetForwardVector(self.forward)

	local speed = self.speed
	if self.proc then return end -- прок не двигает героя (только поворот)
	if self.shard then
		speed = math.max(speed, me:GetIdealSpeed() * (1 - self.shard_penalty / 100))
	end

	local pos = me:GetAbsOrigin() + self.forward * speed * dt
	if not GridNav:IsTraversable(pos) or GridNav:IsBlocked(pos) then return end
	GridNav:DestroyTreesAroundPoint(pos, TREE_RADIUS, true)
	me:SetAbsOrigin(GetGroundPosition(pos, me))
end

-- как в wod: прерывание контроллера приём не обрывает, контроллер ставится заново каждый тик
function M:OnHorizontalMotionInterrupted() end

function M:OnDestroy()
	if not IsServer() then return end
	self.parent:RemoveHorizontalMotionController(self)
	self.parent:FadeGesture(ACT_DOTA_OVERRIDE_ABILITY_1)
	for _, other in ipairs(self.locked or {}) do
		if not other:IsNull() then other:SetActivated(true) end
	end
	FindClearSpaceForUnit(self.parent, self.parent:GetAbsOrigin(), true)
end

function M:DeclareFunctions()
	return {
		MODIFIER_PROPERTY_PREATTACK_BONUS_DAMAGE,
		MODIFIER_PROPERTY_SUPPRESS_CLEAVE,
		MODIFIER_PROPERTY_DISABLE_TURNING,
		MODIFIER_PROPERTY_MAGICAL_RESISTANCE_BONUS,
		MODIFIER_EVENT_ON_ORDER,
	}
end

function M:GetModifierPreAttack_BonusDamage()
	if not IsServer() then return 0 end
	return self.bonus or 0
end

function M:GetSuppressCleave() return 1 end
function M:GetModifierDisableTurning() return 1 end
function M:GetModifierMagicalResistanceBonus() return self.resist or 0 end

-- приказы движения задают, куда поворачивать
-- (собирается на сервере при первом приказе: на клиенте констант DOTA_UNIT_ORDER_* нет,
-- и таблица в теле файла роняла его загрузку - скилл был серым)
local STEER
local function SteerOrders()
	STEER = STEER or {
		[DOTA_UNIT_ORDER_MOVE_TO_POSITION] = true,
		[DOTA_UNIT_ORDER_MOVE_TO_TARGET] = true,
		[DOTA_UNIT_ORDER_ATTACK_MOVE] = true,
		[DOTA_UNIT_ORDER_ATTACK_TARGET] = true,
	}
	return STEER
end

function M:OnOrder(params)
	if not IsServer() or params.unit ~= self.parent or not SteerOrders()[params.order_type] then return end
	local pos = params.target and params.target:GetAbsOrigin() or params.new_pos
	if not pos then return end
	local d = pos - self.parent:GetAbsOrigin()
	d.z = 0
	if d:Length2D() < 1 then return end
	self.wanted = d:Normalized()
end

function M:CheckState()
	local s = {
		[MODIFIER_STATE_DISARMED] = true,
		[MODIFIER_STATE_NO_UNIT_COLLISION] = true,
		[MODIFIER_STATE_IGNORING_MOVE_AND_ATTACK_ORDERS] = true,
	}
	if self.shard then s[MODIFIER_STATE_DEBUFF_IMMUNE] = true end
	return s
end

--------------------------------------------------------------------------------
-- Остановка от взмаха

modifier_dawnbreaker_fire_wreath_aa_slow = class({})

function modifier_dawnbreaker_fire_wreath_aa_slow:IsDebuff() return true end
function modifier_dawnbreaker_fire_wreath_aa_slow:IsPurgable() return true end
function modifier_dawnbreaker_fire_wreath_aa_slow:GetTexture() return "dawnbreaker_fire_wreath" end

function modifier_dawnbreaker_fire_wreath_aa_slow:OnCreated()
	local ab = self:GetAbility()
	self.slow = ab and ab:GetSpecialValueFor("swipe_slow") or 0
end

function modifier_dawnbreaker_fire_wreath_aa_slow:DeclareFunctions()
	return { MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE }
end

function modifier_dawnbreaker_fire_wreath_aa_slow:GetModifierMoveSpeedBonus_Percentage() return self.slow end

--------------------------------------------------------------------------------
-- Талант: шанс запустить Starbreaker при атаке

modifier_dawnbreaker_fire_wreath_aa_proc = class({})

local P = modifier_dawnbreaker_fire_wreath_aa_proc

function P:IsHidden() return true end
function P:IsPurgable() return false end
function P:RemoveOnDeath() return false end

function P:DeclareFunctions()
	return { MODIFIER_EVENT_ON_ATTACK_LANDED }
end

function P:OnAttackLanded(params)
	if not IsServer() then return end
	local p = self:GetParent()
	-- прок и от своей атаки, и от атаки врага по Dawnbreaker; срабатывает в стане/сайленсе/хексе,
	-- отключается только истощением (PassivesDisabled)
	local other
	if params.attacker == p then other = params.target
	elseif params.target == p then other = params.attacker
	else return end
	if p:IsIllusion() or p:PassivesDisabled() then return end
	-- атаки самого Starbreaker (взмахи, молот) прок не дают
	if p:HasModifier("modifier_dawnbreaker_fire_wreath_aa") then return end

	local ab = self:GetAbility()
	if not ab or ab:IsNull() or ab:GetLevel() < 1 then return end
	local target = other
	if not target or target:IsNull() or target:GetTeamNumber() == p:GetTeamNumber() or target:IsBuilding() then return end

	local chance = ab:GetSpecialValueFor("proc_chance")
	if chance <= 0 or not RollPseudoRandomPercentage(chance, DOTA_PSEUDO_RANDOM_CUSTOM_GAME_1, p) then return end

	local dir = target:GetAbsOrigin() - p:GetAbsOrigin()
	dir.z = 0
	if dir:Length2D() < 1 then dir = p:GetForwardVector() end

	-- после возврата из события атаки, чтобы PerformAttack не шёл внутри OnAttackLanded
	Timers:CreateTimer(FrameTime(), function()
		if ab:IsNull() or not p:IsAlive() or p:HasModifier("modifier_dawnbreaker_fire_wreath_aa") then return end
		ab:Start(dir:Normalized(), true)
	end)
end
