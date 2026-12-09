-- Заморозка карты после победы (lib/match/match_over.lua): юнит стоит, не действует,
-- не получает урона. Снимается, когда игроки выбрали "Продолжить".

modifier_aa_match_freeze = modifier_aa_match_freeze or class({})
local mod = modifier_aa_match_freeze

function mod:IsHidden()      return true  end
function mod:IsPurgable()    return false end
function mod:RemoveOnDeath() return false end
function mod:GetAttributes() return MODIFIER_ATTRIBUTE_PERMANENT + MODIFIER_ATTRIBUTE_IGNORE_INVULNERABLE end

function mod:CheckState()
	return {
		[MODIFIER_STATE_STUNNED]      = true,
		[MODIFIER_STATE_FROZEN]       = true,
		[MODIFIER_STATE_INVULNERABLE] = true,
		[MODIFIER_STATE_NO_HEALTH_BAR] = true,
	}
end
