-- Общие правила всех боссов (1.11f). Вешает BossSpawner:SpawnBoss (и тест aa_boss).
--   * Сбитый каст: замах (ability phase) прервали станом/сайленсом - способность
--     уходит в полный КД, босс не перекастует её сразу.
--   * Анти-пермастан: контроль копится; суммарно больше CC_GRACE сек (перерывы
--     до CC_BREAK сек не сбрасывают счёт) - modifier_boss_cc_resist набирает
--     +CC_RESIST_PER_SEC% Status Resistance в сек, до CC_RESIST_MAX%.
--     CC_RESET сек без контроля - всё сбрасывается.
--   * Жуки Weaver (The Swarm): босс бьёт присосавшегося жука первым, удар
--     снимает SWARM_HITS попадания (как Рошан).

modifier_boss_mechanics = modifier_boss_mechanics or class({})
local mod = modifier_boss_mechanics

modifier_boss_cc_resist = modifier_boss_cc_resist or class({})
local resist = modifier_boss_cc_resist

local TICK              = 0.2 -- лаги 1.11f: было 0.05 (20 раз/с на каждом боссе весь матч)
local CC_GRACE          = 4
local CC_BREAK          = 2
local CC_RESET          = 6
local CC_RESIST_PER_SEC = 20
local CC_RESIST_MAX     = 100

local SWARM_UNIT  = "npc_dota_weaver_swarm"
local SWARM_HITS  = 2
local SWARM_RANGE = 300

function mod:IsHidden()      return true  end
function mod:IsPurgable()    return false end
function mod:RemoveOnDeath() return true  end

function mod:OnCreated()
	if not IsServer() then return end
	self.pending = {}
	self.ccTime = 0
	self.lastCC = -100
	self.resist = 0
	self.swarmTick = 0
	self:StartIntervalThink(TICK)
end

function mod:DeclareFunctions()
	return {
		MODIFIER_EVENT_ON_ABILITY_START,
		MODIFIER_EVENT_ON_ABILITY_EXECUTED,
		MODIFIER_EVENT_ON_ATTACK_LANDED,
		MODIFIER_EVENT_ON_ATTACK_FAIL,
		MODIFIER_EVENT_ON_ATTACK,
	}
end

function mod:OnAbilityStart(params)
	if params.unit ~= self:GetParent() then return end
	local ab = params.ability
	if ab and not ab:IsNull() and not ab:IsItem() then self.pending[ab] = true end
end

function mod:OnAbilityExecuted(params)
	if params.unit ~= self:GetParent() then return end
	if params.ability then self.pending[params.ability] = nil end
end

local function Controlled(u)
	return u:IsStunned() or u:IsHexed() or u:IsFrozen() or u:IsSilenced() or u:IsRooted() or u:IsCommandRestricted()
end

function mod:OnIntervalThink()
	local parent = self:GetParent()
	if not parent:IsAlive() then return end

	-- сбитые замахи
	for ab in pairs(self.pending) do
		if ab:IsNull() then
			self.pending[ab] = nil
		elseif not ab:IsInAbilityPhase() then
			self.pending[ab] = nil
			if ab:GetCooldownTimeRemaining() == 0 then
				ab:StartCooldown(ab:GetEffectiveCooldown(ab:GetLevel() - 1))
			end
		end
	end

	-- анти-пермастан
	local now = GameRules:GetGameTime()
	if Controlled(parent) then
		if now - self.lastCC > CC_BREAK then self.ccTime = 0 end
		self.lastCC = now
		self.ccTime = self.ccTime + TICK
		if self.ccTime > CC_GRACE then
			self.resist = math.min(CC_RESIST_MAX, self.resist + CC_RESIST_PER_SEC * TICK)
		end
	elseif now - self.lastCC >= CC_RESET then
		self.ccTime = 0
		self.resist = 0
	end
	self:SyncResist(parent)

	-- жуки Weaver
	self.swarmTick = self.swarmTick + TICK
	if self.swarmTick >= 0.5 then
		self.swarmTick = 0
		parent.aa_swarm = self:FindSwarm(parent)
	end
