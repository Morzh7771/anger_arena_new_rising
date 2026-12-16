if not IsServer() then return end

-- "Отстающая команда" (2026-11-16) - механика камбэка, модификатор modifiers/modifier_aa_underdog.lua.
--
-- Раз в CHECK_PERIOD с до UNTIL_MIN-й минуты сравниваем нетворс команд (кошелёк + запас сверх
-- 50 000 + предметы). Отставание = 1 - НВ отстающих / НВ лидеров.
--   отставание <= GAP_START       - баффа нет;
--   GAP_START..GAP_FULL (15..45%, с 2026-12-15; было 30..60%) - бафф растёт линейно от 0 до MAX_PCT;
--   >= GAP_FULL - MAX_PCT (30%, до 10:00 x1.5): +N% золота, +N% урона по крипам, -N% урона от крипов.
--   Лидеру - modifier_aa_dominating: крипы с вражеской половины дают до LEAD_MAX_PCT % меньше золота.
-- Условие по убийствам: если отстающая по нетворсу команда ВПЕРЕДИ по убийствам - баффа нет
-- (это раздача фарма, а не проигрыш: один фармит, четверо гангают).
-- Пороги подобраны по 174 матчам (2026-11-16): медианный разрыв 35-40%, при разрыве >45%
-- отстающие выигрывают 16-18% игр, к 30-й минуте - 8%.

Underdog = Underdog or {}

local U = Underdog

local CHECK_PERIOD = 10
local UNTIL_MIN = 30
-- 2026-12-15: пороги 30/60% -> 15/45%; по разбору 226 игр 1.11 при отрыве 15-30% на 10-й минуте
-- лидер выигрывал 66%, а бафф ещё не включался
local GAP_START = 0.15
local GAP_FULL = 0.45
local MAX_PCT = 30
-- до EARLY_MIN-й минуты бафф отстающих x EARLY_MULT: отрыв строится на 5-10-й минуте
local EARLY_MIN = 10
local EARLY_MULT = 1.5
local MODIFIER = "modifier_aa_underdog"
-- Лидер: крипы с вражеской половины карты дают меньше золота (до 30-й минуты, сила от разрыва,
-- без раннего множителя). Половина = префикс спавнера RADIANT_/DIRE_ (creep.spawner_info.name);
-- крипы без стороны (мид, медведи) не режутся. Модификатор - modifiers/modifier_aa_dominating.lua.
local LEAD_MAX_PCT = 30
local LEAD_MODIFIER = "modifier_aa_dominating"
local TEAMS = { DOTA_TEAM_GOODGUYS, DOTA_TEAM_BADGUYS }

U.pct = U.pct or {} -- [pid] = текущая сила личного баффа, % (с 2026-12-15 бафф личный)
U.lead = U.lead or {} -- [team] = насколько меньше золота с крипов вражеской половины, %

-- нетворс игрока с запасом сверх кошелька (AngelArena:GiveGold копит его в tPlayers[pid].gold)
local function NetWorth(pid)
	return AANetWorth:Get(pid)
end

local function TeamStats(team)
	local nw, kills = 0, 0

	for pid = 0, DOTA_MAX_TEAM_PLAYERS - 1 do
		if PlayerResource:IsValidPlayerID(pid) and PlayerResource:GetTeam(pid) == team then
			-- 1.11f: предметы ливнувшего не держат нетворс его команды (его золото и так раздано союзникам).
			-- Киллы - движковые киллы игроков: убийства, засчитанные врагам за лив (_G.Kills), сюда не входят.
			if not PlayerResource:IsAbandoned(pid) then
				nw = nw + NetWorth(pid)
			end
			kills = kills + (PlayerResource:GetKills(pid) or 0)
		end
	end

	return nw, kills
end

-- сила баффа для команды team против other
local function CalcPct(team, other)
	local nw, kills = TeamStats(team)
	local onw, okills = TeamStats(other)

	if onw <= 0 or nw >= onw then return 0 end
	if kills > okills then return 0 end

	local gap = 1 - nw / onw

	if gap <= GAP_START then return 0 end

	return math.min(1, (gap - GAP_START) / (GAP_FULL - GAP_START))
end

local function SetHeroModifier(team, name, pct)
	for pid = 0, DOTA_MAX_TEAM_PLAYERS - 1 do
		if PlayerResource:IsValidPlayerID(pid) and PlayerResource:GetTeam(pid) == team then
			local hero = PlayerResource:GetSelectedHeroEntity(pid)

			if hero and not hero:IsNull() then
				local mod = hero:FindModifierByName(name)

				if pct > 0 then
					if not mod then mod = hero:AddNewModifier(hero, nil, name, {}) end
					if mod and mod:GetStackCount() ~= pct then mod:SetStackCount(pct) end
				elseif mod then
					mod:Destroy()
				end
			end
		end
	end
end

local function ApplyLead(team, pct)
	U.lead[team] = pct
	SetHeroModifier(team, LEAD_MODIFIER, pct)
end

