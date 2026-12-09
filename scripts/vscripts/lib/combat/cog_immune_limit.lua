if not IsServer() then return end

-- Clockwerk: талант special_bonus_unique_clockwerk_6 (иммунитет к дебаффам в Power Cogs)
-- действует только первые debuff_immune_max_time сек после каста когов (1.11f).
-- Ванильный модификатор modifier_rattletrap_cog_immune снимаем по таймеру до конца когов.

ListenToGameEvent("dota_player_used_ability", function(event)
	if event.abilityname ~= "rattletrap_power_cogs" then return end
	local caster = event.caster_entindex and EntIndexToHScript(event.caster_entindex)
	if not caster or caster:IsNull() then return end
	local ab = caster:FindAbilityByName("rattletrap_power_cogs")
	if not ab then return end
	local limit = ab:GetSpecialValueFor("debuff_immune_max_time")
	local stop = GameRules:GetGameTime() + ab:GetSpecialValueFor("duration") + 0.5
	if limit <= 0 then return end
	Timers:CreateTimer(limit, function()
		if caster:IsNull() or GameRules:GetGameTime() > stop then return end
		caster:RemoveModifierByName("modifier_rattletrap_cog_immune")
		return 0.1
	end)
end, nil)
