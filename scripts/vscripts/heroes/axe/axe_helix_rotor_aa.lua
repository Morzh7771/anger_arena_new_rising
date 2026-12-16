-- Axe, Raging Rotor (2026-12-15), по сувениру из ивента Dark Carnival:
-- активная кнопка с зарядами. Заряд = spins_per_charge прокруток Counter Helix подряд
-- (урон и радиус текущего уровня Counter Helix, чистый урон).
-- Потратил frenzy_charges зарядов за frenzy_window сек. - ярость: Axe приподнимается и
-- frenzy_duration сек. крутит Helix каждые frenzy_interval сек., атаковать не может.
-- Бонус аганима: без аганима кнопка скрыта. Без прокачанного Counter Helix не работает.

axe_helix_rotor_aa = class({})

LinkLuaModifier("modifier_axe_helix_rotor_aa_frenzy", "heroes/axe/axe_helix_rotor_aa", LUA_MODIFIER_MOTION_NONE)

local FX_HELIX = "particles/units/heroes/hero_axe/axe_attack_blur_counterhelix.vpcf"

function axe_helix_rotor_aa:Precache(context)
	PrecacheResource("particle", FX_HELIX, context)
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_axe.vsndevts", context)
end

local function Helix(ab)
	if not ab or ab:GetLevel() < 1 then return nil end
	return ab
end

function axe_helix_rotor_aa:CastFilterResult()
	if not Helix(self:GetCaster():FindAbilityByName("axe_counter_helix")) then return UF_FAIL_CUSTOM end
	return UF_SUCCESS
end

function axe_helix_rotor_aa:GetCustomCastError()
	return "#dota_hud_error_axe_helix_rotor_no_helix"
end

-- одна прокрутка Counter Helix
function axe_helix_rotor_aa:Spin()
	local caster = self:GetCaster()
	local helix = Helix(caster:FindAbilityByName("axe_counter_helix"))
	if not helix or not caster:IsAlive() then return end
	local radius = helix:GetSpecialValueFor("radius")
	local damage = helix:GetSpecialValueFor("damage")

	caster:StartGesture(ACT_DOTA_CAST_ABILITY_3)
	local fx = ParticleManager:CreateParticle(FX_HELIX, PATTACH_ABSORIGIN_FOLLOW, caster)
	ParticleManager:ReleaseParticleIndex(fx)
	caster:EmitSound("Hero_Axe.CounterHelix")

	local enemies = FindUnitsInRadius(caster:GetTeamNumber(), caster:GetAbsOrigin(), nil, radius, DOTA_UNIT_TARGET_TEAM_ENEMY,
		DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC, DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES, FIND_ANY_ORDER, false)
	for _, e in pairs(enemies) do
		ApplyDamage({ victim = e, attacker = caster, ability = helix, damage = damage, damage_type = DAMAGE_TYPE_PURE })
	end
end

function axe_helix_rotor_aa:OnSpellStart()
	local caster = self:GetCaster()
	local spins = self:GetSpecialValueFor("spins_per_charge")
	local gap = self:GetSpecialValueFor("spin_interval")
	for i = 0, spins - 1 do
		Timers:CreateTimer(gap * i, function()
			if not self:IsNull() then self:Spin() end
		end)
	end

	-- счёт нажатий для ярости
	local now = GameRules:GetGameTime()
	local window = self:GetSpecialValueFor("frenzy_window")
	self.presses = self.presses or {}
	table.insert(self.presses, now)
	while #self.presses > 0 and now - self.presses[1] > window do table.remove(self.presses, 1) end
	if #self.presses >= self:GetSpecialValueFor("frenzy_charges") and not caster:HasModifier("modifier_axe_helix_rotor_aa_frenzy") then
		self.presses = {}
		caster:AddNewModifier(caster, self, "modifier_axe_helix_rotor_aa_frenzy", { duration = self:GetSpecialValueFor("frenzy_duration") })
	end
end

--------------------------------------------------------------------------------
-- Ярость

modifier_axe_helix_rotor_aa_frenzy = class({})

local F = modifier_axe_helix_rotor_aa_frenzy

function F:IsPurgable() return false end
function F:GetTexture() return "axe_counter_helix" end

function F:OnCreated()
	if not IsServer() then return end
	self:StartIntervalThink(self:GetAbility():GetSpecialValueFor("frenzy_interval"))
	self:GetAbility():Spin()
end

function F:OnIntervalThink()
	local ab = self:GetAbility()
	if ab and not ab:IsNull() then ab:Spin() end
end

function F:CheckState() return { [MODIFIER_STATE_DISARMED] = true } end

function F:DeclareFunctions()
	return { MODIFIER_PROPERTY_VISUAL_Z_DELTA }
end

function F:GetVisualZDelta() return 100 end
