-- Axe, Counter Helix на Lua (2026-12-16) - весь кит 7.42 + наш аганим, одна способность.
--
-- Пассивно (как в 7.42): после trigger_attacks атак по Axe он прокручивает топор - чистый урон
-- damage всем врагам в radius. Внутренняя перезарядка helix_cooldown. Ломается Break.
-- Урон растёт от брони (modifier_aa_stat_scaling, lib/combat/stat_scaling_config.lua, damage_pct).
-- Вампиризм helix_lifesteal% от урона (ванильный ключ, у нас талант не стоит - 0).
--
-- Aghanim's Scepter (ваниль): перезарядки нет, атаки самого Axe тоже двигают счётчик (кроме иллюзий),
-- прокрутка вешает на задетых складывающийся эффект: -damage_reduction% урона их атак по Axe
-- (до max_stacks, debuff_duration сек.).
-- Aghanim's Scepter (наше): та же кнопка становится активной - AbilityCharges заряда (восстановление
-- AbilityChargeRestoreTime), нажатие = spins_per_charge прокруток подряд через spin_interval.
-- frenzy_charges нажатий за frenzy_window сек. - ярость: frenzy_duration сек. прокрутка каждые
-- frenzy_interval сек., Axe приподнимается и не может атаковать.

axe_counter_helix_aa = class({})

LinkLuaModifier("modifier_axe_counter_helix_aa", "heroes/axe/axe_counter_helix_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_axe_counter_helix_aa_debuff", "heroes/axe/axe_counter_helix_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_axe_counter_helix_aa_frenzy", "heroes/axe/axe_counter_helix_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_axe_counter_helix_aa_combo", "heroes/axe/axe_counter_helix_aa", LUA_MODIFIER_MOTION_NONE)

local FX_HELIX = "particles/units/heroes/hero_axe/axe_attack_blur_counterhelix.vpcf"

function axe_counter_helix_aa:Precache(context)
	PrecacheResource("particle", FX_HELIX, context)
	PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_axe.vsndevts", context)
end

function axe_counter_helix_aa:GetIntrinsicModifierName() return "modifier_axe_counter_helix_aa" end

-- с аганимом пассивка становится активной кнопкой
function axe_counter_helix_aa:GetBehavior()
	local caster = self:GetCaster()
	if caster and caster:HasScepter() then
		return DOTA_ABILITY_BEHAVIOR_NO_TARGET + DOTA_ABILITY_BEHAVIOR_IMMEDIATE + DOTA_ABILITY_BEHAVIOR_IGNORE_CHANNEL
	end
	return DOTA_ABILITY_BEHAVIOR_PASSIVE
end

function axe_counter_helix_aa:CastFilterResult()
	if not self:GetCaster():HasScepter() then return UF_FAIL_CUSTOM end
	return UF_SUCCESS
end

function axe_counter_helix_aa:GetCustomCastError() return "#dota_hud_error_axe_helix_no_scepter" end

-- одна прокрутка
function axe_counter_helix_aa:Spin()
	local caster = self:GetCaster()
	if not caster or caster:IsNull() or not caster:IsAlive() then return end

	local radius = self:GetSpecialValueFor("radius")
	local damage = self:GetSpecialValueFor("damage")
	local lifesteal = self:GetSpecialValueFor("helix_lifesteal") / 100
	local debuff_time = self:GetSpecialValueFor("debuff_duration")

	caster:StartGesture(ACT_DOTA_CAST_ABILITY_3)
	local fx = ParticleManager:CreateParticle(FX_HELIX, PATTACH_ABSORIGIN_FOLLOW, caster)
	ParticleManager:ReleaseParticleIndex(fx)
	caster:EmitSound("Hero_Axe.CounterHelix")

	local enemies = FindUnitsInRadius(caster:GetTeamNumber(), caster:GetAbsOrigin(), nil, radius, DOTA_UNIT_TARGET_TEAM_ENEMY,
		DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC, DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES, FIND_ANY_ORDER, false)
	local dealt = 0
	for _, e in pairs(enemies) do
		dealt = dealt + ApplyDamage({ victim = e, attacker = caster, ability = self, damage = damage, damage_type = DAMAGE_TYPE_PURE })
		if debuff_time > 0 then
			e:AddNewModifier(caster, self, "modifier_axe_counter_helix_aa_debuff", { duration = debuff_time })
		end
	end
	if lifesteal > 0 and dealt > 0 then caster:Heal(dealt * lifesteal, self) end
end

