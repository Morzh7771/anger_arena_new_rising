LinkLuaModifier("modifier_item_unknown_amulet_stats", "items/item_unknown_amulet.lua", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_item_unknown_amulet_abilites", "items/item_unknown_amulet.lua", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_item_unknown_amulet_disarmor", "items/item_unknown_amulet.lua", LUA_MODIFIER_MOTION_NONE)
for m = 1, 4 do
    LinkLuaModifier("modifier_item_unknown_amulet_mode_" .. m, "items/item_unknown_amulet.lua", LUA_MODIFIER_MOTION_NONE)
end
LinkLuaModifier("modifier_item_unknown_amulet_charges", "items/modifiers/modifier_item_unknown_amulet_charges", LUA_MODIFIER_MOTION_NONE)

-- функции зарядов (UnknownAmulet*) - в lib/combat/unknown_amulet_charges.lua: require грузит в _G,
-- а глобалы, объявленные прямо в ScriptFile предмета, из addon_game_mode не видны
require("lib/combat/unknown_amulet_charges")

item_unknown_amulet = class({
	GetIntrinsicModifierName = function (self) return "modifier_item_unknown_amulet_stats" end,
	OnSpellStart = function (self)
        if self:GetSecondaryCharges() > 3 then
            self:SetSecondaryCharges(1)
        else self:SetSecondaryCharges(self:GetSecondaryCharges() + 1)
        end
    end,
    GetAbilityTextureName = function (self)
        if self:GetSecondaryCharges() == 0 then
            return "unknown_amulet4"
        else
            return "unknown_amulet" .. (self:GetSecondaryCharges())
        end
    end,
    OnDestroy =  function (self)
        self:RemoveAllModifiersByName("modifier_item_unknown_amulet_abilites")
    end,
})

