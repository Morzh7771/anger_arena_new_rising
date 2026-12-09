-- Winter Wyvern: Arctic Burn на Lua (2026-12-02). Причина переписки: горение в % текущего
-- ХП жертвы должно получать половину Spell Amp (Util:Damage, pct_cur_hp).
-- Кит 7.42:
--  * полёт на duration сек: свободное перемещение (FLYING), +attack_range_bonus дальности,
--    +projectile_speed_bonus скорости снаряда, точка атаки attack_point, снаряд arctic_attack;
--  * по окончании полёта ломаются деревья в tree_destruction_radius;
--  * каждая атака в полёте вешает/обновляет дебафф (7.41: без ограничения "один дебафф за каст"):
--    замедление move_slow%, percent_damage% текущего ХП в секунду (тик tick_rate) на damage_duration;
--    дебафф очищается; не действует на Рошана, здания и магимунных;
--  * аганим: способность-переключатель, mana_cost_scepter маны в секунду, +movement_scepter% скорости;
--  * таланты (через AbilityValues): _winter_wyvern_1 (замедление), _winter_wyvern_6 (длительность дебаффа).

winter_wyvern_arctic_burn = class({})

LinkLuaModifier("modifier_winter_wyvern_arctic_burn_flight_aa", "heroes/winter_wyvern/winter_wyvern_arctic_burn", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_winter_wyvern_arctic_burn_slow_aa", "heroes/winter_wyvern/winter_wyvern_arctic_burn", LUA_MODIFIER_MOTION_NONE)

local PROJECTILE = "particles/units/heroes/hero_winter_wyvern/winter_wyvern_arctic_attack.vpcf"
local START = "particles/units/heroes/hero_winter_wyvern/wyvern_arctic_burn_start.vpcf"
local FLY = "particles/units/heroes/hero_winter_wyvern/wyvern_arctic_burn_flying.vpcf"
local SLOW = "particles/units/heroes/hero_winter_wyvern/wyvern_arctic_burn_slow.vpcf"

function winter_wyvern_arctic_burn:Precache(context)
	PrecacheResource("particle", PROJECTILE, context)
	PrecacheResource("particle", START, context)
	PrecacheResource("particle", FLY, context)
	PrecacheResource("particle", SLOW, context)
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_winter_wyvern.vsndevts", context)
end

function winter_wyvern_arctic_burn:GetBehavior()
	if self:GetCaster():HasScepter() then
		return DOTA_ABILITY_BEHAVIOR_NO_TARGET + DOTA_ABILITY_BEHAVIOR_TOGGLE + DOTA_ABILITY_BEHAVIOR_IMMEDIATE
	end
	return DOTA_ABILITY_BEHAVIOR_NO_TARGET + DOTA_ABILITY_BEHAVIOR_IMMEDIATE
end

-- с аганимом без перезарядки (переключатель)
function winter_wyvern_arctic_burn:GetCooldown(level)
	if self:GetCaster():HasScepter() then return 0 end
	return self.BaseClass.GetCooldown(self, level)
end

function winter_wyvern_arctic_burn:StartFlight(duration)
	local caster = self:GetCaster()
	caster:RemoveModifierByName("modifier_winter_wyvern_arctic_burn_flight_aa")
	caster:AddNewModifier(caster, self, "modifier_winter_wyvern_arctic_burn_flight_aa", { duration = duration })
	caster:EmitSound("Hero_Winter_Wyvern.ArcticBurn.Cast")
	local fx = ParticleManager:CreateParticle(START, PATTACH_ABSORIGIN_FOLLOW, caster)
	ParticleManager:ReleaseParticleIndex(fx)
end

function winter_wyvern_arctic_burn:OnSpellStart()
	self:StartFlight(self:GetSpecialValueFor("duration"))
end

function winter_wyvern_arctic_burn:OnToggle()
	local caster = self:GetCaster()
	if self:GetToggleState() then
		self:StartFlight(-1)
	else
		caster:RemoveModifierByName("modifier_winter_wyvern_arctic_burn_flight_aa")
	end
end

--------------------------------------------------------------------------------
-- Полёт на Wyvern

modifier_winter_wyvern_arctic_burn_flight_aa = class({})

function modifier_winter_wyvern_arctic_burn_flight_aa:IsPurgable() return false end
function modifier_winter_wyvern_arctic_burn_flight_aa:GetTexture() return "winter_wyvern_arctic_burn" end
function modifier_winter_wyvern_arctic_burn_flight_aa:GetEffectName() return FLY end
function modifier_winter_wyvern_arctic_burn_flight_aa:GetEffectAttachType() return PATTACH_ABSORIGIN_FOLLOW end

function modifier_winter_wyvern_arctic_burn_flight_aa:OnCreated()
	self.records = {}
	self.toggle = self:GetDuration() < 0
	if not IsServer() then return end
	if self.toggle then self:StartIntervalThink(1.0) end
end

function modifier_winter_wyvern_arctic_burn_flight_aa:OnIntervalThink()
	local parent, ab = self:GetParent(), self:GetAbility()
	if not ab or ab:IsNull() or not parent:HasScepter() then self:Destroy() return end
	-- 7.36: снижение стоимости маны не действует на расход в секунду
	local cost = ab:GetSpecialValueFor("mana_cost_scepter")
	if parent:GetMana() < cost then self:Destroy() return end
	parent:SpendMana(cost, ab)
end

function modifier_winter_wyvern_arctic_burn_flight_aa:OnDestroy()
	if not IsServer() then return end
	local parent, ab = self:GetParent(), self:GetAbility()
	if ab and not ab:IsNull() and ab:GetToggleState() then ab:ToggleAbility() end
	local radius = ab and not ab:IsNull() and ab:GetSpecialValueFor("tree_destruction_radius") or 175
	GridNav:DestroyTreesAroundPoint(parent:GetAbsOrigin(), radius, false)
	FindClearSpaceForUnit(parent, parent:GetAbsOrigin(), true)
end

function modifier_winter_wyvern_arctic_burn_flight_aa:CheckState()
	return { [MODIFIER_STATE_FLYING] = true }
end

function modifier_winter_wyvern_arctic_burn_flight_aa:DeclareFunctions()
	return {
		MODIFIER_PROPERTY_ATTACK_RANGE_BONUS,
		MODIFIER_PROPERTY_PROJECTILE_SPEED_BONUS,
		MODIFIER_PROPERTY_PROJECTILE_NAME,
		MODIFIER_PROPERTY_ATTACK_POINT_CONSTANT,
		MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE,
		MODIFIER_EVENT_ON_ATTACK_RECORD,
		MODIFIER_EVENT_ON_ATTACK_LANDED,
		MODIFIER_EVENT_ON_ATTACK_RECORD_DESTROY,
	}
end

function modifier_winter_wyvern_arctic_burn_flight_aa:GetModifierAttackRangeBonus()
	return self:GetAbility() and self:GetAbility():GetSpecialValueFor("attack_range_bonus") or 0
end

function modifier_winter_wyvern_arctic_burn_flight_aa:GetModifierProjectileSpeedBonus()
	return self:GetAbility() and self:GetAbility():GetSpecialValueFor("projectile_speed_bonus") or 0
end

function modifier_winter_wyvern_arctic_burn_flight_aa:GetModifierProjectileName()
	return PROJECTILE
end

function modifier_winter_wyvern_arctic_burn_flight_aa:GetModifierAttackPointConstant()
	return self:GetAbility() and self:GetAbility():GetSpecialValueFor("attack_point") or nil
end

function modifier_winter_wyvern_arctic_burn_flight_aa:GetModifierMoveSpeedBonus_Percentage()
	if not self:GetParent():HasScepter() then return 0 end
	return self:GetAbility() and self:GetAbility():GetSpecialValueFor("movement_scepter") or 0
end

function modifier_winter_wyvern_arctic_burn_flight_aa:OnAttackRecord(params)
	if not IsServer() or params.attacker ~= self:GetParent() then return end
	self.records[params.record] = true
end

function modifier_winter_wyvern_arctic_burn_flight_aa:OnAttackLanded(params)
	if not IsServer() or params.attacker ~= self:GetParent() or not self.records[params.record] then return end
	local target, ab = params.target, self:GetAbility()
	if not ab or ab:IsNull() or not target or target:IsNull() then return end
	if target:IsBuilding() or target:IsOther() or target:IsMagicImmune() then return end
	if target:GetTeamNumber() == params.attacker:GetTeamNumber() then return end
	if target:GetUnitName() == "npc_dota_roshan" then return end
	target:AddNewModifier(params.attacker, ab, "modifier_winter_wyvern_arctic_burn_slow_aa",
		{ duration = ab:GetSpecialValueFor("damage_duration") })
	target:EmitSound("Hero_Winter_Wyvern.ArcticBurn.projectileImpact")
end

function modifier_winter_wyvern_arctic_burn_flight_aa:OnAttackRecordDestroy(params)
	if self.records then self.records[params.record] = nil end
end

--------------------------------------------------------------------------------
-- Горение + замедление на цели

modifier_winter_wyvern_arctic_burn_slow_aa = class({})

function modifier_winter_wyvern_arctic_burn_slow_aa:IsDebuff() return true end
function modifier_winter_wyvern_arctic_burn_slow_aa:IsPurgable() return true end
function modifier_winter_wyvern_arctic_burn_slow_aa:GetTexture() return "winter_wyvern_arctic_burn" end
function modifier_winter_wyvern_arctic_burn_slow_aa:GetEffectName() return SLOW end
function modifier_winter_wyvern_arctic_burn_slow_aa:GetEffectAttachType() return PATTACH_ABSORIGIN_FOLLOW end

function modifier_winter_wyvern_arctic_burn_slow_aa:OnCreated()
	self:Setup()
	if not IsServer() then return end
	self:StartIntervalThink(self.tick)
end

function modifier_winter_wyvern_arctic_burn_slow_aa:OnRefresh()
	self:Setup()
end

function modifier_winter_wyvern_arctic_burn_slow_aa:Setup()
	local ab = self:GetAbility()
	if not ab then return end
	self.slow = ab:GetSpecialValueFor("move_slow")
	self.pct = ab:GetSpecialValueFor("percent_damage")
	self.tick = math.max(0.1, ab:GetSpecialValueFor("tick_rate"))
	self.ticks_left = math.floor(self:GetDuration() / self.tick + 0.001)
end

function modifier_winter_wyvern_arctic_burn_slow_aa:DeclareFunctions()
	return { MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE }
end

function modifier_winter_wyvern_arctic_burn_slow_aa:GetModifierMoveSpeedBonus_Percentage()
	return -(self.slow or 0)
end

function modifier_winter_wyvern_arctic_burn_slow_aa:Burn()
	if (self.ticks_left or 0) <= 0 then return end
	self.ticks_left = self.ticks_left - 1
	local caster, ab, parent = self:GetCaster(), self:GetAbility(), self:GetParent()
	if not caster or caster:IsNull() or not ab or ab:IsNull() or not parent:IsAlive() then return end
	Util:Damage({ victim = parent, attacker = caster, ability = ab, type = DAMAGE_TYPE_MAGICAL,
		pct_cur_hp = self.pct, mult = self.tick })
end

function modifier_winter_wyvern_arctic_burn_slow_aa:OnIntervalThink()
	self:Burn()
end

function modifier_winter_wyvern_arctic_burn_slow_aa:OnRemoved()
	if not IsServer() then return end
	if self:GetRemainingTime() <= 0.05 and (self.ticks_left or 0) > 0 then
		self.ticks_left = 1
		self:Burn()
	end
end
