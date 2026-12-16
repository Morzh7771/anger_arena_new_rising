if not IsServer() then return end

-- Плашки-алерты справа экрана (panorama hud_alert.js, событие "aa_hud_alert").
-- Объясняют игроку то, что происходит в матче и нигде больше не написано.
-- Каждая - один раз за игру тем, кому она нужна (команде или игроку);
-- исключения - тир нейтралок (на каждый новый) и союзник вышел/АФК (на
-- каждого игрока).
--
-- Кому показывать (H:Wants). Настройка игрока - вкладка "Подсказки" в меню со
-- звездой (panorama hints_settings.js -> ивент aa_hints_set, нет-таблица aa_hints):
--   mode "auto" (по умолчанию) - пока не открыт рейтинг (меньше CALIBRATION_GAMES
--        рейтинговых игр) и в первой игре на текущем патче; нет данных с бэкенда -
--        показываем;
--   mode "on" / "off" - всегда / никогда;
--   off[блок] - выключенные блоки (BLOCKS), действуют при "auto" и "on".
-- Исключение - блоки ALWAYS ("решающая дуэль", заменяет красную надпись по
-- центру): показываются всем всегда, при любом mode, выключаются только своим off.
-- Настройка хранится на бэкенде: POST /api/settings/hints, в ответах lookup и
-- /api/match/start поле hints; там же games (рейтинговые игры) и patch_games
-- (законченные игры на текущем патче).
--
-- Тест: чит-команда -alert <id> показывает плашку себе, без проверки "один раз"
-- и без настройки; -alert all - все по очереди; -alert - список. См. Commands:alert
-- в lib/chat_commands/cheat_commands.lua.

HudAlerts = HudAlerts or {}

local H = HudAlerts

H.once = H.once or {}               -- [ключ] = true, уже показано
H.teamKilledBoss = H.teamKilledBoss or {}  -- [команда] = убила настоящего босса (не Тормента)

local TEAMS = { DOTA_TEAM_GOODGUYS, DOTA_TEAM_BADGUYS }

-- боссы на миникарте - значок логова Рошана (minimap_roshancamp), тут та же морда
local ICON_ROSHAN  = "s2r://panorama/images/hud/icon_roshan_psd.vtex"
local ICON_KILLS   = "s2r://panorama/images/challenges/icon_challenges_xkills_png.vtex"
local ICON_DUEL    = "s2r://panorama/images/dota_plus/shop_killstreak_png.vtex"
local ICON_BOUNTY  = "s2r://panorama/images/hud/timer/bounty_rune_png.vtex"
-- опечатка widsom - валвовская, файл так и называется
local ICON_WISDOM  = "s2r://panorama/images/hud/timer/widsom_rune_png.vtex"
local ICON_FATIGUE = "s2r://panorama/images/spellicons/roshan_spell_block_png.vtex"
-- безумруд - тот же значок, что дота рисует у слота нейтралки
local ICON_NEUTRAL = "s2r://panorama/images/hud/neutral_currency_icon_png.vtex"
local ICON_GOLD    = "s2r://panorama/images/hud/icon_gold_psd.vtex"
local ICON_ALLY    = "s2r://panorama/images/hud/reborn/icon_disconnect_png.vtex"
-- наша книга силы (resource/flash3/images/items)
local ICON_TOME    = "raw://resource/flash3/images/items/tome_str_6.png"

