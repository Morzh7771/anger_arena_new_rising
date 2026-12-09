--local particle = "particles/units/heroes/hero_wisp/wisp_ambient_b_stunned.vpcf"
local particle = "particles/new_charone/charone_spepcter.vpcf"
function HideUnit( event )
	event.caster:AddNoDraw()
	event.caster:Purge(false, true, false, true, false )
	event.caster:RemoveModifierByName("modifier_wisp_tether")
	event.caster.pfx = ParticleManager:CreateParticle( particle, PATTACH_CUSTOMORIGIN, caster )
	ParticleManager:SetParticleControl( event.caster.pfx, 0, event.caster:GetAbsOrigin() )
	ParticleManager:SetParticleControl( event.caster.pfx, 2, event.caster:GetAbsOrigin() )
	ParticleManager:SetParticleControl( event.caster.pfx, 3, event.caster:GetAbsOrigin() )
	ProjectileManager:ProjectileDodge(event.caster)
end

function ShowUnit( event )
	event.caster:RemoveNoDraw()
	ParticleManager:DestroyParticle( event.caster.pfx, false )
	ParticleManager:ReleaseParticleIndex(event.caster.pfx)
	event.caster.pfx = nil
end

-- Charon's Scepter: астрал. Если на владельце в момент каста висит Nullifier,
-- длительность x nullifier_duration_pct% (1.11f). Проверка ДО модификатора:
-- HideUnit снимает дебафы, в том числе сам Nullifier.
function CharonApplyAstral(event)
	local caster = event.caster
	local ability = event.ability
	if not caster or not ability then return end

	local duration = ability:GetSpecialValueFor("astral_duration")
	if caster:HasModifier("modifier_item_nullifier_mute") then
		duration = duration * ability:GetSpecialValueFor("nullifier_duration_pct") / 100
	end

	ability:ApplyDataDrivenModifier(caster, caster, "modifier_charon", { duration = duration })
end