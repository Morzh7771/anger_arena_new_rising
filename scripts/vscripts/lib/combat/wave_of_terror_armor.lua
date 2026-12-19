if not IsServer() then return end

-- Vengeful Spirit, Wave of Terror (2026-12-19): талант 20 уровня (кража урона/брони) добавляет
-- снижение брони в % от брони цели (armor_reduction_pct). Ванильный дебафф снимает константу,
-- поэтому вешаем свой модификатор рядом с ванильным, на ту же длительность.
-- Зовётся из единственного SetModifierGainedFilter (lib/cosmetics/events_fx.lua).

LinkLuaModifier("modifier_wave_of_terror_armor_pct_aa", "modifiers/modifier_wave_of_terror_armor_pct_aa", LUA_MODIFIER_MOTION_NONE)

function AAWaveOfTerrorOnModifierGained(keys)
	if keys.name_const ~= "modifier_vengefulspirit_wave_of_terror" then return end
	local parent = keys.entindex_parent_const and EntIndexToHScript(keys.entindex_parent_const)
	local caster = keys.entindex_caster_const and EntIndexToHScript(keys.entindex_caster_const)
	local ability = keys.entindex_ability_const and EntIndexToHScript(keys.entindex_ability_const)
	if not parent or parent:IsNull() or not caster or caster:IsNull() then return end
	if not ability or ability:IsNull() then
		ability = caster.FindAbilityByName and caster:FindAbilityByName("vengefulspirit_wave_of_terror")
	end
	if not ability then return end
	local pct = ability:GetSpecialValueFor("armor_reduction_pct")
	if pct <= 0 then return end
	local duration = tonumber(keys.duration) or ability:GetSpecialValueFor("AbilityDuration")
	if not duration or duration <= 0 then duration = ability:GetDuration() end
	-- фильтр зовётся до появления ванильного модификатора: вешаем в следующем кадре
	Timers:CreateTimer(FrameTime(), function()
		if parent:IsNull() or not parent:IsAlive() or caster:IsNull() or ability:IsNull() then return end
		parent:AddNewModifier(caster, ability, "modifier_wave_of_terror_armor_pct_aa", { duration = duration, pct = pct })
	end)
end
