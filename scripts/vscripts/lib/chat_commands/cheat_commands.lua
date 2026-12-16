--[[
Cheat lobby commands
 -spawnCreeps, -sc      	-- spawn creeps on map. 
 -enableCreepSpawn			-- enable creep spawning 
 -disableCreepSpawn			-- disable creep spawning 
 -is_cheats 				-- is cheats enabled 
 -addmod modifier_name 10 	-- adding modifier with name 'modifier_name' and duration '10'sec
 -remmod modifier_name		-- removing modifier with name 'modifier_name'
 -str 100					-- set base hero strength to 100
 -agi 100					-- set base hero agility to 100
 -int 100					-- set base hero intellect to 100 
 -cb 
 -perf                  -- счётчики нагрузки: крипы, лагеря, таймеры
 -wipeCreeps, -wc       -- убить всех крипов лагерей (A/B тест по фпс)
 -campsleep 0|1         -- вкл/выкл сон лагерей
 -endgame [radiant|dire] -- закончить игру сейчас (проверка финального экрана)
 -kl [r|d] 50            -- поставить команде счёт убийств (без r/d - своей команде)
 -aa_boss pudge [2]      -- тестовый босс перед героем (2 = как после 2 смертей), -aa_boss_clear, -aa_boss_list
 -aa_elite [имя|all]     -- элиты со всеми префиксами перед героем, -aa_elite_clear
 -bf                     -- снять с себя (и своих самонов) усталость после убийства боссов
 -alert <id>|all         -- показать себе плашку-алерт (lib/match/hud_alerts.lua), без id - список
]]

Commands = Commands or class({})

function Commands:is_cheats( player, arg )
	force_print("Cheats enable state is:", GameRules:IsCheatMode())
end 

------------------------------------------------------------------------------------------------------------

if not GameRules:IsCheatMode() then 
	return 
end 

require('lib/match/attentions')
require('lib/utils')
require('lib/combat/brood_webs')
require('lib/duel/duel_controller')
require("lib/spawners/creep_spawner")
require("lib/spawners/camp_sleep")
require('lib/boss/boss_spawner')

function Commands:ds(player, arg)
	DuelController:StartDuel()
end

function Commands:duel_start(player, arg)
	DuelController:StartDuel()
end

function Commands:de(player, arg)
	DuelController:StopDuel()
end
function Commands:duel_end(player, arg)
	DuelController:StopDuel()
end

function Commands:dt(player, arg)
	DuelController:ToggleDuel()
end

function Commands:duel_toggle(player, arg)
	DuelController:ToggleDuel()
end

function Commands:df( player, arg )
	local val = arg[1]

	if val == nil then
		val = not DuelController:GetFreezeTimer()
	else
		val = val == "1"
	end

	DuelController:SetFreezeTimer( val )
end

function Commands:duel_freeze( player, arg )
	local val = arg[1]

	if val == nil then
		val = not DuelController:GetFreezeTimer()
	else
		val = val == "1"
	end

	DuelController:SetFreezeTimer( val )
end

function Commands:dtime( player, arg )
	local time = arg[1]

	if not time then
		Attentions:SendChatMessage( "Time until duel event: " .. tostring(DuelController:GetTime()) )
	else
		DuelController:SetTime( tonumber(time) )
	end
end

function Commands:duel_time( player, arg )
	local time = arg[1]

	if not time then
		Attentions:SendChatMessage( "Time until duel event: " .. tostring(DuelController:GetTime()) )
	else
		DuelController:SetTime( tonumber(time) )
	end
end

function Commands:spawn_creeps( player, arg )
	CreepSpawner:SpawnCreeps() 
end

function Commands:sc( player, arg ) self:spawn_creeps( player, arg ); end 


function Commands:disable_creeps_spawn(player, arg)
	CreepSpawner:SetEnable(false) 
end 

function Commands:spawn_bosses( player, arg )
	BossSpawner:ForBossClass(function(boss)
		if BossSpawner:IsBossAlive(boss.name) then return end

		BossSpawner:SpawnBoss(boss)
	end)
end

Commands.sb = Commands.spawn_bosses

