-- Дагон копит силу за убийства героев (2026-12-15), как Урна копит заряды.
-- Убийство засчитывается, если герой-враг умер от Дагона владельца или в течение
-- KILL_WINDOW сек. после попадания его Дагона. Каждый заряд: +DAMAGE_PER_STACK% урона Дагона.
-- Сколько убийств нужно на следующий заряд: 1, 2, 2, 3, 3, 4, 4 ... (floor(k/2) + 1).
-- Прогресс живёт на герое: не пропадает при апгрейде Дагона и после смерти.
-- Видно в модификаторе modifier_item_dagon_kills_aa: число на значке - сколько убийств
-- осталось до следующего заряда, в описании - текущий бонус урона.

DagonKills = DagonKills or {}

local KILL_WINDOW = 3
local DAMAGE_PER_STACK = 10
local MOD = "modifier_item_dagon_kills_aa"

LinkLuaModifier(MOD, "items/dagon_kills", LUA_MODIFIER_MOTION_NONE)

local function Need(stack) -- убийств на заряд номер stack (1, 2, ...)
	return math.floor(stack / 2) + 1
end

local function Data(hero)
	hero.aa_dagon_kills = hero.aa_dagon_kills or { stacks = 0, progress = 0 }
	return hero.aa_dagon_kills
end

local function Owner(unit)
	if not unit or unit:IsNull() then return nil end
	if unit:IsRealHero() then return unit end
	local o = unit.GetPlayerOwner and unit:GetPlayerOwner()
	return o and o.GetAssignedHero and o:GetAssignedHero() or nil
end

-- множитель урона Дагона
function DagonKills:Mult(caster)
	local hero = Owner(caster)
	if not hero then return 1 end
	return 1 + Data(hero).stacks * DAMAGE_PER_STACK / 100
end

-- вызвать ДО ApplyDamage Дагона: смерть от самого удара тоже засчитается
function DagonKills:OnHit(caster, target)
	if not IsServer() or not target or target:IsNull() or not target:IsRealHero() then return end
	local hero = Owner(caster)
	if not hero then return end
	target.aa_dagon_hits = target.aa_dagon_hits or {}
	target.aa_dagon_hits[hero:entindex()] = GameRules:GetGameTime()
	self:Refresh(hero)
end

function DagonKills:Refresh(hero)
	local d = Data(hero)
	local mod = hero:FindModifierByName(MOD) or hero:AddNewModifier(hero, nil, MOD, {})
	if not mod then return end
	mod:SetStackCount(Need(d.stacks + 1) - d.progress)
	mod.stacks = d.stacks
	mod:SendBuffRefreshToClients()
end

function DagonKills:OnKilled(event)
	local victim = event.entindex_killed and EntIndexToHScript(event.entindex_killed)
	if not victim or victim:IsNull() or not victim:IsRealHero() or victim:IsReincarnating() then return end
	local hits = victim.aa_dagon_hits
	if not hits then return end
	local now = GameRules:GetGameTime()
	for idx, t in pairs(hits) do
		local hero = EntIndexToHScript(idx)
		if hero and not hero:IsNull() and now - t <= KILL_WINDOW and hero:GetTeamNumber() ~= victim:GetTeamNumber() then
			local d = Data(hero)
			d.progress = d.progress + 1
			if d.progress >= Need(d.stacks + 1) then
				d.stacks = d.stacks + 1
				d.progress = 0
				local fx = ParticleManager:CreateParticle("particles/generic_hero_status/hero_levelup.vpcf", PATTACH_ABSORIGIN_FOLLOW, hero)
				ParticleManager:ReleaseParticleIndex(fx)
			end
			self:Refresh(hero)
		end
	end
	victim.aa_dagon_hits = nil
end

if IsServer() and not DagonKills.listening then
	DagonKills.listening = true
	ListenToGameEvent("entity_killed", function(event) DagonKills:OnKilled(event) end, nil)
end

--------------------------------------------------------------------------------
-- Модификатор: число на значке - убийств до следующего заряда; в описании бонус урона

modifier_item_dagon_kills_aa = class({})

local K = modifier_item_dagon_kills_aa

function K:IsHidden() return false end
function K:IsPurgable() return false end
function K:IsDebuff() return false end
function K:RemoveOnDeath() return false end
function K:GetTexture() return "item_dark_carnival_game_mode/devils_will" end

function K:OnCreated()
	self.stacks = self.stacks or 0
	if IsServer() then self:SetHasCustomTransmitterData(true) end
end

function K:AddCustomTransmitterData() return { stacks = self.stacks or 0 } end
function K:HandleCustomTransmitterData(data) self.stacks = data.stacks or 0 end

function K:DeclareFunctions() return { MODIFIER_PROPERTY_TOOLTIP, MODIFIER_PROPERTY_TOOLTIP2 } end
function K:OnTooltip() return (self.stacks or 0) * DAMAGE_PER_STACK end -- %fMODIFIER_PROPERTY_TOOLTIP%: бонус урона
function K:OnTooltip2() return self:GetStackCount() end -- убийств до следующего заряда
