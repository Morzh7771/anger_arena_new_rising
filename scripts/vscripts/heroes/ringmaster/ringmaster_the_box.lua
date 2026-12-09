-- Ringmaster: Escape Act на Lua (2026-12-03). Причина переписки: движковая коробка с аганимом
-- бросает ВАНИЛЬНЫЕ кинжалы Impalement Arts (полный Spell Amp на % ХП), а Impalement у нас
-- на Lua (heroes/ringmaster/ringmaster_impalement.lua, половинный amp). Теперь коробка бросает
-- наши кинжалы через ringmaster_impalement:LaunchDagger.
-- Кит 7.42:
--  * цель - сам или союзный герой; превращение в коробку (models/heroes/ringmaster/ringmaster_box.vmdl),
--    модель вырастает за model_scale_time;
--  * invis_duration - длительность; бафф: свободный проход сквозь юнитов, slow_resist,
--    magic_resist, move_speed; нельзя выбрать целью, mute, silence, disarm;
--  * коробка открывается по истечении или при выходе за leash_radius от точки применения;
--  * талант special_bonus_unique_ringmaster_the_box_strong_dispel_and_flying: strong_dispel
--    (сильное развеивание при применении) и grant_flying (свободное перемещение);
--  * heal_ally / grant_debuff_immunity (у нас 0) - поддержаны: лечение цели при применении,
--    иммунитет к дебаффам на время коробки;
--  * аганим: заряды (AbilityCharges/AbilityChargeRestoreTime - движок), при открытии
--    launch_daggers_count кинжалов Impalement Arts во все стороны на launch_daggers_range
--    (уровень и таланты - от изученного Impalement Arts; не изучен - кинжалов нет)
--    + взрыв explosion_damage магического урона в explosion_radius.
--  * развеивается (SpellDispellableType YES).
-- Не перенесено: leap_* (в описании 7.42 прыжка нет, ключи от удалённого аспекта) и
-- unicycle_duration (аспект с Unicycle удалён, у нас 0).

ringmaster_the_box = class({})

LinkLuaModifier("modifier_ringmaster_the_box_buff_aa", "heroes/ringmaster/ringmaster_the_box", LUA_MODIFIER_MOTION_NONE)

local BOX_MODEL = "models/heroes/ringmaster/ringmaster_box.vmdl"
local FX_TARGET = "particles/units/heroes/hero_ringmaster/ringmaster_escape_act_target.vpcf"
local FX_AOE = "particles/units/heroes/hero_ringmaster/ringmaster_escape_act_aoe.vpcf"
local FX_DUST = "particles/units/heroes/hero_ringmaster/ringmaster_box_dust_kickup.vpcf"

LinkLuaModifier("modifier_scepter_charges_aa", "modifiers/modifier_scepter_charges_aa", LUA_MODIFIER_MOTION_NONE)

-- аганим: при покупке сразу 1 заряд (modifiers/modifier_scepter_charges_aa.lua)
function ringmaster_the_box:GetIntrinsicModifierName() return "modifier_scepter_charges_aa" end

function ringmaster_the_box:Precache(context)
	PrecacheResource("model", BOX_MODEL, context)
	PrecacheResource("particle", FX_TARGET, context)
	PrecacheResource("particle", FX_AOE, context)
	PrecacheResource("particle", FX_DUST, context)
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_ringmaster.vsndevts", context)
end

function ringmaster_the_box:OnSpellStart()
	local caster = self:GetCaster()
	local target = self:GetCursorTarget()
	if not target or target:IsNull() then return end

	if self:GetSpecialValueFor("strong_dispel") > 0 then
		target:Purge(false, true, false, true, true)
	end

	local heal = self:GetSpecialValueFor("heal_ally")
	if heal > 0 and target ~= caster then
		target:Heal(heal, self)
		SendOverheadEventMessage(nil, OVERHEAD_ALERT_HEAL, target, heal, nil)
	end

	target:AddNewModifier(caster, self, "modifier_ringmaster_the_box_buff_aa",
		{ duration = self:GetSpecialValueFor("invis_duration") })

	caster:EmitSound("Hero_Ringmaster.Box.Cast")
	target:EmitSound("Hero_RingMaster.Box.Target")
end

-- Аганим: открытие коробки в точке origin
function ringmaster_the_box:PopOpen(origin)
	local caster = self:GetCaster()
	if not caster or caster:IsNull() or not caster:HasScepter() then return end

	local radius = self:GetSpecialValueFor("explosion_radius")
	local damage = self:GetSpecialValueFor("explosion_damage")
	if radius > 0 and damage > 0 then
		local enemies = FindUnitsInRadius(caster:GetTeamNumber(), origin, nil, radius,
			DOTA_UNIT_TARGET_TEAM_ENEMY, DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC,
			DOTA_UNIT_TARGET_FLAG_NONE, FIND_ANY_ORDER, false)
		for _, e in ipairs(enemies) do
			Util:Damage({ victim = e, attacker = caster, ability = self, type = DAMAGE_TYPE_MAGICAL, flat = damage })
		end
	end

	local count = self:GetSpecialValueFor("launch_daggers_count")
	local range = self:GetSpecialValueFor("launch_daggers_range")
	local impalement = caster:FindAbilityByName("ringmaster_impalement")
	if count > 0 and range > 0 and impalement and impalement:GetLevel() > 0 and impalement.LaunchDagger then
		local base = caster:GetForwardVector()
		for i = 0, count - 1 do
			local a = 2 * math.pi * i / count
			local dir = Vector(base.x * math.cos(a) - base.y * math.sin(a), base.x * math.sin(a) + base.y * math.cos(a), 0)
			impalement:LaunchDagger(origin, dir, range)
		end
		EmitSoundOnLocationWithCaster(origin, "Hero_RingMaster.Impalement.Cast", caster)
	end
