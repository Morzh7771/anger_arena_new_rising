-- Мана выше 65 535 (1.11f): HUD движка не показывает ману больше 16 бит.
-- Скрытый модификатор на каждом реальном герое; как только макс. мана > порога,
-- он становится видимым баффом с настоящими числами в тултипе
-- (TOOLTIP = текущая, TOOLTIP2 = максимальная). Ниже порога снова прячется.
-- Числа идут клиенту через CustomTransmitterData. Клиентская привязка - addon_init.lua.

AA_MANA_DISPLAY_THRESHOLD = 65535

modifier_aa_mana_display = class({})

function modifier_aa_mana_display:IsHidden() return (self.max_mana or 0) <= AA_MANA_DISPLAY_THRESHOLD end
function modifier_aa_mana_display:IsDebuff() return false end
function modifier_aa_mana_display:IsPurgable() return false end
function modifier_aa_mana_display:RemoveOnDeath() return false end
function modifier_aa_mana_display:GetTexture() return "obsidian_destroyer_essence_flux" end

function modifier_aa_mana_display:DeclareFunctions()
	return {
		MODIFIER_PROPERTY_TOOLTIP,
		MODIFIER_PROPERTY_TOOLTIP2,
	}
end

function modifier_aa_mana_display:OnCreated()
	self.mana = 0
	self.max_mana = 0
	if not IsServer() then return end
	self:SetHasCustomTransmitterData(true)
	self:OnIntervalThink()
	self:StartIntervalThink(0.5)
end

function modifier_aa_mana_display:OnIntervalThink()
	local parent = self:GetParent()
	if not parent or parent:IsNull() then return end

	local mana = math.floor(parent:GetMana())
	local max_mana = math.floor(parent:GetMaxMana())
	local was_shown = self.max_mana > AA_MANA_DISPLAY_THRESHOLD
	local shown = max_mana > AA_MANA_DISPLAY_THRESHOLD

	if mana == self.mana and max_mana == self.max_mana then return end
	self.mana = mana
	self.max_mana = max_mana

	-- ниже порога сеть не гоняем, кроме момента, когда бафф надо спрятать
	if shown or was_shown then
		self:SendBuffRefreshToClients()
	end
end

function modifier_aa_mana_display:AddCustomTransmitterData()
	return { mana = self.mana, max_mana = self.max_mana }
end

function modifier_aa_mana_display:HandleCustomTransmitterData(data)
	self.mana = data.mana or 0
	self.max_mana = data.max_mana or 0
end

function modifier_aa_mana_display:OnTooltip()
	return self.mana or 0
end

function modifier_aa_mana_display:OnTooltip2()
	return self.max_mana or 0
end
