-- Заряды Unknown Amulet (2026-11-29). Вынесено из items/item_unknown_amulet.lua:
-- ScriptFile предмета движок исполняет в своей области видимости, функции оттуда
-- не попадали в _G - руна мудрости (addon_game_mode) видела UnknownAmuletAddCharges == nil
-- и молча ничего не начисляла. Через require модуль грузится в общий _G.
-- Заряды хранятся на герое (modifier_item_unknown_amulet_charges), предмет их только зеркалит.
-- Чей заряд: только настоящий герой; иллюзии читают заряды с копии предмета, как раньше.
local CHARGES_MOD = "modifier_item_unknown_amulet_charges"
local function AmuletChargeHolder(unit)
    if not unit or unit:IsNull() then return nil end
    if not unit.IsRealHero or not unit:IsRealHero() then return nil end
    if unit:IsIllusion() or (unit.IsTempestDouble and unit:IsTempestDouble()) then return nil end
    return unit
end

-- гарантирует модификатор зарядов на герое; возвращает его
_G.UnknownAmuletEnsureCharges = function(hero)
    hero = AmuletChargeHolder(hero)
    if not hero then return nil end
    local mod = hero:FindModifierByName(CHARGES_MOD)
    if not mod then
        mod = hero:AddNewModifier(hero, nil, CHARGES_MOD, {})
    end
    return mod
end

-- переписывает заряды всех амулетов в инвентаре/рюкзаке/стеше/нейтральном слоте героя
_G.UnknownAmuletSyncItems = function(hero)
    if not hero or hero:IsNull() then return end
    local mod = hero:FindModifierByName(CHARGES_MOD)
    if not mod then return end
    local c = mod:GetStackCount()
    for i = 0, 20 do
        local item = hero:GetItemInSlot(i)
        if item and item:GetName() == "item_unknown_amulet" and item:GetCurrentCharges() ~= c then
            item:SetCurrentCharges(c)
        end
    end
end

_G.UnknownAmuletAddCharges = function(hero, amount)
    local mod = UnknownAmuletEnsureCharges(hero)
    if not mod then return end
    mod:SetStackCount(math.max(0, mod:GetStackCount() + amount))
    UnknownAmuletSyncItems(hero)
end

