-- Jakiro: Liquid Fire и Liquid Frost на Lua (2026-12-02). Причина переписки: урон в % макс. ХП
-- жертвы (pct_health_damage: шард +2.5, талант special_bonus_unique_jakiro_3 +3.5) должен
-- получать половину Spell Amp (Util:Damage, pct_max_hp). Кит 7.42:
--  Liquid Fire (jakiro_liquid_fire): орб-атака (автокаст или ручное применение), при попадании
--    горение в radius вокруг цели на AbilityDuration: damage + pct_health_damage% макс. ХП в секунду
--    (тик tick_rate), замедление атаки slow_attack_speed_pct; по зданиям building_dmg_pct% урона,
--    % от ХП по зданиям не идёт. Бьёт и магимунных (как в доте), здания.
--  Liquid Frost (jakiro_liquid_ice): орб-атака по одной цели (не здания): damage при попадании,
--    дебафф duration: замедление movement_slow%, pct_health_damage% макс. ХП в секунду (тик tick_rate),
--    каждый урон по цели от атак и способностей Jakiro (кроме предметов) - доп. инстанс
--    bonus_instance_damage_from_other_abilities (Dual Breath, Ice Path, Macropyre, Liquid Fire...).
--  Общая перезарядка (shares_cooldown), шард: без маны и без общей перезарядки (через AbilityValues).
-- Колбэк урона от интеллекта для jakiro_liquid_fire (lib/combat/percent_damage.lua) срабатывает на каждый
-- инстанс: один Util:Damage на тик, как и раньше (AbilityDuration / tick_rate тиков на цель).

jakiro_liquid_fire = class({})
jakiro_liquid_ice = class({})

LinkLuaModifier("modifier_jakiro_liquid_orb_aa", "heroes/jakiro/jakiro_liquid", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_jakiro_liquid_fire_burn_aa", "heroes/jakiro/jakiro_liquid", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_jakiro_liquid_ice_debuff_aa", "heroes/jakiro/jakiro_liquid", LUA_MODIFIER_MOTION_NONE)

local FIRE_PROJ = "particles/units/heroes/hero_jakiro/jakiro_base_attack_fire.vpcf"
local FIRE_EXPL = "particles/units/heroes/hero_jakiro/jakiro_liquid_fire_explosion.vpcf"
local FIRE_DEBUFF = "particles/units/heroes/hero_jakiro/jakiro_liquid_fire_debuff.vpcf"
local ICE_PROJ = "particles/units/heroes/hero_jakiro/jakiro_liquid_ice_projectile_attack.vpcf"
local ICE_DEBUFF = "particles/units/heroes/hero_jakiro/jakiro_liquid_ice.vpcf"

local function Precache(context)
	for _, p in ipairs({ FIRE_PROJ, FIRE_EXPL, FIRE_DEBUFF, ICE_PROJ, ICE_DEBUFF, "particles/status_fx/status_effect_frost.vpcf" }) do
		PrecacheResource("particle", p, context)
	end
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_jakiro.vsndevts", context)
end

-- общие методы обоих орбов
local function Setup(cls, other_name, is_fire)
	cls.is_fire = is_fire
	cls.other_name = other_name
	cls.Precache = function(self, context) Precache(context) end
	cls.GetIntrinsicModifierName = function() return "modifier_jakiro_liquid_orb_aa" end
	cls.GetCastRange = function(self) return self:GetCaster():Script_GetAttackRange() end
	if is_fire then
		cls.GetAOERadius = function(self) return self:GetSpecialValueFor("radius") end
	end
	cls.OnSpellStart = function(self)
		self.manual = true
		self:ShareCooldown()
		self:GetCaster():MoveToTargetToAttack(self:GetCursorTarget())
	end
	-- общая перезарядка с соседним орбом (шард: shares_cooldown = 0)
	cls.ShareCooldown = function(self)
		if self:GetSpecialValueFor("shares_cooldown") <= 0 then return end
		local other = self:GetCaster():FindAbilityByName(self.other_name)
		if other and other:GetLevel() > 0 then
			local cd = self:GetCooldownTimeRemaining()
			if cd > other:GetCooldownTimeRemaining() then other:EndCooldown() other:StartCooldown(cd) end
		end
	end
	cls.WillFire = function(self, target)
		local caster = self:GetCaster()
		if self:GetLevel() <= 0 or caster:IsSilenced() then return false end
		if target and (target:GetTeamNumber() == caster:GetTeamNumber()) then return false end
		if target and not self.is_fire and target:IsBuilding() then return false end
		if self.manual then return true end
		return self:GetAutoCastState() and self:IsFullyCastable()
	end
end
Setup(jakiro_liquid_fire, "jakiro_liquid_ice", true)
Setup(jakiro_liquid_ice, "jakiro_liquid_fire", false)

