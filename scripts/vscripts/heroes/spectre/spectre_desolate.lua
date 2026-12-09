require("lib/combat/innate_scale")

-- Spectre: Desolate на Lua (ванильное имя, BaseClass ability_lua). Кит 7.42:
--   Spectre и её иллюзии (все, у кого есть способность) бьют доп. чистым уроном
--   (bonus_damage, скейл hero_levelup) цель, рядом с которой (radius) нет её союзников;
--   урон от ловкости (damage_pct) добавляет lib/combat/percent_damage.lua по имени способности;
--   талант spectre_4 - +% всего урона иллюзий (illusion_damage_outgoing). Break выключает.
-- Отличия (только крипы: нейтралы, не боссы):
--   * срабатывает всегда, без условия одиночества;
--   * сплеш: splash_pct% полного урона Desolate остальным крипам в splash_radius.
-- Здания не бьёт. Герои/боссы - строго одиночная цель, без сплеша.
-- Клиентская ссылка модификатора продублирована в addon_init.lua.

spectre_desolate = class({})

LinkLuaModifier("modifier_spectre_desolate_aa", "heroes/spectre/spectre_desolate", LUA_MODIFIER_MOTION_NONE)

function spectre_desolate:GetIntrinsicModifierName() return "modifier_spectre_desolate_aa" end

function spectre_desolate:Precache(context)
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_spectre.vsndevts", context)
	PrecacheResource("particle", "particles/units/heroes/hero_spectre/spectre_desolate.vpcf", context)
end

-- врождённая: уровень 1 сразу (на случай, если движок не прокачал Lua-врождённую,
-- и для иллюзий, которым способность копируется с уровнем 0)
function spectre_desolate:Spawn()
	if IsServer() and self:GetLevel() < 1 then self:SetLevel(1) end
end

local function IsCreepTarget(u)
	return u:GetTeamNumber() == DOTA_TEAM_NEUTRALS and not u:IsHero() and not u:IsConsideredHero()
		and not u.IsAngelArenaBoss
end

--------------------------------------------------------------------------------

modifier_spectre_desolate_aa = class({})

function modifier_spectre_desolate_aa:IsHidden() return true end
function modifier_spectre_desolate_aa:IsPurgable() return false end
function modifier_spectre_desolate_aa:RemoveOnDeath() return false end
function modifier_spectre_desolate_aa:IsPermanent() return true end

function modifier_spectre_desolate_aa:OnCreated()
	if not IsServer() then return end
	local ab = self:GetAbility()
	if ab and not ab:IsNull() and ab:GetLevel() < 1 then ab:SetLevel(1) end
end

function modifier_spectre_desolate_aa:DeclareFunctions()
	return { MODIFIER_EVENT_ON_ATTACK_LANDED, MODIFIER_PROPERTY_DAMAGEOUTGOING_PERCENTAGE }
end

-- талант special_bonus_unique_spectre_4: +% всего урона иллюзий Spectre
function modifier_spectre_desolate_aa:GetModifierDamageOutgoing_Percentage()
	if not self:GetParent():IsIllusion() then return 0 end
	local ab = self:GetAbility()
	if not ab or ab:IsNull() then return 0 end
	return ab:GetSpecialValueFor("illusion_damage_outgoing")
end

function modifier_spectre_desolate_aa:OnAttackLanded(params)
	if not IsServer() then return end
	local parent = self:GetParent()
	if params.attacker ~= parent then return end
	local target = params.target
	local ab = self:GetAbility()
	if not ab or ab:IsNull() or not target or target:IsNull() or not target:IsAlive() then return end
	if parent:PassivesDisabled() then return end
	if target:IsBuilding() or target:IsOther() or target:GetTeamNumber() == parent:GetTeamNumber() then return end

	local creep = IsCreepTarget(target)

	if not creep then
		-- ванильное условие: рядом с целью нет её союзников (крипы-союзники тоже считаются)
		local allies = FindUnitsInRadius(target:GetTeamNumber(), target:GetAbsOrigin(), nil,
			ab:GetSpecialValueFor("radius"), DOTA_UNIT_TARGET_TEAM_FRIENDLY,
			DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC, DOTA_UNIT_TARGET_FLAG_INVULNERABLE,
			FIND_ANY_ORDER, false)
		for _, u in ipairs(allies) do
			if u ~= target and not u:IsBuilding() and not u:IsOther() then return end
		end
	end

	local bonus = InnateScale:Get(ab, "bonus_damage")
	if bonus <= 0 then bonus = 25 end

	-- основная цель: урон от ловкости допишет фильтр (percent_damage по имени способности)
	ApplyDamage({ victim = target, attacker = parent, damage = bonus,
		damage_type = DAMAGE_TYPE_PURE, ability = ab, damage_flags = DOTA_DAMAGE_FLAG_NO_SPELL_AMPLIFICATION })
	target:EmitSound("Hero_Spectre.Desolate")
	-- ванильный партикл срабатывания только на основной цели: CP0 - цель, развёрнутая
	-- по направлению удара (от атакующего к цели), CP4 - точка для DistanceToCPInit
	local tpos = target:GetAbsOrigin()
	local dir = tpos - parent:GetAbsOrigin()
	dir.z = 0
	dir = dir:Length2D() > 0 and dir:Normalized() or parent:GetForwardVector()
	local fx = ParticleManager:CreateParticle("particles/units/heroes/hero_spectre/spectre_desolate.vpcf",
		PATTACH_ABSORIGIN, target)
	ParticleManager:SetParticleControl(fx, 0, tpos)
	ParticleManager:SetParticleControlForward(fx, 0, dir)
	ParticleManager:SetParticleControl(fx, 4, tpos)
	ParticleManager:ReleaseParticleIndex(fx)

	if not creep then return end

	-- сплеш только по крипам: доля полного урона (база + ловкость), колбэк ловкости не нужен
	local pct = ab:GetSpecialValueFor("splash_pct") / 100
	local radius = ab:GetSpecialValueFor("splash_radius")
	if pct <= 0 or radius <= 0 then return end
	local agi = parent.GetAgility and parent:GetAgility() or 0
	local full = bonus + agi * ab:GetSpecialValueFor("damage_pct") / 100
	local enemies = FindUnitsInRadius(parent:GetTeamNumber(), target:GetAbsOrigin(), nil, radius,
		DOTA_UNIT_TARGET_TEAM_ENEMY, DOTA_UNIT_TARGET_BASIC,
		DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES, FIND_ANY_ORDER, false)
	ab._aa_no_attr_bonus = true
	for _, e in ipairs(enemies) do
		if e ~= target and e:IsAlive() and IsCreepTarget(e) then
			ApplyDamage({ victim = e, attacker = parent, damage = full * pct,
				damage_type = DAMAGE_TYPE_PURE, ability = ab, damage_flags = DOTA_DAMAGE_FLAG_NO_SPELL_AMPLIFICATION })
		end
	end
	ab._aa_no_attr_bonus = nil
end
