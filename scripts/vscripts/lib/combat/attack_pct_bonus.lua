if not IsServer() then return end

-- Вешает modifier_aa_attack_pct_bonus (доп. урон проков от урона атаки, 1.11f)
-- на героев из списка. Модификатор линкуется в addon_init.lua.

local HEROES = {
	npc_dota_hero_sniper = true,
}

ListenToGameEvent("npc_spawned", function(event)
	local unit = EntIndexToHScript(event.entindex)
	-- лаги 1.11f: событие на каждый спавн - таймер только нужным героям
	if not unit or unit:IsNull() or not HEROES[unit:GetUnitName()] then return end
	Timers:CreateTimer(FrameTime(), function()
		if not unit or unit:IsNull() or not unit.IsRealHero or not unit:IsRealHero() then return end
		if unit:HasModifier("modifier_aa_attack_pct_bonus") then return end
		unit:AddNewModifier(unit, nil, "modifier_aa_attack_pct_bonus", {})
	end)
end, nil)

-- Phantom Assassin: Phantom Strike -> % ловкости на время баффа
ListenToGameEvent("dota_player_used_ability", function(event)
	if event.abilityname ~= "phantom_assassin_phantom_strike" then return end
	local caster = event.caster_entindex and EntIndexToHScript(event.caster_entindex)
	if not caster or caster:IsNull() then return end
	local ab = caster:FindAbilityByName("phantom_assassin_phantom_strike")
	if not ab then return end
	caster:RemoveModifierByName("modifier_aa_phantom_strike_agi") -- новый каст: бонус от текущей ловкости без старого
	caster:AddNewModifier(caster, ab, "modifier_aa_phantom_strike_agi", { duration = ab:GetSpecialValueFor("duration") + 0.2 })
end, nil)

-- Legion Commander: modifier_aa_duel_wins сам следит за победами в Duel
ListenToGameEvent("npc_spawned", function(event)
	local unit = EntIndexToHScript(event.entindex)
	if not unit or unit:IsNull() or unit:GetUnitName() ~= "npc_dota_hero_legion_commander" then return end
	Timers:CreateTimer(FrameTime(), function()
		if not unit or unit:IsNull() or not unit.IsRealHero or not unit:IsRealHero() then return end
		if unit:HasModifier("modifier_aa_duel_wins") then return end
		unit:AddNewModifier(unit, unit:FindAbilityByName("legion_commander_duel"), "modifier_aa_duel_wins", {})
	end)
end, nil)

-- Largo: урон/хил песен от силы перенесён в stat_scaling_config.lua (2026-12-19)

-- 1.11f: Slardar, Corrosive Haze дополнительно снижает броню цели на armor_reduction_pct %
-- от её брони. Ванильный дебафф цели не отдаёт - после каста ищем юнитов с хейзом этого
-- Слардара и вешаем/обновляем свой modifier_aa_slardar_haze_pct (живёт, пока висит хейз).
ListenToGameEvent("dota_player_used_ability", function(event)
	if event.abilityname ~= "slardar_amplify_damage" then return end
	local caster = event.caster_entindex and EntIndexToHScript(event.caster_entindex)
	if not caster or caster:IsNull() then return end
	local ab = caster:FindAbilityByName("slardar_amplify_damage")
	if not ab or ab:GetSpecialValueFor("armor_reduction_pct") <= 0 then return end
	Timers:CreateTimer(0.1, function()
		if caster:IsNull() or ab:IsNull() then return end
		local units = FindUnitsInRadius(caster:GetTeamNumber(), caster:GetAbsOrigin(), nil, 3000,
			DOTA_UNIT_TARGET_TEAM_ENEMY, DOTA_UNIT_TARGET_ALL, DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES + DOTA_UNIT_TARGET_FLAG_INVULNERABLE + DOTA_UNIT_TARGET_FLAG_OUT_OF_WORLD, FIND_ANY_ORDER, false)
		for _, u in pairs(units) do
			for _, m in pairs(u:FindAllModifiersByName("modifier_slardar_amplify_damage")) do
				if m:GetCaster() == caster then
					u:AddNewModifier(caster, ab, "modifier_aa_slardar_haze_pct", {})
					break
				end
			end
		end
	end)
end, nil)

-- Lich Ice Spire: здоровье делениями (20 + 1 за 2000 маны Лича, удар героя -2)
ListenToGameEvent("npc_spawned", function(event)
	local unit = EntIndexToHScript(event.entindex)
	if not unit or unit:IsNull() or unit:GetUnitName() ~= "npc_dota_lich_ice_spire" then return end
	Timers:CreateTimer(FrameTime(), function()
		if not unit or unit:IsNull() or not unit:IsAlive() then return end
		if unit:HasModifier("modifier_aa_lich_ice_spire") then return end
		unit:AddNewModifier(unit:GetOwner() or unit, nil, "modifier_aa_lich_ice_spire", {})
	end)
end, nil)
