-- Съедаемый гем. Логика один в один из мода frontier (items/consumable_gem):
-- аура снимает невидимость у врагов в радиусе, пропадает со смертью.
-- Предыдущая версия (скрытый item_gem + modifier_truesight) роняла кастомку.

LinkLuaModifier("modifier_edible_gem_aura", "items/edible_gem/item_edible_gem", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_edible_gem_reveal", "items/edible_gem/item_edible_gem", LUA_MODIFIER_MOTION_NONE)

item_edible_gem = item_edible_gem or class({})

function item_edible_gem:OnSpellStart()
	local caster = self:GetCaster()
	caster:AddNewModifier(caster, self, "modifier_edible_gem_aura", {})

	self:Destroy()
end

--------------------------------------------------------------------------------
-- Аура на владельце
--------------------------------------------------------------------------------
modifier_edible_gem_aura = modifier_edible_gem_aura or class({})

function modifier_edible_gem_aura:IsPurgable() return false end
function modifier_edible_gem_aura:RemoveOnDeath() return false end

function modifier_edible_gem_aura:IsAura() return true end
function modifier_edible_gem_aura:GetAuraRadius() return self.radius or 900 end
function modifier_edible_gem_aura:GetAuraSearchTeam() return DOTA_UNIT_TARGET_TEAM_ENEMY end
function modifier_edible_gem_aura:GetAuraSearchType() return DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC + DOTA_UNIT_TARGET_OTHER end
function modifier_edible_gem_aura:GetAuraSearchFlags() return DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES + DOTA_UNIT_TARGET_FLAG_INVULNERABLE end
function modifier_edible_gem_aura:GetModifierAura() return "modifier_edible_gem_reveal" end
function modifier_edible_gem_aura:GetTexture() return "item_gem" end

function modifier_edible_gem_aura:OnCreated()
	self.radius = 900

	local ability = self:GetAbility()
	if ability and not ability:IsNull() then
		self.radius = ability:GetSpecialValueFor("radius")
	end
	if self.radius <= 0 then self.radius = 900 end
end

function modifier_edible_gem_aura:DeclareFunctions()
	return { MODIFIER_EVENT_ON_DEATH }
end

function modifier_edible_gem_aura:OnDeath(params)
	if not IsServer() then return end
	if params.unit ~= self:GetParent() then return end
	if params.unit:IsReincarnating() then return end

	self:Destroy()
end

--------------------------------------------------------------------------------
-- Эффект ауры на враге: снимает невидимость
--------------------------------------------------------------------------------
modifier_edible_gem_reveal = modifier_edible_gem_reveal or class({})

function modifier_edible_gem_reveal:IsHidden() return true end
function modifier_edible_gem_reveal:IsDebuff() return IsClient() end
function modifier_edible_gem_reveal:IsPurgable() return false end
function modifier_edible_gem_reveal:GetPriority() return MODIFIER_PRIORITY_HIGH end

function modifier_edible_gem_reveal:CheckState()
	return { [MODIFIER_STATE_INVISIBLE] = false }
end

function modifier_edible_gem_reveal:DeclareFunctions()
	return { MODIFIER_PROPERTY_INVISIBILITY_LEVEL }
end

function modifier_edible_gem_reveal:GetModifierInvisibilityLevel()
	return 0
end
