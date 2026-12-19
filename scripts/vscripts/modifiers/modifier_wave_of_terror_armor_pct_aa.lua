-- Wave of Terror + талант 20 уровня (special_bonus_unique_vengeful_spirit_wave_of_terror_steal):
-- дополнительно снимает armor_reduction_pct % брони цели (снимок брони в момент попадания).
-- Вешается из lib/combat/wave_of_terror_armor.lua.
modifier_wave_of_terror_armor_pct_aa = class({})

function modifier_wave_of_terror_armor_pct_aa:IsDebuff() return true end
function modifier_wave_of_terror_armor_pct_aa:IsPurgable() return true end
function modifier_wave_of_terror_armor_pct_aa:GetTexture() return "vengefulspirit_wave_of_terror" end

function modifier_wave_of_terror_armor_pct_aa:OnCreated(kv)
	if not IsServer() then return end
	local pct = tonumber(kv.pct) or 0
	-- снимок до нашего же снижения: при обновлении снимаем своё значение обратно
	local armor = self:GetParent():GetPhysicalArmorValue(false) + self:GetStackCount()
	self:SetStackCount(math.max(0, math.floor(armor * pct / 100 + 0.5)))
end

function modifier_wave_of_terror_armor_pct_aa:OnRefresh(kv)
	self:OnCreated(kv)
end

function modifier_wave_of_terror_armor_pct_aa:DeclareFunctions()
	return { MODIFIER_PROPERTY_PHYSICAL_ARMOR_BONUS }
end

function modifier_wave_of_terror_armor_pct_aa:GetModifierPhysicalArmorBonus()
	return -self:GetStackCount()
end
