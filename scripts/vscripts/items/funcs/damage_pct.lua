function DealDamageOfMaxHealth(event)
	local target = event.target
	local caster = event.caster
	if not target or not event.damage_pct or not caster then return end

	Util:DealPercentMaxHp(target, caster, event.ability, DAMAGE_TYPE_MAGICAL, event.damage_pct)
end

function DealDamageOfCurrentHealth(event)
	local target = event.target
	local caster = event.caster
	if not target or not event.damage_pct or not caster then return end

	Util:DealPercentCurrentHp(target, caster, event.ability, DAMAGE_TYPE_MAGICAL, event.damage_pct)
end
