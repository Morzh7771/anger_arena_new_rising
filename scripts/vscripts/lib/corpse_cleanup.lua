-- Чистка трупов крипов лагерей: через CORPSE_DELAY с после смерти труп удаляется.
-- Иначе мёртвые крипы ещё долго лежат сущностями на карте, а их у нас под 480 живых.
-- Идея из Angel Arena Reload (game/entity_cleanup). Подключение: addon_game_mode.lua,
-- колбэк смерти CreepSpawner. Боссы, герои, здания и реинкарнация не трогаются.

if not IsServer() then return end
if CorpseCleanup ~= nil then return end

CorpseCleanup = { queue = {}, removed = 0 }

local C = CorpseCleanup
local CORPSE_DELAY = 3
local TICK = 0.5

local function CanRemove(unit)
	if not unit or unit:IsNull() or unit:IsAlive() then return false end
	if unit:IsHero() or unit:IsBuilding() or unit:IsCourier() or unit.IsAngelArenaBoss then return false end
	if unit.IsReincarnating and unit:IsReincarnating() then return false end
	return true
end

function C:OnCreepDeath(arg)
	local unit = arg and arg.creep
	if not unit or unit:IsNull() or unit.IsAngelArenaBoss then return end

	table.insert(self.queue, { unit = unit, t = GameRules:GetGameTime() + CORPSE_DELAY })

	if not self.ticking then
		self.ticking = true
		Timers:CreateTimer(TICK, function() return C:Tick() end)
	end
end

function C:Tick()
	local now = GameRules:GetGameTime()
	local keep = {}

	for _, e in ipairs(self.queue) do
		if e.t > now then
			keep[#keep + 1] = e
		elseif CanRemove(e.unit) then
			UTIL_Remove(e.unit)
			self.removed = self.removed + 1
		end
	end

	self.queue = keep

	if #keep == 0 then
		self.ticking = false
		return nil
	end

	return TICK
end