modifier_item_unknown_amulet_stats = class({
	IsPassive = function() return false end,
    IsHidden = function() return true end,
    IsPurgable = function() return false end,
    DestroyOnExpire = function() return false end,
    GetAttributes = function(self) return MODIFIER_ATTRIBUTE_PERMANENT end,
    DeclareFunctions = function(self) return {
        --MODIFIER_PROPERTY_TOTALDAMAGEOUTGOING_PERCENTAGE,
        --MODIFIER_PROPERTY_DAMAGEOUTGOING_PERCENTAGE,
        MODIFIER_PROPERTY_INCOMING_DAMAGE_PERCENTAGE,
        MODIFIER_PROPERTY_SPELL_AMPLIFY_PERCENTAGE,
        MODIFIER_PROPERTY_BASEATTACK_BONUSDAMAGE,
        MODIFIER_PROPERTY_STATS_INTELLECT_BONUS,
        MODIFIER_PROPERTY_STATS_STRENGTH_BONUS,
        MODIFIER_PROPERTY_STATS_AGILITY_BONUS,
        MODIFIER_EVENT_ON_ATTACK_LANDED,
        MODIFIER_PROPERTY_TOOLTIP,
        MODIFIER_PROPERTY_TOOLTIP2,
    } end,
    -- режим амулета: на сервере берём из предмета, клиенту он приходит через transmitter
    GetMode = function (self)
        if IsServer() then return self:GetAbility():GetSecondaryCharges() end
        return self.client_mode or 0
    end,
    GetTexture = function (self)
        local mode = self:GetMode()
        if mode == 0 then mode = 4 end
        return "item_unknown_amulet" .. mode
    end,
    -- Ловкость для тултипа: плоская часть и процентная часть снятия брони
    OnTooltip = function (self)
        if self:GetMode() ~= 2 then return 0 end
        return self.charge_disarmor_const * self:GetAbility():GetCurrentCharges()
    end,
    OnTooltip2 = function (self)
        if self:GetMode() ~= 2 then return 0 end
        return (1 - ((100 - self.charge_disarmor) / 100) ^ self:GetAbility():GetCurrentCharges()) * 100
    end,
    AddCustomTransmitterData = function (self) return { mode = self.mode or 0 } end,
    HandleCustomTransmitterData = function (self, data) self.client_mode = data.mode end,
    OnCreated = function (self,kv)
        self.ef_hp = 0
        self.def = 0
        self.all_damage_def_per_charge = self:GetAbility():GetSpecialValueFor("all_damage_def_per_charge") / 100
        self.hand_damage_per_charge = self:GetAbility():GetSpecialValueFor("hand_damage_per_charge")
        self.spell_amp_pre_charge = self:GetAbility():GetSpecialValueFor("spell_amp_pre_charge")
        self.stat_damage =  self:GetAbility():GetSpecialValueFor("stat_damage") / 100
        self.charge_disarmor_const = self:GetAbility():GetSpecialValueFor("charge_disarmor_const")
        self.charge_disarmor = self:GetAbility():GetSpecialValueFor("charge_disarmor")
        if not IsServer() then return end
        self:SetHasCustomTransmitterData(true)
        -- первая покупка/получение: заводим заряды на герое и сразу подменяем
        -- заряды предмета (чужие заряды при передаче не переходят)
        if UnknownAmuletEnsureCharges(self:GetParent()) then
            UnknownAmuletSyncItems(self:GetParent())
        end
        self:OnIntervalThink()
    	self:StartIntervalThink(0.3)
	end,
    OnDestroy = function (self)
        if not IsServer() then return end
        self:SetModeBuff(nil)
    end,
    -- видимый бафф выбранного режима (у каждого атрибута свой тултип), стаки = заряды
    SetModeBuff = function (self, mode)
        local parent = self:GetParent()
        local ability = self:GetAbility()
        if self.mode_buff and not self.mode_buff:IsNull() then
            if mode and self.mode_buff_mode == mode then
                if self.mode_buff:GetStackCount() ~= ability:GetCurrentCharges() then
                    self.mode_buff:SetStackCount(ability:GetCurrentCharges())
                end
                return
            end
            self.mode_buff:Destroy()
        end
        self.mode_buff = nil
        self.mode_buff_mode = nil
        if mode and mode >= 1 and mode <= 4 and ability and not ability:IsNull() and not parent:IsNull() then
            self.mode_buff = parent:AddNewModifier(parent, ability, "modifier_item_unknown_amulet_mode_" .. mode, {})
            self.mode_buff_mode = mode
            if self.mode_buff then self.mode_buff:SetStackCount(ability:GetCurrentCharges()) end
        end
    end,
	OnIntervalThink = function (self)
        if not self:GetAbility() or self:GetAbility():IsNull() then return end
        -- заряды предмета = заряды героя (смерть, руны, передача, повторная покупка)
        UnknownAmuletSyncItems(self:GetParent())
        self.item_stats = self:GetAbility():GetSpecialValueFor("stats")
		self.primary_attribute_pct = self:GetAbility():GetSpecialValueFor("charge_primary_attribute") * self:GetAbility():GetCurrentCharges()
        -- новый амулет (режим 0) рисуется универсальным, но статы давал только режим 4:
        -- сразу ставим универсальный режим, без прокрутки по кругу
        if self:GetAbility():GetSecondaryCharges() == 0 then
            self:GetAbility():SetSecondaryCharges(4)
        end
        local mode = self:GetAbility():GetSecondaryCharges()
        local modeChanged = mode ~= self.mode
        if modeChanged then
            self.mode = mode
            self:SendBuffRefreshToClients()
        end
        -- статы амулета зависят только от режима, зарядов и уровня предмета:
        -- полный пересчёт статов героя - только когда что-то из этого сменилось
        self:SetModeBuff(mode)
        if modeChanged or self.item_stats ~= self._last_stats or self.primary_attribute_pct ~= self._last_pct then
            self._last_stats = self.item_stats
            self._last_pct = self.primary_attribute_pct
    	    self:GetParent():CalculateStatBonus(true)
        end
	end,

	GetModifierBonusStats_Strength = function (self)
		if self.mode == 1 then
    	    return self.primary_attribute_pct + self.item_stats
    	    elseif self.mode == 4 then
    	    return self.item_stats + self.primary_attribute_pct / 3
            else 
                return self.item_stats
    	   end
	end,
	GetModifierBonusStats_Agility = function (self)
		if self.mode == 2  then
    	    return self.primary_attribute_pct + self.item_stats
    	    elseif self.mode == 4 then
    	        return self.item_stats + self.primary_attribute_pct / 3
            else   
                return self.item_stats
    	end
	end,
	GetModifierBonusStats_Intellect = function (self)
		if self.mode == 3  then
    	    return self.primary_attribute_pct + self.item_stats
    	elseif self.mode == 4 then
    	    return self.item_stats + self.primary_attribute_pct / 3
        else 
            return self.item_stats
    	end
	end,
    GetModifierIncomingDamage_Percentage = function (self)
        if self:GetMode() == 1 then
            self.ef_hp = (self:GetAbility():GetCurrentCharges() * self.all_damage_def_per_charge * self:GetParent():GetMaxHealth()) + self:GetParent():GetMaxHealth()
            self.def = ((self:GetParent():GetMaxHealth() / self.ef_hp) - 1) * 100
            return self.def
        end
    end,  
    OnAttackLanded = function (self, kv)
        if self:GetMode() == 2 then
        if self:GetParent() ~= kv.attacker then return end
        local polus = 1
        local charge_disarmor_const = self:GetAbility():GetSpecialValueFor("charge_disarmor_const") * self:GetAbility():GetCurrentCharges()
        local charge_disarmor =  ((100 - self:GetAbility():GetSpecialValueFor("charge_disarmor"))/100)^self:GetAbility():GetCurrentCharges()
        local target_ef_hp =  kv.target:GetPhysicalArmorValue(false) * 0.06 * kv.target:GetMaxHealth()
        local working = target_ef_hp * charge_disarmor
        local magatron  = (working/kv.target:GetMaxHealth())*(50/3)
        local final = (kv.target:GetPhysicalArmorValue(false) - magatron) + charge_disarmor_const
        if kv.target:GetPhysicalArmorValue(false) < 0 then 
            polus = -1
        end
            if kv.target:HasModifier("modifier_item_unknown_amulet_disarmor") then 
                local modifier = kv.target:FindModifierByName("modifier_item_unknown_amulet_disarmor")
                modifier:ForceRefresh() 
            else  
                kv.target:AddNewModifier(self:GetParent(), self:GetAbility(), "modifier_item_unknown_amulet_disarmor", {duration = self:GetAbility():GetSpecialValueFor("duration")})
                -- без действенности атаки (2026-11-29)
                kv.target:SetModifierStackCount("modifier_item_unknown_amulet_disarmor",kv.attacker,final*polus)
               end
        end
    end,
    GetModifierSpellAmplify_Percentage = function (self)
        if self:GetMode() == 3 then
            return self:GetAbility():GetCurrentCharges() * self.spell_amp_pre_charge
         end 
    end,
    GetModifierBaseAttack_BonusDamage = function (self)
        if self:GetMode() == 4 then
            return (self:GetParent():GetStrength() + self:GetParent():GetAgility() + self:GetParent():GetIntellect(false)) * self.stat_damage * self:GetAbility():GetCurrentCharges()
        end
    end,
})

