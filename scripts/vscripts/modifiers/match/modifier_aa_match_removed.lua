-- Герой ушедшего игрока после конца матча (lib/match/match_over.lua): убран с карты.
-- Не умирает (смерть пошла бы в статистику и килфид) - вне игры и не рисуется
-- (AddNoDraw ставит match_over). Вернулся игрок - модификатор снимают.

modifier_aa_match_removed = modifier_aa_match_removed or class({})
local mod = modifier_aa_match_removed

function mod:IsHidden()      return true  end
function mod:IsPurgable()    return false end
function mod:RemoveOnDeath() return false end
function mod:GetAttributes() return MODIFIER_ATTRIBUTE_PERMANENT + MODIFIER_ATTRIBUTE_IGNORE_INVULNERABLE end

function mod:CheckState()
	return {
		[MODIFIER_STATE_OUT_OF_GAME]       = true,
		[MODIFIER_STATE_INVULNERABLE]      = true,
		[MODIFIER_STATE_STUNNED]           = true,
		[MODIFIER_STATE_UNSELECTABLE]      = true,
		[MODIFIER_STATE_NOT_ON_MINIMAP]    = true,
		[MODIFIER_STATE_NO_HEALTH_BAR]     = true,
		[MODIFIER_STATE_NO_UNIT_COLLISION] = true,
	}
end
