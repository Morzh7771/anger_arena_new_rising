-- Phantom Assassin: Fan of Knives на Lua (ванильное имя, BaseClass ability_lua). Кит 7.42 + наши числа:
--   скилл аганима (IsGrantedByScepter); кольцо ножей расходится от точки каста со скоростью
--   projectile_speed до radius; каждый враг (герои и крипы, сквозь иммунитет к магии) получает
--   один раз pct_health_damage_initial% своего макс. ХП (тип - AbilityUnitDamageType из KV, физ.)
--   и Break на duration сек.;
--   max_damage_initial > 0 - потолок урона по одной цели (-1 = без потолка, как в 7.42);
--   %-часть через Util:Damage - половинный Spell Amp (правило мода).
-- Ключи pct_health_damage и degen есть в KV 7.42, но в описании 7.42 их механики нет - не используются.
-- Клиентские ссылки модификаторов продублированы в addon_init.lua.

phantom_assassin_fan_of_knives = class({})

LinkLuaModifier("modifier_phantom_assassin_fan_of_knives_aa", "heroes/phantom_assassin/phantom_assassin_fan_of_knives", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_phantom_assassin_fan_of_knives_ring_aa", "heroes/phantom_assassin/phantom_assassin_fan_of_knives", LUA_MODIFIER_MOTION_NONE)

local P_CAST = "particles/units/heroes/hero_phantom_assassin/phantom_assassin_shard_fan_of_knives.vpcf"
local P_DEBUFF = "particles/units/heroes/hero_phantom_assassin/phantom_assassin_shard_fan_of_knives_dot.vpcf"

function phantom_assassin_fan_of_knives:Precache(context)
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_phantom_assassin.vsndevts", context)
	PrecacheResource("particle", P_CAST, context)
	PrecacheResource("particle", P_DEBUFF, context)
end

function phantom_assassin_fan_of_knives:GetAOERadius() return self:GetSpecialValueFor("radius") end

function phantom_assassin_fan_of_knives:OnSpellStart()
	local caster = self:GetCaster()
	local origin = caster:GetAbsOrigin()

	caster:EmitSound("Hero_PhantomAssassin.FanOfKnives.Cast")

	local fx = ParticleManager:CreateParticle(P_CAST, PATTACH_ABSORIGIN, caster)
	ParticleManager:SetParticleControl(fx, 0, origin)
	ParticleManager:SetParticleControlEnt(fx, 3, caster, PATTACH_ABSORIGIN_FOLLOW, nil, origin, true)
	ParticleManager:ReleaseParticleIndex(fx)

	local radius = self:GetSpecialValueFor("radius")
	local speed = math.max(1, self:GetSpecialValueFor("projectile_speed"))
	CreateModifierThinker(caster, self, "modifier_phantom_assassin_fan_of_knives_ring_aa",
		{ duration = radius / speed + 0.1 }, origin, caster:GetTeamNumber(), false)
end

function phantom_assassin_fan_of_knives:HitTarget(enemy)
	local caster = self:GetCaster()
	if not caster or caster:IsNull() then return end

	local pct = self:GetSpecialValueFor("pct_health_damage_initial")
	local cap = self:GetSpecialValueFor("max_damage_initial")
	local p = { victim = enemy, attacker = caster, ability = self, type = self:GetAbilityDamageType() }
	if cap > 0 and enemy:GetMaxHealth() * pct / 100 > cap then
		p.flat = cap
	else
		p.pct_max_hp = pct
	end
	Util:Damage(p)

	if enemy:IsNull() or not enemy:IsAlive() then return end
	enemy:AddNewModifier(caster, self, "modifier_phantom_assassin_fan_of_knives_aa",
		{ duration = self:GetSpecialValueFor("duration") })
end

--------------------------------------------------------------------------------
-- расходящееся кольцо ножей (thinker в точке каста)

modifier_phantom_assassin_fan_of_knives_ring_aa = class({})

function modifier_phantom_assassin_fan_of_knives_ring_aa:IsHidden() return true end
function modifier_phantom_assassin_fan_of_knives_ring_aa:IsPurgable() return false end

function modifier_phantom_assassin_fan_of_knives_ring_aa:OnCreated()
	if not IsServer() then return end
	local ab = self:GetAbility()
	self.radius = ab:GetSpecialValueFor("radius")
	self.speed = math.max(1, ab:GetSpecialValueFor("projectile_speed"))
	self.team = ab:GetCaster():GetTeamNumber()
	self.hit = {}
	self:StartIntervalThink(0.03)
	self:OnIntervalThink()
end

function modifier_phantom_assassin_fan_of_knives_ring_aa:OnIntervalThink()
	local ab = self:GetAbility()
	if not ab or ab:IsNull() then
		self:StartIntervalThink(-1)
		return
	end
	local r = math.min(self.radius, self.speed * self:GetElapsedTime())
	local enemies = FindUnitsInRadius(self.team, self:GetParent():GetAbsOrigin(), nil, r,
		DOTA_UNIT_TARGET_TEAM_ENEMY, DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC,
		DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES, FIND_ANY_ORDER, false)
	for _, enemy in pairs(enemies) do
		local id = enemy:entindex()
		if not self.hit[id] and enemy:IsAlive() then
			self.hit[id] = true
			ab:HitTarget(enemy)
		end
	end
	if r >= self.radius then self:StartIntervalThink(-1) end
end

function modifier_phantom_assassin_fan_of_knives_ring_aa:OnDestroy()
	if not IsServer() then return end
	local parent = self:GetParent()
	if parent and not parent:IsNull() then UTIL_Remove(parent) end
end

--------------------------------------------------------------------------------
-- Break

modifier_phantom_assassin_fan_of_knives_aa = class({})

function modifier_phantom_assassin_fan_of_knives_aa:IsHidden() return false end
function modifier_phantom_assassin_fan_of_knives_aa:IsDebuff() return true end
function modifier_phantom_assassin_fan_of_knives_aa:IsPurgable() return false end
function modifier_phantom_assassin_fan_of_knives_aa:GetTexture() return "phantom_assassin_fan_of_knives" end
function modifier_phantom_assassin_fan_of_knives_aa:GetEffectName() return P_DEBUFF end
function modifier_phantom_assassin_fan_of_knives_aa:GetEffectAttachType() return PATTACH_ABSORIGIN_FOLLOW end

function modifier_phantom_assassin_fan_of_knives_aa:CheckState()
	return { [MODIFIER_STATE_PASSIVES_DISABLED] = true }
end