modifier_item_unknown_amulet_disarmor = class({ 
    IsHidden = function (self) return false end,
    IsPurgable = function (self) return true end,
    DestroyOnExpire = function (self) return true end,
    GetAttributes = function (self) return  MODIFIER_ATTRIBUTE_PERMANENT end,
    DeclareFunctions = function (self) return {
        MODIFIER_PROPERTY_PHYSICAL_ARMOR_BONUS,
    }end,
    GetModifierPhysicalArmorBonus = function (self) return -self:GetStackCount() end,
})

-- Видимые баффы режимов: у каждого атрибута свой тултип и иконка, стаки = заряды амулета.
-- Значения тултипа считаются на клиенте из стаков и AbilityValues предмета.
local function ModeBuff(mode, tooltip, tooltip2)
    return class({
        IsHidden = function() return false end,
        IsPurgable = function() return false end,
        IsDebuff = function() return false end,
        RemoveOnDeath = function() return false end,
        GetAttributes = function() return MODIFIER_ATTRIBUTE_PERMANENT end,
        GetTexture = function() return "item_unknown_amulet" .. mode end,
        DeclareFunctions = function() return { MODIFIER_PROPERTY_TOOLTIP, MODIFIER_PROPERTY_TOOLTIP2 } end,
        Value = function(self, key)
            local ability = self:GetAbility()
            if not ability or ability:IsNull() then return 0 end
            return ability:GetSpecialValueFor(key)
        end,
        OnTooltip = function(self) return tooltip(self, self:GetStackCount()) end,
        OnTooltip2 = function(self) return tooltip2 and tooltip2(self, self:GetStackCount()) or 0 end,
    })
end

-- Сила: снижение входящего урона (та же формула, что в GetModifierIncomingDamage_Percentage)
modifier_item_unknown_amulet_mode_1 = ModeBuff(1, function(self, c)
    local k = self:Value("all_damage_def_per_charge") / 100
    return (1 - 1 / (1 + c * k)) * 100
end)
-- Ловкость: плоская и процентная часть снятия брони
modifier_item_unknown_amulet_mode_2 = ModeBuff(2, function(self, c)
    return self:Value("charge_disarmor_const") * c
end, function(self, c)
    return (1 - ((100 - self:Value("charge_disarmor")) / 100) ^ c) * 100
end)
-- Интеллект: усиление заклинаний
modifier_item_unknown_amulet_mode_3 = ModeBuff(3, function(self, c)
    return self:Value("spell_amp_pre_charge") * c
end)
-- Универсальный: % суммы статов в базовый урон
modifier_item_unknown_amulet_mode_4 = ModeBuff(4, function(self, c)
    return self:Value("stat_damage") * c
end)
