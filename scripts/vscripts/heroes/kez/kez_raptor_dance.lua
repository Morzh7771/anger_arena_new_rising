-- Kez: Raptor Dance на Lua (ванильное имя, BaseClass ability_lua). Кит 7.42 + наши числа:
--   каст 1.0 сек. (ванильный AbilityCastPoint), в начале каста: basic_dispel (и hard_dispel, если 1), неуязвимость invuln_period сек.;
--   затем strikes ударов раз в strike_interval по всем врагам в radius (сквозь иммунитет к магии):
--   урон base_damage + max_health_damage_pct% макс. ХП цели (физический, как в 7.42);
--   %-часть через Util:Damage - половинный Spell Amp (правило мода), плоская часть - полный;
--   вампиризм lifesteal_pct% от нанесённого, по иллюзиям illusion_lifesteal_pct%, по крипам - только
--   если lifesteal_from_creeps ~= 0;
--   каждый удар - полноценная атака + урон ульты;
--   на время ударов (если magic_resist > 0) - иммунитет к дебаффам и magic_resist% сопротивления магии.
-- Таланты: special_bonus_unique_kez_raptor_dance_strikes / _radius, _ultimate_cooldown - в AbilityValues.
-- Связь со стойками (kez_switch_weapons, движковая): пара - kez_ravens_veil (LinkedAbility).
--   * каст ставит Raven's Veil на перезарядку (если она не на перезарядке);
--   * аганим Switch Discipline: модификатор modifier_kez_switch_weapons_aghs снимается вместо этого,
--     и каст любого оружейного скилла сбрасывает перезарядку Switch Discipline;
--   * уровни пары синхронизируются (intrinsic, раз в 0.5 сек.).
-- Rubick: у него нет пары и Switch Discipline - всё под проверками.
-- Клиентские ссылки модификаторов продублированы в addon_init.lua.

kez_raptor_dance = class({})

LinkLuaModifier("modifier_kez_raptor_dance_aa", "heroes/kez/kez_raptor_dance", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_kez_raptor_dance_invuln_aa", "heroes/kez/kez_raptor_dance", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_kez_raptor_dance_immune_aa", "heroes/kez/kez_raptor_dance", LUA_MODIFIER_MOTION_NONE)

local PAIR = "kez_ravens_veil"
local SWITCH = "kez_switch_weapons"
local SWITCH_AGHS = "modifier_kez_switch_weapons_aghs"

local P_SLASH = "particles/units/heroes/hero_kez/kez_hungering_blades.vpcf"
local P_CAST = "particles/units/heroes/hero_kez/kez_hungering_blades_channel.vpcf" -- синяя сфера на время каста (гаснет сама через 1.15 сек.)
local P_LIFESTEAL = "particles/generic_gameplay/generic_lifesteal.vpcf"

function kez_raptor_dance:Precache(context)
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_kez.vsndevts", context)
	PrecacheResource("particle", P_SLASH, context)
	PrecacheResource("particle", P_CAST, context)
	PrecacheResource("particle", P_LIFESTEAL, context)
end

function kez_raptor_dance:GetIntrinsicModifierName() return "modifier_kez_raptor_dance_aa" end

function kez_raptor_dance:GetAOERadius() return self:GetSpecialValueFor("radius") end

-- пара стойки: перезарядка и аганим Switch Discipline
local function LinkCooldowns(caster)
	local pair = caster:FindAbilityByName(PAIR)
	local aghs = caster:FindModifierByName(SWITCH_AGHS)
	if aghs then
		aghs:Destroy()
	elseif pair and pair:GetLevel() > 0 and pair:IsCooldownReady() then
		pair:StartCooldown(pair:GetEffectiveCooldown(pair:GetLevel() - 1))
	end
	if caster:HasScepter() then
		local switch = caster:FindAbilityByName(SWITCH)
		if switch then switch:EndCooldown() end
	end
end

