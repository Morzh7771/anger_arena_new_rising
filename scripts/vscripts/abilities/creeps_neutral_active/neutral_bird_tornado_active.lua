-- Птица: торнадо в точке, урон и замедление врагов в радиусе.
neutral_bird_tornado_active = neutral_bird_tornado_active or class({})
local ability = neutral_bird_tornado_active

function ability:OnSpellStart()
	local caster = self:GetCaster()
	local point = self:GetCursorPosition()
	local radius = self:GetSpecialValueFor("radius")
	local damage = self:GetSpecialValueFor("damage")
	local damage_health = self:GetSpecialValueFor("damage_health")
	local slow = self:GetSpecialValueFor("slow")
	local duration = self:GetSpecialValueFor("duration")

	EmitSoundOnLocationWithCaster(point, "n_creep_Centaur.Stomp", caster)

	local units = FindUnitsInRadius(caster:GetTeamNumber(), point, nil, radius,
		DOTA_UNIT_TARGET_TEAM_ENEMY, DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC,
		DOTA_UNIT_TARGET_FLAG_NONE, FIND_ANY_ORDER, false)

	for _, unit in pairs(units) do
		Util:Damage({ victim = unit, attacker = caster, ability = self, type = DAMAGE_TYPE_MAGICAL,
			flat = damage, pct_max_hp = damage_health })
		unit:AddNewModifier(caster, self, "modifier_neutral_creep_active", { duration = duration, slow = slow })
	end
end
