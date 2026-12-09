-- Bloodseeker: Bloodrage на Lua (2026-12-02). Кит 7.42:
-- на себя на duration сек: +attack_speed, +spell_amp% усиления заклинаний, +base_damage_amp% базового урона,
-- цена - damage_pct% СВОЕГО макс. здоровья в секунду чистым уроном, не смертельно (Spell Amp не влияет).
-- Шард: атаки под Bloodrage наносят max_health_dmg_pct% макс. здоровья цели чистым уроном
-- (Util:Damage pct_max_hp - половина Spell Amp, правило мода).
-- Таланты: special_bonus_unique_bloodseeker (-damage_pct), _5 (+attack_speed) - через AbilityValues.
-- thirst_threshold_bonus / can_silence - ключи старых аспектов, в моде 0, движковый Thirst их не читает.

bloodseeker_bloodrage = class({})

LinkLuaModifier("modifier_bloodseeker_bloodrage_aa", "heroes/bloodseeker/bloodseeker_bloodrage", LUA_MODIFIER_MOTION_NONE)

local FX = "particles/units/heroes/hero_bloodseeker/bloodseeker_bloodrage.vpcf"
local STATUS_FX = "particles/status_fx/status_effect_bloodrage.vpcf"
local TICK = 0.25

function bloodseeker_bloodrage:Precache(context)
	PrecacheResource("particle", FX, context)
	PrecacheResource("particle", STATUS_FX, context)
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_bloodseeker.vsndevts", context)
end

function bloodseeker_bloodrage:OnSpellStart()
	local caster = self:GetCaster()
	caster:AddNewModifier(caster, self, "modifier_bloodseeker_bloodrage_aa", { duration = self:GetSpecialValueFor("duration") })
	caster:EmitSound("hero_bloodseeker.bloodRage")
end

--------------------------------------------------------------------------------

modifier_bloodseeker_bloodrage_aa = class({})

function modifier_bloodseeker_bloodrage_aa:IsPurgable() return true end
function modifier_bloodseeker_bloodrage_aa:GetTexture() return "bloodseeker_bloodrage" end
function modifier_bloodseeker_bloodrage_aa:GetEffectName() return FX end
function modifier_bloodseeker_bloodrage_aa:GetEffectAttachType() return PATTACH_ABSORIGIN_FOLLOW end
function modifier_bloodseeker_bloodrage_aa:GetStatusEffectName() return STATUS_FX end
function modifier_bloodseeker_bloodrage_aa:StatusEffectPriority() return 8 end

function modifier_bloodseeker_bloodrage_aa:OnCreated()
	self:Snapshot()
	if IsServer() then self:StartIntervalThink(TICK) end
end

function modifier_bloodseeker_bloodrage_aa:OnRefresh()
	self:Snapshot()
end

function modifier_bloodseeker_bloodrage_aa:Snapshot()
	local ab = self:GetAbility()
	if not ab then return end
	self.attack_speed = ab:GetSpecialValueFor("attack_speed")
	self.spell_amp = ab:GetSpecialValueFor("spell_amp")
	self.base_damage_amp = ab:GetSpecialValueFor("base_damage_amp")
	self.damage_pct = ab:GetSpecialValueFor("damage_pct")
	self.max_health_dmg_pct = ab:GetSpecialValueFor("max_health_dmg_pct")
end

function modifier_bloodseeker_bloodrage_aa:OnIntervalThink()
	local parent = self:GetParent()
	if not self.damage_pct or self.damage_pct <= 0 or not parent:IsAlive() then return end
	Util:Damage({
		victim = parent, attacker = parent, ability = self:GetAbility(),
		type = DAMAGE_TYPE_PURE,
		flags = DOTA_DAMAGE_FLAG_NON_LETHAL + DOTA_DAMAGE_FLAG_REFLECTION + DOTA_DAMAGE_FLAG_NO_SPELL_AMPLIFICATION,
		self_pct_max_hp = self.damage_pct,
		amp = "none",
		mult = TICK,
	})
end

function modifier_bloodseeker_bloodrage_aa:DeclareFunctions()
	return {
		MODIFIER_PROPERTY_ATTACKSPEED_BONUS_CONSTANT,
		MODIFIER_PROPERTY_SPELL_AMPLIFY_PERCENTAGE,
		MODIFIER_PROPERTY_BASEDAMAGEOUTGOING_PERCENTAGE,
		MODIFIER_EVENT_ON_ATTACK_LANDED,
	}
end

function modifier_bloodseeker_bloodrage_aa:GetModifierAttackSpeedBonus_Constant() return self.attack_speed or 0 end
function modifier_bloodseeker_bloodrage_aa:GetModifierSpellAmplify_Percentage() return self.spell_amp or 0 end
function modifier_bloodseeker_bloodrage_aa:GetModifierBaseDamageOutgoing_Percentage() return self.base_damage_amp or 0 end

-- шард: % макс. здоровья цели за атаку (значение 0 без шарда - special_bonus_shard в KV)
function modifier_bloodseeker_bloodrage_aa:OnAttackLanded(params)
	if not IsServer() then return end
	local parent = self:GetParent()
	if params.attacker ~= parent then return end
	local target = params.target
	if not target or target:IsNull() or target:IsBuilding() or target:IsOther() then return end
	if target:GetTeamNumber() == parent:GetTeamNumber() then return end
	local ab = self:GetAbility()
	if not ab then return end
	local pct = ab:GetSpecialValueFor("max_health_dmg_pct")
	if pct <= 0 then return end
	Util:Damage({
		victim = target, attacker = parent, ability = ab,
		type = DAMAGE_TYPE_PURE,
		pct_max_hp = pct,
	})
end