-- тест боссов с механиками (lib/boss/boss_test.lua):
--   -aa_boss pudge [смертей], -aa_boss_clear, -aa_boss_list
require('lib/boss/boss_test')

function Commands:aa_boss(player, arg)
	local name = arg and arg[1]
	if not name then
		Attentions:SendChatMessage("-aa_boss <" .. BossTest:Names() .. "> [смертей]")
		return
	end
	local hero = player and player:GetAssignedHero()
	BossTest:Spawn(hero, name, arg[2])
end

function Commands:aa_boss_clear(player, arg)
	BossTest:Clear()
end

-- элиты с префиксами (lib/spawners/elite_affixes.lua): -aa_elite [имя|all], -aa_elite_clear
function Commands:aa_elite(player, arg)
	EliteAffixes:Spawn(player and player:GetAssignedHero(), arg and arg[1])
end

function Commands:aa_elite_clear(player, arg)
	EliteAffixes:Clear()
end

-- снять усталость после убийства боссов (modifier_boss_slayer_fatigue) со
-- своего героя и его юнитов - чтобы бить боссов подряд на тесте
function Commands:bf(player, arg)
	local hero = player and player:GetAssignedHero()
	if not hero then return end
	local pid = hero:GetPlayerOwnerID()
	local n = 0
	if BossSlayerFatigue then BossSlayerFatigue:Clear(pid) end
	for _, u in pairs(FindUnitsInRadius(hero:GetTeamNumber(), Vector(0, 0, 0), nil, FIND_UNITS_EVERYWHERE,
		DOTA_UNIT_TARGET_TEAM_FRIENDLY, DOTA_UNIT_TARGET_ALL, DOTA_UNIT_TARGET_FLAG_INVULNERABLE + DOTA_UNIT_TARGET_FLAG_OUT_OF_WORLD, FIND_ANY_ORDER, false)) do
		if u == hero or u:GetPlayerOwnerID() == pid then
			if u:HasModifier("modifier_boss_slayer_fatigue") then
				u:RemoveModifierByName("modifier_boss_slayer_fatigue")
				n = n + 1
			end
		end
	end
	Attentions:SendChatMessage("Усталость снята: " .. n)
end

Commands.boss_fatigue = Commands.bf

-- ротация боссов спавнера: шаг сетки сейчас / состояние пар
function Commands:aa_boss_rotate(player, arg)
	BossSpawner:ShiftRotation()
	for _, l in pairs(BossSpawner:RotationInfo()) do Attentions:SendChatMessage(l) end
end

function Commands:aa_boss_rotation(player, arg)
	for _, l in pairs(BossSpawner:RotationInfo()) do Attentions:SendChatMessage(l) end
end

function Commands:aa_boss_list(player, arg)
	Attentions:SendChatMessage(BossTest:Names())
end

function Commands:enable_creeps_spawn(player, arg)
	CreepSpawner:SetEnable(true) 
end 

function Commands:addmod(player, arg)
	local hero 			= player:GetAssignedHero() 
	local modifierName 	= arg[1]
	local duration 		= arg[2]

	hero:AddNewModifier(hero, nil, modifierName, { duration = duration }) 
end

function Commands:dev(player, arg)
	local hero 			= player:GetAssignedHero()
	hero:SetBaseIntellect( 10000 ) -- :kekw:
	hero:SetBaseAgility( 10000 )
	hero:SetBaseStrength( 10000 )
	hero:CalculateStatBonus( true )
	hero:AddItemByName("item_boss_soul")
	hero:AddItemByName("item_boss_soul")
	hero:AddItemByName("item_boss_soul")
end
function Commands:fb(player, arg)
	local hero 			= player:GetAssignedHero()
	hero:SetBaseIntellect( 100000 )
	hero:SetBaseAgility( 100000 )
	hero:SetBaseStrength( 100000 )
	hero:AddItemByName("item_desolator_aa_3")
	hero:AddItemByName("item_trisula")
	hero:AddItemByName("item_satanic_3")
