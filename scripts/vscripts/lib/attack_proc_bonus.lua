-- Бонус урона атаки, который движок наносит через ProcAttack_BonusDamage_Physical
-- (Fury Swipes и т.п.). В params.original_damage события OnAttackLanded он
-- не входит, поэтому клив-предметы (Battle Fury, Trisula) его теряли.
--
-- Источник прока в момент прока пишет итоговый бонус по основной цели:
--   AttackProcBonus:Record(attacker, target, value)
-- Клив в OnAttackLanded забирает его (запись живёт 0.05 с, на этот удар):
--   local bonus = AttackProcBonus:Take(attacker, target)
-- Если записи нет (у юнита нет модификатора-записи), считаем по известным
-- способностям напрямую (FALLBACKS).
--
-- Добавить новый прок: в его ProcAttack-хуке вызвать Record (или дописать
-- функцию в FALLBACKS). Урон, уже входящий в original_damage (бонус к атаке,
-- криты), сюда не писать - будет задвоение.

AttackProcBonus = AttackProcBonus or {}

local FALLBACKS = {
	-- Fury Swipes: стаки на цели (к моменту OnAttackLanded этот удар уже добавил свой) x урон за стак
	function(attacker, target)
		local ab = attacker:FindAbilityByName("ursa_fury_swipes")
		if not ab or ab:GetLevel() < 1 or attacker:PassivesDisabled() then return 0 end
		local stacks = target:GetModifierStackCount("modifier_ursa_fury_swipes_damage_increase", attacker)
		local bonus = stacks * ab:GetSpecialValueFor("damage_per_stack")
		if target.IsAngelArenaBoss and attacker:HasModifier("modifier_aa_ursa_boss_swipes") then
			bonus = bonus * 0.5
		end
		return bonus
	end,
}

function AttackProcBonus:Record(attacker, target, value)
	if not attacker or not target then return end
	attacker._aa_proc_bonus = { target = target, value = value, t = GameRules:GetGameTime() }
end

function AttackProcBonus:Take(attacker, target)
	if not attacker or not target or target:IsNull() then return 0 end
	local rec = attacker._aa_proc_bonus
	if rec then
		-- не стираем: на одном ударе могут сработать два клив-предмета (Battle Fury + Trisula)
		if rec.target == target and GameRules:GetGameTime() - rec.t <= 0.05 then
			return math.max(0, rec.value)
		end
	end
	local sum = 0
	for _, fn in ipairs(FALLBACKS) do
		sum = sum + fn(attacker, target)
	end
	return math.max(0, sum)
end
