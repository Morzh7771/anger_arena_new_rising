-- 1.11f: Fury Swipes по боссам наносит x0.5 (крипы и герои как раньше).
-- Висит на Ursa (вешает lib/economy/hero_farm.lua). Движок считает бонус Fury Swipes сам,
-- мы отнимаем половину: стаки на цели x damage_per_stack (+1 стак за этот удар).
require("lib/combat/attack_proc_bonus")
modifier_aa_ursa_boss_swipes = class({})

local BOSS_MULT = 0.5

function modifier_aa_ursa_boss_swipes:IsHidden() return true end
function modifier_aa_ursa_boss_swipes:IsPurgable() return false end
function modifier_aa_ursa_boss_swipes:RemoveOnDeath() return false end

function modifier_aa_ursa_boss_swipes:DeclareFunctions()
	return { MODIFIER_PROPERTY_PROCATTACK_BONUS_DAMAGE_PHYSICAL }
end

function modifier_aa_ursa_boss_swipes:GetModifierProcAttack_BonusDamage_Physical(params)
	if not IsServer() then return 0 end
	local target = params.target
	if not target or target:IsNull() then return 0 end
	local parent = self:GetParent()
	if parent:PassivesDisabled() then return 0 end
	local ab = parent:FindAbilityByName("ursa_fury_swipes")
	if not ab or ab:GetLevel() < 1 then return 0 end
	local stacks = target:GetModifierStackCount("modifier_ursa_fury_swipes_damage_increase", parent)
	local bonus = (stacks + 1) * ab:GetSpecialValueFor("damage_per_stack")
	local is_boss = target.IsAngelArenaBoss and true or false
	-- итоговый бонус по основной цели - для клива (lib/combat/attack_proc_bonus.lua)
	AttackProcBonus:Record(parent, target, is_boss and bonus * BOSS_MULT or bonus)
	if not is_boss then return 0 end
	return -bonus * (1 - BOSS_MULT)
end
