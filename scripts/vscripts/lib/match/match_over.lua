-- Конец матча без выхода из игры (как пауза в доте).
--
-- Победа (GameEnder:_OnEnd) не закрывает игру:
--   1. итог и рейтинг уходят на сервер (MatchTracker), статистика - в нет-таблицу
--      end_game_stats;
--   2. игра встаёт на паузу движка (PauseGame), а кнопка паузы у игроков выключена
--      (SetPauseEnabled false) - снять её F9 нельзя, как на стадии пика. Если паузу
--      всё же что-то сняло - ставим снова. У всех открывается экран статистики с
--      кнопками "Продолжить" и "Выйти" (panorama end_screen.js в режиме HUD);
--   3. первое "Продолжить" запускает отсчёт RESUME_DELAY сек (реальные секунды,
--      остаток сервер шлёт в нет-таблицу) - время рассмотреть статистику. Отсчёт
--      кончился - пауза снимается; у нажавших "Продолжить" меню закрывается, кто
--      ничего не нажал - сидит в меню дальше. Все люди в игре нажали "Продолжить"
--      или "Выйти" - пауза снимается сразу. Дальше игра без рейтинга, дуэли
--      обычные, можно менять команду (MatchOver:ChangeTeam);
--   4. "Выйти" - открывает меню доты, там "Отключиться" / "Покинуть игру";
--      ливом это не считается (SetSafeToLeave);
--   5. никого из людей нет EMPTY_TIMEOUT сек - сервер завершает игру победой той же команды.
--
-- нет-таблица aa_match_over, ключ "state":
--   { winner, decided = 1, free = 0/1, left = <сек до снятия паузы>, pressed = { [pid] = 1 } }

if MatchOver ~= nil then return MatchOver end

MatchOver = {
	winner = nil,
	free = false,
	finished = false,
}

local RESUME_DELAY  = 90
local EMPTY_TIMEOUT = 300
local CHECK_TICK    = 5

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
		left = self.left or -1,
		pressed = self.pressed or {},
		removed = self.removed or {},
		free = self.free and 1 or 0,
	})
end

-- Зовёт GameEnder:_OnEnd. true - матч решён здесь, игру не закрывать.
function M:Decide(team)
	if self.winner then return true end
	self.winner = team

	print("[MatchOver] winner " .. tostring(team))

	-- выход после победы не считается ливом
	pcall(function() GameRules:SetSafeToLeave(true) end)

	if DuelLibrary and DuelLibrary.IsDuelActive and DuelLibrary:IsDuelActive() and DuelController then
		pcall(DuelController._CancelDuels, DuelController)
	end

	self:Publish()
	self:StartEmptyWatch()

	-- решающих дуэлей больше нет: _OnDuelEnd после этого колбэка сразу ставит
	-- следующий отсчёт - он должен быть обычным, а не "решающая дуэль через"
	if DuelController and DuelController.ClearLastDuel then
		pcall(DuelController.ClearLastDuel, DuelController)
	end

	self.pressed = {}
	self.left = nil
	-- кто уже ушёл совсем - убираем сразу (дальше - таймер M.offTimer)
	pcall(self.SweepLeavers, self)
	self:Publish()

	-- Пауза движка, которую игроки не снимут. Ставим со следующего кадра (смерть и
	-- конец дуэли доигрывают свои колбэки) и переутверждаем каждые 0.5 с.
	Timers:CreateTimer({
		endTime = 0.1,
		useGameTime = false,
		callback = function()
			if self.free or self.finished then return nil end
			self:Hold(true)
			return 0.5
		end,
	})

	return true
end

-- Пауза после победы: on - поставить (и переутвердить), off - снять
function M:Hold(on)
	local mode = GameRules:GetGameModeEntity()
	if on then
		if mode then pcall(mode.SetPauseEnabled, mode, false) end
		if not GameRules:IsGamePaused() then
			pcall(PauseGame, true)
			CustomGameEventManager:Send_ServerToAllClients("hide_pause", { show = false })
		end
	else
		pcall(PauseGame, false)
		if mode then pcall(mode.SetPauseEnabled, mode, true) end
		CustomGameEventManager:Send_ServerToAllClients("hide_pause", { show = true })
	end
