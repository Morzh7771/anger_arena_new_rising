-- Конец матча без выхода из игры.
--
-- Победа (GameEnder:_OnEnd) больше не закрывает игру сразу:
--   1. итог и рейтинг уходят на сервер (MatchTracker), статистика - в нет-таблицу
--      end_game_stats, победа засчитана;
--   2. все юниты на карте замирают (modifier_aa_match_freeze), у каждого игрока
--      открывается экран итогов с кнопками "Продолжить" и "Выйти"
--      (panorama end_screen.js в режиме HUD);
--   3. меню открыто у всех RESUME_DELAY сек (полторы минуты). Нажавшим
--      "Продолжить" клиент показывает отсчёт; по его концу заморозка снимается,
--      у нажавших меню закрывается, остальные остаются в нём. Игра идёт дальше
--      без рейтинга (MatchTracker уже закрыт), всем - плашка "Игра окончена",
--      команду можно сменить в меню смены героя (MatchOver:ChangeTeam);
--   4. "Выйти" - клиент уходит в главное меню, выход безопасный (SetSafeToLeave);
--   5. никого из людей нет в игре EMPTY_TIMEOUT сек подряд - сервер сам
--      завершает игру (SetGameWinner) победой той же команды.
--
-- нет-таблица aa_match_over, ключ "state":
--   { winner, decided = 1, resume_at = <Time() или -1>, free = 0/1 }

if MatchOver ~= nil then return MatchOver end

MatchOver = {
	winner = nil,
	resumeAt = nil,
	free = false,
	finished = false,
}

local RESUME_DELAY  = 90
local EMPTY_TIMEOUT = 300
local CHECK_TICK    = 5
local FREEZE_MOD    = "modifier_aa_match_freeze"

local M = MatchOver

function M:IsDecided()
	return self.winner ~= nil
end

function M:IsFree()
	return self.free
end

function M:Publish()
	CustomNetTables:SetTableValue("aa_match_over", "state", {
		winner = self.winner or -1,
		decided = self.winner and 1 or 0,
		resume_at = self.resumeAt or -1,
		free = self.free and 1 or 0,
	})
end

-- все живые юниты карты (и нейтралы) - заморозить/разморозить
local function AllUnits()
	return FindUnitsInRadius(DOTA_TEAM_GOODGUYS, Vector(0, 0, 0), nil, FIND_UNITS_EVERYWHERE,
		DOTA_UNIT_TARGET_TEAM_BOTH, DOTA_UNIT_TARGET_ALL,
		DOTA_UNIT_TARGET_FLAG_INVULNERABLE + DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES
			+ DOTA_UNIT_TARGET_FLAG_OUT_OF_WORLD,
		FIND_ANY_ORDER, false)
end

local function Freeze(unit)
	if unit and not unit:IsNull() and unit.AddNewModifier and not unit:HasModifier(FREEZE_MOD) then
		unit:AddNewModifier(unit, nil, FREEZE_MOD, {})
	end
end

function M:FreezeAll()
	for _, u in ipairs(AllUnits()) do Freeze(u) end
	for _, h in ipairs(HeroList:GetAllHeroes()) do Freeze(h) end
end

function M:UnfreezeAll()
	for _, u in ipairs(AllUnits()) do
		if not u:IsNull() then u:RemoveModifierByName(FREEZE_MOD) end
	end
	for _, h in ipairs(HeroList:GetAllHeroes()) do h:RemoveModifierByName(FREEZE_MOD) end
end

-- Зовёт GameEnder:_OnEnd. true - матч решён здесь, игру не закрывать.
function M:Decide(team)
	if self.winner then return true end
	self.winner = team

	print("[MatchOver] winner " .. tostring(team))

	-- выход после победы не считается ливом
	pcall(function() GameRules:SetSafeToLeave(true) end)

	if DuelController and DuelController.SetFreezeTimer then
		pcall(DuelController.SetFreezeTimer, DuelController, true)
	end
	if DuelLibrary and DuelLibrary.IsDuelActive and DuelLibrary:IsDuelActive() and DuelController then
		pcall(DuelController._CancelDuels, DuelController)
	end

	self:FreezeAll()
	self.resumeAt = GameRules:GetGameTime() + RESUME_DELAY  -- клиент считает по Game.Time()
	self:Publish()
	self:StartEmptyWatch()

	Timers:CreateTimer({
		endTime = RESUME_DELAY,
		useGameTime = false,
		callback = function()
			if self.finished then return end
			self.free = true
			self:UnfreezeAll()
			self:StartDisconnectSweep()
			if DuelController and DuelController.ResetAfterMatch then
				pcall(DuelController.ResetAfterMatch, DuelController)
			end
			self:Publish()
			if HudAlerts then pcall(HudAlerts.Show, HudAlerts, "match_over_free", nil, nil, true) end
		end,
	})
	return true
