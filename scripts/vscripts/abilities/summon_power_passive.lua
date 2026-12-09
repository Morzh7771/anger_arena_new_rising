-- Пассивка суммонов "Summon Power": вешает бафф от характеристик хозяина
-- (modifiers/modifier_summon_power.lua), в тултипе - коэффициенты.
-- Прописана в heroes/*/unit.txt; прочим суммонам её выдаёт lib/combat/summon_power.lua
-- уже после баффа - тогда второй бафф не нужен.

summon_power_passive = class({})

function summon_power_passive:GetIntrinsicModifierName()
	local caster = self:GetCaster()

	if caster and caster.HasModifier and caster:HasModifier("modifier_summon_power") then return nil end

	return "modifier_summon_power"
end

-- юниты получают способности нулевого уровня, тогда иконка серая
function summon_power_passive:Spawn()
	if IsServer() and self:GetLevel() == 0 then self:SetLevel(1) end
end