function jakiro_liquid_fire:Impact(target)
	local caster = self:GetCaster()
	local radius = self:GetSpecialValueFor("radius")
	local fx = ParticleManager:CreateParticle(FIRE_EXPL, PATTACH_CUSTOMORIGIN, nil)
	ParticleManager:SetParticleControlEnt(fx, 0, target, PATTACH_POINT_FOLLOW, "attach_hitloc", target:GetAbsOrigin(), true)
	ParticleManager:SetParticleControl(fx, 1, Vector(radius, radius, radius))
	ParticleManager:ReleaseParticleIndex(fx)
	local units = FindUnitsInRadius(caster:GetTeamNumber(), target:GetAbsOrigin(), nil, radius,
		DOTA_UNIT_TARGET_TEAM_ENEMY, DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC + DOTA_UNIT_TARGET_BUILDING,
		DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES, FIND_ANY_ORDER, false)
	for _, u in ipairs(units) do
		u:AddNewModifier(caster, self, "modifier_jakiro_liquid_fire_burn_aa", { duration = self:GetDuration() })
	end
	target:EmitSound("Hero_Jakiro.LiquidFire")
end

function jakiro_liquid_ice:Impact(target)
	local caster = self:GetCaster()
	if target:IsMagicImmune() then return end
	target:AddNewModifier(caster, self, "modifier_jakiro_liquid_ice_debuff_aa", { duration = self:GetSpecialValueFor("duration") })
	Util:Damage({ victim = target, attacker = caster, ability = self, type = DAMAGE_TYPE_MAGICAL,
		flat = self:GetSpecialValueFor("damage") })
	target:EmitSound("Hero_Jakiro.LiquidFrost")
end

--------------------------------------------------------------------------------
-- Орб на Jakiro (по одному модификатору от каждой способности)

modifier_jakiro_liquid_orb_aa = class({})

function modifier_jakiro_liquid_orb_aa:IsHidden() return true end
function modifier_jakiro_liquid_orb_aa:IsPurgable() return false end
function modifier_jakiro_liquid_orb_aa:GetAttributes() return MODIFIER_ATTRIBUTE_MULTIPLE end

function modifier_jakiro_liquid_orb_aa:OnCreated()
	self.records = {}
end

function modifier_jakiro_liquid_orb_aa:DeclareFunctions()
	return {
		MODIFIER_EVENT_ON_ATTACK_RECORD,
		MODIFIER_EVENT_ON_ATTACK_LANDED,
		MODIFIER_EVENT_ON_ATTACK_RECORD_DESTROY,
		MODIFIER_PROPERTY_PROJECTILE_NAME,
	}
end

function modifier_jakiro_liquid_orb_aa:GetModifierProjectileName()
	local ab = self:GetAbility()
	if ab and not ab:IsNull() and ab:WillFire() then return ab.is_fire and FIRE_PROJ or ICE_PROJ end
end

function modifier_jakiro_liquid_orb_aa:OnAttackRecord(params)
	if not IsServer() or params.attacker ~= self:GetParent() then return end
	local parent, ab = self:GetParent(), self:GetAbility()
	if not ab or ab:IsNull() or parent:IsIllusion() or not params.target then return end
	-- одна атака несёт только один орб (Fire и Frost оба на автокасте с шардом)
	if parent._jakiro_orb_record == params.record then return end
	if not ab:WillFire(params.target) then return end
	parent._jakiro_orb_record = params.record
	if ab.manual then
		ab.manual = nil
	else
		ab:UseResources(true, false, false, true)
		ab:ShareCooldown()
	end
	self.records[params.record] = true
end

function modifier_jakiro_liquid_orb_aa:OnAttackLanded(params)
	if not IsServer() or params.attacker ~= self:GetParent() or not self.records[params.record] then return end
	local ab = self:GetAbility()
	if ab and not ab:IsNull() and params.target and not params.target:IsNull() then ab:Impact(params.target) end
end

function modifier_jakiro_liquid_orb_aa:OnAttackRecordDestroy(params)
	if self.records then self.records[params.record] = nil end
end

--------------------------------------------------------------------------------
-- Тикающий урон (общий для Fire и Frost): flat_per_sec + pct% макс. ХП в секунду

local function TickSetup(self, flat, pct)
	local ab = self:GetAbility()
	self.tick = math.max(0.1, ab:GetSpecialValueFor("tick_rate"))
	self.ticks_left = math.floor(self:GetDuration() / self.tick + 0.001)
	self.flat, self.pct = flat, pct
end

local function TickDamage(self)
	if (self.ticks_left or 0) <= 0 then return end
	self.ticks_left = self.ticks_left - 1
	local caster, ab, parent = self:GetCaster(), self:GetAbility(), self:GetParent()
	if not caster or caster:IsNull() or not ab or ab:IsNull() or not parent:IsAlive() then return end
	local flat, pct = self.flat or 0, self.pct or 0
	if parent:IsBuilding() then
		flat = flat * ab:GetSpecialValueFor("building_dmg_pct") / 100
		pct = 0
	end
	if flat <= 0 and pct <= 0 then return end
	Util:Damage({ victim = parent, attacker = caster, ability = ab, type = DAMAGE_TYPE_MAGICAL,
		flat = flat, pct_max_hp = pct, mult = self.tick })
end

local function TickRemoved(self)
	if not IsServer() then return end
	if self:GetRemainingTime() <= 0.05 and (self.ticks_left or 0) > 0 then
		self.ticks_left = 1
		TickDamage(self)
	end