end

-- клиент: "Продолжить" - только меню на клиенте, сервер ждёт RESUME_DELAY в любом случае
function M:OnContinue(pid)
	print(string.format("[MatchOver] pid %d pressed continue", pid or -1))
end

-- никого нет EMPTY_TIMEOUT сек - сервер закрывает игру победой той же команды
function M:StartEmptyWatch()
	local emptySince

	Timers:CreateTimer({
		endTime = CHECK_TICK,
		useGameTime = false,
		callback = function()
			if self.finished then return nil end

			local connected = 0
			for pid = 0, DOTA_MAX_TEAM_PLAYERS - 1 do
				if PlayerResource:IsValidPlayerID(pid) and not PlayerResource:IsFakeClient(pid)
					and PlayerResource:GetConnectionState(pid) == DOTA_CONNECTION_STATE_CONNECTED then
					connected = connected + 1
				end
			end

			if connected > 0 then
				emptySince = nil
			else
				emptySince = emptySince or Time()
				if Time() - emptySince >= EMPTY_TIMEOUT then
					self:Finish()
					return nil
				end
			end

			return CHECK_TICK
		end,
	})
end

function M:Finish()
	if self.finished then return end
	self.finished = true
	print("[MatchOver] all players gone - closing game, winner " .. tostring(self.winner))

	if self.winner == DOTA_TEAM_GOODGUYS then
		GameRules:SetCustomVictoryMessage("#aa_on_win_radiant_message")
	elseif self.winner == DOTA_TEAM_BADGUYS then
		GameRules:SetCustomVictoryMessage("#aa_on_win_dire_message")
	end
	GameRules:SetGameWinner(self.winner)
end

local TEAM_LIMIT = 5

-- Игрок в игре: подключён (боты тоже) и герой не убран за дисконнект
local function IsActive(pid)
	if M.removed and M.removed[pid] then return false end
	if not PlayerResource:IsValidPlayerID(pid) then return false end
	if PlayerResource:IsFakeClient(pid) then return true end
	return PlayerResource:GetConnectionState(pid) == DOTA_CONNECTION_STATE_CONNECTED
end

function M:ActiveCount(team)
	local n = 0
	for pid = 0, DOTA_MAX_TEAM_PLAYERS - 1 do
		if PlayerResource:IsValidPlayerID(pid) and PlayerResource:GetTeam(pid) == team and IsActive(pid) then
			n = n + 1
		end
	end
	return n
end

-- Продолжение без рейтинга: кто отключился - его героя убираем с карты
-- (не стоит на фонтане, не мешает переходу в эту команду). Проверка каждые CHECK_TICK.
function M:StartDisconnectSweep()
	self.removed = self.removed or {}
	Timers:CreateTimer({
		endTime = 0,
		useGameTime = false,
		callback = function()
			if self.finished then return nil end
			-- Героя не удаляем из игры (его хендл держат десятки систем) - убиваем и не
			-- воскрешаем: с фонтана пропадает, в подсчёте команды не участвует.
			-- Вернулся - воскрешаем на фонтане.
			for pid = 0, DOTA_MAX_TEAM_PLAYERS - 1 do
				if PlayerResource:IsValidPlayerID(pid) and not PlayerResource:IsFakeClient(pid) then
					local online = PlayerResource:GetConnectionState(pid) == DOTA_CONNECTION_STATE_CONNECTED
					local hero = PlayerResource:GetSelectedHeroEntity(pid)
					local ok = hero and not hero:IsNull()
					if not online and not self.removed[pid] then
						self.removed[pid] = true
						print(string.format("[MatchOver] pid %d disconnected - hero removed", pid))
						if ok then
							pcall(function()
								hero:SetRespawnsDisabled(true)
								if hero:IsAlive() then hero:ForceKill(false) end
								hero:AddNoDraw()
							end)
						end
					elseif online and self.removed[pid] then
						self.removed[pid] = nil
						print(string.format("[MatchOver] pid %d back - hero respawned", pid))
						if ok then
							pcall(function()
								hero:RemoveNoDraw()
								hero:SetRespawnsDisabled(false)
								if not hero:IsAlive() then hero:RespawnHero(false, false) end
							end)
						end
					end
				end
			end
			return CHECK_TICK
		end,
	})