-- Все плашки. Токены: #aa_alert_<id>_title / #aa_alert_<id>_text в addon_*.txt.
-- test - переменные для тестовой команды (настоящие подставляет вызов).
local DEFS = {
	goal                = { icon = ICON_KILLS,   style = "Goal",   duration = 12, test = function() return { limit = _G.KILL_LIMIT or 0 } end },
	bosses_spawned      = { icon = ICON_ROSHAN,  style = "Goal",   duration = 12 },
	enemy_first_boss    = { icon = ICON_ROSHAN,  style = "Danger", duration = 12 },
	no_boss_yet         = { icon = ICON_ROSHAN,  style = "Danger", duration = 14, test = function() return { min = 25 } end },
	boss_fatigue        = { icon = ICON_FATIGUE, style = "Info",   duration = 12, test = function() return { pct = 30, time = 150 } end },
	duel_soon           = { icon = ICON_DUEL,    style = "Goal",   duration = 14, test = function() return { sec = 15 } end },
	decisive_ours       = { icon = ICON_DUEL,    style = "Goal",   duration = 12 },
	decisive_enemy      = { icon = ICON_DUEL,    style = "Danger", duration = 12 },
	neutral_tier        = { icon = ICON_NEUTRAL, style = "Info",   duration = 12, test = function() return { tier = 2 } end },
	bounty_rune         = { icon = ICON_BOUNTY,  style = "Info",   duration = 12 },
	wisdom_rune         = { icon = ICON_WISDOM,  style = "Info",   duration = 12 },
	underdog            = { icon = ICON_GOLD,    style = "Info",   duration = 12, test = function() return { pct = 15 } end },
	ally_left           = { icon = ICON_ALLY,    style = "Danger", duration = 10, test = function() return { name = "Player" } end },
	enemy_left          = { icon = ICON_KILLS,   style = "Goal",   duration = 12, test = function() return { name = "Player", kills = 8 } end },
	ally_afk            = { icon = ICON_ALLY,    style = "Danger", duration = 10, test = function() return { name = "Player" } end },
	duel_double_kills   = { icon = ICON_DUEL,    style = "Danger", duration = 14, test = function() return { x = 2 } end },
	rich_tomes          = { icon = ICON_TOME,    style = "Info",   duration = 16, test = function() return { gold = "100 000" } end },
	match_over_free     = { icon = ICON_DUEL,    style = "Goal",   duration = 25 },
	aghanim_tormentor   = { icon = "s2r://panorama/images/items/ultimate_scepter_roshan_png.vtex", style = "Info", duration = 12 },
}

-- Блоки для настройки игрока (порядок - как во вкладке "Подсказки").
-- Токены названий: #aa_hints_block_<блок>.
local BLOCKS = { "decisive", "basics", "bosses", "economy", "team" }

-- не подсказка, а важное событие матча: видят все, mode не действует
local ALWAYS = { decisive = true }

local BLOCK_OF = {
	decisive_ours = "decisive", decisive_enemy = "decisive", duel_double_kills = "decisive",
	match_over_free = "decisive",
	goal = "basics", duel_soon = "basics",
	bosses_spawned = "bosses", enemy_first_boss = "bosses", no_boss_yet = "bosses",
	boss_fatigue = "bosses", aghanim_tormentor = "bosses",
	bounty_rune = "economy", wisdom_rune = "economy", neutral_tier = "economy", underdog = "economy", rich_tomes = "economy",
	ally_left = "team", enemy_left = "team", ally_afk = "team",
}

-- порядок для -alert all и списка
local ORDER = {
	"goal", "duel_soon", "bosses_spawned", "enemy_first_boss", "no_boss_yet", "boss_fatigue",
	"bounty_rune", "wisdom_rune", "neutral_tier", "aghanim_tormentor", "underdog", "rich_tomes",
	"duel_double_kills", "decisive_ours", "decisive_enemy", "match_over_free", "ally_left", "enemy_left", "ally_afk",
}

local SOUND = "ui.npe_objective_given"

-- Ник в плашке выводится html-подписью: убираем то, что сломает разметку.
local function SafeName(pid)
	local name = tostring(PlayerResource:GetPlayerName(pid) or "")

	name = name:gsub("[<>{}]", "")

	if name == "" then name = "?" end

	return name
end

local function Payload(id, vars)
	local def = DEFS[id]

	return {
		title    = "#aa_alert_" .. id .. "_title",
		text     = "#aa_alert_" .. id .. "_text",
		vars     = vars or {},
		icon     = def.icon,
		style    = def.style,
		duration = def.duration,
		sound    = SOUND,
	}
end

local function OtherTeam(team)
	return team == DOTA_TEAM_GOODGUYS and DOTA_TEAM_BADGUYS or DOTA_TEAM_GOODGUYS
end

local function IsPlayTeam(team)
	return team == DOTA_TEAM_GOODGUYS or team == DOTA_TEAM_BADGUYS
end

--------------------------------------------------------------------------------
-- настройка игрока: кому показывать
--------------------------------------------------------------------------------