end

--------------------------------------------------------------------------------
-- Liquid Fire: горение

modifier_jakiro_liquid_fire_burn_aa = class({})

function modifier_jakiro_liquid_fire_burn_aa:IsDebuff() return true end
function modifier_jakiro_liquid_fire_burn_aa:IsPurgable() return true end
function modifier_jakiro_liquid_fire_burn_aa:GetTexture() return "jakiro_liquid_fire" end
function modifier_jakiro_liquid_fire_burn_aa:GetEffectName() return FIRE_DEBUFF end
function modifier_jakiro_liquid_fire_burn_aa:GetEffectAttachType() return PATTACH_ABSORIGIN_FOLLOW end

function modifier_jakiro_liquid_fire_burn_aa:OnCreated()
	self:Setup()
	if not IsServer() then return end
	self:StartIntervalThink(self.tick)
end
function modifier_jakiro_liquid_fire_burn_aa:OnRefresh() self:Setup() end
function modifier_jakiro_liquid_fire_burn_aa:Setup()
	local ab = self:GetAbility()
	if not ab then return end
	self.as_slow = ab:GetSpecialValueFor("slow_attack_speed_pct")
	TickSetup(self, ab:GetSpecialValueFor("damage"), ab:GetSpecialValueFor("pct_health_damage"))
end
function modifier_jakiro_liquid_fire_burn_aa:OnIntervalThink() TickDamage(self) end
function modifier_jakiro_liquid_fire_burn_aa:OnRemoved() TickRemoved(self) end

function modifier_jakiro_liquid_fire_burn_aa:DeclareFunctions()
	return { MODIFIER_PROPERTY_ATTACKSPEED_BONUS_CONSTANT }
end
function modifier_jakiro_liquid_fire_burn_aa:GetModifierAttackSpeedBonus_Constant()
	return self.as_slow or 0
end

--------------------------------------------------------------------------------
-- Liquid Frost: замедление, % ХП в секунду, доп. урон от атак и способностей Jakiro

modifier_jakiro_liquid_ice_debuff_aa = class({})

function modifier_jakiro_liquid_ice_debuff_aa:IsDebuff() return true end
function modifier_jakiro_liquid_ice_debuff_aa:IsPurgable() return true end
function modifier_jakiro_liquid_ice_debuff_aa:GetTexture() return "jakiro_liquid_ice" end
function modifier_jakiro_liquid_ice_debuff_aa:GetEffectName() return ICE_DEBUFF end
function modifier_jakiro_liquid_ice_debuff_aa:GetEffectAttachType() return PATTACH_ABSORIGIN_FOLLOW end
function modifier_jakiro_liquid_ice_debuff_aa:GetStatusEffectName() return "particles/status_fx/status_effect_frost.vpcf" end

function modifier_jakiro_liquid_ice_debuff_aa:OnCreated()
	self:Setup()
	if not IsServer() then return end
	self:StartIntervalThink(self.tick)
end
function modifier_jakiro_liquid_ice_debuff_aa:OnRefresh() self:Setup() end
function modifier_jakiro_liquid_ice_debuff_aa:Setup()
	local ab = self:GetAbility()
	if not ab then return end
	self.slow = ab:GetSpecialValueFor("movement_slow")
	self.bonus = ab:GetSpecialValueFor("bonus_instance_damage_from_other_abilities")
	TickSetup(self, 0, ab:GetSpecialValueFor("pct_health_damage"))
end
function modifier_jakiro_liquid_ice_debuff_aa:OnIntervalThink() TickDamage(self) end
function modifier_jakiro_liquid_ice_debuff_aa:OnRemoved() TickRemoved(self) end

function modifier_jakiro_liquid_ice_debuff_aa:DeclareFunctions()
	return { MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE, MODIFIER_PROPERTY_TOOLTIP, MODIFIER_EVENT_ON_TAKE_DAMAGE }
end
function modifier_jakiro_liquid_ice_debuff_aa:GetModifierMoveSpeedBonus_Percentage() return -(self.slow or 0) end
function modifier_jakiro_liquid_ice_debuff_aa:OnTooltip() return self.bonus or 0 end

function modifier_jakiro_liquid_ice_debuff_aa:OnTakeDamage(params)
	if not IsServer() or params.unit ~= self:GetParent() or params.attacker ~= self:GetCaster() then return end
	local ab = self:GetAbility()
	if not ab or ab:IsNull() or (self.bonus or 0) <= 0 or not self:GetParent():IsAlive() then return end
	local inf = params.inflictor
	if inf and not inf:IsNull() then
		if inf == ab or inf:IsItem() then return end
		-- доп. урон колбэков lib/combat/percent_damage.lua - часть того же инстанса
		if inf:GetAbilityName() == "divine_intervention" then return end
	end
	if params.damage_flags and Util:testflag(params.damage_flags, DOTA_DAMAGE_FLAG_REFLECTION) then return end
	Util:Damage({ victim = self:GetParent(), attacker = self:GetCaster(), ability = ab, type = DAMAGE_TYPE_MAGICAL,
		flat = self.bonus })
end
