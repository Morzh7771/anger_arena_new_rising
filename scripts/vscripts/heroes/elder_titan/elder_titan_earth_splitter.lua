-- Elder Titan: Earth Splitter на Lua (2026-12-02). Причина: урон в % макс. ХП жертвы
-- получает только половину Spell Amp (Util:Damage, pct_max_hp в режиме half).
-- Как в доте 7.42: трещина длиной crack_distance идёт от Титана в сторону точки каста
-- со скоростью speed, через crack_time после каста схлопывается по всей длине
-- (ширина crack_width): каждый враг получает damage_pct% своего макс. ХП - половина
-- магическим, половина физическим уроном (снижение брони/маг. резиста от Natural Order
-- и Astral Spirit работает само, урон обычный), и замедляется на slow_pct% на slow_duration.
-- Вдоль трещины даётся обзор (vision_width, шаг vision_step, total_steps точек раз в
-- vision_interval, каждая на vision_duration). Талант special_bonus_unique_elder_titan_3
-- (-КД) - через AbilityCooldown в KV.

elder_titan_earth_splitter = class({})

LinkLuaModifier("modifier_elder_titan_earth_splitter_aa", "heroes/elder_titan/elder_titan_earth_splitter", LUA_MODIFIER_MOTION_NONE)

local CRACK_FX = "particles/units/heroes/hero_elder_titan/elder_titan_earth_splitter.vpcf"

function elder_titan_earth_splitter:Precache(context)
	PrecacheResource("particle", CRACK_FX, context)
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_elder_titan.vsndevts", context)
end

function elder_titan_earth_splitter:OnSpellStart()
	local caster = self:GetCaster()
	local origin = caster:GetAbsOrigin()
	local dir = self:GetCursorPosition() - origin
	dir.z = 0
	if dir:Length2D() < 1 then dir = caster:GetForwardVector() end
	dir = dir:Normalized()

	local distance = self:GetSpecialValueFor("crack_distance")
	local crack_time = self:GetSpecialValueFor("crack_time")
	local finish = origin + dir * distance
	finish = GetGroundPosition(finish, nil)

	caster:EmitSound("Hero_ElderTitan.EarthSplitter.Cast")

	local fx = ParticleManager:CreateParticle(CRACK_FX, PATTACH_WORLDORIGIN, nil)
	ParticleManager:SetParticleControl(fx, 0, origin)
	ParticleManager:SetParticleControl(fx, 1, finish)
	ParticleManager:SetParticleControl(fx, 3, Vector(0, crack_time, 0))
	ParticleManager:ReleaseParticleIndex(fx)

	-- обзор вдоль трещины
	local team = caster:GetTeamNumber()
	local vision_width = self:GetSpecialValueFor("vision_width")
	local vision_duration = self:GetSpecialValueFor("vision_duration")
	local vision_step = self:GetSpecialValueFor("vision_step")
	local vision_interval = self:GetSpecialValueFor("vision_interval")
	local total_steps = self:GetSpecialValueFor("total_steps")
	local step = 0
	Timers:CreateTimer(0, function()
		if step > total_steps then return nil end
		AddFOWViewer(team, origin + dir * math.min(step * vision_step, distance), vision_width, vision_duration, false)
		step = step + 1
		return vision_interval
	end)

	-- схлопывание
	local ability = self
	Timers:CreateTimer(crack_time, function()
		if ability:IsNull() then return nil end
		ability:Implode(origin, finish)
		return nil
	end)
end

function elder_titan_earth_splitter:Implode(start, finish)
	local caster = self:GetCaster()
	if not caster or caster:IsNull() then return end
	EmitSoundOnLocationWithCaster((start + finish) / 2, "Hero_ElderTitan.EarthSplitter.Destroy", caster)

	local width = self:GetSpecialValueFor("crack_width")
	local half_pct = self:GetSpecialValueFor("damage_pct") / 2
	local slow_duration = self:GetSpecialValueFor("slow_duration")

	local units = FindUnitsInLine(caster:GetTeamNumber(), start, finish, nil, width,
		DOTA_UNIT_TARGET_TEAM_ENEMY, DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC,
		DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES)
	for _, unit in ipairs(units) do
		if unit:IsAlive() then
			unit:AddNewModifier(caster, self, "modifier_elder_titan_earth_splitter_aa", { duration = slow_duration })
			Util:Damage({ victim = unit, attacker = caster, ability = self, type = DAMAGE_TYPE_MAGICAL, pct_max_hp = half_pct })
			if unit:IsAlive() then
				Util:Damage({ victim = unit, attacker = caster, ability = self, type = DAMAGE_TYPE_PHYSICAL, pct_max_hp = half_pct })
			end
		end
	end
end

--------------------------------------------------------------------------------
-- Замедление

modifier_elder_titan_earth_splitter_aa = class({})

function modifier_elder_titan_earth_splitter_aa:IsDebuff() return true end
function modifier_elder_titan_earth_splitter_aa:IsPurgable() return true end
function modifier_elder_titan_earth_splitter_aa:GetTexture() return "elder_titan_earth_splitter" end

function modifier_elder_titan_earth_splitter_aa:OnCreated()
	local ab = self:GetAbility()
	self.slow = ab and ab:GetSpecialValueFor("slow_pct") or 0
end

function modifier_elder_titan_earth_splitter_aa:OnRefresh()
	self:OnCreated()
end

function modifier_elder_titan_earth_splitter_aa:DeclareFunctions()
	return { MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE }
end

function modifier_elder_titan_earth_splitter_aa:GetModifierMoveSpeedBonus_Percentage()
	return -self.slow
end
