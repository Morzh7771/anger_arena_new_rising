item_apex_aa = ({
    GetIntrinsicModifierName = function (self) return 'modifier_item_apex_aa' end
})

LinkLuaModifier( "modifier_item_apex_aa", "items/item_apex_aa.lua", LUA_MODIFIER_MOTION_NONE )

modifier_item_apex_aa = ({
    IsHidden = function(self) return true end,
    DeclareFunctions = function(self) return {
        MODIFIER_PROPERTY_STATS_STRENGTH_BONUS,
		MODIFIER_PROPERTY_STATS_AGILITY_BONUS,
		MODIFIER_PROPERTY_STATS_INTELLECT_BONUS,
    } end,
})
function modifier_item_apex_aa:OnCreated()
    self.primary_attribute_pct = self:GetAbility():GetSpecialValueFor("primary_attribute_pct")
    self.str_bonus = 0
    self.agi_bonus = 0
    self.int_bonus = 0
    if not IsServer() then return end
    self:StartIntervalThink(0.1)
end

function modifier_item_apex_aa:OnIntervalThink()
    if not IsServer() then return end
    -- иллюзия: бонус = бонус героя, один раз. Свой счёт от собственных статов
    -- (в которые входит этот же бонус) сходился у каждой копии по-своему и
    -- дёргал полный пересчёт статов 10 раз в секунду на каждой иллюзии
    local parent = self:GetParent()
    if parent:IsIllusion() then
        local src = AAGetIllusionSource and AAGetIllusionSource(parent)
        local src_mod = src and src:FindModifierByName("modifier_item_apex_aa")
        if src_mod and src_mod.str_bonus then
            self.str_bonus, self.agi_bonus, self.int_bonus = src_mod.str_bonus, src_mod.agi_bonus, src_mod.int_bonus
            self:StartIntervalThink(-1)
            parent:CalculateStatBonus(true)
            return
        end
    end
    local s, a, i = self.str_bonus, self.agi_bonus, self.int_bonus
    self.str_bonus = self:GetParent():GetStrength() / 100 * self.primary_attribute_pct
    self.agi_bonus = self:GetParent():GetAgility() / 100 * self.primary_attribute_pct
    self.int_bonus = self:GetParent():GetIntellect(false) / 100 * self.primary_attribute_pct
    -- полный пересчёт статов героя (дёргает все его модификаторы) - только если
    -- бонус сдвинулся; раньше шёл 10 раз в секунду при неизменных статах
    if math.abs(self.str_bonus - s) + math.abs(self.agi_bonus - a) + math.abs(self.int_bonus - i) >= 0.001 then
        self:GetParent():CalculateStatBonus(true)
    end
end

function modifier_item_apex_aa:GetModifierBonusStats_Strength(params)
    if self:GetParent():GetPrimaryAttribute() == DOTA_ATTRIBUTE_STRENGTH then
        return self.str_bonus + self:GetAbility():GetSpecialValueFor("primary_attribute")
    elseif self:GetParent():GetPrimaryAttribute() == DOTA_ATTRIBUTE_ALL then
        return (self.str_bonus+ self:GetAbility():GetSpecialValueFor("primary_attribute"))/self:GetAbility():GetSpecialValueFor("atribute_all_minus")
    end
end
function modifier_item_apex_aa:GetModifierBonusStats_Agility(params)
    if self:GetParent():GetPrimaryAttribute() == DOTA_ATTRIBUTE_AGILITY  then
        return self.agi_bonus + self:GetAbility():GetSpecialValueFor("primary_attribute")
    elseif self:GetParent():GetPrimaryAttribute() == DOTA_ATTRIBUTE_ALL then
        return (self.agi_bonus + self:GetAbility():GetSpecialValueFor("primary_attribute"))/self:GetAbility():GetSpecialValueFor("atribute_all_minus")
    end
end
function modifier_item_apex_aa:GetModifierBonusStats_Intellect(params)
    if self:GetParent():GetPrimaryAttribute() == DOTA_ATTRIBUTE_INTELLECT  then
        return self.int_bonus + self:GetAbility():GetSpecialValueFor("primary_attribute")
    elseif self:GetParent():GetPrimaryAttribute() == DOTA_ATTRIBUTE_ALL then
        return (self.int_bonus + self:GetAbility():GetSpecialValueFor("primary_attribute"))/self:GetAbility():GetSpecialValueFor("atribute_all_minus") 
    end
end