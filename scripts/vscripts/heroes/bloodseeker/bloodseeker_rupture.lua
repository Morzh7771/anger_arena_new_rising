-- Bloodseeker: Rupture на Lua (2026-12-02). Кит 7.42:
-- при касте hp_pct% ТЕКУЩЕГО здоровья цели чистым уроном (через Util:Damage pct_cur_hp - половина Spell Amp),
-- пока цель движется - movement_damage_pct% пройденного расстояния чистым уроном (полный Spell Amp, как раньше);
-- перемещение больше damage_cap_amount за проверку (блинк, телепорт) урона не даёт.
-- Аганим: +hp_pct, заряды и кулдаун - движок по AbilityCharges/AbilityCooldown из KV.
-- Талант special_bonus_unique_bloodseeker_3 (+дальность) - через AbilityCastRange в KV.
-- knockback / knockback_duration - ключи старого аспекта, в моде 0; если задать - толчок от Bloodseeker.

bloodseeker_rupture = class({})

LinkLuaModifier("modifier_bloodseeker_rupture_aa", "heroes/bloodseeker/bloodseeker_rupture", LUA_MODIFIER_MOTION_NONE)

local FX = "particles/units/heroes/hero_bloodseeker/bloodseeker_rupture.vpcf"
local STATUS_FX = "particles/status_fx/status_effect_rupture.vpcf"
local TICK = 0.1

LinkLuaModifier("modifier_scepter_charges_aa", "modifiers/modifier_scepter_charges_aa", LUA_MODIFIER_MOTION_NONE)

-- аганим: при покупке сразу 1 заряд (modifiers/modifier_scepter_charges_aa.lua)
function bloodseeker_rupture:GetIntrinsicModifierName() return "modifier_scepter_charges_aa" end

function bloodseeker_rupture:Precache(context)
	PrecacheResource("particle", FX, context)
	PrecacheResource("particle", STATUS_FX, context)
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_bloodseeker.vsndevts", context)
end

function bloodseeker_rupture:OnSpellStart()
	local caster = self:GetCaster()
	local target = self:GetCursorTarget()
	if not target or target:IsNull() then return end

	caster:EmitSound("hero_bloodseeker.rupture.cast")
	if target:TriggerSpellAbsorb(self) then return end

	target:AddNewModifier(caster, self, "modifier_bloodseeker_rupture_aa", { duration = self:GetSpecialValueFor("duration") })
	target:EmitSound("hero_bloodseeker.rupture")

	local knockback = self:GetSpecialValueFor("knockback")
	if knockback > 0 then
		local center = caster:GetAbsOrigin()
		local kb_duration = self:GetSpecialValueFor("knockback_duration")
		target:AddNewModifier(caster, self, "modifier_knockback", {
			center_x = center.x, center_y = center.y, center_z = center.z,
			knockback_distance = knockback, knockback_duration = kb_duration,
			knockback_height = 0, duration = kb_duration, should_stun = 0,
		})
	end

	Util:Damage({
		victim = target, attacker = caster, ability = self,
		type = DAMAGE_TYPE_PURE,
		pct_cur_hp = self:GetSpecialValueFor("hp_pct"),
	})
end

--------------------------------------------------------------------------------

modifier_bloodseeker_rupture_aa = class({})

function modifier_bloodseeker_rupture_aa:IsDebuff() return true end
function modifier_bloodseeker_rupture_aa:IsPurgable() return false end
function modifier_bloodseeker_rupture_aa:GetTexture() return "bloodseeker_rupture" end
function modifier_bloodseeker_rupture_aa:GetEffectName() return FX end
function modifier_bloodseeker_rupture_aa:GetEffectAttachType() return PATTACH_POINT_FOLLOW end
function modifier_bloodseeker_rupture_aa:GetStatusEffectName() return STATUS_FX end
function modifier_bloodseeker_rupture_aa:StatusEffectPriority() return 10 end

function modifier_bloodseeker_rupture_aa:OnCreated()
	if not IsServer() then return end
	self:Snapshot()
	self.last_pos = self:GetParent():GetAbsOrigin()
	self:StartIntervalThink(TICK)
end

function modifier_bloodseeker_rupture_aa:OnRefresh()
	if not IsServer() then return end
	self:Snapshot()
	self.last_pos = self:GetParent():GetAbsOrigin()
end

function modifier_bloodseeker_rupture_aa:Snapshot()
	local ab = self:GetAbility()
	if not ab then return end
	self.move_pct = ab:GetSpecialValueFor("movement_damage_pct")
	self.cap = ab:GetSpecialValueFor("damage_cap_amount")
end

function modifier_bloodseeker_rupture_aa:OnIntervalThink()
	local parent, caster, ab = self:GetParent(), self:GetCaster(), self:GetAbility()
	local pos = parent:GetAbsOrigin()
	local dist = (pos - self.last_pos):Length2D()
	self.last_pos = pos
	if not ab or not caster or caster:IsNull() then return end
	if dist <= 0 or dist > self.cap then return end
	Util:Damage({
		victim = parent, attacker = caster, ability = ab,
		type = DAMAGE_TYPE_PURE,
		flat = dist * self.move_pct / 100,
	})
end

function modifier_bloodseeker_rupture_aa:OnDestroy()
	if not IsServer() then return end
	self:GetParent():StopSound("hero_bloodseeker.rupture")
end
