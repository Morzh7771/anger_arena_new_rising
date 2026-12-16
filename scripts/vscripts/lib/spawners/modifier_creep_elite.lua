modifier_creep_elite = class({})

function modifier_creep_elite:DeclareFunctions()
	return {MODIFIER_PROPERTY_MODEL_SCALE}
end

function modifier_creep_elite:IsHidden()
	return true
end
function modifier_creep_elite:IsDebuff()
	return false
end
function modifier_creep_elite:RemoveOnDeath()
	return true
end
function modifier_creep_elite:IsPurgable()
	return false
end
function modifier_creep_elite:GetModifierModelScale()
	return 30
end
-- Старый вид элита (кровавая аура Spirit Vessel) убран: у элита теперь префикс со своим
-- цветом и эффектом (lib/spawners/elite_affixes.lua). Модификатор только увеличивает модель.
