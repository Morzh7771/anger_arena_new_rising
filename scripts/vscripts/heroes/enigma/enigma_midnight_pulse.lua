--[[
	Midnight Pulse Энигмы на Lua - как в доте 7.42, но % текущего ХП жертвы
	получает половину Spell Amp (Util:Damage, pct_cur_hp).

	Точка в cast range: зона radius (талант special_bonus_unique_enigma_9 +200,
	affected_by_aoe_increase) на duration сек., рубит деревья в зоне.
	Враги в зоне (герои и крипы, сквозь иммунитет к дебаффам) раз в tick_rate
	получают магический урон: (base_damage + damage_percent % текущего ХП) в секунду.
	Несколько Midnight Pulse не складываются: на цели урон наносит только один экземпляр.
	Аганима/шарда у способности в 7.42 нет; Black Hole в 7.42 с ней не взаимодействует.
]]

LinkLuaModifier("modifier_enigma_midnight_pulse_thinker_aa", "heroes/enigma/enigma_midnight_pulse", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_enigma_midnight_pulse_damage_aa", "heroes/enigma/enigma_midnight_pulse", LUA_MODIFIER_MOTION_NONE)

enigma_midnight_pulse = enigma_midnight_pulse or class({})

function enigma_midnight_pulse:GetAOERadius()
	return self:GetSpecialValueFor("radius")
end

function enigma_midnight_pulse:OnSpellStart()
	local caster = self:GetCaster()
	local point = self:GetCursorPosition()
	local duration = self:GetSpecialValueFor("duration")
	local radius = self:GetSpecialValueFor("radius")

	GridNav:DestroyTreesAroundPoint(point, radius, false)
	CreateModifierThinker(caster, self, "modifier_enigma_midnight_pulse_thinker_aa",
		{ duration = duration }, point, caster:GetTeamNumber(), false)
end

--------------------------------------------------------------------------------
-- Зона: аура дебаффа урона + партикл и звук
modifier_enigma_midnight_pulse_thinker_aa = modifier_enigma_midnight_pulse_thinker_aa or class({})

function modifier_enigma_midnight_pulse_thinker_aa:IsHidden() return true end
function modifier_enigma_midnight_pulse_thinker_aa:IsPurgable() return false end
function modifier_enigma_midnight_pulse_thinker_aa:IsAura() return true end
function modifier_enigma_midnight_pulse_thinker_aa:GetModifierAura() return "modifier_enigma_midnight_pulse_damage_aa" end
function modifier_enigma_midnight_pulse_thinker_aa:GetAuraRadius() return self.radius or 0 end
function modifier_enigma_midnight_pulse_thinker_aa:GetAuraDuration() return 0.1 end
function modifier_enigma_midnight_pulse_thinker_aa:GetAuraSearchTeam() return DOTA_UNIT_TARGET_TEAM_ENEMY end
function modifier_enigma_midnight_pulse_thinker_aa:GetAuraSearchType() return DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC end
function modifier_enigma_midnight_pulse_thinker_aa:GetAuraSearchFlags() return DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES end

function modifier_enigma_midnight_pulse_thinker_aa:OnCreated()
	local ab = self:GetAbility()
	self.radius = ab and ab:GetSpecialValueFor("radius") or 0
	if not IsServer() then return end
	local parent = self:GetParent()
	local fx = ParticleManager:CreateParticle("particles/units/heroes/hero_enigma/enigma_midnight_pulse.vpcf", PATTACH_WORLDORIGIN, nil)
	ParticleManager:SetParticleControl(fx, 0, parent:GetAbsOrigin())
	ParticleManager:SetParticleControl(fx, 1, Vector(self.radius, 0, 0))
	self:AddParticle(fx, false, false, -1, false, false)
	EmitSoundOnLocationWithCaster(parent:GetAbsOrigin(), "Hero_Enigma.Midnight_Pulse", self:GetCaster())
end

function modifier_enigma_midnight_pulse_thinker_aa:OnDestroy()
	if IsServer() then
		local parent = self:GetParent()
		if parent and not parent:IsNull() then UTIL_Remove(parent) end
	end
end

--------------------------------------------------------------------------------
-- Дебафф на враге в зоне: урон в секунду, тик tick_rate
modifier_enigma_midnight_pulse_damage_aa = modifier_enigma_midnight_pulse_damage_aa or class({})

function modifier_enigma_midnight_pulse_damage_aa:IsDebuff() return true end
function modifier_enigma_midnight_pulse_damage_aa:IsPurgable() return false end
function modifier_enigma_midnight_pulse_damage_aa:GetAttributes() return MODIFIER_ATTRIBUTE_MULTIPLE end

function modifier_enigma_midnight_pulse_damage_aa:OnCreated()
	local ab = self:GetAbility()
	if not ab then return end
	self.base = ab:GetSpecialValueFor("base_damage")
	self.pct = ab:GetSpecialValueFor("damage_percent")
	self.tick = ab:GetSpecialValueFor("tick_rate")
	if self.tick <= 0 then self.tick = 0.5 end
	if IsServer() then self:StartIntervalThink(self.tick) end
end

-- Несколько зон не складываются: урон наносит только первый экземпляр на цели
function modifier_enigma_midnight_pulse_damage_aa:IsPrimary()
	local parent = self:GetParent()
	for _, m in pairs(parent:FindAllModifiersByName(self:GetName())) do
		if not m:IsNull() then return m == self end
	end
	return true
end

function modifier_enigma_midnight_pulse_damage_aa:OnIntervalThink()
	local ab = self:GetAbility()
	local caster = self:GetCaster()
	local parent = self:GetParent()
	if not ab or ab:IsNull() or not caster or caster:IsNull() or not parent:IsAlive() then return end
	if not self:IsPrimary() then return end
	Util:Damage({ victim = parent, attacker = caster, ability = ab, type = DAMAGE_TYPE_MAGICAL,
		flat = self.base, pct_cur_hp = self.pct, mult = self.tick })
end

function modifier_enigma_midnight_pulse_damage_aa:DeclareFunctions()
	return { MODIFIER_PROPERTY_TOOLTIP }
end

-- "Получает X урона в секунду" (до резистов и Spell Amp)
function modifier_enigma_midnight_pulse_damage_aa:OnTooltip()
	return (self.base or 0) + (self.pct or 0) * self:GetParent():GetHealth() / 100
end
