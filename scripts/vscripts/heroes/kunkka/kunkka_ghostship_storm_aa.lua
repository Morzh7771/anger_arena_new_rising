-- Kunkka, талант 25 уровня (2026-12-15), по реликвии Captain's Wheel из ивента Dark Carnival:
-- когда Ghostship врезается, в течение storm_duration сек. каждые storm_interval сек. в случайной
-- точке в радиусе storm_radius от места крушения бьёт Torrent (урон, оглушение и подброс
-- текущего уровня Torrent, урон умножается на torrent_damage_pct%).
-- Ghostship ванильный: место крушения = точка каста, время до крушения = ghostship_distance / ghostship_speed.
-- Талант - special_bonus_base с цифрами; скрытая kunkka_ghostship_storm_aa ждёт каст Ghostship и проверяет, что талант взят.

kunkka_ghostship_storm_aa = class({})

local TALENT = "special_bonus_unique_kunkka_ghostship_storm_aa"

LinkLuaModifier("modifier_kunkka_ghostship_storm_aa", "heroes/kunkka/kunkka_ghostship_storm_aa", LUA_MODIFIER_MOTION_NONE)

local FX_SPLASH = "particles/units/heroes/hero_kunkka/kunkka_spell_torrent_splash.vpcf"

function kunkka_ghostship_storm_aa:GetIntrinsicModifierName()
	return "modifier_kunkka_ghostship_storm_aa"
end

function kunkka_ghostship_storm_aa:Precache(context)
	PrecacheResource("particle", FX_SPLASH, context)
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_kunkka.vsndevts", context)
end

modifier_kunkka_ghostship_storm_aa = class({})

local M = modifier_kunkka_ghostship_storm_aa

function M:IsHidden() return true end
function M:IsPurgable() return false end
function M:RemoveOnDeath() return false end

function M:DeclareFunctions() return { MODIFIER_EVENT_ON_ABILITY_FULLY_CAST } end

function M:OnAbilityFullyCast(params)
	if not IsServer() then return end
	local caster = self:GetParent()
	local talent = caster:FindAbilityByName(TALENT)
	if params.unit ~= caster or not params.ability or params.ability:GetAbilityName() ~= "kunkka_ghostship" then return end
	if not talent or talent:GetLevel() < 1 then return end

	local ship = params.ability
	local point = ship:GetCursorPosition()
	local delay = ship:GetSpecialValueFor("ghostship_distance") / math.max(1, ship:GetSpecialValueFor("ghostship_speed"))

	-- с аганимом флот: fleet_count кораблей в ту же точку через fleet_interval, шторм от каждого
	local fleet = math.max(1, ship:GetSpecialValueFor("fleet_count"))
	local gap = ship:GetSpecialValueFor("fleet_interval")
	for k = 0, fleet - 1 do
		-- шторм начинается через storm_delay сек. после крушения корабля
		Timers:CreateTimer(delay + gap * k + talent:GetSpecialValueFor("storm_delay"), function()
			if caster:IsNull() then return end
			self:Storm(caster, talent, point)
		end)
	end
end

function M:Storm(caster, talent, center)
	local duration = talent:GetSpecialValueFor("storm_duration")
	local interval = talent:GetSpecialValueFor("storm_interval")
	local radius = talent:GetSpecialValueFor("storm_radius")
	local pct = talent:GetSpecialValueFor("torrent_damage_pct") / 100
	local t = 0
	Timers:CreateTimer(0, function()
		if caster:IsNull() then return end
		self:Torrent(caster, center + RandomVector(RandomFloat(0, radius)), pct)
		t = t + interval
		if t < duration then return interval end
	end)
end

-- один Torrent в точке pos: значения текущего уровня Torrent у Kunkka
function M:Torrent(caster, pos, pct)
	local torrent = caster:FindAbilityByName("kunkka_torrent")
	if not torrent or torrent:GetLevel() < 1 then return end

	local radius = torrent:GetSpecialValueFor("radius")
	local damage = torrent:GetSpecialValueFor("torrent_damage") * pct
	local stun = torrent:GetSpecialValueFor("stun_duration")
	pos = GetGroundPosition(pos, nil)

	local fx = ParticleManager:CreateParticle(FX_SPLASH, PATTACH_WORLDORIGIN, nil)
	ParticleManager:SetParticleControl(fx, 0, pos)
	ParticleManager:SetParticleControl(fx, 1, Vector(radius, radius, radius))
	ParticleManager:ReleaseParticleIndex(fx)
	EmitSoundOnLocationWithCaster(pos, "Ability.Torrent", caster)

	local enemies = FindUnitsInRadius(caster:GetTeamNumber(), pos, nil, radius, DOTA_UNIT_TARGET_TEAM_ENEMY,
		DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC, DOTA_UNIT_TARGET_FLAG_NONE, FIND_ANY_ORDER, false)
	for _, e in pairs(enemies) do
		if not e:IsDebuffImmune() then
			local dur = stun * (1 - e:GetStatusResistance())
			e:AddNewModifier(caster, torrent, "modifier_knockback", {
				center_x = pos.x, center_y = pos.y, center_z = pos.z,
				knockback_distance = 0, knockback_height = 350,
				knockback_duration = dur, duration = dur, should_stun = 1,
			})
		end
		ApplyDamage({ victim = e, attacker = caster, ability = torrent, damage = damage, damage_type = DAMAGE_TYPE_MAGICAL })
	end
end
