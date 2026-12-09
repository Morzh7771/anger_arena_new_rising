-- Слушатель журнала урона (lib/admin/damage_log.lua), висит на одном невидимом
-- тинкере. OnTakeDamage отдаёт урон, который реально дошёл (после брони, резистов,
-- блока, щитов и %-снижений), - как журнал в 1х6. Непремиум отсекается в DamageLog.
modifier_aa_damage_log = class({
	IsHidden = function() return true end,
	IsPurgable = function() return false end,
	RemoveOnDeath = function() return false end,
	DeclareFunctions = function() return { MODIFIER_EVENT_ON_TAKEDAMAGE } end,
})

function modifier_aa_damage_log:OnTakeDamage(p)
	if not IsServer() or not DamageLog or not p.unit or not p.attacker then return end
	if p.unit:IsNull() or p.attacker:IsNull() then return end

	local inf = p.inflictor
	local ev = {
		entindex_victim_const = p.unit:entindex(),
		entindex_attacker_const = p.attacker:entindex(),
		entindex_inflictor_const = (inf and not inf:IsNull()) and inf:entindex() or nil,
		damagetype_const = p.damage_type,
		damage = p.original_damage or p.damage,
		post = p.damage,
	}

	pcall(DamageLog.OnApplied, DamageLog, ev)
end