end

function mod:SyncResist(parent)
	local stacks = math.floor(self.resist)
	if stacks == self.syncedStacks then return end
	self.syncedStacks = stacks
	local m = parent:FindModifierByName("modifier_boss_cc_resist")
	if stacks <= 0 then
		if m then m:Destroy() end
		return
	end
	if not m then m = parent:AddNewModifier(parent, nil, "modifier_boss_cc_resist", { duration = -1 }) end
	if m and m:GetStackCount() ~= stacks then m:SetStackCount(stacks) end
end

-- жук The Swarm, присосавшийся к боссу
function mod:FindSwarm(parent)
	local list = FindUnitsInRadius(parent:GetTeamNumber(), parent:GetAbsOrigin(), nil, SWARM_RANGE,
		DOTA_UNIT_TARGET_TEAM_ENEMY, DOTA_UNIT_TARGET_ALL,
		DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES + DOTA_UNIT_TARGET_FLAG_INVULNERABLE + DOTA_UNIT_TARGET_FLAG_OUT_OF_WORLD,
		FIND_CLOSEST, false)
	for _, u in ipairs(list) do
		if u:GetUnitName() == SWARM_UNIT and u:IsAlive() then return u end
	end
end

-- промах (уворот) - тоже удар: босс не застрял
function mod:OnAttackFail(params)
	if params.attacker ~= self:GetParent() then return end
	params.attacker.aa_last_hit_at = GameRules:GetGameTime()
end

function mod:OnAttackLanded(params)
	if params.attacker ~= self:GetParent() then return end
	-- для Attack в lib/ai/ai_actions.lua: босс реально бьёт, не застрял
	params.attacker.aa_last_hit_at = GameRules:GetGameTime()
	local t = params.target
	if not t or t:IsNull() or t:IsHero() or t:IsBuilding() then return end

	-- Как Рошан в доте: юнитам, у которых ХП = число попаданий (жук Weaver,
	-- варды, птица Huntress, яйцо Феникса...), удар босса снимает SWARM_HITS делений.
	-- Такой юнит узнаём по факту, без списков и порогов ХП: удар с уроном больше 1
	-- снял ровно 1 ХП. ХП до удара - из OnAttack (замах), после - через кадр.
	local before = self.preHp and self.preHp[t]
	if self.preHp then self.preHp[t] = nil end
	if not before or (params.damage or 0) <= 1 then return end

	local attacker = params.attacker
	Timers:CreateTimer(FrameTime(), function()
		if t:IsNull() or not t:IsAlive() then return end
		local hp = t:GetHealth()
		if before - hp ~= 1 then return end
		local want = before - SWARM_HITS
		if want <= 0 then
			t:Kill(nil, attacker)
		else
			t:SetHealth(want)
		end
	end)
end

function mod:OnAttack(params)
	if params.attacker ~= self:GetParent() then return end
	local t = params.target
	if not t or t:IsNull() or not t.GetHealth then return end
	self.preHp = self.preHp or setmetatable({}, { __mode = "k" })
	self.preHp[t] = t:GetHealth()
end

--------------------------------------------------------------------------------
-- Видимый бафф анти-пермастана: стаки = % Status Resistance.

function resist:IsHidden()      return false end
function resist:IsDebuff()      return false end
function resist:IsPurgable()    return false end
function resist:RemoveOnDeath() return true  end
function resist:GetTexture()    return "roshan_spell_block" end

function resist:DeclareFunctions()
	return { MODIFIER_PROPERTY_STATUS_RESISTANCE_STACKING, MODIFIER_PROPERTY_TOOLTIP }
end

function resist:GetModifierStatusResistanceStacking() return self:GetStackCount() end
function resist:OnTooltip() return self:GetStackCount() end
