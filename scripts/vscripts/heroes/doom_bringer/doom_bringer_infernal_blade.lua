-- Doom: Infernal Blade на Lua (2026-12-02). Причина: горение в % макс. ХП жертвы
-- получает только половину Spell Amp (Util:Damage, pct_max_hp в режиме half);
-- плоский burn_damage - полный amp, как было.
-- Как в доте 7.42: орб-атака (автокаст или ручное применение), тратит ману и уходит
-- в КД при замахе; при попадании мини-стан ministun_duration (сбивает каналы) и горение
-- на burn_duration: burn_damage + burn_damage_pct% макс. ХП цели магическим уроном в
-- секунду (тик раз в секунду). Повторное попадание обновляет длительность.
-- Таланты: special_bonus_unique_doom_1 (+% от ХП), special_bonus_unique_doom_4 (+стан) - в KV.
-- Не действует на невосприимчивых к магии (SPELL_IMMUNITY_ENEMIES_NO), здания и от иллюзий.
-- Аганим/шард 7.42 у Doom/Devour, со скиллом не связаны.

doom_bringer_infernal_blade = class({})

LinkLuaModifier("modifier_doom_bringer_infernal_blade_aa", "heroes/doom_bringer/doom_bringer_infernal_blade", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_doom_bringer_infernal_blade_aa_burn", "heroes/doom_bringer/doom_bringer_infernal_blade", LUA_MODIFIER_MOTION_NONE)

local IMPACT_FX = "particles/units/heroes/hero_doom_bringer/doom_infernal_blade_impact.vpcf"
local DEBUFF_FX = "particles/units/heroes/hero_doom_bringer/doom_infernal_blade_debuff.vpcf"
local WEAPON_FX = "particles/units/heroes/hero_doom_bringer/doom_infernal_blade.vpcf"
local TICK = 1.0

function doom_bringer_infernal_blade:Precache(context)
	PrecacheResource("particle", IMPACT_FX, context)
	PrecacheResource("particle", DEBUFF_FX, context)
	PrecacheResource("particle", WEAPON_FX, context)
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_doombringer.vsndevts", context)
end

function doom_bringer_infernal_blade:GetIntrinsicModifierName()
	return "modifier_doom_bringer_infernal_blade_aa"
end

function doom_bringer_infernal_blade:GetCastRange(location, target)
	return self:GetCaster():Script_GetAttackRange()
end

function doom_bringer_infernal_blade:OnSpellStart()
	-- ручное применение: следующая атака по цели - орб (ресурсы списываются на замахе)
	self:EndCooldown()
	self:RefundManaCost()
	self.manual = true
	self:GetCaster():MoveToTargetToAttack(self:GetCursorTarget())
end

--------------------------------------------------------------------------------
-- Орб на Думе

modifier_doom_bringer_infernal_blade_aa = class({})

function modifier_doom_bringer_infernal_blade_aa:IsHidden() return true end
function modifier_doom_bringer_infernal_blade_aa:IsPurgable() return false end
function modifier_doom_bringer_infernal_blade_aa:RemoveOnDeath() return false end

function modifier_doom_bringer_infernal_blade_aa:OnCreated()
	self.records = {}
end

function modifier_doom_bringer_infernal_blade_aa:DeclareFunctions()
	return {
		MODIFIER_EVENT_ON_ATTACK_START,
		MODIFIER_EVENT_ON_ATTACK_RECORD,
		MODIFIER_EVENT_ON_ATTACK_LANDED,
		MODIFIER_EVENT_ON_ATTACK_RECORD_DESTROY,
		MODIFIER_EVENT_ON_ORDER,
		MODIFIER_PROPERTY_TRANSLATE_ACTIVITY_MODIFIERS,
	}
end

function modifier_doom_bringer_infernal_blade_aa:CanFire(target)
	local ab = self:GetAbility()
	local parent = self:GetParent()
	if not ab or ab:GetLevel() <= 0 or parent:IsIllusion() or parent:IsSilenced() then return false end
	if not (ab.manual or ab:GetAutoCastState()) then return false end
	if not ab:IsCooldownReady() or not ab:IsOwnersManaEnough() then return false end
	if not target or target:IsNull() or target:IsBuilding() or target:IsMagicImmune()
		or target:GetTeamNumber() == parent:GetTeamNumber() then return false end
	return true
end

-- ручной клик снят другим приказом - больше не стреляем орбом
function modifier_doom_bringer_infernal_blade_aa:OnOrder(params)
	if not IsServer() or params.unit ~= self:GetParent() then return end
	local ab = self:GetAbility()
	if ab and ab.manual and params.ability ~= ab then ab.manual = nil end
end

function modifier_doom_bringer_infernal_blade_aa:OnAttackStart(params)
	if not IsServer() or params.attacker ~= self:GetParent() then return end
	self.swing = self:CanFire(params.target)
	if self.swing then self:GetParent():EmitSound("Hero_DoomBringer.InfernalBlade.PreAttack") end
end

function modifier_doom_bringer_infernal_blade_aa:GetActivityTranslationModifiers()
	if self.swing then return "infernal_blade" end
end

function modifier_doom_bringer_infernal_blade_aa:OnAttackRecord(params)
	if not IsServer() or params.attacker ~= self:GetParent() then return end
	if not self:CanFire(params.target) then return end
	local ab = self:GetAbility()
	ab.manual = nil
	ab:UseResources(true, false, false, true)
	self.records[params.record] = true
end

function modifier_doom_bringer_infernal_blade_aa:OnAttackLanded(params)
	if not IsServer() or params.attacker ~= self:GetParent() or not self.records[params.record] then return end
	self.swing = nil
	local target = params.target
	if not target or target:IsNull() or not target:IsAlive() or target:IsMagicImmune() then return end
	local parent, ab = self:GetParent(), self:GetAbility()

	target:AddNewModifier(parent, ab, "modifier_stunned", { duration = ab:GetSpecialValueFor("ministun_duration") })
	target:AddNewModifier(parent, ab, "modifier_doom_bringer_infernal_blade_aa_burn", { duration = ab:GetSpecialValueFor("burn_duration") })

	local fx = ParticleManager:CreateParticle(IMPACT_FX, PATTACH_ABSORIGIN_FOLLOW, target)
	ParticleManager:ReleaseParticleIndex(fx)
	target:EmitSound("Hero_DoomBringer.InfernalBlade.Target")
end

function modifier_doom_bringer_infernal_blade_aa:OnAttackRecordDestroy(params)
	if self.records then self.records[params.record] = nil end
end

--------------------------------------------------------------------------------
-- Горение на цели

modifier_doom_bringer_infernal_blade_aa_burn = class({})

function modifier_doom_bringer_infernal_blade_aa_burn:IsDebuff() return true end
function modifier_doom_bringer_infernal_blade_aa_burn:IsPurgable() return true end
function modifier_doom_bringer_infernal_blade_aa_burn:GetTexture() return "doom_bringer_infernal_blade" end
function modifier_doom_bringer_infernal_blade_aa_burn:GetEffectName() return DEBUFF_FX end
function modifier_doom_bringer_infernal_blade_aa_burn:GetEffectAttachType() return PATTACH_ABSORIGIN_FOLLOW end

function modifier_doom_bringer_infernal_blade_aa_burn:DeclareFunctions()
	return { MODIFIER_PROPERTY_TOOLTIP }
end

function modifier_doom_bringer_infernal_blade_aa_burn:OnTooltip()
	local ab = self:GetAbility()
	if not ab or ab:IsNull() then return 0 end
	return ab:GetSpecialValueFor("burn_damage") + self:GetParent():GetMaxHealth() * ab:GetSpecialValueFor("burn_damage_pct") / 100
end

function modifier_doom_bringer_infernal_blade_aa_burn:OnCreated()
	if not IsServer() then return end
	self:StartIntervalThink(TICK)
end

function modifier_doom_bringer_infernal_blade_aa_burn:OnIntervalThink()
	local caster, ab = self:GetCaster(), self:GetAbility()
	if not caster or caster:IsNull() or not ab or ab:IsNull() then self:Destroy() return end
	Util:Damage({ victim = self:GetParent(), attacker = caster, ability = ab, type = DAMAGE_TYPE_MAGICAL,
		flat = ab:GetSpecialValueFor("burn_damage"), pct_max_hp = ab:GetSpecialValueFor("burn_damage_pct"), mult = TICK })
end