-- начало каста (AbilityCastPoint 1.0, неуправляемое состояние, как в 7.42): развеивание и неуязвимость
function kez_raptor_dance:OnAbilityPhaseStart()
	local caster = self:GetCaster()
	caster:EmitSound("Hero_Kez.RaptorDance.Katana.Cast")
	self.cast_fx = ParticleManager:CreateParticle(P_CAST, PATTACH_ABSORIGIN_FOLLOW, caster)
	if self:GetSpecialValueFor("hard_dispel") ~= 0 then
		caster:Purge(false, true, false, true, true)
	elseif self:GetSpecialValueFor("basic_dispel") ~= 0 then
		caster:Purge(false, true, false, false, false)
	end
	local invuln = self:GetSpecialValueFor("invuln_period")
	if invuln > 0 then
		caster:AddNewModifier(caster, self, "modifier_kez_raptor_dance_invuln_aa", { duration = invuln })
	end
	return true
end

function kez_raptor_dance:StopCastFx()
	if self.cast_fx then
		ParticleManager:DestroyParticle(self.cast_fx, false)
		ParticleManager:ReleaseParticleIndex(self.cast_fx)
		self.cast_fx = nil
	end
end

function kez_raptor_dance:OnAbilityPhaseInterrupted()
	self:GetCaster():StopSound("Hero_Kez.RaptorDance.Katana.Cast")
	self:StopCastFx()
end

-- каст завершён: серия круговых ударов
function kez_raptor_dance:OnSpellStart()
	local caster = self:GetCaster()
	self:StopCastFx()
	local strikes = math.max(1, self:GetSpecialValueFor("strikes"))
	local interval = math.max(0.03, self:GetSpecialValueFor("strike_interval"))
	caster:AddNewModifier(caster, self, "modifier_kez_raptor_dance_immune_aa",
		{ duration = (strikes - 1) * interval + 0.1 })
	LinkCooldowns(caster)
end

-- один удар по всем врагам в радиусе
function kez_raptor_dance:Strike()
	local caster = self:GetCaster()
	if not caster or caster:IsNull() or not caster:IsAlive() then return end

	local origin = caster:GetAbsOrigin()
	local radius = self:GetSpecialValueFor("radius")
	local base = self:GetSpecialValueFor("base_damage")
	local pct = self:GetSpecialValueFor("max_health_damage_pct")
	local ls = self:GetSpecialValueFor("lifesteal_pct")
	local ls_illusion = self:GetSpecialValueFor("illusion_lifesteal_pct")
	local ls_creeps = self:GetSpecialValueFor("lifesteal_from_creeps")
	local dtype = self:GetAbilityDamageType()

	local fx = ParticleManager:CreateParticle(P_SLASH, PATTACH_ABSORIGIN_FOLLOW, caster)
	ParticleManager:SetParticleControl(fx, 0, origin)
	ParticleManager:SetParticleControl(fx, 2, Vector(radius, radius, radius))
	ParticleManager:ReleaseParticleIndex(fx)
	caster:EmitSound("Hero_Kez.RaptorDance.Katana.Slash")

	local enemies = FindUnitsInRadius(caster:GetTeamNumber(), origin, nil, radius,
		DOTA_UNIT_TARGET_TEAM_ENEMY, DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC,
		DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES, FIND_ANY_ORDER, false)

	local heal = 0
	for _, enemy in pairs(enemies) do
		if enemy and not enemy:IsNull() and enemy:IsAlive() then
			-- удар = полноценная атака Kez (урон атаки, криты, on-hit модификаторы и предметы, не промахивается)
			-- + урон ульты ниже (base_damage + % макс. ХП)
			caster:PerformAttack(enemy, true, true, true, true, false, false, true)
		end
		if enemy and not enemy:IsNull() and enemy:IsAlive() then
			local _, applied = Util:Damage({
				victim = enemy, attacker = caster, ability = self, type = dtype,
				flat = base, pct_max_hp = pct,
			})
			enemy:EmitSound("Hero_Kez.RaptorDance.Katana.Target")

			applied = applied or 0
			if applied > 0 then
				local k = ls
				if enemy:IsIllusion() then
					k = ls_illusion
				elseif not enemy:IsHero() and not enemy:IsConsideredHero() and ls_creeps == 0 then
					k = 0
				end
				heal = heal + applied * k / 100
			end
		end
	end

	if heal > 0 and caster:IsAlive() then
		Util:Heal({ target = caster, caster = caster, ability = self, flat = heal })
		local lfx = ParticleManager:CreateParticle(P_LIFESTEAL, PATTACH_ABSORIGIN_FOLLOW, caster)
		ParticleManager:ReleaseParticleIndex(lfx)
	end
end

