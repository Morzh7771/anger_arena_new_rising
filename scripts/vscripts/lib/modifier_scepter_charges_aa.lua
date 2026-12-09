-- Встроенный модификатор Lua-способностей, у которых заряды появляются только с аганимом
-- (AbilityCharges "0" + special_bonus_scepter): движок при покупке аганима даёт 0 зарядов,
-- и до рефрешера способность не нажать. При появлении аганима выдаём 1 заряд.
-- Подключение: ability:GetIntrinsicModifierName() return "modifier_scepter_charges_aa" end

modifier_scepter_charges_aa = class({})

function modifier_scepter_charges_aa:IsHidden() return true end
function modifier_scepter_charges_aa:IsPurgable() return false end
function modifier_scepter_charges_aa:RemoveOnDeath() return false end
function modifier_scepter_charges_aa:IsPermanent() return true end

function modifier_scepter_charges_aa:OnCreated()
	if not IsServer() then return end
	self.had = self:GetParent():HasScepter()
	self:StartIntervalThink(0.2)
end

function modifier_scepter_charges_aa:OnIntervalThink()
	local ab = self:GetAbility()
	if not ab or ab:IsNull() then return end
	local has = self:GetParent():HasScepter()
	if has and not self.had and ab:GetLevel() > 0 then
		-- движку нужен кадр, чтобы пересчитать AbilityCharges с аганимом
		Timers:CreateTimer(FrameTime(), function()
			if ab:IsNull() then return end
			if ab:GetCurrentAbilityCharges() < 1 then ab:SetCurrentAbilityCharges(1) end
		end)
	end
	self.had = has
end