function axe_counter_helix_aa:OnSpellStart()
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
	-- видимый счётчик серии: стаки = нажатий, полоска = сколько осталось успеть
	local combo = caster:FindModifierByName("modifier_axe_counter_helix_aa_combo")
	if #self.presses == 1 and combo then combo:Destroy(); combo = nil end
	if not combo then combo = caster:AddNewModifier(caster, self, "modifier_axe_counter_helix_aa_combo", { duration = window - (now - self.presses[1]) }) end
	if combo then combo:SetStackCount(#self.presses) end
	if #self.presses >= self:GetSpecialValueFor("frenzy_charges") and not caster:HasModifier("modifier_axe_counter_helix_aa_frenzy") then
		self.presses = {}
		if combo then combo:Destroy() end
		caster:AddNewModifier(caster, self, "modifier_axe_counter_helix_aa_frenzy", { duration = self:GetSpecialValueFor("frenzy_duration") })
	end
end

--------------------------------------------------------------------------------
-- Пассивка: счётчик атак (стаки = сколько атак уже набрано)

modifier_axe_counter_helix_aa = class({})

local M = modifier_axe_counter_helix_aa

function M:IsHidden() return self:GetAbility():GetLevel() < 1 end
function M:IsPurgable() return false end
function M:RemoveOnDeath() return false end

function M:DeclareFunctions() return { MODIFIER_EVENT_ON_ATTACK_LANDED } end

-- аганим получен - сразу все заряды (иначе кнопка появлялась с 0 и копила с нуля)
function M:OnCreated()
	if not IsServer() then return end
	self:StartIntervalThink(0.25)
end

function M:OnIntervalThink()
	local p, ab = self:GetParent(), self:GetAbility()
	local has = p:HasScepter()
	if has and not self.had_scepter and ab and ab:GetLevel() > 0 then
		ab:SetCurrentAbilityCharges(ab:GetMaxAbilityCharges(ab:GetLevel()))
	end
	self.had_scepter = has and ab and ab:GetLevel() > 0
end

function M:OnAttackLanded(params)
	if not IsServer() then return end
	local p, ab = self:GetParent(), self:GetAbility()
	if not ab or ab:GetLevel() < 1 or p:PassivesDisabled() or not p:IsAlive() then return end

	local counts = false
	if params.target == p then
		local a = params.attacker
		counts = a and not a:IsNull() and a:GetTeamNumber() ~= p:GetTeamNumber() and not a:IsBuilding()
	elseif params.attacker == p and not p:IsIllusion() then
		-- аганим: атаки самого Axe тоже двигают счётчик
		counts = ab:GetSpecialValueFor("attacks_increase_counter") > 0
	end
	if not counts then return end

	local now = GameRules:GetGameTime()
	if self.ready_at and now < self.ready_at then return end

	local n = self:GetStackCount() + 1
	if n < ab:GetSpecialValueFor("trigger_attacks") then
		self:SetStackCount(n)
		return
	end
	self:SetStackCount(0)
	self.ready_at = now + ab:GetSpecialValueFor("helix_cooldown")
	ab:Spin()
end

--------------------------------------------------------------------------------
-- Аганим: меньше урона атак по Axe

modifier_axe_counter_helix_aa_debuff = class({})

local D = modifier_axe_counter_helix_aa_debuff

function D:IsDebuff() return true end
function D:IsPurgable() return true end
function D:GetTexture() return "axe_counter_helix" end

function D:OnCreated()
	if not IsServer() then return end
	self:SetStackCount(1)
end

function D:OnRefresh()
	if not IsServer() then return end
	local ab = self:GetAbility()
	local max = ab and ab:GetSpecialValueFor("max_stacks") or 1
	self:SetStackCount(math.min(max, self:GetStackCount() + 1))
end

function D:DeclareFunctions()
	return { MODIFIER_PROPERTY_TOTALDAMAGEOUTGOING_PERCENTAGE, MODIFIER_PROPERTY_TOOLTIP }
end

function D:Reduction()
	local ab = self:GetAbility()
	return ab and not ab:IsNull() and ab:GetSpecialValueFor("damage_reduction") * self:GetStackCount() or 0
end

function D:GetModifierTotalDamageOutgoing_Percentage(params)
	if params.target ~= self:GetCaster() or params.damage_category ~= DOTA_DAMAGE_CATEGORY_ATTACK then return 0 end
	return -self:Reduction()
end

function D:OnTooltip() return self:Reduction() end

--------------------------------------------------------------------------------
-- Ярость (наш аганим)

modifier_axe_counter_helix_aa_frenzy = class({})

local F = modifier_axe_counter_helix_aa_frenzy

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
function F:DeclareFunctions() return { MODIFIER_PROPERTY_VISUAL_Z_DELTA } end
function F:GetVisualZDelta() return 100 end

--------------------------------------------------------------------------------
-- Серия нажатий до ярости: стаки = нажато, время = сколько осталось

modifier_axe_counter_helix_aa_combo = class({})

local C = modifier_axe_counter_helix_aa_combo

function C:IsPurgable() return false end
function C:GetTexture() return "axe_counter_helix" end
function C:DeclareFunctions() return { MODIFIER_PROPERTY_TOOLTIP } end
function C:OnTooltip()
	local ab = self:GetAbility()
	return ab and not ab:IsNull() and ab:GetSpecialValueFor("frenzy_charges") or 0
end