--------------------------------------------------------------------------------
-- intrinsic: синхронизация уровня с Raven's Veil (уровни пары растут вместе)

modifier_kez_raptor_dance_aa = class({})

function modifier_kez_raptor_dance_aa:IsHidden() return true end
function modifier_kez_raptor_dance_aa:IsPurgable() return false end
function modifier_kez_raptor_dance_aa:RemoveOnDeath() return false end
function modifier_kez_raptor_dance_aa:IsPermanent() return true end

function modifier_kez_raptor_dance_aa:OnCreated()
	if not IsServer() then return end
	if self:GetParent():IsIllusion() then return end
	self:StartIntervalThink(0.5)
end

function modifier_kez_raptor_dance_aa:OnIntervalThink()
	local ab = self:GetAbility()
	if not ab or ab:IsNull() then return end
	local pair = self:GetParent():FindAbilityByName(PAIR)
	if not pair or pair:IsNull() then return end
	local a, b = ab:GetLevel(), pair:GetLevel()
	if a > b and b < pair:GetMaxLevel() then
		pair:SetLevel(math.min(a, pair:GetMaxLevel()))
	elseif b > a and a < ab:GetMaxLevel() then
		ab:SetLevel(math.min(b, ab:GetMaxLevel()))
	end
end

--------------------------------------------------------------------------------
-- неуязвимость в начале каста

modifier_kez_raptor_dance_invuln_aa = class({})

function modifier_kez_raptor_dance_invuln_aa:IsHidden() return true end
function modifier_kez_raptor_dance_invuln_aa:IsPurgable() return false end

function modifier_kez_raptor_dance_invuln_aa:CheckState()
	return { [MODIFIER_STATE_INVULNERABLE] = true }
end

--------------------------------------------------------------------------------
-- удары + иммунитет к дебаффам и сопротивление магии на время танца

modifier_kez_raptor_dance_immune_aa = class({})

function modifier_kez_raptor_dance_immune_aa:IsHidden() return false end
function modifier_kez_raptor_dance_immune_aa:IsDebuff() return false end
function modifier_kez_raptor_dance_immune_aa:IsPurgable() return false end

function modifier_kez_raptor_dance_immune_aa:OnCreated()
	local ab = self:GetAbility()
	self.magic_resist = ab and ab:GetSpecialValueFor("magic_resist") or 0
	if not IsServer() then return end

	self.left = math.max(1, ab:GetSpecialValueFor("strikes"))
	local parent = self:GetParent()

	self:OnIntervalThink()
	self:StartIntervalThink(math.max(0.03, ab:GetSpecialValueFor("strike_interval")))
end

function modifier_kez_raptor_dance_immune_aa:OnIntervalThink()
	local ab = self:GetAbility()
	if not ab or ab:IsNull() or (self.left or 0) <= 0 then
		self:StartIntervalThink(-1)
		return
	end
	self.left = self.left - 1
	-- на каждый удар герой машет оружием: анимация атаки, чередуем две, ускоряем под интервал
	local parent = self:GetParent()
	local act = (self.left % 2 == 0) and ACT_DOTA_ATTACK or ACT_DOTA_ATTACK2
	parent:FadeGesture(ACT_DOTA_ATTACK)
	parent:FadeGesture(ACT_DOTA_ATTACK2)
	parent:StartGestureWithPlaybackRate(act, 2)
	ab:Strike()
	if self.left <= 0 then self:StartIntervalThink(-1) end
end

function modifier_kez_raptor_dance_immune_aa:OnDestroy()
	if not IsServer() then return end
	local parent = self:GetParent()
	if parent and not parent:IsNull() then
		parent:FadeGesture(ACT_DOTA_ATTACK)
		parent:FadeGesture(ACT_DOTA_ATTACK2)
	end
end

function modifier_kez_raptor_dance_immune_aa:CheckState()
	if (self.magic_resist or 0) <= 0 then return {} end
	return { [MODIFIER_STATE_DEBUFF_IMMUNE] = true }
end

function modifier_kez_raptor_dance_immune_aa:DeclareFunctions()
	return { MODIFIER_PROPERTY_MAGICAL_RESISTANCE_BONUS }
end

function modifier_kez_raptor_dance_immune_aa:GetModifierMagicalResistanceBonus()
	return self.magic_resist or 0
end
