-- Huskar: Life Break на Lua (2026-12-02). Кит 7.42:
-- прыжок к цели со скоростью charge_speed; в прыжке Хускар невосприимчив к дебаффам (снимает их при старте)
-- и получает immunity_resist% сопротивления магии. Прыжок нельзя сбить невидимостью/блинком цели (не disjoint),
-- он обрывается, если Хускара обездвижили или цель сместилась больше чем на 1400 за кадр.
-- При ударе: health_damage (доля) от ТЕКУЩЕГО здоровья цели магическим уроном
-- (Util:Damage pct_cur_hp - половина Spell Amp, правило мода), Хускар получает health_cost_percent
-- своего текущего здоровья магическим уроном (как в доте, полный Spell Amp),
-- цель замедлена на movespeed% и attack_speed на AbilityDuration сек (работает по невосприимчивым к магии).
-- Аганим: таунт цели на Хускара taunt_duration сек и +cast_range_bonus дальности.
-- Таланты: special_bonus_unique_huskar (+урон), _4 (+длительность замедления), _7 (-кулдаун) - через AbilityValues.
-- splash_radius / life_break_heal_radius / life_break_heal_pct - ключи аспектов, в моде 0;
-- если задать - замедление врагов вокруг цели и лечение союзников вокруг цели (% нанесённого урона).

huskar_life_break = class({})