local NET_TABLE = "aa_hints"
-- рейтинг открывается после стольких рейтинговых игр (бэкенд core.py, calibration_matches)
local CALIBRATION_GAMES = 5
local MODES = { auto = true, on = true, off = true }
local SAVE_DELAY = 1.5

local BLOCK_SET = {}
for _, b in ipairs(BLOCKS) do BLOCK_SET[b] = true end

H.prefs = H.prefs or {}             -- [pid] = { mode, off = { [блок] = true } }
H.prefsLoaded = H.prefsLoaded or {} -- [pid] = настройка уже взята с бэкенда или изменена игроком
H.info = H.info or {}               -- [pid] = { games, patch_games } с бэкенда
H.saveToken = H.saveToken or {}

function H:Prefs(pid)
	local p = self.prefs[pid]

	if not p then
		p = { mode = "auto", off = {} }
		self.prefs[pid] = p
	end

	return p
end

-- "auto" (по умолчанию) теперь = показывать всем всегда: опытные игроки
-- пропускали новые механики. Не хочешь - "Никогда" или блоки в настройках.
function H:AutoOn(pid)
	return true
end

function H:Wants(pid, id)
	local p = self:Prefs(pid)
	local block = BLOCK_OF[id]

	if block and ALWAYS[block] then return not p.off[block] end

	if p.mode == "off" then return false end
	if p.mode == "auto" and not self:AutoOn(pid) then return false end

	return not (block and p.off[block])
end

function H:Publish(pid)
	local p = self:Prefs(pid)
	local info = self.info[pid] or {}
	local off = {}

	for _, b in ipairs(BLOCKS) do off[b] = p.off[b] and 1 or 0 end

	CustomNetTables:SetTableValue(NET_TABLE, tostring(pid), {
		mode        = p.mode,
		off         = off,
		auto_on     = self:AutoOn(pid) and 1 or 0,
		games       = info.games or -1,
		patch_games = info.patch_games or -1,
		calib       = CALIBRATION_GAMES,
	})
end

-- CosmeticsCore:OnPlayersInfo: строка игрока из lookup / /api/match/start.
function H:OnPlayerInfo(pid, row)
	if type(row) ~= "table" then return end

	local info = self.info[pid] or {}

	info.games = tonumber(row.games) or info.games
	info.patch_games = tonumber(row.patch_games) or info.patch_games
	self.info[pid] = info

	-- настройку берём один раз: дальше игрок меняет её сам
	if not self.prefsLoaded[pid] and type(row.hints) == "table" then
		self.prefsLoaded[pid] = true

		local p = self:Prefs(pid)
		local mode = tostring(row.hints.mode or "auto")

		if MODES[mode] then p.mode = mode end

		p.off = {}

		if type(row.hints.off) == "table" then
			for _, b in pairs(row.hints.off) do
				if BLOCK_SET[tostring(b)] then p.off[tostring(b)] = true end
			end
		end
	end

	self:Publish(pid)
end

-- aa_hints_set { mode } | { block, on 0/1 }
function H:OnSet(data)
	local pid = data and data.PlayerID

	if pid == nil or not PlayerResource:IsValidPlayerID(pid) then return end

	local p = self:Prefs(pid)

	self.prefsLoaded[pid] = true

	local mode = data.mode ~= nil and tostring(data.mode) or nil

	if mode and MODES[mode] then p.mode = mode end

	local block = data.block ~= nil and tostring(data.block) or nil

	if block and BLOCK_SET[block] then
		p.off[block] = (tonumber(data.on) ~= 1) or nil
	end

	self:Publish(pid)
	self:Persist(pid)
end

-- на бэкенд с задержкой: щелчки подряд уходят одним запросом
function H:Persist(pid)
	local token = {}

	self.saveToken[pid] = token

	Timers:CreateTimer({ endTime = SAVE_DELAY, useGameTime = false, callback = function()
		if self.saveToken[pid] ~= token then return nil end

		self.saveToken[pid] = nil

		if not MatchTracker or not MatchTracker.SignedPost or not CosmeticsCore or not CosmeticsCore.SteamIdOf then return nil end

		local p = self:Prefs(pid)
		local off = {}

		for _, b in ipairs(BLOCKS) do
			if p.off[b] then table.insert(off, b) end
		end

		pcall(function()
			MatchTracker:SignedPost("/api/settings/hints", {
				steam_id = CosmeticsCore:SteamIdOf(pid),
				mode = p.mode,
				off = off,
			}, nil)
		end)

		return nil
	end })
