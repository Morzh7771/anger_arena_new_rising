LinkLuaModifier( "modifier_fountain_attack", "fountain/fountain_attack.lua", LUA_MODIFIER_MOTION_NONE )
LinkLuaModifier( "modifier_fountain_attack_swipes", "fountain/fountain_attack.lua", LUA_MODIFIER_MOTION_NONE )

-- Рост урона фонтана по одной цели: вместо движкового modifier_fountain_fury_swipes_damage_increase
-- (+фикс. урон за удар, танк с 1000+ брони/HP его перекрывал) - каждый удар +SWIPE_PCT %
-- к урону атаки, сложным процентом: множитель (1 + SWIPE_PCT/100)^стаки.
-- 2%: к 35 ударам (~5 сек) x2, к 70 (~10 сек) x4.
local SWIPE_PCT = 2
local SWIPE_DURATION = 5
local SWIPE_MAX_STACKS = 300
local ENGINE_SWIPES = "modifier_fountain_fury_swipes_damage_increase"

--Abilities
if fountain_attack == nil then
	fountain_attack = class({})
end
function fountain_attack:GetIntrinsicModifierName()
	return "modifier_fountain_attack"
end
---------------------------------------------------------------------
--Modifiers
if modifier_fountain_attack == nil then
	modifier_fountain_attack = class({})
end
function modifier_fountain_attack:IsHidden() return true end
function modifier_fountain_attack:IsPurgable() return false end

function modifier_fountain_attack:OnCreated(params)
	self.bonusDmg = self:GetAbility():GetSpecialValueFor('BonusPercentDamage')
end

function modifier_fountain_attack:DeclareFunctions()
	return {
		MODIFIER_EVENT_ON_ATTACK,
		MODIFIER_EVENT_ON_ATTACK_LANDED,
		MODIFIER_PROPERTY_DAMAGEOUTGOING_PERCENTAGE,
	}
end

function modifier_fountain_attack:OnAttack(event)
	if event.attacker == self:GetParent() then
		-- отладочный print убран: горячий путь (каждый удар/лечение)
		local damageTable = {
			victim = event.target,
			attacker = self:GetCaster(),
			damage = event.target:GetMaxHealth()/100*self.bonusDmg,
			damage_type = DAMAGE_TYPE_PURE,
			ability = self:GetAbility(), --Optional.
		}
		ApplyDamage(damageTable)
	end
end

-- стаки на цели: каждый попавший удар +1 (с обновлением длительности)
function modifier_fountain_attack:OnAttackLanded(event)
	if not IsServer() or event.attacker ~= self:GetParent() then return end
	local target = event.target
	if not target or target:IsNull() then return end

	target:RemoveModifierByName(ENGINE_SWIPES)

	local mod = target:FindModifierByName("modifier_fountain_attack_swipes")
	if not mod then
		mod = target:AddNewModifier(self:GetParent(), self:GetAbility(), "modifier_fountain_attack_swipes", { duration = SWIPE_DURATION })
	else
		mod:SetDuration(SWIPE_DURATION, true)
	end
	if mod and mod:GetStackCount() < SWIPE_MAX_STACKS then
		mod:IncrementStackCount()
	end
end

-- урон атаки по цели x (1 + SWIPE_PCT/100)^стаки (стаки до этого удара)
function modifier_fountain_attack:GetModifierDamageOutgoing_Percentage(params)
	if not IsServer() then return 0 end
	local target = params and params.target
	if not target or target:IsNull() then return 0 end
	local mod = target:FindModifierByName("modifier_fountain_attack_swipes")
	if not mod or mod:GetCaster() ~= self:GetParent() then return 0 end
	return ((1 + SWIPE_PCT / 100) ^ mod:GetStackCount() - 1) * 100
end

---------------------------------------------------------------------
modifier_fountain_attack_swipes = class({})
function modifier_fountain_attack_swipes:IsHidden() return false end
function modifier_fountain_attack_swipes:IsDebuff() return true end
function modifier_fountain_attack_swipes:IsPurgable() return false end
function modifier_fountain_attack_swipes:GetTexture() return "ursa_fury_swipes" end