end
function Commands:ggf(player, arg)
	local hero 			= player:GetAssignedHero()
	hero:AddItemByName("item_burning_butterfly")
	hero:AddItemByName("item_trisula")
	hero:AddItemByName("item_disperser_aa_3")
	hero:AddItemByName("item_snake_boots")
	hero:AddItemByName("item_trident_aa")
	hero:AddItemByName("item_swift_blink_2")
	hero:AddItemByName("item_pirate_hat")
end
function Commands:alls(player, arg)
	if not player then return end
	MouseCursor:OnNearestUnit(player, function(unit)
		unit:SetBaseStrength( tonumber(arg[1]) )
		unit:SetBaseAgility( tonumber(arg[1]) )
		unit:SetBaseIntellect( tonumber(arg[1]) )
		unit:CalculateStatBonus( true )
	end)
end 

function Commands:remmod(player, arg)
	local hero 			= player:GetAssignedHero() 
	local modifierName 	= arg[1]
	hero:RemoveModifierByName(modifierName)
end 

function Commands:cd(player, arg)
	if not player then return end
	MouseCursor:OnCursorPosition(player:GetPlayerID(), function(position)
		-- double check cause call time is unknown, player might abandon
		if not player then return end
		local hero = player:GetAssignedHero()
		local target = CreateUnitByName( "npc_dota_hero_target_dummy", position, true, nil, nil, hero:GetOpposingTeamNumber() )
		target:SetAbilityPoints( 0 )
		target:SetControllableByPlayer( hero:GetPlayerOwnerID(), false )
		target:Hold()
		target:SetIdleAcquire( false )
		target:SetAcquisitionRange( 0 )
	end)
end

function Commands:create_dummy(player, arg)
	if not player then return end
	MouseCursor:OnCursorPosition(player:GetPlayerID(), function(position)
		-- double check cause call time is unknown, player might abandon
		if not player then return end
		local hero = player:GetAssignedHero()
		local target = CreateUnitByName( "npc_dota_hero_target_dummy", position, true, nil, nil, hero:GetOpposingTeamNumber() )
		target:SetAbilityPoints( 0 )
		target:SetControllableByPlayer( hero:GetPlayerOwnerID(), false )
		target:Hold()
		target:SetIdleAcquire( false )
		target:SetAcquisitionRange( 0 )
	end)
end


function Commands:str(player, arg)
	if not player then return end
	MouseCursor:OnNearestUnit(player, function(unit)
		unit:SetBaseStrength( tonumber(arg[1]) )
		unit:CalculateStatBonus( true )
	end)
end 

function Commands:agi(player, arg)
	if not player then return end
	MouseCursor:OnNearestUnit(player, function(unit)
		unit:SetBaseAgility( tonumber(arg[1]) )
		unit:CalculateStatBonus( true )
	end)
end 

function Commands:int(player, arg)
	if not player then return end
	MouseCursor:OnNearestUnit(player, function(unit)
		unit:SetBaseIntellect( tonumber(arg[1]) )
		unit:CalculateStatBonus( true )
	end)
end 
function Commands:sbd(player, arg)
	if not player then return end
	BearSpawner:SetDeath(tonumber(arg[1]))
end 

function Commands:rmana(player, arg)
	if not player then return end
	MouseCursor:OnNearestUnit(player, function(unit)
		unit:Script_ReduceMana( tonumber(arg[1]), nil )
	end) 	
end

function Commands:nofog(player, arg)
	local GameMode = GameRules:GetGameModeEntity()
	GameMode:SetFogOfWarDisabled(true)
end

-- ReplaceHeroWith без прекеша даёт error-модель и способности без партиклов:
-- ресурсы нового героя на этот момент ещё не загружены. Ждём PrecacheUnitByNameAsync,
-- как это уже сделано в lib/pick/hero_change.lua
local function _SwitchHeroPrecached(player, heroName)
	if not player then return end

	local hero = player:GetAssignedHero()

	if not hero or hero:IsNull() then return end

	local playerid = player:GetPlayerID()
	local gold = hero:GetGold()
	-- Четвёртый аргумент ReplaceHeroWith - опыт: без него герой первого уровня.
	local xp = hero:GetCurrentXP() or 0

	PrecacheUnitByNameAsync(heroName, function()
		RemoveBroodWebs(playerid)
		PlayerResource:ReplaceHeroWith( playerid, heroName, gold, xp )
	end, playerid)