end

if not H.setListening then
	H.setListening = true

	CustomGameEventManager:RegisterListener("aa_hints_set", function(_, data)
		local ok, err = pcall(H.OnSet, H, data)
		if not ok then print("[HudAlerts] set: " .. tostring(err)) end
	end)
end

--------------------------------------------------------------------------------
-- показ
--------------------------------------------------------------------------------

-- кому слать: { pid = N } | { team = N } | nil (обе команды)
local function Targets(to)
	if to and to.pid ~= nil then return { to.pid } end

	local out = {}

	for pid = 0, DOTA_MAX_TEAM_PLAYERS - 1 do
		if PlayerResource:IsValidPlayerID(pid) and not PlayerResource:IsFakeClient(pid) then
			local team = PlayerResource:GetTeam(pid)

			if (to and to.team ~= nil and team == to.team) or (not (to and to.team ~= nil) and IsPlayTeam(team)) then
				table.insert(out, pid)
			end
		end
	end

	return out
end

-- Показать сейчас - каждому адресату, если он хочет эту подсказку (force - тест).
function H:Show(id, to, vars, force)
	if not DEFS[id] then
		print("[HudAlerts] неизвестная плашка " .. tostring(id))
		return
	end

	local data = Payload(id, vars)

	for _, pid in ipairs(Targets(to)) do
		if force or self:Wants(pid, id) then
			local player = PlayerResource:GetPlayer(pid)
			if player then CustomGameEventManager:Send_ServerToPlayer(player, "aa_hud_alert", data) end
		end
	end
end

-- Показать, если по этому ключу ещё не показывали.
function H:ShowOnce(key, id, to, vars)
	if self.once[key] then return end

	self.once[key] = true
	self:Show(id, to, vars)
end

--------------------------------------------------------------------------------
-- события матча
--------------------------------------------------------------------------------

-- BossClass:Spawn. Торменторы (miniboss) не в счёт.
function H:OnBossSpawned(kind)
	if kind == "miniboss" then return end

	self:ShowOnce("bosses_spawned", "bosses_spawned")
end

-- BossClass:OnDeath. fatigueSec - на сколько команде повесили усталость (0 - нет).
function H:OnBossKilled(killerTeam, kind, fatigueSec, fatiguePct)
	if not IsPlayTeam(killerTeam) then return end

	-- первая усталость команды - объясняем, откуда она (и за Тормента тоже)
	if (fatigueSec or 0) > 0 then
		self:ShowOnce("boss_fatigue_" .. killerTeam, "boss_fatigue", { team = killerTeam },
			{ pct = fatiguePct or 30, time = math.floor(fatigueSec) })
	end

	if kind == "miniboss" then return end

	local first = not self.teamKilledBoss[killerTeam]
	self.teamKilledBoss[killerTeam] = true

	if not first then return end

	-- враги убили первого босса, а мы ещё ни одного
	local other = OtherTeam(killerTeam)

	if not self.teamKilledBoss[other] then
		self:ShowOnce("enemy_first_boss_" .. other, "enemy_first_boss", { team = other })
	end
end

-- DuelController:_OnTick, за несколько секунд до первой дуэли.
function H:OnFirstDuelSoon(sec)
	self:ShowOnce("duel_soon", "duel_soon", nil, { sec = sec })
end

-- DuelController:AddLastDuelTeam: команда набрала лимит убийств.
function H:OnKillLimitReached(team)
	if not IsPlayTeam(team) then return end

	self:ShowOnce("decisive_ours_" .. team, "decisive_ours", { team = team })
	self:ShowOnce("decisive_enemy_" .. OtherTeam(team), "decisive_enemy", { team = OtherTeam(team) })
end

-- DuelController:_StartDuel: первая дуэль, где убийства идут в лимит x mult.
function H:OnDoubleKillDuels(mult)
	self:ShowOnce("duel_double_kills", "duel_double_kills", nil, { x = mult or 2 })
end