end

-- Игра продолжается: снять паузу, обычные дуэли, следить за отключившимися
function M:Resume()
	if self.free or self.finished then return end
	self.free = true
	self:Hold(false)
	if EndGameStats and EndGameStats.StartAfterMatch then
		pcall(EndGameStats.StartAfterMatch, EndGameStats, self.winner)
	end
	if DuelController and DuelController.ResetAfterMatch then
		pcall(DuelController.ResetAfterMatch, DuelController)
	end
	self:Publish()
	if HudAlerts then pcall(HudAlerts.Show, HudAlerts, "match_over_free", nil, nil, true) end
end

-- клиент: "Продолжить". Пауза снимается, когда нажали все люди в игре или вышло RESUME_DELAY
-- how: "continue" | "leave". Первое "Продолжить" запускает отсчёт.
function M:OnContinue(pid, how)
	print(string.format("[MatchOver] pid %d pressed %s", pid or -1, how or "continue"))
	if not self.winner or pid == nil then return end
	self.pressed = self.pressed or {}
	self.pressed[pid] = 1
	-- пауза уже снята: только запомнить нажатие (перезагруженный экран не откроется снова)
	if self.free then self:Publish() return end
	if how ~= "leave" then self:StartCountdown() end
	self:Publish()

	if self:AllPressed() then self:Resume() end
end

-- RESUME_DELAY реальных секунд (игра на паузе - игровое время стоит)
function M:StartCountdown()
	if self.left then return end
	self.left = RESUME_DELAY

	Timers:CreateTimer({
		endTime = 1,
		useGameTime = false,
		callback = function()
			if self.free or self.finished then return nil end
			self.left = math.max(0, self.left - 1)
			-- кто не нажал, мог отключиться - тогда остальные уже не ждут
			if self.left <= 0 or self:AllPressed() then self:Resume() return nil end
			self:Publish()
			return 1
		end,
	})
end

-- нажали все люди, кто сейчас в игре (боты и отключившиеся не в счёт)
function M:AllPressed()
	local pressed = self.pressed or {}
	for p = 0, DOTA_MAX_TEAM_PLAYERS - 1 do
		if PlayerResource:IsValidPlayerID(p) and not PlayerResource:IsFakeClient(p)
			and PlayerResource:GetConnectionState(p) == DOTA_CONNECTION_STATE_CONNECTED
			and not pressed[p] then
			return false
		end
	end
	return true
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

local TEAM_LIMIT   = 5    -- портретов в топбаре на команду
local LEFT_TIMEOUT = 300  -- отключён столько секунд подряд - считается ушедшим (как в доте)

-- Сколько секунд подряд каждый человек отключён. Считаем всю игру (реальные секунды),
-- а убираем героев только после конца матча: до него на них набивают лимит убийств.
M.offSec = M.offSec or {}

local function IsGone(pid)
	if PlayerResource:IsFakeClient(pid) then return false end
	local st = PlayerResource:GetConnectionState(pid)
	if st == DOTA_CONNECTION_STATE_ABANDONED then return true end
	return st ~= DOTA_CONNECTION_STATE_CONNECTED and (M.offSec[pid] or 0) >= LEFT_TIMEOUT
end

if not M.offTimer then
	M.offTimer = Timers:CreateTimer({
		endTime = CHECK_TICK,
		useGameTime = false,
		callback = function()
			for pid = 0, DOTA_MAX_TEAM_PLAYERS - 1 do
				if PlayerResource:IsValidPlayerID(pid) and not PlayerResource:IsFakeClient(pid) then
					if PlayerResource:GetConnectionState(pid) == DOTA_CONNECTION_STATE_CONNECTED then
						M.offSec[pid] = 0
					else
						M.offSec[pid] = (M.offSec[pid] or 0) + CHECK_TICK
					end
				end
			end
			if M.winner and not M.finished then pcall(M.SweepLeavers, M) end
			return CHECK_TICK
		end,
	})
end

-- Игрок занимает место в команде (и портрет в топбаре), пока его не убрали
local function Holds(pid)
	return PlayerResource:IsValidPlayerID(pid) and not (M.removed and M.removed[pid])
