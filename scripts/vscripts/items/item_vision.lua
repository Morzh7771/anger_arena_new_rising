local target = nil
itemBaseClass = class ({})
item_vision = itemBaseClass

LinkLuaModifier( "modifier_item_vision", "items/item_vision", LUA_MODIFIER_MOTION_NONE )
LinkLuaModifier( "modifier_item_vision_caster", "items/item_vision", LUA_MODIFIER_MOTION_NONE )

function itemBaseClass:GetIntrinsicModifierName()
    return "modifier_item_vision_caster"
end
function itemBaseClass:OnDestroy()
    
end
function itemBaseClass:OnSpellStart()
    self.caster = self:GetCaster()

    local enemies = FindUnitsInRadius(
			self.caster:GetTeamNumber(),	-- int, your team number
			self.caster:GetAbsOrigin(),	-- point, center point
			nil,	-- handle, cacheUnit. (not known)
			999999,	-- float, radius. or use FIND_UNITS_EVERYWHERE
			DOTA_UNIT_TARGET_TEAM_ENEMY,	-- int, team filter
			DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC,	-- int, type filter
			DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES,	-- int, flag filter
			0,	-- int, order filter
			false	-- bool, can grow cache
	    )
    for _,enemy in pairs(enemies) do
        if enemy:HasModifier("modifier_item_vision") then
            enemy:RemoveModifierByName("modifier_item_vision")
            enemy:AddNewModifier(self.caster, self, "modifier_item_vision", {duration = self:GetSpecialValueFor("duration")})
            return
        end
    end
    for _,enemy in pairs(enemies) do
        if enemy:IsRealHero() then
            enemy:AddNewModifier(self.caster, self, "modifier_item_vision", {duration = self:GetSpecialValueFor("duration")})
            target = enemy
            break
        end
    end
end

modifier_item_vision = class({
    IsDebuff = function(self) return true end,
    IsHidden = function(self) return true end,
    IsPurgable = function(self) return false end,
    RemoveOnDeath = function(self) return true end,
    DeclareFunctions = function(self) return { MODIFIER_EVENT_ON_DEATH } end,
})

-- Отмеченный враг умер, а владелец глаза - убийца или в ассисте (как у золота
-- за героя, lib/economy/hero_kill_bounty.lua: бил жертву или живой рядом в
-- ASSIST_RADIUS) -> текущий КД глаза меньше на kill_cd_reduction_pct%.
local ASSIST_RADIUS = 1300

local function IsKillOrAssist(owner, victim, killer)
    if killer and not killer:IsNull() and killer.GetPlayerOwnerID
        and killer:GetPlayerOwnerID() == owner:GetPlayerOwnerID() then return true end
    local pid = owner:GetPlayerOwnerID()
    if victim.GetNumAttackers then
        for i = 0, victim:GetNumAttackers() - 1 do
            if victim:GetAttacker(i) == pid then return true end
        end
    end
    return owner:IsAlive() and (owner:GetAbsOrigin() - victim:GetAbsOrigin()):Length2D() <= ASSIST_RADIUS
end

function modifier_item_vision:OnDeath(params)
    if not IsServer() then return end
    local victim = self:GetParent()
    if params.unit ~= victim or victim:IsReincarnating() then return end
    local item, owner = self:GetAbility(), self:GetCaster()
    if not item or item:IsNull() or not owner or owner:IsNull() then return end
    if not IsKillOrAssist(owner, victim, params.attacker) then return end

    local left = item:GetCooldownTimeRemaining()
    if left <= 0 then return end
    local pct = item:GetSpecialValueFor("kill_cd_reduction_pct")
    item:EndCooldown()
    item:StartCooldown(left * (1 - pct / 100))
end

-- вьюер раз в 0.1 с, а не каждый кадр: живёт чуть дольше тика (без мигания),
-- радиус - обзор героя (~1800), сдвиг цели за 0.1 с на его фоне не виден
local VISION_TICK = 0.1

function modifier_item_vision:OnCreated()
    if IsServer() then
		self:StartIntervalThink(VISION_TICK)
		self:OnIntervalThink()
	end
end
function modifier_item_vision:OnIntervalThink()
	if not IsServer() then return end
    local hero = self:GetParent()
    AddFOWViewer(hero:GetOpposingTeamNumber(), hero:GetAbsOrigin(), hero:GetCurrentVisionRange(), VISION_TICK + FrameTime(), false)
end
function modifier_item_vision:OnDestroy()
    self:StartIntervalThink(-1)
end
modifier_item_vision_caster = class({
    IsDebuff = function(self) return false end,
    IsHidden = function(self) return true end,
    IsPurgable = function(self) return false end,
    
    DeclareFunctions = function(self) return {
        MODIFIER_PROPERTY_BONUS_DAY_VISION,
        MODIFIER_PROPERTY_BONUS_NIGHT_VISION,
        MODIFIER_PROPERTY_STATS_STRENGTH_BONUS,
        MODIFIER_PROPERTY_STATS_INTELLECT_BONUS,
    }end,
    OnDestroy = function(self) if target ~= nil then target:RemoveModifierByNameAndCaster("modifier_item_vision",self:GetParent()) end end,
    GetBonusDayVision = function(self) return self:GetAbility():GetSpecialValueFor("day_vision") end,
    GetBonusNightVision = function(self) return self:GetAbility():GetSpecialValueFor("night_vision")  end,
    GetModifierBonusStats_Strength = function(self) return self:GetAbility():GetSpecialValueFor("bonus_str") end,
    GetModifierBonusStats_Intellect = function(self) return self:GetAbility():GetSpecialValueFor("bonus_int")  end,
})
