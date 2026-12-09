-- Недиспелящийся дизарм. В 7.42 движковые дизармы (Deafening Blast) стали
-- снимаемыми, KV SpellDispellableType на C++ модификатор не влияет - поэтому
-- lib/combat/bkb_disarm.lua подменяет их этим модификатором на остаток длительности.
-- Иконку берёт у способности, которая наложила дизарм.

modifier_aa_disarm_undispellable = modifier_aa_disarm_undispellable or class({})
local mod = modifier_aa_disarm_undispellable

function mod:IsHidden()      return false end
function mod:IsDebuff()      return true  end
function mod:IsPurgable()    return false end
function mod:RemoveOnDeath() return true  end

function mod:GetTexture()
	local ability = self:GetAbility()
	return ability and not ability:IsNull() and ability:GetAbilityTextureName() or "invoker_deafening_blast"
end

function mod:GetEffectName()       return "particles/units/heroes/hero_invoker/invoker_deafening_blast_disarm_debuff.vpcf" end
function mod:GetEffectAttachType() return PATTACH_OVERHEAD_FOLLOW end

function mod:CheckState()
	return { [MODIFIER_STATE_DISARMED] = true }
end