end

-- Смена команды после конца матча (продолжение без рейтинга): игрок со всем,
-- что у него есть, переходит к противнику. Герой - на фонтан новой команды.
function M:ChangeTeam(pid)
	if not self.free then return false, "not_now" end

	local hero = PlayerResource:GetSelectedHeroEntity(pid)
	if not hero or hero:IsNull() then return false, "no_hero" end
	if DuelLibrary and DuelLibrary.IsDuelActive and DuelLibrary:IsDuelActive() then return false, "duel" end
	if not hero:IsAlive() then return false, "dead" end

	local oldTeam = PlayerResource:GetTeam(pid)
	local newTeam = oldTeam == DOTA_TEAM_GOODGUYS and DOTA_TEAM_BADGUYS or DOTA_TEAM_GOODGUYS

	-- считаем только тех, кто в игре: отключившихся убирает StartDisconnectSweep
	local newCount, oldCount = self:ActiveCount(newTeam), self:ActiveCount(oldTeam)
	if newCount >= TEAM_LIMIT then return false, "team_full" end
	-- только в команду, где игроков меньше (после перехода не станет перекоса в другую сторону)
	if newCount >= oldCount then return false, "fewer_only" end

	GameRules:SetCustomGameTeamMaxPlayers(newTeam, GameRules:GetCustomGameTeamMaxPlayers(newTeam) + 1)
	PlayerResource:SetPlayerTeam(pid, newTeam)
	if ReconnectTeamFix then ReconnectTeamFix:Remember(pid, newTeam) end
	GameRules:SetCustomGameTeamMaxPlayers(oldTeam, math.max(0, GameRules:GetCustomGameTeamMaxPlayers(oldTeam) - 1))

	local units = { hero }
	local courier = Structures and Structures.GetCourier and Structures:GetCourier(pid)
	if courier and not courier:IsNull() then table.insert(units, courier) end
	if LoneDruidBear and LoneDruidBear.GetBears then
		for _, b in ipairs(LoneDruidBear:GetBears(hero)) do table.insert(units, b) end
	end

	local fountain = FindFountain and FindFountain(newTeam)
	local base = fountain and fountain:GetAbsOrigin()

	for _, u in ipairs(units) do
		if u:GetTeamNumber() ~= newTeam then u:SetTeam(newTeam) end
		if base then FindClearSpaceForUnit(u, base + RandomVector(150), true) end
		Timers:CreateTimer(function()
			if not u:IsNull() and ReloadUnitModifiers then pcall(ReloadUnitModifiers, u) end
		end)
	end

	print(string.format("[MatchOver] pid %d team %d -> %d", pid, oldTeam, newTeam))
	return true
end

ListenToGameEvent("npc_spawned", function(event)
	if not M.winner or M.free or M.finished then return end
	local unit = event.entindex and EntIndexToHScript(event.entindex)
	-- что появилось во время заморозки (крипы, возрождение) - тоже замирает
	Timers:CreateTimer(0.05, function() pcall(Freeze, unit) end)
end, nil)

-- кнопка статистики у звезды: свежие цифры в end_game_stats (после финала - итог)
CustomGameEventManager:RegisterListener("aa_stats_request", function()
	if EndGameStats and EndGameStats.Snapshot then EndGameStats:Snapshot() end
end)
CustomGameEventManager:RegisterListener("aa_match_continue", function(_, data)
	local ok, err = pcall(M.OnContinue, M, data and tonumber(data.PlayerID))
	if not ok then print("[MatchOver] continue: " .. tostring(err)) end
end)

CustomGameEventManager:RegisterListener("aa_match_change_team", function(_, data)
	local pid = data and tonumber(data.PlayerID)
	if pid == nil then return end
	local ok, done, reason = pcall(M.ChangeTeam, M, pid)
	if not ok then print("[MatchOver] change team: " .. tostring(done)) return end
	if not done then
		local player = PlayerResource:GetPlayer(pid)
		if player then
			CustomGameEventManager:Send_ServerToPlayer(player, "CreateIngameErrorMessage", { message = "#aa_change_team_" .. tostring(reason) })
		end
	end
end)

return M
