-- Lina, Flame Cloak (аганим): пока плащ активен, любой урон Лины с шансом echo_chance%
-- повторяет случайную её способность (Dragon Slave / Light Strike Array / Laguna Blade)
-- с echo_damage_pct% урона этой способности, без оглушения. Прокает любой урон, кроме поджога Slow Burn, Desolator
-- и Piercing Blade, не чаще раза в echo_cooldown сек. Эхо может вызвать новое эхо, но бросок один на каждое эхо, а не на каждую
-- задетую цель: иначе Dragon Slave по толпе давал бы бесконечную цепочку.
-- Вешается на героя с lina_dragon_slave при первом спавне (addon_game_mode OnNPCSpawned).

modifier_lina_flame_cloak_echo_aa = class({})

local M = modifier_lina_flame_cloak_echo_aa

function M:IsHidden() return true end
function M:IsPurgable() return false end
function M:RemoveOnDeath() return false end

function M:DeclareFunctions() return { MODIFIER_EVENT_ON_TAKEDAMAGE } end

local EXCLUDED = { "lina_slow_burn", "item_desolator", "item_piercing_blade" }

local SPELLS = { "lina_dragon_slave", "lina_light_strike_array", "lina_laguna_blade" }

function M:Hit(target, ability, damage, echo)
	if not target or target:IsNull() or not target:IsAlive() then return end
	self.in_echo = echo
	ApplyDamage({ victim = target, attacker = self:GetParent(), ability = ability,
		damage = damage, damage_type = ability:GetAbilityDamageType() })
	self.in_echo = nil
end

function M:DragonSlave(ab, target, pct, echo)
	local lina = self:GetParent()
	local origin = lina:GetAbsOrigin()
	local dir = target:GetAbsOrigin() - origin
	dir.z = 0
	dir = dir:Length2D() > 0 and dir:Normalized() or lina:GetForwardVector()
	local speed = ab:GetSpecialValueFor("dragon_slave_speed")
	local dist = ab:GetSpecialValueFor("dragon_slave_distance")
	local w0, w1 = ab:GetSpecialValueFor("dragon_slave_width_initial"), ab:GetSpecialValueFor("dragon_slave_width_end")
	local damage = ab:GetSpecialValueFor("dragon_slave_damage") * pct

	local fx = ParticleManager:CreateParticle("particles/units/heroes/hero_lina/lina_spell_dragon_slave.vpcf", PATTACH_WORLDORIGIN, nil)
	ParticleManager:SetParticleControl(fx, 0, origin)
	ParticleManager:SetParticleControl(fx, 1, dir * speed)
	Timers:CreateTimer(dist / speed, function() ParticleManager:DestroyParticle(fx, false) ParticleManager:ReleaseParticleIndex(fx) end)
	EmitSoundOn("Hero_Lina.DragonSlave", lina)

	local units = FindUnitsInLine(lina:GetTeamNumber(), origin, origin + dir * dist, nil, w1,
		DOTA_UNIT_TARGET_TEAM_ENEMY, DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC, DOTA_UNIT_TARGET_FLAG_NONE)
	for _, u in pairs(units) do
		local d = (u:GetAbsOrigin() - origin):Length2D()
		local width = w0 + (w1 - w0) * math.min(1, d / dist)
		local side = (u:GetAbsOrigin() - (origin + dir * d)):Length2D()
		if side <= width then
			Timers:CreateTimer(d / speed, function() if not self:IsNull() then self:Hit(u, ab, damage, echo) end end)
		end
	end
end

