-- "Доминирующая команда" (2026-12-15): ставит lib/economy/underdog.lua на лидера по нетворсу,
-- пока у соперника есть бафф отстающих (до 30:00). Стаки = на сколько % меньше золота дают
-- крипы с вражеской половины карты (режет AngelArena:GoldFilter через Underdog:CreepGoldMult).
-- Клиентская привязка - addon_init.lua.

modifier_aa_dominating = class({})

function modifier_aa_dominating:IsHidden() return self:GetStackCount() <= 0 end
function modifier_aa_dominating:IsDebuff() return true end
function modifier_aa_dominating:IsPurgable() return false end
function modifier_aa_dominating:RemoveOnDeath() return false end
function modifier_aa_dominating:GetTexture() return "alchemist_chemical_rage" end
function modifier_aa_dominating:DeclareFunctions() return { MODIFIER_PROPERTY_TOOLTIP } end
function modifier_aa_dominating:OnTooltip() return self:GetStackCount() end