end

--------------------------------------------------------------------------------
-- Бафф коробки

modifier_ringmaster_the_box_buff_aa = class({})

function modifier_ringmaster_the_box_buff_aa:IsHidden() return false end
function modifier_ringmaster_the_box_buff_aa:IsDebuff() return false end
function modifier_ringmaster_the_box_buff_aa:IsPurgable() return true end
function modifier_ringmaster_the_box_buff_aa:GetTexture() return "ringmaster_the_box" end

function modifier_ringmaster_the_box_buff_aa:OnCreated()
	local ab = self:GetAbility()
	if not ab then return end
	self.slow_resist = ab:GetSpecialValueFor("slow_resist")
	self.move_speed = ab:GetSpecialValueFor("move_speed")
	self.magic_resist = ab:GetSpecialValueFor("magic_resist")
	self.flying = ab:GetSpecialValueFor("grant_flying") > 0
	self.debuff_immune = ab:GetSpecialValueFor("grant_debuff_immunity") > 0
	self.scale_time = math.max(0.01, ab:GetSpecialValueFor("model_scale_time"))
	self.start_time = GameRules:GetGameTime()
	if not IsServer() then return end

	local parent = self:GetParent()
	self.center = parent:GetAbsOrigin()
	self.leash = ab:GetSpecialValueFor("leash_radius")

	local fx = ParticleManager:CreateParticle(FX_TARGET, PATTACH_ABSORIGIN_FOLLOW, parent)
	ParticleManager:SetParticleControlEnt(fx, 0, parent, PATTACH_ABSORIGIN_FOLLOW, nil, parent:GetAbsOrigin(), true)
	ParticleManager:SetParticleControl(fx, 1, parent:GetAbsOrigin() + Vector(0, 0, 1000))
	ParticleManager:SetParticleControlEnt(fx, 6, parent, PATTACH_ABSORIGIN_FOLLOW, nil, parent:GetAbsOrigin(), true)
	self:AddParticle(fx, false, false, -1, false, false)

	local aoe = ParticleManager:CreateParticle(FX_AOE, PATTACH_WORLDORIGIN, nil)
	ParticleManager:SetParticleControl(aoe, 0, self.center)
	ParticleManager:SetParticleControl(aoe, 1, Vector(self.leash, 0, 0))
	ParticleManager:SetParticleControl(aoe, 2, Vector(1, 0, 0))
	self:AddParticle(aoe, false, false, -1, false, false)

	self:Dust()
	self:StartIntervalThink(0.1)
end

function modifier_ringmaster_the_box_buff_aa:Dust()
	local parent = self:GetParent()
	local fx = ParticleManager:CreateParticle(FX_DUST, PATTACH_ABSORIGIN, parent)
	ParticleManager:SetParticleControl(fx, 0, parent:GetAbsOrigin())
	ParticleManager:SetParticleControl(fx, 1, parent:GetAbsOrigin())
	ParticleManager:ReleaseParticleIndex(fx)
end

function modifier_ringmaster_the_box_buff_aa:OnIntervalThink()
	local parent = self:GetParent()
	if (parent:GetAbsOrigin() - self.center):Length2D() > self.leash then
		self:Destroy()
	end
end

function modifier_ringmaster_the_box_buff_aa:OnDestroy()
	if not IsServer() then return end
	local parent = self:GetParent()
	local origin = parent:GetAbsOrigin()
	self:Dust()
	parent:EmitSound("Hero_RingMaster.Box.Destroy")
	local ab = self:GetAbility()
	if ab and not ab:IsNull() and ab.PopOpen then
		ab:PopOpen(origin)
	end
end

function modifier_ringmaster_the_box_buff_aa:CheckState()
	local state = {
		[MODIFIER_STATE_NO_UNIT_COLLISION] = true,
		[MODIFIER_STATE_UNTARGETABLE] = true,
		[MODIFIER_STATE_MUTED] = true,
		[MODIFIER_STATE_SILENCED] = true,
		[MODIFIER_STATE_DISARMED] = true,
	}
	if self.flying then state[MODIFIER_STATE_FLYING_FOR_PATHING_PURPOSES_ONLY] = true end
	if self.debuff_immune and MODIFIER_STATE_DEBUFF_IMMUNE then state[MODIFIER_STATE_DEBUFF_IMMUNE] = true end
	return state
end

function modifier_ringmaster_the_box_buff_aa:DeclareFunctions()
	return {
		MODIFIER_PROPERTY_SLOW_RESISTANCE_STACKING,
		MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE,
		MODIFIER_PROPERTY_MAGICAL_RESISTANCE_BONUS,
		MODIFIER_PROPERTY_MODEL_CHANGE,
		MODIFIER_PROPERTY_MODEL_SCALE,
	}
end

function modifier_ringmaster_the_box_buff_aa:GetModifierSlowResistance_Stacking() return self.slow_resist or 0 end
function modifier_ringmaster_the_box_buff_aa:GetModifierMoveSpeedBonus_Percentage() return self.move_speed or 0 end
function modifier_ringmaster_the_box_buff_aa:GetModifierMagicalResistanceBonus() return self.magic_resist or 0 end
function modifier_ringmaster_the_box_buff_aa:GetModifierModelChange() return BOX_MODEL end

-- коробка вырастает из нуля за model_scale_time
function modifier_ringmaster_the_box_buff_aa:GetModifierModelScale()
	local t = (GameRules:GetGameTime() - (self.start_time or 0)) / (self.scale_time or 0.2)
	if t >= 1 then return 0 end
	return -100 * (1 - math.max(0, t))
end
