--[[
	Summon Lone Druid - аганим медведя, как в доте 7.42
	(ванильный lone_druid_spirit_bear_summon_druid, переписан на Lua).

	Aghanim's Scepter у МЕДВЕДЯ (в его инвентаре):
	  * друид получил смертельный урон, медведь жив и не дальше
	    attack_leash_range_tooltip от него, способность не на кулдауне -
	    друид не умирает: роняет Divine Rapier и Gem of True Sight, его дух
	    прячется в медведе (друид пропадает с карты);
	  * активка (через summon_lockout сек после этого) - друид появляется
	    рядом с медведем с summon_health_pct%% здоровья и summon_mana_pct%% маны;
	  * убили медведя с духом внутри - умирает и друид (убийство засчитывается
	    убийце медведя);
	  * пассивно дальность отключения атак медведя +bonus_attack_leash_range.
	Отличие от доты: медведь потерял аганим, пока дух внутри, - друид сразу
	появляется рядом с медведем (в доте этот случай не описан).

	Модификаторы:
	  modifier_lone_druid_summon_druid_aa_bear   - на медведе, следит за всем;
	  modifier_lone_druid_summon_druid_aa_guard  - на друиде: не даёт умереть
	                                               и добавляет дальность поводка;
	  modifier_lone_druid_summon_druid_aa_stored - на друиде, пока дух в медведе.
	Линкуются в addon_init.lua (нужны и клиенту).
]]

lone_druid_spirit_bear_summon_druid_aa = lone_druid_spirit_bear_summon_druid_aa or class({})

local BEAR_MOD   = "modifier_lone_druid_summon_druid_aa_bear"
local GUARD_MOD  = "modifier_lone_druid_summon_druid_aa_guard"
local STORED_MOD = "modifier_lone_druid_summon_druid_aa_stored"

local function OwnerHero(bear)
	if LoneDruidBear and LoneDruidBear.GetOwnerHero then
		return LoneDruidBear:GetOwnerHero(bear)
	end
	local pid = bear:GetPlayerOwnerID()
	if pid and pid >= 0 then return PlayerResource:GetSelectedHeroEntity(pid) end
end

local function IsUsable(unit)
	return unit and not unit:IsNull() and IsValidEntity(unit)
end

--------------------------------------------------------------------------------
-- способность

-- модификатор медведя вешает lib/combat/lone_druid_bear.lua (EnsureModifiers): у
-- неизученной способности (нет аганима) intrinsic не появляется

function lone_druid_spirit_bear_summon_druid_aa:CastFilterResult()
	if not IsServer() then return UF_SUCCESS end

	local hero = OwnerHero(self:GetCaster())
	local stored = IsUsable(hero) and hero:FindModifierByName(STORED_MOD)

	if not stored then
		self.cast_error = "#dota_hud_error_aa_druid_spirit_not_stored"
		return UF_FAIL_CUSTOM
	end

	if stored:GetElapsedTime() < self:GetSpecialValueFor("summon_lockout") then
		self.cast_error = "#dota_hud_error_aa_druid_spirit_lockout"
		return UF_FAIL_CUSTOM
	end

	return UF_SUCCESS
end

function lone_druid_spirit_bear_summon_druid_aa:GetCustomCastError()
	return self.cast_error or ""
end

function lone_druid_spirit_bear_summon_druid_aa:OnSpellStart()
	local bear = self:GetCaster()
	local hero = OwnerHero(bear)

	if not IsUsable(hero) then return end

	local stored = hero:FindModifierByName(STORED_MOD)
	if not stored then return end

	stored.summoned = true
	stored:Destroy()

	lone_druid_spirit_bear_summon_druid_aa.Release(hero, bear,
		self:GetSpecialValueFor("summon_health_pct"), self:GetSpecialValueFor("summon_mana_pct"))
end

-- друид появляется рядом с медведем
function lone_druid_spirit_bear_summon_druid_aa.Release(hero, bear, hp_pct, mana_pct)
	if not IsUsable(hero) or not hero:IsAlive() then return end

	local pos = IsUsable(bear) and bear:GetAbsOrigin() or hero:GetAbsOrigin()

	FindClearSpaceForUnit(hero, pos + RandomVector(100), true)
	hero:SetHealth(math.max(1, hero:GetMaxHealth() * (hp_pct or 100) / 100))
	hero:SetMana(hero:GetMaxMana() * (mana_pct or 100) / 100)

	EmitSoundOn("Hero_LoneDruid.SpiritBear.Cast", hero)

	local fx = ParticleManager:CreateParticle("particles/units/heroes/hero_lone_druid/lone_druid_bear_blink_end.vpcf",
		PATTACH_ABSORIGIN, hero)
	ParticleManager:ReleaseParticleIndex(fx)

