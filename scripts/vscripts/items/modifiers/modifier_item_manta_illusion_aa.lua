-- Пассивка Manta Style (1.11f): все иллюзии владельца (любого источника)
-- получают меньше урона и наносят больше. Вешает lib/combat/manta_illusions.lua,
-- один модификатор на иллюзию - несколько Manta не стакаются.
modifier_item_manta_illusion_aa = class({
	IsHidden = function(self) return false end,
	IsPurgable = function(self) return false end,
	IsDebuff = function(self) return false end,
	RemoveOnDeath = function(self) return true end,
	GetTexture = function(self) return "item_manta" end,

	OnCreated = function(self, kv)
		self.damage = kv and tonumber(kv.damage) or 20
		self.reduction = kv and tonumber(kv.reduction) or 20
		if IsServer() then self:SetHasCustomTransmitterData(true) end
	end,

	AddCustomTransmitterData = function(self)
		return { damage = self.damage, reduction = self.reduction }
	end,

	HandleCustomTransmitterData = function(self, data)
		self.damage = data.damage
		self.reduction = data.reduction
	end,

	DeclareFunctions = function(self)
		return {
			MODIFIER_PROPERTY_DAMAGEOUTGOING_PERCENTAGE,
			MODIFIER_PROPERTY_INCOMING_DAMAGE_PERCENTAGE,
			MODIFIER_PROPERTY_TOOLTIP,
			MODIFIER_PROPERTY_TOOLTIP2,
		}
	end,

	GetModifierDamageOutgoing_Percentage = function(self) return self.damage or 0 end,
	GetModifierIncomingDamage_Percentage = function(self) return -(self.reduction or 0) end,
	OnTooltip = function(self) return self.damage or 0 end,
	OnTooltip2 = function(self) return self.reduction or 0 end,
})
