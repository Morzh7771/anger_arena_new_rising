-- Барьер Nether Swap: % от суммы макс. ХП Венги и цели (lib/combat/nether_swap_barrier.lua)
modifier_nether_swap_barrier_aa = class({})

function modifier_nether_swap_barrier_aa:IsPurgable() return true end
function modifier_nether_swap_barrier_aa:GetTexture() return "vengefulspirit_nether_swap" end
function modifier_nether_swap_barrier_aa:GetEffectName() return "particles/units/heroes/hero_vengeful/vengeful_swap_buff_overhead.vpcf" end
function modifier_nether_swap_barrier_aa:GetEffectAttachType() return PATTACH_OVERHEAD_FOLLOW end

function modifier_nether_swap_barrier_aa:OnCreated(kv)
	if not IsServer() then return end
	self.shield = tonumber(kv.amount) or 0
	self:SetStackCount(math.ceil(self.shield))
end

function modifier_nether_swap_barrier_aa:OnRefresh(kv)
	self:OnCreated(kv)
end

function modifier_nether_swap_barrier_aa:DeclareFunctions()
	return { MODIFIER_PROPERTY_INCOMING_DAMAGE_CONSTANT }
end

function modifier_nether_swap_barrier_aa:GetModifierIncomingDamageConstant(params)
	if not IsServer() then return self:GetStackCount() end
	if self.shield <= 0 then return 0 end
	local absorb = math.min(self.shield, params.damage)
	self.shield = self.shield - absorb
	self:SetStackCount(math.ceil(self.shield))
	if self.shield <= 0 then self:Destroy() end
	return -absorb
end
