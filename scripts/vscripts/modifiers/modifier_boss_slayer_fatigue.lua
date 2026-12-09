-- Усталость после убийства босса: -30% урона по боссам за каждое убийство.
-- Вешается на всех героев команды, убившей босса (BossClass:OnDeath), в том
-- числе на мёртвых.
-- Каждое убийство - свой стак со своим таймером (spawn_interval убитого
-- босса): 3 убийства = -90%, стаки спадают по одному, когда истекает их время.
-- Подконтрольные юниты (самоны, иллюзии) режутся через хозяина: проверка
-- в modifier_boss_power смотрит модификатор и на атакующем, и на его герое.
--
-- Время стаков живёт не в модификаторе, а в BossSlayerFatigue.expires[playerID]:
-- модификатор слетал со смертью/репиком, а с ним и усталость. Теперь на
-- каждом npc_spawned героя (респавн, репик) модификатор вешается заново
-- с оставшимися стаками.

modifier_boss_slayer_fatigue = class({})

BOSS_SLAYER_FATIGUE_PCT = 30

BossSlayerFatigue = BossSlayerFatigue or { expires = {} }

-- живые (не истёкшие) времена окончания стаков игрока
function BossSlayerFatigue:List(pid)
	if pid == nil or pid < 0 then return nil end
	local list = self.expires[pid]
	if not list then
		list = {}
		self.expires[pid] = list
	end
	local now = GameRules:GetGameTime()
	for i = #list, 1, -1 do
		if list[i] <= now then table.remove(list, i) end
	end
	return list
end

-- новое убийство: стак игроку, и на героя (живого или мёртвого), если он есть
function BossSlayerFatigue:Add(pid, duration)
	local list = self:List(pid)
	if not list or duration <= 0 then return end
	table.insert(list, GameRules:GetGameTime() + duration)
	self:Apply(pid)
end

function BossSlayerFatigue:Apply(pid)
	local hero = PlayerResource:GetSelectedHeroEntity(pid)
	if not hero or hero:IsNull() then return end
	local list = self:List(pid)
	if not list or #list == 0 then return end
	local m = hero:FindModifierByName("modifier_boss_slayer_fatigue")
	if m then
		m:Sync()
	else
		hero:AddNewModifier(hero, nil, "modifier_boss_slayer_fatigue", { duration = -1 })
	end
end

function BossSlayerFatigue:Clear(pid)
	self.expires[pid] = nil
end

if IsServer() and not BossSlayerFatigue.listening then
	BossSlayerFatigue.listening = true
	ListenToGameEvent("npc_spawned", function(event)
		local unit = event.entindex and EntIndexToHScript(event.entindex)
		if not unit or unit:IsNull() or not unit.IsRealHero or not unit:IsRealHero() then return end
		local pid = unit:GetPlayerOwnerID()
		-- модификатор ещё не на юните в момент события: ждём кадр
		Timers:CreateTimer(0.1, function()
			if unit:IsNull() then return end
			if PlayerResource:GetSelectedHeroEntity(pid) ~= unit then return end
			BossSlayerFatigue:Apply(pid)
		end)
	end, nil)
end

function modifier_boss_slayer_fatigue:IsHidden() return false end
function modifier_boss_slayer_fatigue:IsDebuff() return true end
function modifier_boss_slayer_fatigue:IsPurgable() return false end
function modifier_boss_slayer_fatigue:RemoveOnDeath() return false end
function modifier_boss_slayer_fatigue:DestroyOnExpire() return false end
function modifier_boss_slayer_fatigue:GetTexture() return "roshan_spell_block" end

-- Итоговое снижение урона, % (не больше 100).
function modifier_boss_slayer_fatigue:GetReductionPct()
	return math.min(100, self:GetStackCount() * BOSS_SLAYER_FATIGUE_PCT)
end

function modifier_boss_slayer_fatigue:OnCreated(kv)
	if not IsServer() then return end
	self.pid = self:GetParent():GetPlayerOwnerID()
	self:Sync()
	self:StartIntervalThink(0.5)
end

function modifier_boss_slayer_fatigue:OnIntervalThink()
	self:Sync()
end

-- Число стаков и полоска длительности - до самого позднего стака.
function modifier_boss_slayer_fatigue:Sync()
	local list = BossSlayerFatigue:List(self.pid)
	if not list or #list == 0 then
		self:Destroy()
		return
	end
	local last = 0
	for _, t in ipairs(list) do last = math.max(last, t) end
	if self:GetStackCount() ~= #list then self:SetStackCount(#list) end
	local left = last - GameRules:GetGameTime()
	if math.abs(self:GetRemainingTime() - left) > 0.1 then self:SetDuration(left, true) end
end

function modifier_boss_slayer_fatigue:DeclareFunctions()
	return { MODIFIER_PROPERTY_TOOLTIP }
end

-- в подсказке и пинге без потолка (4 стака = 120%), урон режется не больше чем до нуля
function modifier_boss_slayer_fatigue:OnTooltip() return self:GetStackCount() * BOSS_SLAYER_FATIGUE_PCT end
