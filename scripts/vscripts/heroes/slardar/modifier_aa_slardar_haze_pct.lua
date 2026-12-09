-- 1.11f: Slardar, Corrosive Haze - доп. снижение брони на armor_reduction_pct % от брони цели.
-- Вешает lib/combat/attack_pct_bonus.lua после каста. Броня берётся на момент наложения, без плоского
-- снижения хейза; число хранится в стаках (x10), чтобы клиент видел то же.
-- Снимается вместе с ванильным modifier_slardar_amplify_damage.
modifier_aa_slardar_haze_pct = class({})

function modifier_aa_slardar_haze_pct:IsHidden() return false end
function modifier_aa_slardar_haze_pct:IsDebuff() return true end
function modifier_aa_slardar_haze_pct:IsPurgable() return false end
function modifier_aa_slardar_haze_pct:GetTexture() return "slardar_amplify_damage" end

function modifier_aa_slardar_haze_pct:OnCreated()
	if not IsServer() then return end
	local ab = self:GetAbility()
	local parent = self:GetParent()
	if not ab then return end
	-- текущая броня без нашего прошлого снижения и без плоского снижения хейза
	local armor = parent:GetPhysicalArmorValue(false) + self:GetStackCount() / 10 - ab:GetSpecialValueFor("armor_reduction")
	local red = math.max(0, armor) * ab:GetSpecialValueFor("armor_reduction_pct") / 100
	self:SetStackCount(math.floor(red * 10 + 0.5))
	self:StartIntervalThink(0.25)
end

function modifier_aa_slardar_haze_pct:OnRefresh() self:OnCreated() end

function modifier_aa_slardar_haze_pct:OnIntervalThink()
	local parent = self:GetParent()
	local caster = self:GetCaster()
	for _, m in pairs(parent:FindAllModifiersByName("modifier_slardar_amplify_damage")) do
		if m:GetCaster() == caster then return end
	end
	self:Destroy()
end

function modifier_aa_slardar_haze_pct:DeclareFunctions()
	return { MODIFIER_PROPERTY_PHYSICAL_ARMOR_BONUS }
end

function modifier_aa_slardar_haze_pct:GetModifierPhysicalArmorBonus()
	return -self:GetStackCount() / 10
end