end

function Commands:sh(player, arg)
	_SwitchHeroPrecached( player, "npc_dota_hero_" .. arg[1] )
end
function Commands:switchhero(player, arg)
	_SwitchHeroPrecached( player, "npc_dota_hero_" .. arg[1] )
end

-- Закончить игру сразу, без 30-секундного отсчёта: финальный экран и
-- статистику иначе не проверить, не доиграв матч. По умолчанию побеждает
-- команда того, кто ввёл команду.
function Commands:endgame(player, arg)
	local team = player and PlayerResource:GetTeam(player:GetPlayerID()) or DOTA_TEAM_GOODGUYS

	if arg and arg[1] == "radiant" then
		team = DOTA_TEAM_GOODGUYS
	elseif arg and arg[1] == "dire" then
		team = DOTA_TEAM_BADGUYS
	end

	GameEnder:ForceEnd(team)
end

-- -kl r 50 / -kl d 80 / -kl 50: счёт убийств команды, как на верхней панели.
-- Дошли до кил-лимита - объявляется последняя дуэль, ровно как при обычном
-- убийстве в AngelArena:OnEntityKilled.
local KL_TEAMS = {
	r = DOTA_TEAM_GOODGUYS, radiant = DOTA_TEAM_GOODGUYS,
	d = DOTA_TEAM_BADGUYS,  dire    = DOTA_TEAM_BADGUYS,
}

function Commands:kl(player, arg)
	arg = arg or {}

	local team = KL_TEAMS[tostring(arg[1] or ""):lower()]
	local count = tonumber(team and arg[2] or arg[1])

	if not team and player then
		team = PlayerResource:GetTeam(player:GetPlayerID())
	end

	if not team or not count then
		Attentions:SendChatMessage("-kl [r|d] <count>, kill limit: " .. tostring(_G.KILL_LIMIT))
		return
	end

	count = math.max(0, math.floor(count))

	_G.Kills[team] = count

	local GameMode = GameRules:GetGameModeEntity()

	GameMode:SetCustomRadiantScore(_G.Kills[DOTA_TEAM_GOODGUYS] or 0)
	GameMode:SetCustomDireScore(_G.Kills[DOTA_TEAM_BADGUYS] or 0)

	if count >= (_G.KILL_LIMIT or KILL_LIMIT) and not DuelController:IsLastDuelTeam(team) then
		DuelController:AddLastDuelTeam(team)
		-- вместо красной надписи - плашка "решающая дуэль" (lib/match/hud_alerts.lua)
		if not HudAlerts then Attentions:SendAttentionText("#aa_last_duel_coming", 10, 2) end
		if KillFeed then KillFeed:LastDuel() end
	end
end

-- -alert goal / -alert all / -alert: плашки справа (lib/match/hud_alerts.lua) себе,
-- без проверки "один раз", с тестовыми числами
function Commands:alert(player, arg)
	if not HudAlerts or not player then return end

	local id = arg and arg[1] and tostring(arg[1]):lower()

	if id and HudAlerts:Test(player:GetPlayerID(), id) then return end

	Attentions:SendChatMessage("-alert <id>|all: " .. table.concat(HudAlerts:TestIds(), " "))
end

function Commands:fog(player, arg)
	local GameMode = GameRules:GetGameModeEntity()
	GameMode:SetFogOfWarDisabled(false)
end

-- Читовое золото ставится через SetGold, мимо GoldFilter, и камбэк его не
-- видел: на тестах богатый герой считался бедным и получал камбэк-золото.
-- Прибавку записываем в золото команды сами.
local function CheatSetGold(hero, gold)
	local playerid = hero:GetPlayerOwnerID()
	local before = PlayerResource:GetGold(playerid)

	hero:SetGold(gold, false)

	local delta = PlayerResource:GetGold(playerid) - before

	if delta > 0 and ComebackSystem then
		ComebackSystem:OnGiveGold(playerid, delta)
	end
end