function M:LightStrike(ab, target, pct, echo)
	local lina = self:GetParent()
	local pos = target:GetAbsOrigin()
	local radius = ab:GetSpecialValueFor("light_strike_array_aoe")
	local damage = ab:GetSpecialValueFor("light_strike_array_damage") * pct
	Timers:CreateTimer(ab:GetSpecialValueFor("light_strike_array_delay_time"), function()
		if self:IsNull() then return end
		local fx = ParticleManager:CreateParticle("particles/units/heroes/hero_lina/lina_spell_light_strike_array.vpcf", PATTACH_WORLDORIGIN, nil)
		ParticleManager:SetParticleControl(fx, 0, pos)
		ParticleManager:SetParticleControl(fx, 1, Vector(radius, 0, 0))
		ParticleManager:ReleaseParticleIndex(fx)
		EmitSoundOnLocationWithCaster(pos, "Ability.LightStrikeArray", lina)
		-- без оглушения: только урон
		for _, u in pairs(FindUnitsInRadius(lina:GetTeamNumber(), pos, nil, radius, DOTA_UNIT_TARGET_TEAM_ENEMY,
			DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC, DOTA_UNIT_TARGET_FLAG_NONE, FIND_ANY_ORDER, false)) do
			self:Hit(u, ab, damage, echo)
		end
	end)
end

function M:Laguna(ab, target, pct, echo)
	local lina = self:GetParent()
	local fx = ParticleManager:CreateParticle("particles/units/heroes/hero_lina/lina_spell_laguna_blade.vpcf", PATTACH_CUSTOMORIGIN, lina)
	ParticleManager:SetParticleControlEnt(fx, 0, lina, PATTACH_POINT_FOLLOW, "attach_attack1", lina:GetAbsOrigin(), true)
	ParticleManager:SetParticleControlEnt(fx, 1, target, PATTACH_POINT_FOLLOW, "attach_hitloc", target:GetAbsOrigin(), true)
	ParticleManager:ReleaseParticleIndex(fx)
	EmitSoundOn("Ability.LagunaBlade", lina)
	local damage = ab:GetSpecialValueFor("damage") * pct
	Timers:CreateTimer(ab:GetSpecialValueFor("damage_delay"), function()
		if self:IsNull() then return end
		EmitSoundOn("Ability.LagunaBladeImpact", target)
		self:Hit(target, ab, damage, echo)
	end)
end

function M:OnTakeDamage(params)
	if not IsServer() then return end
	local lina = self:GetParent()
	if params.attacker ~= lina or not lina:HasModifier("modifier_lina_flame_cloak") then return end
	-- прокает любой урон Лины (атаки, скиллы, предметы: Radiance, Parasma, Maelstrom, MKB и т.д.),
	-- кроме самого поджога врождёнки Slow Burn. Частые тики сдерживает echo_cooldown
	-- исключения: поджог Slow Burn, Desolator и Piercing Blade (их урон идёт от другого урона и тикает)
	local inf = params.inflictor
	if inf and not inf:IsNull() then
		local n = inf:GetAbilityName()
		for _, prefix in ipairs(EXCLUDED) do
			if string.sub(n, 1, #prefix) == prefix then return end
		end
	end
	-- урон эха: один бросок на всё эхо
	local parent_echo = self.in_echo
	if parent_echo then
		if parent_echo.rolled then return end
		parent_echo.rolled = true
	end
	local target = params.unit
	if not target or target:IsNull() or target:GetTeamNumber() == lina:GetTeamNumber() or target:IsBuilding() then return end

	local cloak = lina:FindAbilityByName("lina_flame_cloak")
	if not cloak then return end
	-- внутренний кулдаун: не чаще одного эха за echo_cooldown сек.
	local now = GameRules:GetGameTime()
	if self.next_echo and now < self.next_echo then return end
	if not RollPercentage(cloak:GetSpecialValueFor("echo_chance")) then return end
	self.next_echo = now + cloak:GetSpecialValueFor("echo_cooldown")
	local pct = cloak:GetSpecialValueFor("echo_damage_pct") / 100

	local learned = {}
	for _, name in ipairs(SPELLS) do
		local ab = lina:FindAbilityByName(name)
		if ab and ab:GetLevel() > 0 then table.insert(learned, ab) end
	end
	if #learned == 0 then return end
	local ab = learned[RandomInt(1, #learned)]
	local name = ab:GetAbilityName()
	local echo = {}
	if name == "lina_dragon_slave" then self:DragonSlave(ab, target, pct, echo)
	elseif name == "lina_light_strike_array" then self:LightStrike(ab, target, pct, echo)
	else self:Laguna(ab, target, pct, echo) end
end