end

function M:ActiveCount(team)
	local n = 0
	for pid = 0, DOTA_MAX_TEAM_PLAYERS - 1 do
		if Holds(pid) and PlayerResource:GetTeam(pid) == team then n = n + 1 end
	end
	return n
end

-- После конца матча: кто ушёл совсем (покинул игру или отключён LEFT_TIMEOUT подряд),
-- того героя убираем с карты, а портрет прячет клиент (top_bar_fix.js по state.removed).
-- Место в команде освобождается. Вернулся - герой снова на фонтане.
function M:SweepLeavers()
	self.removed = self.removed or {}
	local changed = false

	for pid = 0, DOTA_MAX_TEAM_PLAYERS - 1 do
		if PlayerResource:IsValidPlayerID(pid) then
			local gone = IsGone(pid)
			local hero = PlayerResource:GetSelectedHeroEntity(pid)
			local ok = hero and not hero:IsNull()

			if gone and not self.removed[pid] then
				self.removed[pid] = 1
				changed = true
				print(string.format("[MatchOver] pid %d left - hero removed", pid))
				if ok then
					pcall(function()
						hero:AddNewModifier(hero, nil, "modifier_aa_match_removed", {})
						hero:AddNoDraw()
						hero:SetRespawnsDisabled(true)
					end)
				end
			elseif not gone and self.removed[pid]
				and PlayerResource:GetConnectionState(pid) == DOTA_CONNECTION_STATE_CONNECTED then
				self.removed[pid] = nil
				changed = true
				print(string.format("[MatchOver] pid %d back - hero returned", pid))
				if ok then
					pcall(function()
						hero:RemoveModifierByName("modifier_aa_match_removed")
						hero:RemoveNoDraw()
						hero:SetRespawnsDisabled(false)
						if not hero:IsAlive() then
							hero:RespawnHero(false, false)
						else
							local f = FindFountain and FindFountain(hero:GetTeamNumber())
							if f then FindClearSpaceForUnit(hero, f:GetAbsOrigin() + RandomVector(150), true) end
						end
					end)
				end
			end
		end
	end

	if changed then self:Publish() end
end

-- Перенос игрока в другую команду - только механика, без проверок. Отдельно от
-- ChangeTeam, чтобы звать из чит-меню и консоли (aa_change_team) и видеть в логе,
-- на каком шаге встало. PlayerResource:SetPlayerTeam в движке НЕТ (это хелпер
-- из чужих модов) - из-за него кнопка "Сменить команду" молча падала (лог 09.12).
-- Порядок как в рабочем team changer'е aabs: слот в команде, назначение, сущность игрока.
function M:MoveToTeam(pid, newTeam)
	local oldTeam = PlayerResource:GetTeam(pid)
	if oldTeam == newTeam then return false, "same_team" end

	local function Step(name, fn)
		local ok, err = pcall(fn)
		if not ok then print(string.format("[MatchOver] move pid %d: %s failed: %s", pid, name, tostring(err))) end
		return ok
	end

	Step("max+", function()
		GameRules:SetCustomGameTeamMaxPlayers(newTeam, GameRules:GetCustomGameTeamMaxPlayers(newTeam) + 1)
	end)
	Step("UpdateTeamSlot", function()
		PlayerResource:UpdateTeamSlot(pid, newTeam, PlayerResource:GetPlayerCountForTeam(newTeam))
	end)
	Step("SetCustomTeamAssignment", function() PlayerResource:SetCustomTeamAssignment(pid, newTeam) end)
	Step("player:SetTeam", function()
		local player = PlayerResource:GetPlayer(pid)
		if player then player:SetTeam(newTeam) end
	end)
	Step("max-", function()
		GameRules:SetCustomGameTeamMaxPlayers(oldTeam, math.max(0, GameRules:GetCustomGameTeamMaxPlayers(oldTeam) - 1))
	end)

	local now = PlayerResource:GetTeam(pid)
	if now ~= newTeam then
		print(string.format("[MatchOver] move pid %d: движок оставил в команде %d (хотели %d)", pid, now, newTeam))
		return false, "engine"
	end
	if ReconnectTeamFix then ReconnectTeamFix:Remember(pid, newTeam) end

	local hero = PlayerResource:GetSelectedHeroEntity(pid)
	local units = {}
	if hero and not hero:IsNull() then table.insert(units, hero) end
	local courier = Structures and Structures.GetCourier and Structures:GetCourier(pid)
	if courier and not courier:IsNull() then table.insert(units, courier) end
	if hero and LoneDruidBear and LoneDruidBear.GetBears then
		for _, b in ipairs(LoneDruidBear:GetBears(hero)) do table.insert(units, b) end
	end

	local fountain = FindFountain and FindFountain(newTeam)
	local base = fountain and fountain:GetAbsOrigin()

	for _, u in ipairs(units) do
		Step("unit team", function()
			if u:GetTeamNumber() ~= newTeam then u:SetTeam(newTeam) end
			if base then FindClearSpaceForUnit(u, base + RandomVector(150), true) end
		end)
		Timers:CreateTimer(function()
			if not u:IsNull() and ReloadUnitModifiers then pcall(ReloadUnitModifiers, u) end
		end)
	end

	print(string.format("[MatchOver] pid %d team %d -> %d", pid, oldTeam, newTeam))
	return true
