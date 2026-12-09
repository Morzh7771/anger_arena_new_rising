--[[
	Кулдауны предметов в тайнике (стеше).

	В доте кулдаун предмета в тайнике идёт, кроме Refresher Orb и Hand of Midas
	(у них он стоит, пока предмет в тайнике). У нас кулдауны в тайнике стояли у всех.

	Раз в TICK секунд смотрим предметы в слотах тайника всех героев игроков:
	  - обычный предмет: если оставшийся кулдаун не уменьшился (движок держит
	    его на паузе), уменьшаем сами на прошедшее время;
	  - Refresher / Midas: если кулдаун пошёл, возвращаем значение, с которым
	    предмет лёг в тайник.
	Предмету, который только что вышел из тайника, ещё раз сверяем кулдаун:
	если движок при выходе вернул старое (замороженное) значение - ставим наше.
	Если движок сам ведёт кулдауны правильно, код ничего не меняет.
]]

StashCooldown = StashCooldown or {}

local TICK = 0.5
local SLOT_FIRST = DOTA_STASH_SLOT_1 or 9
local SLOT_LAST = DOTA_STASH_SLOT_6 or 14
local EPS = 0.25

local function IsPausedInStash(item)
	local name = item:GetAbilityName() or ""
	return string.find(name, "refresher", 1, true) ~= nil or string.find(name, "midas", 1, true) ~= nil
end

local function SetRemaining(item, value)
	item:EndCooldown()
	if value > 0.05 then item:StartCooldown(value) end
end

function StashCooldown:Init()
	if self.started then return end
	self.started = true
	self.track = {}
	self.last = GameRules:GetGameTime()
	Timers:CreateTimer(TICK, function()
		local ok, err = pcall(self.Tick, self)
		if not ok then print("[StashCooldown] " .. tostring(err)) end
		return TICK
	end)
end

function StashCooldown:Tick()
	local now = GameRules:GetGameTime()
	local dt = now - (self.last or now)
	self.last = now
	if dt <= 0 then return end

	local seen = {}

	for pid = 0, DOTA_MAX_TEAM_PLAYERS - 1 do
		if PlayerResource:IsValidPlayerID(pid) then
			local hero = PlayerResource:GetSelectedHeroEntity(pid)
			if hero and not hero:IsNull() then
				for slot = SLOT_FIRST, SLOT_LAST do
					local item = hero:GetItemInSlot(slot)
					if item and not item:IsNull() then
						local rem = item:GetCooldownTimeRemaining()
						local entry = self.track[item]
						if rem > 0 then
							if IsPausedInStash(item) then
								local frozen = entry and entry.frozen or rem
								if rem < frozen - EPS then SetRemaining(item, frozen) end
								self.track[item] = { frozen = frozen, rem = frozen }
							else
								local expected = entry and entry.rem and (entry.rem - dt)
								if expected and rem > expected + EPS then
									rem = math.max(0, expected)
									SetRemaining(item, rem)
								end
								self.track[item] = { rem = rem }
							end
							seen[item] = true
						end
					end
				end
			end
		end
	end

	-- вышли из тайника (или откатились): последняя сверка и забываем
	for item, entry in pairs(self.track) do
		if not seen[item] then
			if item and not item:IsNull() and entry.rem and not entry.frozen then
				local expected = entry.rem - dt
				local rem = item:GetCooldownTimeRemaining()
				-- только если это то самое замороженное значение, а не новый кулдаун после применения
				if rem > math.max(0, expected) + EPS and math.abs(rem - entry.rem) <= EPS then
					SetRemaining(item, math.max(0, expected))
				end
			end
			self.track[item] = nil
		end
	end
end

return StashCooldown
