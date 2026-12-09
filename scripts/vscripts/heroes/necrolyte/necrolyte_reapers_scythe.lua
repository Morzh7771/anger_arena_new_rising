-- Necrophos: Reaper's Scythe на Lua (2026-12-02). Кит 7.42:
-- стан на stun_duration, в конце стана урон damage_per_health за каждую единицу недостающего ХП
-- (через Util:Damage pct_missing_hp - половинный Spell Amp по правилу мода),
-- талант special_bonus_unique_necrophos_reaper_scythe_damage_per_health (+0.3 в KV),
-- убийство под эффектом засчитывается Necrophos (цель не может умереть от чужого урона, пока висит стан,
-- её добивает коса), за убийство героя навсегда +hp_per_kill реген ХП и +mana_per_kill реген маны.
-- Аганима и шарда у способности в 7.42 нет.

necrolyte_reapers_scythe = class({})

LinkLuaModifier("modifier_necrolyte_reapers_scythe_aa", "heroes/necrolyte/necrolyte_reapers_scythe", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_necrolyte_reapers_scythe_aa_regen", "heroes/necrolyte/necrolyte_reapers_scythe", LUA_MODIFIER_MOTION_NONE)

local FX_START = "particles/units/heroes/hero_necrolyte/necrolyte_scythe_start.vpcf"
local FX_SCYTHE = "particles/units/heroes/hero_necrolyte/necrolyte_scythe.vpcf"

function necrolyte_reapers_scythe:Precache(context)
	PrecacheResource("particle", FX_START, context)
	PrecacheResource("particle", FX_SCYTHE, context)
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_necrolyte.vsndevts", context)
end

function necrolyte_reapers_scythe:OnSpellStart()
	local caster = self:GetCaster()
	local target = self:GetCursorTarget()
	if not target or target:IsNull() then return end

	caster:EmitSound("Hero_Necrolyte.ReapersScythe.Cast")
	if target:TriggerSpellAbsorb(self) then return end

	target:EmitSound("Hero_Necrolyte.ReapersScythe.Target")
	target:AddNewModifier(caster, self, "modifier_necrolyte_reapers_scythe_aa", { duration = self:GetSpecialValueFor("stun_duration") })
end

--------------------------------------------------------------------------------
-- Стан косы на цели

modifier_necrolyte_reapers_scythe_aa = class({})

function modifier_necrolyte_reapers_scythe_aa:IsHidden() return false end
function modifier_necrolyte_reapers_scythe_aa:IsDebuff() return true end
function modifier_necrolyte_reapers_scythe_aa:IsStunDebuff() return true end
function modifier_necrolyte_reapers_scythe_aa:IsPurgable() return false end
function modifier_necrolyte_reapers_scythe_aa:IsPurgeException() return false end
function modifier_necrolyte_reapers_scythe_aa:GetAttributes() return MODIFIER_ATTRIBUTE_MULTIPLE end

function modifier_necrolyte_reapers_scythe_aa:CheckState()
	return { [MODIFIER_STATE_STUNNED] = true }
end

function modifier_necrolyte_reapers_scythe_aa:DeclareFunctions()
	return {
		MODIFIER_PROPERTY_OVERRIDE_ANIMATION,
		MODIFIER_PROPERTY_MIN_HEALTH,
		MODIFIER_EVENT_ON_TAKEDAMAGE,
	}
end

function modifier_necrolyte_reapers_scythe_aa:GetOverrideAnimation() return ACT_DOTA_DISABLED end

-- любое убийство под эффектом засчитывается Necrophos (как в доте): смертельный чужой урон
-- оставляет 1 ХП (MIN_HEALTH), и цель сразу же, в тот же момент, убивает Necrophos
function modifier_necrolyte_reapers_scythe_aa:GetMinHealth()
	if self.ending then return 0 end
	return 1
end

function modifier_necrolyte_reapers_scythe_aa:OnTakeDamage(params)
	if not IsServer() or self.ending or params.unit ~= self:GetParent() then return end
	local parent = self:GetParent()
	if not parent:IsAlive() or parent:GetHealth() > 1 then return end
	local caster, ability = self:GetCaster(), self:GetAbility()
	if not caster or caster:IsNull() or not ability or ability:IsNull() then return end
	self.ending = true
	parent:Kill(ability, caster)
	self:GrantKill(parent, caster, ability)
	if not self:IsNull() then self:Destroy() end
end

-- за убийство настоящего героя - вечный реген Necrophos
function modifier_necrolyte_reapers_scythe_aa:GrantKill(parent, caster, ability)
	if parent:IsAlive() or not parent:IsRealHero() or parent:IsClone() or parent:IsTempestDouble() then return end
	if self.granted then return end
	self.granted = true
	local mod = caster:FindModifierByName("modifier_necrolyte_reapers_scythe_aa_regen")
	if not mod then
		mod = caster:AddNewModifier(caster, ability, "modifier_necrolyte_reapers_scythe_aa_regen", {})
	end
	if mod then mod:AddKill(ability:GetSpecialValueFor("hp_per_kill"), ability:GetSpecialValueFor("mana_per_kill")) end
end

function modifier_necrolyte_reapers_scythe_aa:OnCreated()
	if not IsServer() then return end
	local parent = self:GetParent()
	local caster = self:GetCaster()

	local fx = ParticleManager:CreateParticle(FX_START, PATTACH_ABSORIGIN_FOLLOW, caster)
	ParticleManager:SetParticleControlEnt(fx, 0, caster, PATTACH_POINT_FOLLOW, "attach_attack1", caster:GetAbsOrigin(), true)
	ParticleManager:SetParticleControlEnt(fx, 1, parent, PATTACH_POINT_FOLLOW, "attach_hitloc", parent:GetAbsOrigin(), true)
	ParticleManager:ReleaseParticleIndex(fx)

	local fx2 = ParticleManager:CreateParticle(FX_SCYTHE, PATTACH_ABSORIGIN_FOLLOW, parent)
	ParticleManager:SetParticleControlEnt(fx2, 0, caster, PATTACH_POINT_FOLLOW, "attach_attack1", caster:GetAbsOrigin(), true)
	ParticleManager:SetParticleControlEnt(fx2, 1, parent, PATTACH_POINT_FOLLOW, "attach_hitloc", parent:GetAbsOrigin(), true)
	self:AddParticle(fx2, false, false, -1, false, false)
end

function modifier_necrolyte_reapers_scythe_aa:OnDestroy()
	if not IsServer() then return end
	if self.ending then return end -- уже убит в OnTakeDamage
	self.ending = true

	local parent = self:GetParent()
	local caster = self:GetCaster()
	local ability = self:GetAbility()
	if not parent or parent:IsNull() or not parent:IsAlive() then return end
	if not caster or caster:IsNull() or not ability or ability:IsNull() then return end

	local per_health = ability:GetSpecialValueFor("damage_per_health")
	Util:Damage({
		victim = parent,
		attacker = caster,
		ability = ability,
		type = ability:GetAbilityDamageType(),
		pct_missing_hp = per_health * 100,
	})

	self:GrantKill(parent, caster, ability)
end

--------------------------------------------------------------------------------
-- Вечный реген за убийства косой

modifier_necrolyte_reapers_scythe_aa_regen = class({})

function modifier_necrolyte_reapers_scythe_aa_regen:IsHidden() return false end
function modifier_necrolyte_reapers_scythe_aa_regen:IsDebuff() return false end
function modifier_necrolyte_reapers_scythe_aa_regen:IsPurgable() return false end
function modifier_necrolyte_reapers_scythe_aa_regen:RemoveOnDeath() return false end
function modifier_necrolyte_reapers_scythe_aa_regen:IsPermanent() return true end
function modifier_necrolyte_reapers_scythe_aa_regen:GetTexture() return "necrolyte_reapers_scythe" end

function modifier_necrolyte_reapers_scythe_aa_regen:OnCreated()
	self.hp = 0
	self.mana = 0
	if IsServer() then self:SetHasCustomTransmitterData(true) end
end

function modifier_necrolyte_reapers_scythe_aa_regen:AddKill(hp, mana)
	self.hp = self.hp + hp
	self.mana = self.mana + mana
	self:IncrementStackCount()
	self:SendBuffRefreshToClients()
	-- при первом убийстве модификатор только что создан: в том же кадре клиент обновление теряет
	-- (тултип показывал 0), поэтому дублируем отправку через кадр
	Timers:CreateTimer(FrameTime(), function()
		if not self:IsNull() then self:SendBuffRefreshToClients() end
	end)
end

function modifier_necrolyte_reapers_scythe_aa_regen:AddCustomTransmitterData()
	return { hp = self.hp, mana = self.mana }
end

function modifier_necrolyte_reapers_scythe_aa_regen:HandleCustomTransmitterData(data)
	self.hp = data.hp or 0
	self.mana = data.mana or 0
end

function modifier_necrolyte_reapers_scythe_aa_regen:DeclareFunctions()
	return {
		MODIFIER_PROPERTY_HEALTH_REGEN_CONSTANT,
		MODIFIER_PROPERTY_MANA_REGEN_CONSTANT,
	}
end

function modifier_necrolyte_reapers_scythe_aa_regen:GetModifierConstantHealthRegen() return self.hp or 0 end
function modifier_necrolyte_reapers_scythe_aa_regen:GetModifierConstantManaRegen() return self.mana or 0 end
