--[[
	Потолок скорости паучков Broodmother (2026-11-29): паутина Spin Web снимает
	лимит скорости, и спайдерлинги/спайдериты с бонусом скорости от хозяина
	(modifier_summon_power) разгонялись заметно выше 900. Абсолютный максимум
	действует и поверх снятия лимита. Вешает lib/combat/brood_spider_limit.lua, только
	на пауков - саму Broodmother не трогает.
]]

modifier_brood_spider_speed_cap = class({})

modifier_brood_spider_speed_cap.MAX_SPEED = 900

function modifier_brood_spider_speed_cap:IsHidden() return true end
function modifier_brood_spider_speed_cap:IsPurgable() return false end
function modifier_brood_spider_speed_cap:RemoveOnDeath() return true end

function modifier_brood_spider_speed_cap:DeclareFunctions()
	return { MODIFIER_PROPERTY_MOVESPEED_ABSOLUTE_MAX }
end

function modifier_brood_spider_speed_cap:GetModifierMoveSpeed_AbsoluteMax()
	return self.MAX_SPEED
end
