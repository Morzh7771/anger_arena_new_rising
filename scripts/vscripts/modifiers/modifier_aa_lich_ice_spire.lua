-- Ice Spire (шард Лича): своё здоровье по делениям вместо дотовских 4/8 ударов.
-- Делений base_hits + 1 за каждые mana_per_hit макс. маны Лича (на момент постановки).
-- Любая атака врага ломает 1 деление, отскок Chain Frost на шпиль - chain_frost_pips.
-- Тик Frost Shield на шпиле чинит 1 деление (как в доте 7.42).
-- Движковый счёт ударов выключен в KV (max_hero_attacks / max_creep_attacks = 999),
-- весь урон по шпилю блокируется, деления считает этот модификатор.
modifier_aa_lich_ice_spire = modifier_aa_lich_ice_spire or class({})

local BASE_HITS = 20
local MANA_PER_HIT = 2000
local CHAIN_FROST_PIPS = 2
local SHIELD_TICK = 1.0

function modifier_aa_lich_ice_spire:IsHidden() return true end
function modifier_aa_lich_ice_spire:IsPurgable() return false end

function modifier_aa_lich_ice_spire:OnCreated()
	if not IsServer() then return end
	local spire = self:GetParent()
	local owner = spire:GetOwner()
	local mana = (owner and not owner:IsNull() and owner.GetMaxMana) and owner:GetMaxMana() or 0
	local ab = owner and not owner:IsNull() and owner.FindAbilityByName and owner:FindAbilityByName("lich_ice_spire")
	local base = ab and ab:GetSpecialValueFor("base_hits") or 0
	local per = ab and ab:GetSpecialValueFor("mana_per_hit") or 0
	self.frostPips = ab and ab:GetSpecialValueFor("chain_frost_pips") or 0
	if base <= 0 then base = BASE_HITS end
	if per <= 0 then per = MANA_PER_HIT end
	if self.frostPips <= 0 then self.frostPips = CHAIN_FROST_PIPS end
	self.maxPips = 0
	local hits = base + math.floor(mana / per)
	self:SetStackCount(hits)
	spire:SetBaseMaxHealth(hits)
	spire:SetMaxHealth(hits)
	spire:SetHealth(hits)
	self.maxPips = hits
	self:StartIntervalThink(SHIELD_TICK)
end

-- Frost Shield на шпиле: +1 деление за тик
function modifier_aa_lich_ice_spire:OnIntervalThink()
	local spire = self:GetParent()
	if not spire:IsAlive() or not spire:HasModifier("modifier_lich_frost_shield") then return end
	if spire:GetHealth() < self.maxPips then spire:SetHealth(spire:GetHealth() + 1) end
end

function modifier_aa_lich_ice_spire:Hit(attacker, pips)
	local spire = self:GetParent()
	if not spire:IsAlive() then return end
	local hp = spire:GetHealth() - pips
	if hp > 0 then
		spire:SetHealth(hp)
	else
		spire:Kill(nil, attacker)
	end
end

function modifier_aa_lich_ice_spire:DeclareFunctions()
	return {
		MODIFIER_PROPERTY_TOTAL_CONSTANT_BLOCK,
		MODIFIER_PROPERTY_DISABLE_HEALING,
		MODIFIER_PROPERTY_HEALTHBAR_PIPS,
		MODIFIER_EVENT_ON_ATTACK_LANDED,
	}
end

-- весь урон по шпилю гасим; отскок Chain Frost ломает деления
function modifier_aa_lich_ice_spire:GetModifierTotal_ConstantBlock(params)
	if not IsServer() then return 0 end
	local inf = params.inflictor
	if inf and not inf:IsNull() and inf:GetAbilityName() == "lich_chain_frost" then
		self:Hit(params.attacker, self.frostPips or CHAIN_FROST_PIPS)
	end
	return params.damage
end
function modifier_aa_lich_ice_spire:GetDisableHealing() return 1 end
function modifier_aa_lich_ice_spire:GetModifierHealthBarPips() return self:GetStackCount() end

function modifier_aa_lich_ice_spire:OnAttackLanded(params)
	if not IsServer() then return end
	local spire = self:GetParent()
	if params.target ~= spire then return end
	local attacker = params.attacker
	if not attacker or attacker:IsNull() or attacker:GetTeamNumber() == spire:GetTeamNumber() then return end

	self:Hit(attacker, 1)
end
