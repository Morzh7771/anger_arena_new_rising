if not IsServer() then return end

-- Vengeful Spirit, Nether Swap (2026-12-19): ванильный барьер (= урону свапа) заменяем своим -
-- barrier_hp_pct % от суммы макс. ХП Венги и цели свапа. Барьер получают Венга и союзная цель,
-- как в доте; длительность - damage_reduction_duration.

LinkLuaModifier("modifier_nether_swap_barrier_aa", "modifiers/modifier_nether_swap_barrier_aa", LUA_MODIFIER_MOTION_NONE)

local VANILLA = "modifier_vengefulspirit_nether_swap_damage_reduction"

ListenToGameEvent("dota_player_used_ability", function(event)
	if event.abilityname ~= "vengefulspirit_nether_swap" then return end
	local caster = event.caster_entindex and EntIndexToHScript(event.caster_entindex)
	if not caster or caster:IsNull() then return end
	local ab = caster:FindAbilityByName("vengefulspirit_nether_swap")
	if not ab then return end
	local target = ab:GetCursorTarget()
	if not target or target:IsNull() then return end

	local pct = ab:GetSpecialValueFor("barrier_hp_pct")
	if pct <= 0 then return end
	local amount = (caster:GetMaxHealth() + target:GetMaxHealth()) * pct / 100
	local duration = ab:GetSpecialValueFor("damage_reduction_duration")

	-- ванильный модификатор вешается в том же кадре - ждём кадр и подменяем
	Timers:CreateTimer(FrameTime(), function()
		local units = { caster }
		if target:GetTeamNumber() == caster:GetTeamNumber() and target ~= caster then table.insert(units, target) end
		for _, u in ipairs(units) do
			if not u:IsNull() and u:IsAlive() then
				u:RemoveModifierByName(VANILLA)
				u:AddNewModifier(caster, ab, "modifier_nether_swap_barrier_aa", { duration = duration, amount = amount })
			end
		end
	end)
end, nil)