LinkLuaModifier("modifier_huskar_life_break_aa_charge", "heroes/huskar/huskar_life_break", LUA_MODIFIER_MOTION_HORIZONTAL)
LinkLuaModifier("modifier_huskar_life_break_aa_slow", "heroes/huskar/huskar_life_break", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_huskar_life_break_aa_taunt", "heroes/huskar/huskar_life_break", LUA_MODIFIER_MOTION_NONE)

local CAST_FX = "particles/units/heroes/hero_huskar/huskar_life_break_cast.vpcf"
local IMPACT_FX = "particles/units/heroes/hero_huskar/huskar_life_break.vpcf"
local STATUS_FX = "particles/status_fx/status_effect_huskar_lifebreak.vpcf"
local BREAK_JUMP = 1400	-- смещение цели за кадр, при котором прыжок обрывается
local MAX_TIME = 5		-- страховка от бесконечной погони

function huskar_life_break:Precache(context)
	PrecacheResource("particle", CAST_FX, context)
	PrecacheResource("particle", IMPACT_FX, context)
	PrecacheResource("particle", STATUS_FX, context)
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_huskar.vsndevts", context)
end

function huskar_life_break:GetCastRange(location, target)
	return self.BaseClass.GetCastRange(self, location, target) + self:GetSpecialValueFor("cast_range_bonus")
end

function huskar_life_break:OnSpellStart()
	local caster = self:GetCaster()
	local target = self:GetCursorTarget()
	if not target or target:IsNull() then return end
	caster:EmitSound("Hero_Huskar.Life_Break")
	caster:AddNewModifier(caster, self, "modifier_huskar_life_break_aa_charge", { target = target:entindex() })
end

function huskar_life_break:Impact(target)
	local caster = self:GetCaster()
	if not target or target:IsNull() or not target:IsAlive() then return end
	if target:TriggerSpellAbsorb(self) then return end

	local fx = ParticleManager:CreateParticle(IMPACT_FX, PATTACH_ABSORIGIN_FOLLOW, target)
	ParticleManager:SetParticleControlEnt(fx, 1, target, PATTACH_POINT_FOLLOW, "attach_hitloc", target:GetAbsOrigin(), true)
	ParticleManager:ReleaseParticleIndex(fx)
	target:EmitSound("Hero_Huskar.Life_Break.Impact")

	local _, dealt = Util:Damage({
		victim = target, attacker = caster, ability = self,
		type = DAMAGE_TYPE_MAGICAL,
		pct_cur_hp = self:GetSpecialValueFor("health_damage") * 100,
	})

	-- цена здоровьем: % своего текущего здоровья, магический урон по себе (как в доте)
	Util:Damage({
		victim = caster, attacker = caster, ability = self,
		type = DAMAGE_TYPE_MAGICAL,
		flags = DOTA_DAMAGE_FLAG_REFLECTION,
		pct_cur_hp = self:GetSpecialValueFor("health_cost_percent") * 100,
		amp = "full",
	})

	local slow_duration = self:GetSpecialValueFor("AbilityDuration")
	target:AddNewModifier(caster, self, "modifier_huskar_life_break_aa_slow", { duration = slow_duration })

	local splash = self:GetSpecialValueFor("splash_radius")
	if splash > 0 then
		local enemies = FindUnitsInRadius(caster:GetTeamNumber(), target:GetAbsOrigin(), nil, splash,
			DOTA_UNIT_TARGET_TEAM_ENEMY, DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC, DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES, FIND_ANY_ORDER, false)
		for _, e in pairs(enemies) do
			if e ~= target then e:AddNewModifier(caster, self, "modifier_huskar_life_break_aa_slow", { duration = slow_duration }) end
		end
	end

	local heal_radius = self:GetSpecialValueFor("life_break_heal_radius")
	local heal_pct = self:GetSpecialValueFor("life_break_heal_pct")
	if heal_radius > 0 and heal_pct > 0 and dealt and dealt > 0 then
		local allies = FindUnitsInRadius(caster:GetTeamNumber(), target:GetAbsOrigin(), nil, heal_radius,
			DOTA_UNIT_TARGET_TEAM_FRIENDLY, DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC, DOTA_UNIT_TARGET_FLAG_NONE, FIND_ANY_ORDER, false)
		for _, a in pairs(allies) do
			Util:Heal({ target = a, caster = caster, ability = self, flat = dealt * heal_pct / 100, show = true })
		end
	end

	local taunt = self:GetSpecialValueFor("taunt_duration")
	if taunt > 0 and target:IsAlive() then
		target:AddNewModifier(caster, self, "modifier_huskar_life_break_aa_taunt", { duration = taunt })
	end

	if caster:IsAlive() and target:IsAlive() then
		caster:MoveToTargetToAttack(target)
	end
end

--------------------------------------------------------------------------------
-- Прыжок (на Хускаре)

modifier_huskar_life_break_aa_charge = class({})

function modifier_huskar_life_break_aa_charge:IsHidden() return true end
function modifier_huskar_life_break_aa_charge:IsPurgable() return false end
function modifier_huskar_life_break_aa_charge:GetEffectName() return CAST_FX end
function modifier_huskar_life_break_aa_charge:GetEffectAttachType() return PATTACH_ABSORIGIN_FOLLOW end

function modifier_huskar_life_break_aa_charge:OnCreated(kv)
	local ab = self:GetAbility()
	self.resist = ab and ab:GetSpecialValueFor("immunity_resist") or 0
	if not IsServer() then return end
	self.target = EntIndexToHScript(kv.target)
	self.speed = ab:GetSpecialValueFor("charge_speed")
	self.elapsed = 0
	self.hit = false
	if not self.target or self.target:IsNull() then self:Destroy() return end
	self.target_pos = self.target:GetAbsOrigin()
	-- невосприимчивость к дебаффам, как BKB, снимает текущие дебаффы
	self:GetParent():Purge(false, true, false, false, false)
	if not self:ApplyHorizontalMotionController() then self:Destroy() end
end

function modifier_huskar_life_break_aa_charge:CheckState()
	return {
		[MODIFIER_STATE_DEBUFF_IMMUNE] = true,
		[MODIFIER_STATE_NO_UNIT_COLLISION] = true,
	}
end

function modifier_huskar_life_break_aa_charge:DeclareFunctions()
	return { MODIFIER_PROPERTY_MAGICAL_RESISTANCE_BONUS, MODIFIER_PROPERTY_OVERRIDE_ANIMATION }
end

function modifier_huskar_life_break_aa_charge:GetModifierMagicalResistanceBonus() return self.resist end
function modifier_huskar_life_break_aa_charge:GetOverrideAnimation() return ACT_DOTA_CAST_ABILITY_4 end

function modifier_huskar_life_break_aa_charge:UpdateHorizontalMotion(parent, dt)
	local target = self.target
	if not target or target:IsNull() or not target:IsAlive() then self:Destroy() return end
	if parent:IsStunned() or parent:IsHexed() or parent:IsRooted() or parent:IsFrozen() then self:Destroy() return end

	local tpos = target:GetAbsOrigin()
	if (tpos - self.target_pos):Length2D() > BREAK_JUMP then self:Destroy() return end
	self.target_pos = tpos

	self.elapsed = self.elapsed + dt
	if self.elapsed > MAX_TIME then self:Destroy() return end

	local pos = parent:GetAbsOrigin()
	local dir = tpos - pos
	dir.z = 0
	local dist = dir:Length2D()
	local reach = parent:GetHullRadius() + target:GetHullRadius()
	local step = self.speed * dt
	if dist - reach <= step then
		if dist > reach then
			parent:SetAbsOrigin(GetGroundPosition(pos + dir:Normalized() * (dist - reach), parent))
		end
		self.hit = true
		self:Destroy()
		return
	end
	dir = dir:Normalized()
	parent:SetForwardVector(dir)
	parent:SetAbsOrigin(GetGroundPosition(pos + dir * step, parent))
end

function modifier_huskar_life_break_aa_charge:GetPriority() return DOTA_MOTION_CONTROLLER_PRIORITY_HIGHEST end

-- чужой контроллер перехватил движение: возвращаем себе в следующем кадре, прыжок не обрывается
function modifier_huskar_life_break_aa_charge:OnHorizontalMotionInterrupted()
	if not IsServer() or self.reclaiming then return end
	self.reclaiming = true
	Timers:CreateTimer(FrameTime(), function()
		if self:IsNull() then return end
		self.reclaiming = false
		if not self:ApplyHorizontalMotionController() then self:Destroy() end
	end)
end

function modifier_huskar_life_break_aa_charge:OnDestroy()
	if not IsServer() then return end
	local parent = self:GetParent()
	parent:RemoveHorizontalMotionController(self)
	FindClearSpaceForUnit(parent, parent:GetAbsOrigin(), true)
	local ab = self:GetAbility()
	if self.hit and ab and parent:IsAlive() then
		ab:Impact(self.target)
	end
end

--------------------------------------------------------------------------------
-- Замедление (развеивается базовым развеиванием)

modifier_huskar_life_break_aa_slow = class({})

function modifier_huskar_life_break_aa_slow:IsDebuff() return true end
function modifier_huskar_life_break_aa_slow:IsPurgable() return true end
function modifier_huskar_life_break_aa_slow:GetTexture() return "huskar_life_break" end
function modifier_huskar_life_break_aa_slow:GetStatusEffectName() return STATUS_FX end
function modifier_huskar_life_break_aa_slow:StatusEffectPriority() return 10 end

function modifier_huskar_life_break_aa_slow:OnCreated()
	local ab = self:GetAbility()
	self.ms = ab and ab:GetSpecialValueFor("movespeed") or 0
	self.as = ab and ab:GetSpecialValueFor("attack_speed") or 0
end
modifier_huskar_life_break_aa_slow.OnRefresh = modifier_huskar_life_break_aa_slow.OnCreated

function modifier_huskar_life_break_aa_slow:DeclareFunctions()
	return { MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE, MODIFIER_PROPERTY_ATTACKSPEED_BONUS_CONSTANT }
end

-- в 7.42 movespeed отрицательный, attack_speed положительный (величина замедления)
function modifier_huskar_life_break_aa_slow:GetModifierMoveSpeedBonus_Percentage() return self.ms end
function modifier_huskar_life_break_aa_slow:GetModifierAttackSpeedBonus_Constant() return -math.abs(self.as) end

--------------------------------------------------------------------------------
-- Аганим: таунт на Хускара

modifier_huskar_life_break_aa_taunt = class({})

function modifier_huskar_life_break_aa_taunt:IsDebuff() return true end
function modifier_huskar_life_break_aa_taunt:IsPurgable() return false end
function modifier_huskar_life_break_aa_taunt:GetTexture() return "huskar_life_break" end
function modifier_huskar_life_break_aa_taunt:GetStatusEffectName() return "particles/status_fx/status_effect_beserkers_call.vpcf" end

function modifier_huskar_life_break_aa_taunt:OnCreated()
	if not IsServer() then return end
	local parent, caster = self:GetParent(), self:GetCaster()
	parent:SetForceAttackTarget(caster)
	parent:MoveToTargetToAttack(caster)
	self:StartIntervalThink(0.1)
end

function modifier_huskar_life_break_aa_taunt:OnIntervalThink()
	local caster = self:GetCaster()
	if not caster or caster:IsNull() or not caster:IsAlive() then self:Destroy() end
end

function modifier_huskar_life_break_aa_taunt:OnDestroy()
	if not IsServer() then return end
	self:GetParent():SetForceAttackTarget(nil)
end

function modifier_huskar_life_break_aa_taunt:CheckState()
	return { [MODIFIER_STATE_COMMAND_RESTRICTED] = true }
end
