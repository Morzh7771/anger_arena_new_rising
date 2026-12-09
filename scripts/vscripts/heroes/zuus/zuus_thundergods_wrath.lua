-- Zeus: Thundergod's Wrath на Lua (ванильное имя, BaseClass ability_lua). Кит 7.42:
--   бьёт всех вражеских героев на карте (невидимых тоже, иммунных к магии - нет),
--   перед ударом даёт обзор (sight_radius_day/night на sight_duration) и раскрывает
--   невидимость цели (true sight) на sight_duration; урон damage (+ талант zeus_4).
--   Урон срабатывает как удар способности Zeus, поэтому вызывает Static Field.
--   Ключи устаревшего аспекта Divine Rampage (growing_delay, grow_kill_amp) поддержаны:
--   при growing_delay > 0 удары идут по очереди от меньшего ХП к большему, каждое
--   убийство усиливает следующие на grow_kill_amp%. У нас оба 0 - удар по всем сразу.
--   Aghanim (Nimbus, zuus_cloud) - отдельная движковая способность, бьёт Lightning Bolt.
-- Отличие мода: damage_pct - доп. урон в % от МАКС. ХП жертвы (Spell Amp наполовину, Util:Damage).
-- Клиентская ссылка модификатора - в addon_init.lua.

zuus_thundergods_wrath = class({})

LinkLuaModifier("modifier_zuus_thundergods_wrath_aa_reveal", "heroes/zuus/zuus_thundergods_wrath", LUA_MODIFIER_MOTION_NONE)

local FX_START  = "particles/units/heroes/hero_zuus/zuus_thundergods_wrath_start.vpcf"
local FX_STRIKE = "particles/units/heroes/hero_zuus/zuus_thundergods_wrath.vpcf"

function zuus_thundergods_wrath:Precache(context)
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_zuus.vsndevts", context)
	PrecacheResource("particle", FX_START, context)
	PrecacheResource("particle", FX_STRIKE, context)
end

function zuus_thundergods_wrath:OnAbilityPhaseStart()
	local caster = self:GetCaster()
	caster:EmitSound("Hero_Zuus.GodsWrath.PreCast")
	local fx = ParticleManager:CreateParticle(FX_START, PATTACH_ABSORIGIN_FOLLOW, caster)
	ParticleManager:SetParticleControlEnt(fx, 1, caster, PATTACH_POINT_FOLLOW, "attach_attack1", caster:GetAbsOrigin(), true)
	ParticleManager:SetParticleControlEnt(fx, 2, caster, PATTACH_POINT_FOLLOW, "attach_attack2", caster:GetAbsOrigin(), true)
	ParticleManager:ReleaseParticleIndex(fx)
	return true
end

function zuus_thundergods_wrath:OnAbilityPhaseInterrupted()
	self:GetCaster():StopSound("Hero_Zuus.GodsWrath.PreCast")
end

function zuus_thundergods_wrath:Strike(target, amp_pct)
	if not target or target:IsNull() or not target:IsAlive() then return false end
	if target:IsMagicImmune() or target:IsInvulnerable() then return false end
	local caster = self:GetCaster()
	local pos = target:GetAbsOrigin()

	-- обзор и true sight до удара
	local sight = GameRules:IsDaytime() and self:GetSpecialValueFor("sight_radius_day") or self:GetSpecialValueFor("sight_radius_night")
	local dur = self:GetSpecialValueFor("sight_duration")
	AddFOWViewer(caster:GetTeamNumber(), pos, sight, dur, false)
	target:AddNewModifier(caster, self, "modifier_zuus_thundergods_wrath_aa_reveal", { duration = dur })

	local fx = ParticleManager:CreateParticle(FX_STRIKE, PATTACH_WORLDORIGIN, target)
	ParticleManager:SetParticleControl(fx, 0, pos + Vector(0, 0, 4000))
	ParticleManager:SetParticleControl(fx, 1, pos)
	ParticleManager:SetParticleControl(fx, 2, pos)
	ParticleManager:ReleaseParticleIndex(fx)
	target:EmitSound("Hero_Zuus.GodsWrath.Target")

	-- один инстанс урона: плоская часть - полный Spell Amp, % макс. ХП - половина
	Util:Damage({
		victim = target, attacker = caster, ability = self, type = self:GetAbilityDamageType(),
		flat = self:GetSpecialValueFor("damage"),
		pct_max_hp = self:GetSpecialValueFor("damage_pct"),
		mult = 1 + (amp_pct or 0) / 100,
	})
	return not target:IsAlive()
end

function zuus_thundergods_wrath:OnSpellStart()
	local caster = self:GetCaster()
	caster:EmitSound("Hero_Zuus.GodsWrath")

	local heroes = FindUnitsInRadius(caster:GetTeamNumber(), caster:GetAbsOrigin(), nil, FIND_UNITS_EVERYWHERE,
		DOTA_UNIT_TARGET_TEAM_ENEMY, DOTA_UNIT_TARGET_HERO, DOTA_UNIT_TARGET_FLAG_NONE, FIND_ANY_ORDER, false)

	local delay = self:GetSpecialValueFor("growing_delay")
	if delay <= 0 then
		for _, h in ipairs(heroes) do self:Strike(h, 0) end
		return
	end

	-- Divine Rampage: по одному, от меньшего ХП к большему
	table.sort(heroes, function(a, b) return a:GetHealth() < b:GetHealth() end)
	local kill_amp = self:GetSpecialValueFor("grow_kill_amp")
	local idx, kills = 0, 0
	Timers:CreateTimer(0, function()
		if self:IsNull() then return end
		idx = idx + 1
		local h = heroes[idx]
		if not h then return end
		if self:Strike(h, kills * kill_amp) then kills = kills + 1 end
		return delay
	end)
end

--------------------------------------------------------------------------------
-- true sight по цели Wrath: невидимость снята на sight_duration

modifier_zuus_thundergods_wrath_aa_reveal = class({})

function modifier_zuus_thundergods_wrath_aa_reveal:IsHidden() return true end
function modifier_zuus_thundergods_wrath_aa_reveal:IsDebuff() return true end
function modifier_zuus_thundergods_wrath_aa_reveal:IsPurgable() return false end
function modifier_zuus_thundergods_wrath_aa_reveal:GetPriority() return MODIFIER_PRIORITY_ULTRA end

function modifier_zuus_thundergods_wrath_aa_reveal:CheckState()
	return { [MODIFIER_STATE_INVISIBLE] = false }
end

function modifier_zuus_thundergods_wrath_aa_reveal:DeclareFunctions()
	return { MODIFIER_PROPERTY_PROVIDES_FOW_POSITION }
end

function modifier_zuus_thundergods_wrath_aa_reveal:GetModifierProvidesFOWVision() return 1 end