end

--------------------------------------------------------------------------------
-- на медведе: выдаёт друиду охрану, следит за аганимом и духом внутри

LinkLuaModifier(BEAR_MOD, "heroes/lone_druid/lone_druid_spirit_bear_summon_druid_aa", LUA_MODIFIER_MOTION_NONE)

modifier_lone_druid_summon_druid_aa_bear = modifier_lone_druid_summon_druid_aa_bear or class({})

local M_BEAR = modifier_lone_druid_summon_druid_aa_bear

function M_BEAR:IsHidden() return true end
function M_BEAR:IsPurgable() return false end
function M_BEAR:RemoveOnDeath() return false end
function M_BEAR:GetAttributes() return MODIFIER_ATTRIBUTE_PERMANENT end

function M_BEAR:OnCreated()
	if not IsServer() then return end
	self.no_scepter_time = 0
	self:StartIntervalThink(0.1)
end

function M_BEAR:OnIntervalThink()
	local bear = self:GetParent()
	local ab = self:GetAbility()

	if not ab or ab:IsNull() then return end

	local has = bear:HasScepter()

	-- как IsGrantedByScepter: есть аганим - способность видна и изучена
	if has then
		if ab:GetLevel() < 1 then ab:SetLevel(1) end
		if ab:IsHidden() then ab:SetHidden(false) end
	elseif not ab:IsHidden() then
		ab:SetHidden(true)
	end

	local hero = OwnerHero(bear)
	if not IsUsable(hero) then return end

	if not hero:HasModifier(GUARD_MOD) then
		hero:AddNewModifier(bear, ab, GUARD_MOD, {})
	end

	-- дух внутри, а аганима у медведя больше нет - выпускаем друида
	local stored = hero:FindModifierByName(STORED_MOD)
	if stored and not has then
		self.no_scepter_time = self.no_scepter_time + 0.1
		if self.no_scepter_time >= 0.5 then
			stored.summoned = true
			stored:Destroy()
			lone_druid_spirit_bear_summon_druid_aa.Release(hero, bear,
				ab:GetSpecialValueFor("summon_health_pct"), ab:GetSpecialValueFor("summon_mana_pct"))
		end
	else
		self.no_scepter_time = 0
	end
end

function M_BEAR:DeclareFunctions()
	return { MODIFIER_EVENT_ON_DEATH }
end

-- медведь убит с духом внутри - умирает и друид
function M_BEAR:OnDeath(p)
	if not IsServer() or p.unit ~= self:GetParent() then return end

	local hero = OwnerHero(p.unit)
	if not IsUsable(hero) then return end

	local stored = hero:FindModifierByName(STORED_MOD)
	if not stored then return end

	stored.summoned = true
	stored:Destroy()

	local killer = p.attacker
	if not IsUsable(killer) then killer = p.unit end

	hero:Kill(self:GetAbility(), killer)
end

--------------------------------------------------------------------------------
-- на друиде: не даёт умереть, пока условия аганима медведя выполнены

LinkLuaModifier(GUARD_MOD, "heroes/lone_druid/lone_druid_spirit_bear_summon_druid_aa", LUA_MODIFIER_MOTION_NONE)

modifier_lone_druid_summon_druid_aa_guard = modifier_lone_druid_summon_druid_aa_guard or class({})

local M_GUARD = modifier_lone_druid_summon_druid_aa_guard

function M_GUARD:IsHidden() return true end
function M_GUARD:IsPurgable() return false end
function M_GUARD:RemoveOnDeath() return false end
function M_GUARD:GetAttributes() return MODIFIER_ATTRIBUTE_PERMANENT end

-- можно ли сейчас спасти друида
function M_GUARD:CanSave()
	local hero = self:GetParent()
	local bear = self:GetCaster()
	local ab = self:GetAbility()

	if not IsUsable(bear) or not bear:IsAlive() or not ab or ab:IsNull() then return false end
	if not bear:HasScepter() or ab:GetLevel() < 1 or not ab:IsCooldownReady() then return false end
	if hero:HasModifier(STORED_MOD) then return false end
	if hero:IsIllusion() or (hero.IsTempestDouble and hero:IsTempestDouble()) then return false end
	if hero.IsReincarnating and hero:IsReincarnating() then return false end

	local range = ab:GetSpecialValueFor("attack_leash_range_tooltip")
	return (hero:GetAbsOrigin() - bear:GetAbsOrigin()):Length2D() <= range
end

