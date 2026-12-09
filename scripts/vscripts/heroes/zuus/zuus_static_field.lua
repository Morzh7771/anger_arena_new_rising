-- Zeus: Static Field на Lua (ванильное имя, BaseClass ability_lua, врождённая). Кит 7.42:
--   враг, которого Zeus атакует или бьёт своей способностью (zuus_*: Arc Lightning, Lightning Bolt,
--   Heavenly Jump, Thundergod's Wrath, удары Nimbus (аганим) и молнии Thunder Trail / Lightning
--   Hands (шард)), получает магический урон damage_health_pct% от ТЕКУЩЕГО ХП.
--   damage_health_pct скейлится от уровня героя (hero_levelup, InnateScale), талант
--   special_bonus_unique_zeus_static_field_dmg. Предметы и чужие способности не вызывают.
--   Иллюзии не вызывают. Break выключает. Здания не бьёт.
--   Ключи устаревшего аспекта Livewire (distance_threshold_min/max, damage_health_pct_max/min_close)
--   поддержаны: если distance_threshold_max > 0, % идёт от max_close (вблизи) до min_close (вдали).
-- Отличие мода: % текущего ХП получает от Spell Amp только половину (Util:Damage, pct_cur_hp).
-- Клиентская ссылка модификатора - в addon_init.lua.

require("lib/combat/innate_scale")

zuus_static_field = class({})

LinkLuaModifier("modifier_zuus_static_field_aa", "heroes/zuus/zuus_static_field", LUA_MODIFIER_MOTION_NONE)

local FX = "particles/units/heroes/hero_zuus/zuus_static_field.vpcf"

function zuus_static_field:GetIntrinsicModifierName() return "modifier_zuus_static_field_aa" end

function zuus_static_field:Precache(context)
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_zuus.vsndevts", context)
	PrecacheResource("particle", FX, context)
end

function zuus_static_field:Spawn()
	if IsServer() and self:GetLevel() < 1 then self:SetLevel(1) end
end

function zuus_static_field:GetPct(victim)
	local caster = self:GetCaster()
	local pct = InnateScale:Get(self, "damage_health_pct")
	local dmax = self:GetSpecialValueFor("distance_threshold_max")
	if dmax > 0 and victim then
		local dmin = self:GetSpecialValueFor("distance_threshold_min")
		local close_max = self:GetSpecialValueFor("damage_health_pct_max_close")
		local close_min = self:GetSpecialValueFor("damage_health_pct_min_close")
		local dist = (victim:GetAbsOrigin() - caster:GetAbsOrigin()):Length2D()
		local t = 0
		if dist >= dmax then t = 1 elseif dist > dmin then t = (dist - dmin) / math.max(1, dmax - dmin) end
		pct = pct + close_max + (close_min - close_max) * t
	end
	return pct
end

function zuus_static_field:Shock(victim)
	local caster = self:GetCaster()
	if not victim or victim:IsNull() or not victim:IsAlive() then return end
	if victim:GetTeamNumber() == caster:GetTeamNumber() then return end
	if victim:IsBuilding() or victim:IsOther() or victim:IsMagicImmune() then return end
	local pct = self:GetPct(victim)
	if pct <= 0 then return end

	local fx = ParticleManager:CreateParticle(FX, PATTACH_ABSORIGIN_FOLLOW, victim)
	ParticleManager:ReleaseParticleIndex(fx)
	victim:EmitSound("Hero_Zuus.StaticField")

	Util:Damage({
		victim = victim, attacker = caster, ability = self, type = DAMAGE_TYPE_MAGICAL,
		pct_cur_hp = pct,
	})
end

--------------------------------------------------------------------------------

modifier_zuus_static_field_aa = class({})

function modifier_zuus_static_field_aa:IsHidden() return true end
function modifier_zuus_static_field_aa:IsPurgable() return false end
function modifier_zuus_static_field_aa:RemoveOnDeath() return false end
function modifier_zuus_static_field_aa:IsPermanent() return true end

function modifier_zuus_static_field_aa:OnCreated()
	if not IsServer() then return end
	self.recent = {}
	local ab = self:GetAbility()
	if ab and not ab:IsNull() and ab:GetLevel() < 1 then ab:SetLevel(1) end
end

function modifier_zuus_static_field_aa:DeclareFunctions()
	return { MODIFIER_EVENT_ON_ATTACK_LANDED, MODIFIER_EVENT_ON_TAKEDAMAGE }
end

function modifier_zuus_static_field_aa:Active()
	local parent = self:GetParent()
	local ab = self:GetAbility()
	if not ab or ab:IsNull() then return nil end
	if parent:IsIllusion() or parent:PassivesDisabled() then return nil end
	return ab
end

function modifier_zuus_static_field_aa:OnAttackLanded(params)
	if not IsServer() or params.attacker ~= self:GetParent() then return end
	local ab = self:Active()
	if ab then ab:Shock(params.target) end
end

-- удары способностей Zeus (и Nimbus: облако - юнит Zeus). Один шок на цель за инстанс каста:
-- повторный урон той же способностью по той же цели в течение 0.1 с не шокирует (защита от
-- многочастных инстансов).
function modifier_zuus_static_field_aa:OnTakeDamage(params)
	if not IsServer() then return end
	local parent = self:GetParent()
	local attacker = params.attacker
	if not attacker or attacker:IsNull() then return end
	if attacker ~= parent and not (attacker.GetOwner and attacker:GetOwner() == parent
		and attacker:GetUnitName() == "npc_dota_zeus_cloud") then return end
	local inflictor = params.inflictor
	if not inflictor or inflictor:IsNull() or inflictor:IsItem() then return end
	local ab = self:Active()
	if not ab or inflictor == ab then return end
	local name = inflictor:GetAbilityName()
	if name:sub(1, 5) ~= "zuus_" then return end
	-- атаки обрабатывает OnAttackLanded; молнии Lightning Hands идут с inflictor Arc Lightning
	local victim = params.unit
	if not victim or victim:IsNull() then return end
	local key = victim:entindex() .. ":" .. name
	local now = GameRules:GetGameTime()
	if self.recent[key] and now - self.recent[key] < 0.1 then return end
	self.recent[key] = now
	if next(self.recent) and (self.cleanup or 0) < now then
		self.cleanup = now + 10
		for k, t in pairs(self.recent) do if now - t > 1 then self.recent[k] = nil end end
	end
	ab:Shock(victim)
end