-- Личный бафф (2026-12-15): свой нетворс против СРЕДНЕГО нетворса вражеской команды.
-- Раскормленный в отстающей команде баффа не получает, бедные - получают, даже если
-- команда в сумме не отстаёт. Условие по убийствам - командное, как раньше.
local function ApplyPlayer(pid, pct)
	-- бафф только что появился - плашка игроку, один раз за игру (lib/match/hud_alerts.lua)
	if pct > 0 and (U.pct[pid] or 0) <= 0 and HudAlerts then
		pcall(HudAlerts.OnUnderdog, HudAlerts, pid, pct)
	end

	U.pct[pid] = pct

	local hero = PlayerResource:GetSelectedHeroEntity(pid)
	if not hero or hero:IsNull() then return end
	local mod = hero:FindModifierByName(MODIFIER)
	if pct > 0 then
		if not mod then mod = hero:AddNewModifier(hero, nil, MODIFIER, {}) end
		if mod and mod:GetStackCount() ~= pct then mod:SetStackCount(pct) end
	elseif mod then
		mod:Destroy()
	end
end

local function TeamPids(team)
	local out = {}
	for pid = 0, DOTA_MAX_TEAM_PLAYERS - 1 do
		if PlayerResource:IsValidPlayerID(pid) and PlayerResource:GetTeam(pid) == team then table.insert(out, pid) end
	end
	return out
end

local function ApplyTeam(team, other, early)
	local _, kills = TeamStats(team)
	local _, okills = TeamStats(other)
	local sum, n = 0, 0
	for _, pid in ipairs(TeamPids(other)) do
		if not PlayerResource:IsAbandoned(pid) then sum = sum + NetWorth(pid); n = n + 1 end
	end
	local avg = n > 0 and sum / n or 0

	for _, pid in ipairs(TeamPids(team)) do
		local pct = 0
		if early and avg > 0 and not PlayerResource:IsAbandoned(pid) then
			local gap = 1 - NetWorth(pid) / avg
			if gap > GAP_START then
				local k = math.min(1, (gap - GAP_START) / (GAP_FULL - GAP_START))
				-- команда впереди по убийствам - бафф в полсилы (2026-12-15, было: нет баффа)
				local kill_mult = kills > okills and 0.5 or 1
				pct = math.floor(MAX_PCT * early * k * kill_mult + 0.5)
			end
		end
		ApplyPlayer(pid, pct)
	end
end

function U:Tick()
	local state = GameRules:State_Get()

	if state > DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then return nil end

	if state == DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then
		local minutes = GameRules:GetDOTATime(false, false) / 60

		if minutes >= UNTIL_MIN then
			-- после 30-й минуты механики нет: снимаем и больше не считаем
			for _, team in ipairs(TEAMS) do ApplyTeam(team, nil, nil) ApplyLead(team, 0) end

			return nil
		end

		local early = minutes < EARLY_MIN and EARLY_MULT or 1
		-- личный бафф отстающим
		ApplyTeam(DOTA_TEAM_GOODGUYS, DOTA_TEAM_BADGUYS, early)
		ApplyTeam(DOTA_TEAM_BADGUYS, DOTA_TEAM_GOODGUYS, early)
		-- штраф лидеру - от разрыва нетворсов КОМАНД (CalcPct: отставание team от other)
		local kg = CalcPct(DOTA_TEAM_GOODGUYS, DOTA_TEAM_BADGUYS)
		local kb = CalcPct(DOTA_TEAM_BADGUYS, DOTA_TEAM_GOODGUYS)
		ApplyLead(DOTA_TEAM_BADGUYS, math.floor(LEAD_MAX_PCT * kg + 0.5))
		ApplyLead(DOTA_TEAM_GOODGUYS, math.floor(LEAD_MAX_PCT * kb + 0.5))
	end

	return CHECK_PERIOD
end

-- множитель золота для AngelArena:GoldFilter
function U:GoldMult(pid)
	local pct = U.pct[pid] or 0

	return 1 + pct / 100
end

-- множитель золота за крипа: лидер, крип с вражеской половины (side = 2/3, nil - без стороны)
function U:CreepGoldMult(pid, side)
	local team = PlayerResource:GetTeam(pid)
	local pct = U.lead[team] or 0
	if pct <= 0 or not side or side == team then return 1 end
	return 1 - pct / 100
end

-- сторона крипа по имени спавнера
function U:CreepSide(creep)
	local info = creep and creep.spawner_info
	local name = info and info.name
	if type(name) ~= "string" then return nil end
	if name:find("^RADIANT") then return DOTA_TEAM_GOODGUYS end
	if name:find("^DIRE") then return DOTA_TEAM_BADGUYS end
	return nil
end

if not U.started then
	U.started = true

	Timers:CreateTimer(CHECK_PERIOD, function()
		local ok, res = pcall(U.Tick, U)

		if not ok then
			print("[Underdog] tick: " .. tostring(res))

			return CHECK_PERIOD
		end

		return res
	end)
end