function Commands:q(player, arg)
	local hero 			= player:GetAssignedHero()
	hero:AddItemByName("item_boss_soul")
	hero:AddItemByName("item_boss_soul")
	hero:AddItemByName("item_boss_soul")
	hero:AddItemByName("item_boss_soul")
	hero:AddItemByName("item_boss_soul")
	hero:AddItemByName("item_boss_soul")
	hero:AddItemByName("item_boss_soul")
	hero:AddItemByName("item_boss_soul")
	CheatSetGold(hero, 99999)
end

function Commands:cb(player, arg)
	if not player then return end
	MouseCursor:OnCursorPosition(player:GetPlayerID(), function(position)
		-- double check cause call time is unknown, player might abandon
		if not player then return end
		local hero = player:GetAssignedHero()
		hero:AddExperience(999999,0,true,true)
		CheatSetGold(hero, 9999999)
		local target = CreateUnitByName( "npc_dota_hero_axe", position, true, nil, nil, hero:GetOpposingTeamNumber() )
		target:SetControllableByPlayer( hero:GetPlayerOwnerID(), false )
		target:AddExperience(999999,0,true,true)
	end)
end
------------------------------------------------------------------------------------------------------------
-- ЗАМЕРЫ ПРОИЗВОДИТЕЛЬНОСТИ
--
-- Нужны, чтобы не гадать, откуда просадка. Порядок работы:
--   1) доиграть до момента, когда фпс просел (обычно 8-10 минута);
--   2) -perf   - записать числа;
--   3) -wc     - выпилить всех крипов лагерей и посмотреть на фпс;
--   4) если фпс вернулся - виноваты крипы, дальше крутим -campsleep;
--      если нет - копать надо не там, крипы ни при чём.
------------------------------------------------------------------------------------------------------------

function Commands:perf(player, arg)
	local aliveCreeps = 0

	for idx, _ in pairs(CreepSpawner._unitMetaByEntindex or {}) do
		local u = EntIndexToHScript(idx)
		if u and not u:IsNull() and u:IsAlive() then
			aliveCreeps = aliveCreeps + 1
		end
	end

	local timers = 0
	for _, _ in pairs(Timers.timers or {}) do timers = timers + 1 end

	local camps, sleeping, tracked, asleepUnits = CampSleep:GetStats()

	force_print("[perf] ---------------------------------------")
	force_print("[perf] время:", string.format("%.1f", GameRules:GetDOTATime(false, false) / 60), "мин")
	force_print("[perf] живых крипов лагерей:", aliveCreeps)
	force_print("[perf] лагерей под учётом:", camps, "из них спят:", sleeping)
	force_print("[perf] крипов под учётом:", tracked, "из них спят:", asleepUnits)
	force_print("[perf] активных lua-таймеров:", timers)
	force_print("[perf] сон лагерей включён:", tostring(CampSleep:GetEnabled()))
	force_print("[perf] ---------------------------------------")
end

-- убить всех крипов лагерей: A/B-тест "виноваты ли крипы"
function Commands:wipe_creeps(player, arg)
	-- снимок индексов: ForceKill дёргает entity_killed, который правит
	-- ту самую таблицу, по которой мы идём
	local indexes = {}
	for idx, _ in pairs(CreepSpawner._unitMetaByEntindex or {}) do
		indexes[#indexes + 1] = idx
	end

	local killed = 0
	for _, idx in pairs(indexes) do
		local u = EntIndexToHScript(idx)
		if u and not u:IsNull() and u:IsAlive() then
			u:ForceKill(false)
			killed = killed + 1
		end
	end

	force_print("[perf] убито крипов лагерей:", killed)
end

function Commands:wc(player, arg) self:wipe_creeps(player, arg); end

-- -campsleep 0 / -campsleep 1
function Commands:campsleep(player, arg)
	local val = arg and arg[1]

	if val == nil then
		CampSleep:SetEnabled(not CampSleep:GetEnabled())
	else
		CampSleep:SetEnabled(val ~= "0" and val ~= "false")
	end

	force_print("[perf] сон лагерей:", tostring(CampSleep:GetEnabled()))
end
