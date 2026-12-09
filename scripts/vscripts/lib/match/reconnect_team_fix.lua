-- Реконнект в чужую команду (плейтест 29.11): после раскидки лобби
-- (lib/match/lobby_leader.lua, SetCustomTeamAssignment) движок при реконнекте
-- перекидывал игрока в другую команду: без вижена своих, респ на вражеском
-- фонтане, курьер на чужой базе.
-- Команду каждого игрока запоминаем на старте игры (PRE_GAME) и дальше
-- возвращаем в неё и игрока, и героя, и курьера. Законная смена команды
-- (item_team_changer) обновляет запись через ReconnectTeamFix:Remember.

ReconnectTeamFix = ReconnectTeamFix or { teams = {} }

local function IsPlayTeam(t)
	return t == DOTA_TEAM_GOODGUYS or t == DOTA_TEAM_BADGUYS
end

function ReconnectTeamFix:Remember(pid, team)
	if IsPlayTeam(team) then self.teams[pid] = team end
end

local function MoveUnit(unit, team, pos)
	if not unit or unit:IsNull() or unit:GetTeamNumber() == team then return false end
	unit:SetTeam(team)
	if pos then FindClearSpaceForUnit(unit, pos, true) end
	Timers:CreateTimer(function()
		if not unit:IsNull() and ReloadUnitModifiers then pcall(ReloadUnitModifiers, unit) end
	end)
	return true
end

function ReconnectTeamFix:Fix(pid)
	local team = self.teams[pid]
	if not team then return end

	local playerTeam = PlayerResource:GetTeam(pid)

	if playerTeam ~= team then
		print(string.format("[ReconnectTeamFix] pid %d: player team %d -> %d", pid, playerTeam, team))

		if IsPlayTeam(playerTeam) then
			GameRules:SetCustomGameTeamMaxPlayers(team, GameRules:GetCustomGameTeamMaxPlayers(team) + 1)
			PlayerResource:SetPlayerTeam(pid, team)
			GameRules:SetCustomGameTeamMaxPlayers(playerTeam, math.max(0, GameRules:GetCustomGameTeamMaxPlayers(playerTeam) - 1))
		else
			PlayerResource:SetPlayerTeam(pid, team)
		end

		pcall(function() PlayerResource:SetCustomTeamAssignment(pid, team) end)

		local player = PlayerResource:GetPlayer(pid)
		if player then pcall(function() player:SetTeam(team) end) end
	end

	local hero = PlayerResource:GetSelectedHeroEntity(pid)
	local fountain = FindFountain and FindFountain(team)
	local base = fountain and fountain:GetAbsOrigin()

	if hero and not hero:IsNull() and hero:GetTeamNumber() ~= team then
		print(string.format("[ReconnectTeamFix] pid %d: hero team %d -> %d", pid, hero:GetTeamNumber(), team))
		-- героя не двигаем: может быть на дуэли, респ сам будет на своём фонтане
		MoveUnit(hero, team, nil)
	end

	local courier = Structures and Structures.GetCourier and Structures:GetCourier(pid)
	if courier and not courier:IsNull() and courier:GetTeamNumber() ~= team then
		print(string.format("[ReconnectTeamFix] pid %d: courier team %d -> %d", pid, courier:GetTeamNumber(), team))
		MoveUnit(courier, team, base and (base + RandomVector(150)) or nil)
	end
end

local function RememberAll()
	for pid = 0, DOTA_MAX_TEAM_PLAYERS - 1 do
		if PlayerResource:IsValidPlayerID(pid) and not ReconnectTeamFix.teams[pid] then
			ReconnectTeamFix:Remember(pid, PlayerResource:GetTeam(pid))
		end
	end
end

local function OnConnect(event)
	local pid = event.PlayerID
	if pid == nil and event.index then
		local player = EntIndexToHScript(event.index + 1)
		if player and player.GetPlayerID then pid = player:GetPlayerID() end
	end
	if pid == nil or pid < 0 then return end

	-- движок переставляет команду не сразу - проверяем несколько раз
	for _, delay in ipairs({ 0.1, 1, 3, 6 }) do
		Timers:CreateTimer(delay, function()
			local ok, err = pcall(ReconnectTeamFix.Fix, ReconnectTeamFix, pid)
			if not ok then print("[ReconnectTeamFix] " .. tostring(err)) end
			return nil
		end)
	end
end

ListenToGameEvent("player_reconnected", function(e) pcall(OnConnect, e) end, nil)
ListenToGameEvent("player_connect_full", function(e) pcall(OnConnect, e) end, nil)

-- запоминаем на PRE_GAME (раскидка лобби уже закончена), дальше страховка раз в 5 с
Timers:CreateTimer(1, function()
	local s = GameRules:State_Get()
	if s >= DOTA_GAMERULES_STATE_PRE_GAME and s <= DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then
		RememberAll()
		for pid, _ in pairs(ReconnectTeamFix.teams) do
			pcall(ReconnectTeamFix.Fix, ReconnectTeamFix, pid)
		end
	end
	if s > DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then return nil end
	return 5
end)