end

-- Смена команды после конца матча (продолжение без рейтинга): игрок со всем,
-- что у него есть, переходит к противнику. Герой - на фонтан новой команды.
-- force - без проверок (чит-меню, консоль).
function M:ChangeTeam(pid, force)
	local oldTeam = PlayerResource:GetTeam(pid)
	local newTeam = oldTeam == DOTA_TEAM_GOODGUYS and DOTA_TEAM_BADGUYS or DOTA_TEAM_GOODGUYS

	if not force then
		if not self.free then return false, "not_now" end

		local hero = PlayerResource:GetSelectedHeroEntity(pid)
		if not hero or hero:IsNull() then return false, "no_hero" end
		if DuelLibrary and DuelLibrary.IsDuelActive and DuelLibrary:IsDuelActive() then return false, "duel" end
		if not hero:IsAlive() then return false, "dead" end

		-- считаем всех, кто держит место в команде (портрет); ушедших совсем убирает SweepLeavers
		local newCount, oldCount = self:ActiveCount(newTeam), self:ActiveCount(oldTeam)
		print(string.format("[MatchOver] change team pid %d: %d -> %d, игроков %d -> %d", pid, oldTeam, newTeam, oldCount, newCount))
		if newCount >= TEAM_LIMIT then return false, "team_full" end
		-- только в команду, где игроков меньше (после перехода не станет перекоса в другую сторону)
		if newCount >= oldCount then return false, "fewer_only" end
	end

	return self:MoveToTeam(pid, newTeam)
end

-- консоль: aa_change_team [pid] [force]. Без pid - свой игрок; force - без проверок
Convars:RegisterCommand("aa_change_team", function(_, a, b)
	local client = Convars:GetCommandClient()
	if not IsInToolsMode() and not GameRules:IsCheatMode() then
		print("[MatchOver] aa_change_team: только в тулзах или с читами")
		return
	end
	local pid = tonumber(a)
	if pid == nil then pid = client and client:GetPlayerID() or 0 end
	local force = a == "force" or b == "force"
	local ok, done, reason = pcall(M.ChangeTeam, M, pid, force)
	print(string.format("[MatchOver] aa_change_team %d%s: %s", pid, force and " force" or "",
		not ok and ("ошибка " .. tostring(done)) or (done and "готово" or ("отказ " .. tostring(reason)))))
end, "Смена команды: aa_change_team [pid] [force]", 0)

-- кнопка статистики у звезды: свежие цифры в end_game_stats (после финала - итог)
CustomGameEventManager:RegisterListener("aa_stats_request", function()
	if EndGameStats and EndGameStats.Snapshot then EndGameStats:Snapshot() end
end)
CustomGameEventManager:RegisterListener("aa_match_continue", function(_, data)
	local ok, err = pcall(M.OnContinue, M, data and tonumber(data.PlayerID), data and data.how == "leave" and "leave" or "continue")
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
