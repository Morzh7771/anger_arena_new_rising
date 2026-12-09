if not IsServer() then return end

-- Пассивка Manta Style (1.11f): при появлении иллюзии ищем её хозяина-героя;
-- если у него в основном инвентаре есть Manta Style любого уровня - вешаем
-- modifier_item_manta_illusion_aa (числа из KV предмета). Иллюзии любого
-- источника (Manta, Phantom Lancer, Naga, руна и т.п.), без стака.

MantaIllusions = MantaIllusions or {}

local MANTAS = { item_manta = true, item_manta_2 = true, item_manta_3 = true }
local MODIFIER = "modifier_item_manta_illusion_aa"

local function FindOwnerHero(unit)
	local owner = unit:GetPlayerOwner()
	local hero = owner and owner:GetAssignedHero()
	if hero and not hero:IsNull() then return hero end

	local o = unit:GetOwnerEntity()
	if o and not o:IsNull() and o.IsRealHero and o:IsRealHero() then return o end
	return nil
end

local function FindManta(hero)
	for slot = DOTA_ITEM_SLOT_1, DOTA_ITEM_SLOT_6 do
		local item = hero:GetItemInSlot(slot)
		if item and MANTAS[item:GetAbilityName()] then return item end
	end
	return nil
end

function MantaIllusions:TryApply(unit)
	if not unit or unit:IsNull() or not unit:IsAlive() then return true end
	if not unit:IsIllusion() or unit:HasModifier(MODIFIER) then return true end

	local hero = FindOwnerHero(unit)
	if not hero then return false end

	local manta = FindManta(hero)
	if not manta then return true end

	unit:AddNewModifier(hero, nil, MODIFIER, {
		damage = manta:GetSpecialValueFor("illusion_bonus_damage"),
		reduction = manta:GetSpecialValueFor("illusion_damage_reduction"),
	})
	return true
end

if not MantaIllusions.listening then
	MantaIllusions.listening = true

	ListenToGameEvent("npc_spawned", function(event)
		local unit = event.entindex and EntIndexToHScript(event.entindex)
		if not unit or unit:IsNull() or not unit.IsIllusion then return end
		-- лаги 1.11f: событие приходит на каждый спавн (крипы лагерей, суммоны) - таймер
		-- заводим только героям: иллюзии Manta/PL/руны - это герои
		if not unit.IsHero or not unit:IsHero() or unit:GetTeamNumber() == DOTA_TEAM_NEUTRALS then return end

		-- флаг иллюзии и хозяин выставляются после спавна: проверяем кадром позже
		local tries = 0
		Timers:CreateTimer(FrameTime(), function()
			local ok, done = pcall(MantaIllusions.TryApply, MantaIllusions, unit)
			if not ok then print("[MantaIllusions] " .. tostring(done)) return nil end
			if done then return nil end
			tries = tries + 1
			if tries >= 5 then return nil end
			return FrameTime()
		end)
	end, nil)
end