-- MadstoneSystem:OnDuelEnd: открылся новый разряд нейтралок. На каждый разряд.
function H:OnNeutralTier(tier)
	self:ShowOnce("neutral_tier_" .. tostring(tier), "neutral_tier", nil, { tier = tier })
end

-- Руна активирована (AngelArena:OnRuneActivate). kind - "bounty" | "wisdom".
function H:OnRune(kind, team)
	if not IsPlayTeam(team) then return end

	if kind == "bounty" then
		self:ShowOnce("bounty_rune_" .. team, "bounty_rune", { team = team })
	elseif kind == "wisdom" then
		self:ShowOnce("wisdom_rune_" .. team, "wisdom_rune", { team = team })
	end
end

-- Underdog: у команды появился бафф отстающих.
-- бафф отстающих личный (lib/economy/underdog.lua): плашка игроку, один раз за игру
function H:OnUnderdog(pid, pct)
	if pid == nil or pid < 0 then return end

	self:ShowOnce("underdog_p" .. pid, "underdog", { pid = pid }, { pct = pct })
end

-- Купил или собрал Aghanim's Scepter - подсказка, что с Тормента падает
-- поглощаемый (item_ultimate_scepter_roshan). Один раз игроку. Слушаем и
-- появление в инвентаре, и покупку, и сборку - что придёт первым.
-- Поля - игровых событий (resource/game.gameevents 7.42):
--   dota_inventory_item_added { itemname, inventory_player_id, inventory_parent_entindex, ... }
--   dota_item_purchased / dota_item_combined { PlayerID, itemname }
-- НЕ item_entindex_const / inventory_parent_entindex_const - это поля фильтра
-- ItemAddedToInventoryFilter, в событии их нет: из-за этого плашка молчала.
local SCEPTER_ITEM = "item_ultimate_scepter"

function H:_OnItemAdded(event)
	if tostring(event.itemname or "") ~= SCEPTER_ITEM then return end

	local pid = tonumber(event.PlayerID) or tonumber(event.inventory_player_id)

	if pid == nil or pid < 0 then
		local unit = event.inventory_parent_entindex and EntIndexToHScript(event.inventory_parent_entindex)
		pid = unit and not unit:IsNull() and unit.GetPlayerOwnerID and unit:GetPlayerOwnerID() or nil
	end

	if pid == nil or pid < 0 then return end

	self:ShowOnce("aghanim_tormentor_" .. pid, "aghanim_tormentor", { pid = pid })
end

-- свой флаг: старый H.listening остаётся после перезагрузки скриптов, а новые
-- события надо подписать; обработчик берётся из H при каждом вызове
if not H.listeningScepter then
	H.listeningScepter = true

	for _, name in ipairs({ "dota_inventory_item_added", "dota_item_purchased", "dota_item_combined" }) do
		ListenToGameEvent(name, function(event)
			local ok, err = pcall(H._OnItemAdded, H, event)
			if not ok then print("[HudAlerts] item: " .. tostring(err)) end
		end, nil)
	end
end

-- Ливер (AngelArena:OnAbandoned, на него же lib/base/player.lua пропускает
-- "игроков" без героя - фантомный ID, который раньше "ливал" каждую игру).
-- Союзникам: его золото делится между ними.
function H:OnAllyLeft(pid, team)
	if not IsPlayTeam(team) or not PlayerResource:GetSelectedHeroEntity(pid) then return end

	self:ShowOnce("ally_left_" .. pid, "ally_left", { team = team }, { name = SafeName(pid) })
end

-- Врагам ушедшего: сколько убийств им засчитано (доля оставшихся до лимита).
function H:OnEnemyLeft(pid, team, kills)
	if not IsPlayTeam(team) or not PlayerResource:GetSelectedHeroEntity(pid) then return end
	if (kills or 0) <= 0 then return end

	self:ShowOnce("enemy_left_" .. pid, "enemy_left", { team = team }, { name = SafeName(pid), kills = kills })
end

-- АФК: сами смотрим раз в CHECK_PERIOD, своим союзникам.
local CHECK_PERIOD = 5

-- К этой минуте команда без единого убитого босса (Торменторы не в счёт)
-- получает плашку "пора убить босса".
local NO_BOSS_MINUTE = 25