function M_GUARD:DeclareFunctions()
	return {
		MODIFIER_PROPERTY_MIN_HEALTH,
		MODIFIER_EVENT_ON_TAKEDAMAGE,
		MODIFIER_PROPERTY_OVERRIDE_ABILITY_SPECIAL,
		MODIFIER_PROPERTY_OVERRIDE_ABILITY_SPECIAL_VALUE,
	}
end

function M_GUARD:GetMinHealth()
	if not IsServer() then return 0 end
	if self:GetParent():HasModifier(STORED_MOD) then return 1 end
	return self:CanSave() and 1 or 0
end

function M_GUARD:OnTakeDamage(p)
	if not IsServer() or p.unit ~= self:GetParent() then return end

	local hero = self:GetParent()
	if hero:GetHealth() > 1 or hero:HasModifier(STORED_MOD) or not self:CanSave() then return end

	local bear = self:GetCaster()

	-- как в доте: перед тем как спрятаться, друид роняет рапиру и гем
	for i = 0, 8 do
		local item = hero:GetItemInSlot(i)
		if item and not item:IsNull() then
			local name = item:GetAbilityName()
			if string.find(name, "item_rapier", 1, true) or name == "item_gem" then
				hero:DropItemAtPositionImmediate(item, hero:GetAbsOrigin() + RandomVector(50))
			end
		end
	end

	hero:Purge(false, true, false, true, true)
	hero:AddNewModifier(bear, self:GetAbility(), STORED_MOD, {})
end

-- аганим медведя: +bonus_attack_leash_range к поводку атак медведя
function M_GUARD:GetModifierOverrideAbilitySpecial(p)
	if not p.ability or p.ability:IsNull() then return 0 end
	if p.ability:GetAbilityName() ~= "lone_druid_spirit_bear" then return 0 end
	if p.ability_special_value ~= "bear_attack_leash_range" then return 0 end

	local bear = self:GetCaster()
	if not IsUsable(bear) or not bear:HasScepter() then return 0 end

	return 1
end

function M_GUARD:GetModifierOverrideAbilitySpecialValue(p)
	local base = p.ability:GetLevelSpecialValueNoOverride("bear_attack_leash_range", p.ability_special_level)
	local ab = self:GetAbility()
	local bonus = ab and not ab:IsNull() and ab:GetSpecialValueFor("bonus_attack_leash_range") or 0
	return base + bonus
end

--------------------------------------------------------------------------------
-- на друиде: дух в медведе

LinkLuaModifier(STORED_MOD, "heroes/lone_druid/lone_druid_spirit_bear_summon_druid_aa", LUA_MODIFIER_MOTION_NONE)

modifier_lone_druid_summon_druid_aa_stored = modifier_lone_druid_summon_druid_aa_stored or class({})

local M_STORED = modifier_lone_druid_summon_druid_aa_stored

function M_STORED:IsHidden() return false end
function M_STORED:IsPurgable() return false end
function M_STORED:RemoveOnDeath() return true end
function M_STORED:GetTexture() return "lone_druid_spirit_bear_summon_druid" end

function M_STORED:CheckState()
	local state = {
		[MODIFIER_STATE_INVULNERABLE] = true,
		[MODIFIER_STATE_OUT_OF_GAME] = true,
		[MODIFIER_STATE_STUNNED] = true,
		[MODIFIER_STATE_NO_HEALTH_BAR] = true,
		[MODIFIER_STATE_NO_UNIT_COLLISION] = true,
		[MODIFIER_STATE_NOT_ON_MINIMAP] = true,
		[MODIFIER_STATE_UNSELECTABLE] = true,
	}
	-- в старых сборках константы нет
	if MODIFIER_STATE_UNTARGETABLE then state[MODIFIER_STATE_UNTARGETABLE] = true end
	return state
end

function M_STORED:OnCreated()
	if not IsServer() then return end

	local hero = self:GetParent()
	hero:AddNoDraw()
	hero:Stop()

	local fx = ParticleManager:CreateParticle("particles/units/heroes/hero_lone_druid/lone_druid_bear_blink_start.vpcf",
		PATTACH_ABSORIGIN, hero)
	ParticleManager:ReleaseParticleIndex(fx)


	self:StartIntervalThink(0.1)
end

-- дух ездит вместе с медведем
function M_STORED:OnIntervalThink()
	local bear = self:GetCaster()
	if not IsUsable(bear) then
		self:Destroy()
		return
	end
	self:GetParent():SetAbsOrigin(bear:GetAbsOrigin())
end

function M_STORED:OnDestroy()
	if not IsServer() then return end
	self:GetParent():RemoveNoDraw()
end
