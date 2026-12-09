-- Заряды Unknown Amulet живут на ГЕРОЕ, а не в предмете (2026-11-28).
-- Вешается при первом получении амулета и не снимается никогда: смерть, диспел,
-- продажа, передача, стеш - заряды остаются на герое. Предмет в инвентаре только
-- зеркалит число (item:SetCurrentCharges) для счётчика и бонусов.
-- Потеря при смерти - здесь, в OnDeath: срабатывает при любой смерти героя,
-- который хоть раз владел амулетом, где бы амулет ни лежал.
if IsServer() then require("lib/combat/unknown_amulet_charges") end

modifier_item_unknown_amulet_charges = class({
	IsHidden = function() return true end,
	IsPurgable = function() return false end,
	IsPurgeException = function() return false end,
	IsDebuff = function() return false end,
	IsPermanent = function() return true end,
	RemoveOnDeath = function() return false end,
	AllowIllusionDuplicate = function() return false end,
	GetAttributes = function() return MODIFIER_ATTRIBUTE_PERMANENT + MODIFIER_ATTRIBUTE_IGNORE_INVULNERABLE end,
	DeclareFunctions = function() return { MODIFIER_EVENT_ON_DEATH } end,
})

-- доля зарядов, теряемая при смерти (как было в AngelArena:OnHeroDeath)
modifier_item_unknown_amulet_charges.DEATH_LOSS = 0.3

function modifier_item_unknown_amulet_charges:OnDeath(params)
	if not IsServer() then return end
	local parent = self:GetParent()
	if params.unit ~= parent then return end
	-- реинкарнация (WK, аегис) - не смерть, раньше тоже не отнимали
	if params.reincarnate or (parent.IsReincarnating and parent:IsReincarnating()) then return end
	local c = self:GetStackCount()
	if c <= 0 then return end
	self:SetStackCount(math.floor(c - c * self.DEATH_LOSS))
	UnknownAmuletSyncItems(parent)
end