function H:_CheckNoBoss()
	if GameRules:GetDOTATime(false, false) < NO_BOSS_MINUTE * 60 then return end

	for _, team in ipairs(TEAMS) do
		if not self.teamKilledBoss[team] then
			self:ShowOnce("no_boss_yet_" .. team, "no_boss_yet", { team = team }, { min = NO_BOSS_MINUTE })
		end
	end
end

-- столько золота на руках - плашка про книги атрибутов
local RICH_GOLD = 100000

function H:_CheckPlayers()
	if GameRules:State_Get() ~= DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then return end

	self:_CheckNoBoss()

	for pid = 0, DOTA_MAX_TEAM_PLAYERS - 1 do
		if PlayerResource:IsValidPlayerID(pid) and not PlayerResource:IsFakeClient(pid) then
			local team = PlayerResource:GetTeam(pid)

			if IsPlayTeam(team) and PlayerResource:GetSelectedHeroEntity(pid) then
				-- много золота на руках: подсказать про книги атрибутов
				if PlayerResource:GetGold(pid) >= RICH_GOLD then
					self:ShowOnce("rich_tomes_" .. pid, "rich_tomes", { pid = pid }, { gold = "100 000" })
				end

				if AfkTracker and PlayerResource:GetConnectionState(pid) == DOTA_CONNECTION_STATE_CONNECTED
					and AfkTracker:IsAfk(pid) then
					self:ShowOnce("ally_afk_" .. pid, "ally_afk", { team = team }, { name = SafeName(pid) })
				end
			end
		end
	end
end

if not H.started then
	H.started = true

	Timers:CreateTimer(CHECK_PERIOD, function()
		if GameRules:State_Get() > DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then return nil end

		local ok, err = pcall(H._CheckPlayers, H)
		if not ok then print("[HudAlerts] players: " .. tostring(err)) end

		return CHECK_PERIOD
	end)
end

-- Цель игры: через GOAL_DELAY после того, как в PRE_GAME выставлен лимит убийств.
-- Таймер по реальному времени: в PRE_GAME игра бывает на паузе.
local GOAL_DELAY = 2
-- скрипты перезагрузили посреди игры - цель уже не показываем
local GOAL_LATE = 60

if not H.goalStarted then
	H.goalStarted = true

	Timers:CreateTimer({ endTime = 1, useGameTime = false, callback = function()
		local state = GameRules:State_Get()

		if state > DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then return nil end

		local kl = CustomNetTables:GetTableValue("game_info", "kill_limit")

		if state < DOTA_GAMERULES_STATE_PRE_GAME or not kl or not kl.kl then return 1 end
		if GameRules:GetDOTATime(false, true) > GOAL_LATE then return nil end

		-- настройка во вкладке "Подсказки" должна быть видна и без ответа бэкенда
		for pid = 0, DOTA_MAX_TEAM_PLAYERS - 1 do
			if PlayerResource:IsValidPlayerID(pid) and not CustomNetTables:GetTableValue(NET_TABLE, tostring(pid)) then
				pcall(H.Publish, H, pid)
			end
		end

		Timers:CreateTimer({ endTime = GOAL_DELAY, useGameTime = false, callback = function()
			local now = CustomNetTables:GetTableValue("game_info", "kill_limit")

			H:ShowOnce("goal", "goal", nil, { limit = now and now.kl or kl.kl })

			return nil
		end })

		return nil
	end })
end

--------------------------------------------------------------------------------
-- тест
--------------------------------------------------------------------------------

function H:TestIds()
	return ORDER
end

-- Показать плашку игроку pid без проверки "один раз". id = "all" - все по очереди.
function H:Test(pid, id)
	if id == "all" then
		for i, name in ipairs(ORDER) do
			-- по 5 с: на экране держится 2-3 плашки, стопка не уезжает вниз
			Timers:CreateTimer((i - 1) * 5, function()
				H:Test(pid, name)
			end)
		end
		return true
	end

	local def = DEFS[id]

	if not def then return false end

	local vars = def.test and def.test() or {}

	if (id == "ally_left" or id == "ally_afk" or id == "enemy_left") and pid ~= nil then
		vars.name = SafeName(pid)
	end

	self:Show(id, { pid = pid }, vars, true)

	return true
end
