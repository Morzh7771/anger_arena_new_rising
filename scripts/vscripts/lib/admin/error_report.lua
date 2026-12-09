-- Ошибки Lua и лаги сервера -> события матча на бэкенд (через MatchTracker:Push).
--
--   lua_error   { where, msg, n }  - ошибка в колбэке; n - сколько раз этот
--               текст повторился с прошлой отправки (вместе с этой).
--   perf_spike  { ms, cb, cb_ms, worst, worst_ms } - тик таймеров дольше SPIKE_MS.
--   server_perf - раз в минуту, шлёт lib/admin/diag_log.lua.
--
-- Только наблюдение: ошибка печатается и пробрасывается дальше как раньше
-- (Guard делает error() тем же текстом). Библиотеку debug не трогаем - на
-- боевом сервере её нет.
--
-- Рекурсии нет: Report ставит флаг busy, Push идёт в pcall, плюс дедуп и
-- потолок событий на матч.

if not IsServer() then return end
if _G.ErrorReport then return end

ErrorReport = {}

local DEDUP_SEC   = 60   -- один текст не чаще раза в минуту
local MAX_ERRORS  = 50   -- lua_error на матч
local MSG_LEN     = 400
local SPIKE_MS    = 100  -- тик таймеров дольше - perf_spike
local SPIKE_GAP   = 10   -- сек между perf_spike
local MAX_SPIKES  = 30

local seen = {}        -- key -> { last = t, n = неотправленных повторов }
local sent = 0
local busy = false
local spikes = 0
local lastSpike = -1000

local function Now()
	return Time and Time() or 0
end

local function Push(etype, data)
	if not MatchTracker or not MatchTracker.Push then return end

	pcall(MatchTracker.Push, MatchTracker, etype, -1, data)
end

-- первая строка без traceback (в tools mode он есть), обрезанная
local function Clean(err)
	local s = tostring(err)
	local nl = string.find(s, "\n", 1, true)

	if nl then s = string.sub(s, 1, nl - 1) end
	if #s > MSG_LEN then s = string.sub(s, 1, MSG_LEN) end

	return s
end

function ErrorReport.Report(where, err)
	if busy then return end

	busy = true

	pcall(function()
		local msg = Clean(err)
		local key = tostring(where) .. "|" .. msg
		local e = seen[key]
		local now = Now()

		if e then
			e.n = e.n + 1

			if now - e.last < DEDUP_SEC then return end
		else
			e = { last = -1000, n = 1 }
			seen[key] = e
		end

		if sent >= MAX_ERRORS then return end

		sent = sent + 1
		Push("lua_error", { where = tostring(where), msg = msg, n = e.n })
		e.last = now
		e.n = 0
	end)

	busy = false
end

-- Обёртка колбэка: при ошибке шлём событие и пробрасываем ту же ошибку
-- (поведение и вывод в консоль движка прежние). Без лишних аллокаций на вызов.
local function Finish(where, ok, ...)
	if ok then return ... end

	local err = ...

	ErrorReport.Report(where, err)
	error(err, 0)
end

function ErrorReport.Guard(where, fn)
	if type(fn) ~= "function" then return fn end

	return function(...)
		return Finish(where, pcall(fn, ...))
	end
end

-- из Timers:_Think, только в ветке медленного кадра
function ErrorReport.Spike(ms, cbCount, cbMs, worst, worstMs)
	if ms < SPIKE_MS or spikes >= MAX_SPIKES then return end

	local now = Now()

	if now - lastSpike < SPIKE_GAP then return end

	lastSpike = now
	spikes = spikes + 1

	Push("perf_spike", {
		ms = math.floor(ms),
		cb = cbCount,
		cb_ms = math.floor(cbMs),
		worst = worst,
		worst_ms = math.floor(worstMs or 0),
	})
end

function ErrorReport.PushPerf(data)
	Push("server_perf", data)
end

-- ---------------------------------------------------------- точки перехвата

-- ListenToGameEvent: все слушатели, зарегистрированные после загрузки модуля
if type(ListenToGameEvent) == "function" then
	local origListen = ListenToGameEvent

	ListenToGameEvent = function(name, fn, ctx)
		return origListen(name, ErrorReport.Guard("event:" .. tostring(name), fn), ctx)
	end
end
