if not IsServer() then return end

--[[
	Медведь Лон Друида получает системы героя (Discord 2026-11-28, плейтест 2026-11-29):
	  * нейтралка: у медведя СВОЙ выбор артефакта и чары (madstone_system).
	    Разряд тот же, что у друида; один оплаченный крафт = выбор и себе, и
	    медведю: скрафтил одному - второму следующий крафт разряда даром.
	    Меню - то же (madstone_craft.js), данные медведя в "<playerID>_bear",
	    оно открывается, когда выбран медведь;
	  * аганим медведя - heroes/lone_druid/lone_druid_spirit_bear_summon_druid_aa.lua
	    (как в 7.42: свой Aghanim's Scepter в инвентаре медведя), здесь только
	    следим, чтобы у медведя был его модификатор;
	  * Refresher: друид или медведь жмёт Refresher Orb/Shard - откатываются и
	    предметы второго (кроме того, что Refresher и в доте не откатывает);
	  * дуэль: GetBears - кого везти на арену и чьи кулдауны сбросить
	    (lib/duel/duel_lib.lua, lib/duel/duel_controller.lua);
	  * сплэш по крипам - modifier_aa_hero_farm (тут только гарантия, что он висит).

	Владелец медведя ищется по playerID: GetOwner у медведя ненадёжен (раньше
	из-за него медведь не ехал на дуэль и не сплэшил).
]]

require('lib/timers')
require('lib/combat/summon_utils')

LoneDruidBear = LoneDruidBear or {}

local HERO_NAME = "npc_dota_hero_lone_druid"
local BEAR_CLASS = "npc_dota_lone_druid_bear"
local FARM_MOD = "modifier_aa_hero_farm"
local SCEPTER_ABILITY = "lone_druid_spirit_bear_summon_druid_aa"
local SCEPTER_BEAR_MOD = "modifier_lone_druid_summon_druid_aa_bear"

local SLOT_ITEM        = DOTA_ITEM_NEUTRAL_ACTIVE_SLOT or 16
local SLOT_ENHANCEMENT = DOTA_ITEM_NEUTRAL_PASSIVE_SLOT or 17

-- 1.11g: свой крафт медведя выключен - медведь носит копию артефакта друида,
-- чара друида действует на медведя модификатором (слот чары у медведя не работал,
-- а движок перетирал его отдельно скрафченный артефакт)
BEAR_OWN_CRAFT = false
local ENH_MOD = "modifier_item_aa_enhancement"

-- ключ счётчика Enchanter's Bauble медведя (у героя ключ - playerID)
local BAUBLE_KEY_OFFSET = 1000

local REFRESHERS = {
	item_refresher = true,
	item_refresher_shard = true,
}

-- что Refresher и в доте не откатывает (подстрока имени - ловит и наши уровни)
local NOT_REFRESHABLE = {
	"refresher", "aeon_disk", "arcane_boots", "midas",
	"helm_of_the_dominator", "helm_of_the_overlord",
}

function LoneDruidBear:IsBear(unit)
	return unit and not unit:IsNull() and unit.GetUnitName
		and string.find(unit:GetUnitName() or "", "npc_dota_lone_druid_bear", 1, true) == 1
end

-- друид-владелец медведя: по playerID, GetOwner - запасной путь
function LoneDruidBear:GetOwnerHero(bear)
	if not bear or bear:IsNull() then return nil end

	local pid = bear:GetPlayerOwnerID()

	if pid and pid >= 0 and PlayerResource:IsValidPlayerID(pid) then
		local hero = PlayerResource:GetSelectedHeroEntity(pid)
		if hero and not hero:IsNull() and not self:IsBear(hero) then return hero end
	end

	local hero = SummonUtils and SummonUtils:GetOwnerHero(bear)

	if hero and not hero:IsNull() and hero ~= bear and not self:IsBear(hero) then return hero end

	return nil
end

-- медведь игрока, запомненный при спавне (npc_spawned): без поиска по карте
function LoneDruidBear:CachedBear(pid)
	local bear = self.bears and pid and self.bears[pid]
	if bear and not bear:IsNull() then return bear end
	if self.bears and pid then self.bears[pid] = nil end
	return nil
end

-- медведи друида, в том числе мёртвые (сущность медведя живёт между призывами)
function LoneDruidBear:GetBears(hero)
	local res = {}
	if not hero or hero:IsNull() then return res end
	local pid = hero:GetPlayerOwnerID()
	local cached = self:CachedBear(pid)
	if cached then return { cached } end
	for _, bear in ipairs(Entities:FindAllByClassname(BEAR_CLASS)) do
		if self:IsBear(bear) and not bear:IsIllusion()
			and (bear:GetPlayerOwnerID() == pid or self:GetOwnerHero(bear) == hero) then
			table.insert(res, bear)
		end
	end
	-- запасной поиск по имени юнита, если класс сущности другой
	if #res == 0 then
		local units = FindUnitsInRadius(hero:GetTeamNumber(), Vector(0, 0, 0), nil, FIND_UNITS_EVERYWHERE,
			DOTA_UNIT_TARGET_TEAM_FRIENDLY, DOTA_UNIT_TARGET_ALL,
			DOTA_UNIT_TARGET_FLAG_INVULNERABLE + DOTA_UNIT_TARGET_FLAG_OUT_OF_WORLD + DOTA_UNIT_TARGET_FLAG_DEAD,
			FIND_ANY_ORDER, false)
		for _, bear in ipairs(units) do
			if self:IsBear(bear) and not bear:IsIllusion() and bear:GetPlayerOwnerID() == pid then
				table.insert(res, bear)
			end
		end
	end
	if res[1] and self.bears and pid and pid >= 0 then self.bears[pid] = res[1] end
	return res
end

-- медведь ещё не изучен - искать его по всей карте (запасной поиск в GetBears) незачем
function LoneDruidBear:BearLearned(hero)
	local ab = hero:FindAbilityByName("lone_druid_spirit_bear")
	return not ab or ab:GetLevel() > 0
end

function LoneDruidBear:GetBearByPlayer(playerID)
	local hero = PlayerResource:GetSelectedHeroEntity(playerID)
	if not hero or hero:IsNull() or hero:GetUnitName() ~= HERO_NAME then return nil end
	return self:GetBears(hero)[1]
end

--------------------------------------------------------------------------------
-- Нейтралка медведя: своё предложение крафта

-- цена для медведя: бесплатный выбор после крафта друида, иначе как у друида
function LoneDruidBear:_Cost(playerID, tier)
	if self.bearFree[playerID] == tier then return 0 end
	return MadstoneSystem:GetRawCraftCost(playerID, tier)
end

-- друид скрафтил за безумруды - медведю выбор даром (зовёт madstone_system)
function LoneDruidBear:GrantBearCraft(playerID, tier)
	if not self:GetBearByPlayer(playerID) then return end
	self.bearFree[playerID] = tier
	self.bearOffers[playerID] = nil
end

function LoneDruidBear:_TryMakeOffer(playerID, bear)
	local MS = MadstoneSystem
	local tier = MS:GetAllowedTier()

	if tier <= 0 or MS:GetMadstones(playerID) < self:_Cost(playerID, tier) then
		self.bearOffers[playerID] = nil
		return
	end

	local offer = self.bearOffers[playerID]
	if offer and offer.tier == tier then return end

	local itemCount = MS.itemOptionsOverride or 0
	local enhCount  = MS.enhOptionsOverride or 0
	if itemCount <= 0 then itemCount = MS.itemOptions[tier] or 4 end
	if enhCount  <= 0 then enhCount  = MS.enhOptions[tier] or 4 end

	local ownedItem = bear:GetItemInSlot(SLOT_ITEM)
	local ownedEnh  = bear:GetItemInSlot(SLOT_ENHANCEMENT)
	local ownedItemName = ownedItem and ownedItem:GetAbilityName() or nil
	local ownedEnhName  = ownedEnh and ownedEnh:GetAbilityName() or nil
	local ownedEnhLevel = ownedEnh and ownedEnh:GetLevel() or 1

	if ownedEnhName then
		ownedEnhLevel = MS:_GetEnhancementLevel(tier, ownedEnhName) or ownedEnhLevel
	end

	local items = MS:_RollItems(tier, itemCount, ownedItemName)
	local enhancements = MS:_RollEnhancements(bear, tier, enhCount, ownedEnhName)

	if ownedItemName then table.insert(items, 1, ownedItemName) end
	if ownedEnhName then table.insert(enhancements, 1, { ownedEnhName, ownedEnhLevel }) end

	local itemPages = { [tier] = items }
	for t = 1, tier - 1 do
		itemPages[t] = MS:_AllItems(t)
	end

	local enhPages = { [tier] = enhancements }
	if tier == 5 then
		enhPages[4] = MS:_AllEnhancements(bear, 4)
	end

	self.bearOffers[playerID] = {
		tier = tier, items = items, enhancements = enhancements,
		itemPages = itemPages, enhPages = enhPages,
		ownedItem = ownedItemName, ownedEnh = ownedEnhName,
	}
end

-- зовётся из MadstoneSystem:_Push после данных героя
function LoneDruidBear:PushBear(playerID)
	local key = tostring(playerID) .. "_bear"
	-- 1.11g: своего крафта у медведя нет (как в доте - копия нейтралки друида,
	-- см. SyncNeutral), меню медведя всегда закрыто
	local bear = BEAR_OWN_CRAFT and self:GetBearByPlayer(playerID) or nil

	if not bear then
		if self.pushedBear[playerID] then
			self.pushedBear[playerID] = nil
			CustomNetTables:SetTableValue("madstone_progress", key, { bear_ent = -1 })
		end
		return
	end

	local MS = MadstoneSystem
	local tier = MS:GetAllowedTier()

	self:_TryMakeOffer(playerID, bear)

	local offer = self.bearOffers[playerID]
	local cost = tier > 0 and self:_Cost(playerID, tier) or 0

	local data = {
		bear_ent     = bear:entindex(),
		madstones    = MS:GetMadstones(playerID),
		tier         = tier,
		cost         = cost,
		first_cost   = tier > 0 and MS:GetCraftCost(tier) or 0,
		reroll_cost  = tier > 0 and MS:GetRerollCost(tier) or 0,
		reroll       = (tier > 0 and MS:IsReroll(playerID, tier)) and 1 or 0,
		free         = (tier > 0 and self.bearFree[playerID] == tier) and 1 or 0,
		can_craft    = offer and 1 or 0,
		items        = offer and table.concat(offer.items, "|") or "",
		enhancements = offer and MS:_EncodeEnhancements(offer.enhancements) or "",
		owned_item   = offer and offer.ownedItem or "",
		owned_enh    = offer and offer.ownedEnh or "",
		duels        = MS.duelsFinished,
	}

	if offer then
		local itemTiers, enhTiers = {}, {}
		for t, list in pairs(offer.itemPages) do
			table.insert(itemTiers, t)
			data["items_" .. t] = table.concat(list, "|")
		end
		for t, list in pairs(offer.enhPages) do
			table.insert(enhTiers, t)
			data["enhancements_" .. t] = MS:_EncodeEnhancements(list)
		end
		table.sort(itemTiers)
		table.sort(enhTiers)
		data.item_pages = table.concat(itemTiers, "|")
		data.enh_pages  = table.concat(enhTiers, "|")
	end

	self.pushedBear[playerID] = true
	CustomNetTables:SetTableValue("madstone_progress", key, data)
end

-- клиент выбрал артефакт и чару для медведя (event.bear == 1)
function LoneDruidBear:OnBearCraft(event)
	if not BEAR_OWN_CRAFT then return end
	local MS = MadstoneSystem
	local playerID = event.PlayerID
	local bear = self:GetBearByPlayer(playerID)
	if not bear then return end

	local offer = self.bearOffers[playerID]
	local tier = MS:GetAllowedTier()
	if not offer then return end
	if offer.tier ~= tier then
		self.bearOffers[playerID] = nil
		return
	end

	local free = self.bearFree[playerID] == tier
	local cost = self:_Cost(playerID, tier)
	if MS:GetMadstones(playerID) < cost then return end

	local wantedItem = tostring(event.item or "")
	local wantedEnh  = tostring(event.enhancement or "")
	local itemTier = tonumber(event.item_tier) or tier
	local enhTier  = tonumber(event.enh_tier) or tier

	local itemOk = false
	for _, name in pairs(offer.itemPages[itemTier] or {}) do
		if name == wantedItem then itemOk = true break end
	end

	local enhLevel = nil
	for _, entry in pairs(offer.enhPages[enhTier] or {}) do
		if entry[1] == wantedEnh then enhLevel = entry[2] break end
	end

	if not itemOk then return end
	if #offer.enhancements > 0 and not enhLevel then return end

	self.bearOffers[playerID] = nil

	if free then
		self.bearFree[playerID] = nil
	else
		-- медведь скрафтил за безумруды: это и крафт друида на разряде,
		-- и друиду следующий выбор даром
		if EndGameStats then EndGameStats:OnMadstoneCraft(playerID, cost, MS:IsReroll(playerID, tier)) end
		MS.madstones[playerID] = MS:GetMadstones(playerID) - cost
		MS.craftedTier[playerID] = tier
		MS.freeCrafts = MS.freeCrafts or {}
		MS.freeCrafts[playerID] = tier
		MS.offers[playerID] = nil
	end

	local potency = wantedItem ~= "item_dormant_curio" and MS:_GetCurioPotency(bear) or 0

	MS:_EquipNeutral(bear, wantedItem, nil, SLOT_ITEM)

	if potency > 0 then MS:_ApplyCurio(bear, potency) end

	if enhLevel then
		MS:_EquipNeutral(bear, wantedEnh, enhLevel, SLOT_ENHANCEMENT)
	end

	MS:_UpdateBauble(bear, playerID + BAUBLE_KEY_OFFSET, wantedItem)

	MS:_TryMakeOffer(playerID)
	MS:_Push(playerID)
end

--------------------------------------------------------------------------------
-- Refresher

local function IsRefreshable(name)
	for _, part in ipairs(NOT_REFRESHABLE) do
		if string.find(name, part, 1, true) then return false end
	end
	return true
end

function LoneDruidBear:RefreshItems(unit)
	for i = 0, 16 do
		local item = unit:GetItemInSlot(i)
		if item and not item:IsNull() and IsRefreshable(item:GetAbilityName()) then
			item:EndCooldown()
		end
	end
end

function LoneDruidBear:OnAbilityUsed(event)
	if not REFRESHERS[event.abilityname or ""] then return end
	local caster = event.caster_entindex and EntIndexToHScript(event.caster_entindex)
	if not caster or caster:IsNull() then return end

	if self:IsBear(caster) then
		local hero = self:GetOwnerHero(caster)
		if hero and not hero:IsNull() and hero:GetUnitName() == HERO_NAME then
			self:RefreshItems(hero)
		end
	elseif caster.GetUnitName and caster:GetUnitName() == HERO_NAME and caster:IsRealHero() then
		for _, bear in ipairs(self:GetBears(caster)) do
			self:RefreshItems(bear)
		end
	end
end

--------------------------------------------------------------------------------
-- модификаторы медведя: сплэш по крипам и аганим

function LoneDruidBear:EnsureModifiers(bear)
	if not bear or bear:IsNull() then return end

	if not bear:HasModifier(FARM_MOD) then
		bear:AddNewModifier(bear, nil, FARM_MOD, {})
	end

	local ab = bear:FindAbilityByName(SCEPTER_ABILITY)
	if ab and not bear:HasModifier(SCEPTER_BEAR_MOD) then
		bear:AddNewModifier(bear, ab, SCEPTER_BEAR_MOD, {})
	end
end

--------------------------------------------------------------------------------

-- 1.11f: нейтралка и чара медведя не слетают при его смерти/левелапе.
-- Раз в SNAPSHOT_INTERVAL с (и в момент смерти медведя) запоминаем, что надето
-- в нейтральных слотах; новому медведю (возрождение, новый уровень) возвращаем то, чего у него нет.
-- merge = true: только дописать найденное, пустые слоты не затирают снимок (смерть).
local SNAPSHOT_INTERVAL = 4

function LoneDruidBear:SnapshotGear(bear, merge)
	local pid = bear:GetPlayerOwnerID()
	if not pid or pid < 0 or (not merge and not bear:IsAlive()) then return end
	self.bearGear = self.bearGear or {}
	local gear = merge and (self.bearGear[pid] or {}) or {}
	for _, slot in ipairs({ SLOT_ITEM, SLOT_ENHANCEMENT }) do
		local item = bear:GetItemInSlot(slot)
		if item and not item:IsNull() then
			gear[slot] = { name = item:GetAbilityName(), level = item:GetLevel() }
		end
	end
	self.bearGear[pid] = gear
end

function LoneDruidBear:RestoreGear(bear)
	local pid = bear:GetPlayerOwnerID()
	local gear = self.bearGear and pid and self.bearGear[pid]
	if not gear or not MadstoneSystem then return end
	for _, slot in ipairs({ SLOT_ITEM, SLOT_ENHANCEMENT }) do
		local want = gear[slot]
		local have = bear:GetItemInSlot(slot)
		if want and not have then
			MadstoneSystem:_EquipNeutral(bear, want.name, slot == SLOT_ENHANCEMENT and want.level or nil, slot)
		end
	end
end

-- копия нейтралки друида на медведе: артефакт - предметом в его слот (свой кулдаун),
-- чара - модификатором с предмета друида (числа берутся с чары друида)
function LoneDruidBear:SyncNeutral(bear, hero)
	if not bear or bear:IsNull() or not hero or hero:IsNull() or not MadstoneSystem then return end

	local heroItem = hero:GetItemInSlot(SLOT_ITEM)
	local bearItem = bear:GetItemInSlot(SLOT_ITEM)
	if heroItem and not heroItem:IsNull() then
		local name, level = heroItem:GetAbilityName(), heroItem:GetLevel()
		if not bearItem or bearItem:GetAbilityName() ~= name then
			MadstoneSystem:_EquipNeutral(bear, name, level, SLOT_ITEM)
		elseif bearItem:GetLevel() ~= level then
			bearItem:SetLevel(level)
		end
	elseif bearItem then
		bear:RemoveItem(bearItem)
	end

	-- старая чара в слоте медведя (от прежнего своего крафта) - убрать
	local oldEnh = bear:GetItemInSlot(SLOT_ENHANCEMENT)
	if oldEnh and not oldEnh:IsNull() then bear:RemoveItem(oldEnh) end

	local enh = hero:GetItemInSlot(SLOT_ENHANCEMENT)
	if enh and enh:IsNull() then enh = nil end
	local mod = bear.aa_enh_copy
	if mod and (mod:IsNull() or mod:GetAbility() ~= enh) then
		if not mod:IsNull() then mod:Destroy() end
		mod = nil
	end
	if not mod and enh then
		mod = bear:AddNewModifier(hero, enh, ENH_MOD, {})
	end
	bear.aa_enh_copy = mod
end

function LoneDruidBear:Init()
	if self.inited then return end
	self.inited = true
	self.heroes = {}
	self.bearOffers = {}
	self.bearFree = {}
	self.pushedBear = {}
	self.bears = {}

	ListenToGameEvent("npc_spawned", function(event)
		local unit = EntIndexToHScript(event.entindex)
		if not unit or unit:IsNull() or not unit.GetUnitName then return end
		if unit:GetUnitName() == HERO_NAME and unit:IsRealHero() and not unit:IsIllusion()
			and not (unit.IsTempestDouble and unit:IsTempestDouble()) then
			self.heroes[unit:entindex()] = unit
		elseif self:IsBear(unit) and not unit:IsIllusion() then
			local spawn_pid = unit:GetPlayerOwnerID()
			if spawn_pid and spawn_pid >= 0 then self.bears[spawn_pid] = unit end
			Timers:CreateTimer(0.1, function()
				if unit:IsNull() then return end
				local ok, err = pcall(function()
					self:EnsureModifiers(unit)
					local owner = self:GetOwnerHero(unit)
					if owner then self:SyncNeutral(unit, owner) end
					-- медведь появился - в меню крафта появилось и его предложение
					local pid = unit:GetPlayerOwnerID()
					if MadstoneSystem and MadstoneSystem.enabled and pid and pid >= 0 then
						MadstoneSystem:_Push(pid)
					end
				end)
				if not ok then print("[LoneDruidBear] " .. tostring(err)) end
			end)
		end
	end, nil)

	ListenToGameEvent("dota_player_used_ability", function(event)
		local ok, err = pcall(self.OnAbilityUsed, self, event)
		if not ok then print("[LoneDruidBear] " .. tostring(err)) end
	end, nil)

	-- смерть медведя: снимок нейтралки в тот же момент (без затирания пустыми слотами)
	ListenToGameEvent("entity_killed", function(event)
		local unit = event.entindex_killed and EntIndexToHScript(event.entindex_killed)
		if not unit or unit:IsNull() or not self:IsBear(unit) or unit:IsIllusion() then return end
		local ok, err = pcall(self.SnapshotGear, self, unit, true)
		if not ok then print("[LoneDruidBear] " .. tostring(err)) end
	end, nil)

	-- страховка: модификаторы медведя (могли слететь при смене героя и т.п.) и снимок
	-- нейтралки. Медведь берётся из кэша (npc_spawned), по карте не ищется.
	Timers:CreateTimer(SNAPSHOT_INTERVAL, function()
		for idx, hero in pairs(self.heroes) do
			if hero:IsNull() then
				self.heroes[idx] = nil
			elseif self:BearLearned(hero) then
				for _, bear in ipairs(self:GetBears(hero)) do
					local ok, err = pcall(self.EnsureModifiers, self, bear)
					if ok then ok, err = pcall(self.SyncNeutral, self, bear, hero) end
					if not ok then print("[LoneDruidBear] " .. tostring(err)) end
				end
			end
		end
		return SNAPSHOT_INTERVAL
	end)
end

LoneDruidBear:Init()
