-- Доп. урон проков атаки "X% от урона атаки" (патч 1.11f).
-- Ванильные проки (Jinada, Tidebringer, Bash of the Deep, Headshot) не переписаны:
-- ловим момент прока и добавляем отдельный физический урон
-- attack_damage_pct% от урона атаки героя (ключ в AbilityValues способности).
-- Вешает lib/combat/attack_pct_bonus.lua на героев из списка PROCS.

modifier_aa_attack_pct_bonus = class({})

function modifier_aa_attack_pct_bonus:IsHidden() return true end
function modifier_aa_attack_pct_bonus:IsPurgable() return false end
function modifier_aa_attack_pct_bonus:RemoveOnDeath() return false end
function modifier_aa_attack_pct_bonus:GetAttributes() return MODIFIER_ATTRIBUTE_PERMANENT end

-- как распознать прок: cooldown - способность ушла в КД этой атакой,
-- debuff - на цели только что повешен модификатор прока
-- Урон от атаки у проков перенесён в modifier_aa_stat_scaling; здесь осталось только
-- снятие отталкивания Headshot с боссов.
local PROCS = {
	sniper_headshot = { kind = "debuff", mod = "modifier_sniper_headshot", no_boss_knockback = true },
}

function modifier_aa_attack_pct_bonus:DeclareFunctions()
	return { MODIFIER_EVENT_ON_ATTACK_RECORD, MODIFIER_EVENT_ON_ATTACK_LANDED, MODIFIER_EVENT_ON_ATTACK_RECORD_DESTROY }
end

function modifier_aa_attack_pct_bonus:OnCreated()
	if not IsServer() then return end
	self.ready = {}
	self.abilities = {}
	local parent = self:GetParent()
	for name, cfg in pairs(PROCS) do
		if parent:FindAbilityByName(name) then self.abilities[name] = cfg end
	end
end

function modifier_aa_attack_pct_bonus:OnAttackRecord(p)
	if not IsServer() or p.attacker ~= self:GetParent() then return end
	local ready = {}
	for name, cfg in pairs(self.abilities) do
		local ab = self:GetParent():FindAbilityByName(name)
		if cfg.kind == "cooldown" and ab and ab:GetLevel() > 0 and ab:IsCooldownReady() then ready[name] = true end
	end
	self.ready[p.record] = ready
end

function modifier_aa_attack_pct_bonus:OnAttackRecordDestroy(p)
	if self.ready then self.ready[p.record] = nil end
end

function modifier_aa_attack_pct_bonus:OnAttackLanded(p)
	if not IsServer() or p.attacker ~= self:GetParent() then return end
	local parent, target = self:GetParent(), p.target
	if not target or target:IsNull() or target:IsBuilding() or parent:GetTeamNumber() == target:GetTeamNumber() then return end
	local ready = self.ready[p.record] or {}
	-- ванильный прок срабатывает в том же кадре, проверяем чуть позже
	Timers:CreateTimer(0.03, function()
		if parent:IsNull() or target:IsNull() or not target:IsAlive() then return end
		for name, cfg in pairs(self.abilities) do
			local ab = parent:FindAbilityByName(name)
			if ab and ab:GetLevel() > 0 then
				local proc = false
				if cfg.kind == "cooldown" then
					proc = ready[name] and not ab:IsCooldownReady()
				else
					local m = target:FindModifierByNameAndCaster(cfg.mod, parent)
					proc = m and m:GetElapsedTime() <= 0.1
				end
				if proc then
					-- урон от атаки теперь внутри урона прока (modifier_aa_stat_scaling, stat = "attack")
					if cfg.no_boss_knockback and target.IsAngelArenaBoss then
						for _, m in ipairs(target:FindAllModifiers()) do
							if m:GetCaster() == parent and string.find(m:GetName(), "knockback", 1, true) then m:Destroy() end
						end
					end
				end
			end
		end
	end)
end
