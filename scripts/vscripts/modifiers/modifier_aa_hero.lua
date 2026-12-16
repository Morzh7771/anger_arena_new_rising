--[[
	Бонусы героя от характеристик (плавные формулы, без порогов и капов).

	Интеллект -> усиление заклинаний, линейно:
	  spell_amp% = INT_SPELL_AMP_PER_POINT * интеллект
	  1000 -> 20%   2500 -> 50%   5000 -> 100%   10000 -> 200%

	Сила -> снижение входящего урона, убывающая отдача:
	  снижение% = STR_RESIST_LIMIT * сила / (сила + STR_RESIST_HALF)
	  к STR_RESIST_LIMIT только стремится и никогда его не достигает (и тем более 100%)
	  1000 -> 8.6%   2500 -> 15%   5000 -> 20%   10000 -> 24%
]]
require("lib/combat/damage_reduction_stack")

AA_HERO_INT_SPELL_AMP_PER_POINT = 0.04 -- было 0.02, усилено в 2 раза
AA_HERO_STR_RESIST_LIMIT = 30
AA_HERO_STR_RESIST_HALF = 2500

function AAHeroStatSpellAmp(int)
	return AA_HERO_INT_SPELL_AMP_PER_POINT * math.max(0, int or 0)
end

function AAHeroStatDamageReduction(str)
	str = math.max(0, str or 0)
	return AA_HERO_STR_RESIST_LIMIT * str / (str + AA_HERO_STR_RESIST_HALF)
end

modifier_aa_hero = class({})
LinkLuaModifier("bonus_str_tome", "modifiers/modifier_aa_hero", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("bonus_agi_tome", "modifiers/modifier_aa_hero", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("bonus_int_tome", "modifiers/modifier_aa_hero", LUA_MODIFIER_MOTION_NONE)
bonus_str_tome = class({
	IsHidden = function (self) return true end, -- книги видны в подсказке статов у портрета
	IsPurgable = function (self) return false end,
	RemoveOnDeath = function (self) return false end,
	GetTexture = function (self)
		if self:GetName() == "bonus_str_tome" then return "../items/tome_str_6" end
		if self:GetName() == "bonus_agi_tome" then return "../items/tome_agi_6" end
		if self:GetName() == "bonus_int_tome" then return "../items/tome_int_6" end
	end,
})
bonus_agi_tome = bonus_str_tome
bonus_int_tome = bonus_str_tome

function modifier_aa_hero:IsHidden()
	return true
end
function modifier_aa_hero:IsPurgable()
	return false
end
function modifier_aa_hero:RemoveOnDeath()
    return false
end

function modifier_aa_hero:OnCreated()
	self.limit = 700
	-- OnCreated и тик идут и на клиенте, а у клиентской копии юнита нет
	-- AddNewModifier и SetBaseMagicalResistanceValue - там сыпались ошибки
	if not IsServer() then return end
	self:StartIntervalThink(1.0)
	if not self:GetParent():IsIllusion() then  
		self:GetParent():AddNewModifier(self:GetParent(),nil,'bonus_str_tome',{duration = -1})
		self:GetParent():AddNewModifier(self:GetParent(),nil,'bonus_agi_tome',{duration = -1})
		self:GetParent():AddNewModifier(self:GetParent(),nil,'bonus_int_tome',{duration = -1})
	end
	-- единый BAT героя (modifiers/modifier_bat.lua): вешаем тут, чтобы был у всех героев,
	-- в том числе созданных мимо первого спавна (боты, -createhero, репик)
	if not self:GetParent():HasModifier("modifier_bat") then
		self:GetParent():AddNewModifier(self:GetParent(), nil, "modifier_bat", {duration = -1})
	end
end

function modifier_aa_hero:DeclareFunctions()
	local funcs = {
		MODIFIER_PROPERTY_MOVESPEED_LIMIT,
		MODIFIER_PROPERTY_MOVESPEED_MAX,
		MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE,
		MODIFIER_PROPERTY_IGNORE_MOVESPEED_LIMIT,
		MODIFIER_PROPERTY_STATS_STRENGTH_BONUS,
		MODIFIER_PROPERTY_STATS_AGILITY_BONUS,
		MODIFIER_PROPERTY_STATS_INTELLECT_BONUS,
		MODIFIER_EVENT_ON_DEATH,
		MODIFIER_EVENT_ON_TELEPORTED,
		MODIFIER_PROPERTY_SPELL_AMPLIFY_PERCENTAGE,
		MODIFIER_PROPERTY_INCOMING_DAMAGE_PERCENTAGE,
		MODIFIER_PROPERTY_AOE_BONUS_CONSTANT,
		MODIFIER_PROPERTY_ABSOLUTE_NO_DAMAGE_PHYSICAL,
		MODIFIER_PROPERTY_ABSOLUTE_NO_DAMAGE_MAGICAL,
		MODIFIER_PROPERTY_ABSOLUTE_NO_DAMAGE_PURE,
	}
	return funcs
end

-- Gleipnir 2 (BaseClass item_gungir): ванильный модификатор у него радиус спеллов
-- не увеличивал. AOE_BONUS_CONSTANT не стакается (берётся наибольший), поэтому
-- дубля с ванильным бонусом нет.
-- Имя строго GetModifierAoEBonusConstant (заглавная E): с "Aoe" движок функцию
-- не находил и бонус был 0. Модификатор есть и на клиенте, круг и тултип совпадают.
function modifier_aa_hero:GetModifierAoEBonusConstant()
	local parent = self:GetParent()
	if not parent.GetItemInSlot then return 0 end
	local best = 0
	for slot = 0, 5 do
		local item = parent:GetItemInSlot(slot)
		if item and not item:IsNull() and item:GetAbilityName() == "item_gungir_2" then
			best = math.max(best, item:GetSpecialValueFor("bonus_aoe"))
		end
	end
	return best
end

-- Ливер: герой не получает урон от источников дальше LEAVER_DAMAGE_RANGE
-- (расстояние от атакующего/кастера до героя)
local LEAVER_DAMAGE_RANGE = 2000
function modifier_aa_hero:LeaverFarDamage(params)
	if not IsServer() then return 0 end
	local parent = self:GetParent()
	local attacker = params.attacker
	if not attacker or attacker:IsNull() or attacker == parent then return 0 end
	if not parent:IsRealHero() or not parent.IsPlayerAbandoned or not parent:IsPlayerAbandoned() then return 0 end
	if (attacker:GetAbsOrigin() - parent:GetAbsOrigin()):Length2D() > LEAVER_DAMAGE_RANGE then return 1 end
	return 0
end
function modifier_aa_hero:GetAbsoluteNoDamagePhysical(params) return self:LeaverFarDamage(params) end
function modifier_aa_hero:GetAbsoluteNoDamageMagical(params) return self:LeaverFarDamage(params) end
function modifier_aa_hero:GetAbsoluteNoDamagePure(params) return self:LeaverFarDamage(params) end
function GetPlayerSteamID(heroEntity)
    local playerID = heroEntity:GetPlayerID()
    if playerID and playerID ~= -1 then
        local playerInfo = PlayerResource:GetPlayer(playerID)
        if playerInfo then
            return tostring(PlayerResource:GetSteamAccountID(playerID))
        end
    end
    return nil
end
-- ненадёжные статы книг (стаки bonus_*_tome): при смерти сгорает 20%, если их больше 10.
-- Сколько сгорит - эта же функция считает для подсказки статов (stats_tooltip.js повторяет)
function AATomeDeathLoss(stacks)
	if stacks <= 10 then return 0 end
	return stacks - math.floor(stacks * (1 - 20/100))
end

function modifier_aa_hero:OnDeath(data)
	if not IsServer() or data.unit ~= self:GetParent() then return end
	local parent = self:GetParent()
	local before, after = 0, 0
	for _, name in ipairs({ "bonus_str_tome", "bonus_agi_tome", "bonus_int_tome" }) do
		local mod = parent:FindModifierByName(name)
		if mod then
			local stacks = mod:GetStackCount()
			local left = stacks - AATomeDeathLoss(stacks)
			before = before + stacks
			after = after + left
			if left ~= stacks then mod:SetStackCount(left) end
		end
	end
	-- нетворс (lib/economy/networth.lua): ненадёжное золото книг сгорает в той же доле
	if before > 0 and after < before and parent.aa_tome_unrel_gold then
		parent.aa_tome_unrel_gold = parent.aa_tome_unrel_gold * after / before
	end
end
-- Телепорт (свиток, ботинки и т.п.): вырубаем деревья в точке прилёта, чтобы
-- герой не застревал в лесу. Идея из Angel Arena Reload
local TELEPORT_TREE_RADIUS = 250
function modifier_aa_hero:OnTeleported(data)
	if not IsServer() or data.unit ~= self:GetParent() then return end
	local parent = self:GetParent()
	if not parent:IsRealHero() then return end
	GridNav:DestroyTreesAroundPoint(parent:GetAbsOrigin(), TELEPORT_TREE_RADIUS, false)
end

function modifier_aa_hero:GetModifierIgnoreMovespeedLimit()
    return 1
end
-- стаки книг: хэндл модификатора кэшируется (геттеры статов движок зовёт
-- на каждом пересчёте, у PL с десятком копий - очень часто)
function modifier_aa_hero:TomeStacks(name)
	self.tome_mods = self.tome_mods or {}
	local mod = self.tome_mods[name]
	if not mod or mod:IsNull() then
		mod = self:GetParent():FindModifierByName(name)
		self.tome_mods[name] = mod
	end
	local stacks = mod and mod:GetStackCount() or 0
	if stacks > 1 then return stacks end
end
function modifier_aa_hero:GetModifierBonusStats_Strength() return self:TomeStacks("bonus_str_tome") end
function modifier_aa_hero:GetModifierBonusStats_Agility() return self:TomeStacks("bonus_agi_tome") end
function modifier_aa_hero:GetModifierBonusStats_Intellect() return self:TomeStacks("bonus_int_tome") end

-- лимит скорости: перебор всех модификаторов не чаще раза в 0.1 с
function modifier_aa_hero:GetModifierMoveSpeed_Limit( params )
	local now = GameRules:GetGameTime()
	if self.ms_limit_time and now - self.ms_limit_time < 0.1 and now >= self.ms_limit_time then
		return self.ms_limit_value
	end
	self.ms_limit_value = self:CalcMoveSpeedLimit()
	self.ms_limit_time = now
	return self.ms_limit_value
end

-- Io Tether: ванильная связка держит скорость в 550, поднимаем потолок до общего лимита
-- (self.ms_tether обновляет CalcMoveSpeedLimit, не чаще раза в 0.1 с)
function modifier_aa_hero:GetModifierMoveSpeed_Max()
	if self.ms_tether then return self.ms_limit_value end
end

function modifier_aa_hero:CalcMoveSpeedLimit()
	-- FindAllModifiers есть только на сервере; на клиенте модификатор тоже живёт
	local parent = self:GetParent()
	self.ms_tether = nil
	for _, mod in ipairs(parent.FindAllModifiers and parent:FindAllModifiers() or {}) do
		if string.find(mod:GetName(), "modifier_wisp_tether", 1, true) then self.ms_tether = true end
		if string.find(string.lower(mod:GetName()), "tailwind", 1, true) then
			local ability = mod:GetAbility() or self:GetParent():FindAbilityByName("windrunner_tailwind")
			if ability then return ability:GetSpecialValueFor("max_movespeed") end
		end
	end
	-- Обычный лимит: 700, Fleetfooted (чара в нейтральном пассивном слоте) +movespeed_limit_bonus.
	-- Руна Haste даёт этот же текущий лимит. Скиллы, снимающие лимит, - без изменений.
	local limit = 700
	-- чару ищем в обоих нейтральных слотах: константа слота в сборке может не совпасть
	if parent.GetItemInSlot then
		for _, slot in ipairs({ DOTA_ITEM_NEUTRAL_PASSIVE_SLOT or 17, DOTA_ITEM_NEUTRAL_ACTIVE_SLOT or 16 }) do
			local enh = parent:GetItemInSlot(slot)
			if enh and not enh:IsNull() and enh:GetAbilityName() == "item_aa_enhancement_fleetfooted" then
				limit = limit + enh:GetSpecialValueFor("movespeed_limit_bonus")
				break
			end
		end
	end
	if     self:GetParent():HasModifier("modifier_rune_haste") then
		return limit
	elseif self:GetParent():HasModifier("modifier_spirit_breaker_charge_of_darkness")
	or 	   self:GetParent():HasModifier("modifier_bloodseeker_thirst")
	or 	   self:GetParent():HasModifier("modifier_primal_beast_trample")
	or 	   self:GetParent():HasModifier("modifier_spirit_breaker_bulldoze")
	or 	   self:GetParent():HasModifier("modifier_weaver_shukuchi")
	or 	   self:GetParent():HasModifier("modifier_dark_seer_surge") then
		return 10000
	elseif self:GetParent():HasModifier("modifier_centaur_horsepower") then
		return math.max(800, limit)
	elseif self:GetParent():HasModifier("modifier_lycan_shapeshift_speed") or self:GetParent():HasModifier("modifier_lycan_shapeshift") then
		-- фиксированная скорость ульта (speed) выше общего лимита 700
		local ability = self:GetParent():FindAbilityByName("lycan_shapeshift")
		return math.max(ability and ability:GetSpecialValueFor("speed") or 800, limit)
	end
	return limit
end
function modifier_aa_hero:GetModifierMoveSpeedBonus_Percentage()
	if(0.05 * self:GetParent():GetAgility()>35) then
		return 35
	else
		return (0.05 * self:GetParent():GetAgility())
	end
end
function modifier_aa_hero:OnIntervalThink()
	if not IsServer() then return end
	-- раз в минуту в console.log: что сейчас дают сила и интеллект
	self.aa_log_tick = (self.aa_log_tick or 0) + 1
	if self.aa_log_tick % 60 == 1 and not self:GetParent():IsIllusion() then
		local parent = self:GetParent()
		print(string.format("[AA.stats] %s str=%d int=%d -> damage_reduction=%.1f%% spell_amp=%.1f%%",
			parent:GetUnitName(), parent:GetStrength(), parent:GetIntellect(false),
			AAHeroStatDamageReduction(parent:GetStrength()), AAHeroStatSpellAmp(parent:GetIntellect(false))))
	end
	-- снижение урона от силы - в net table юнита: его показывает панель
	-- статов при наведении на портрет (panorama stats_tooltip.js), без
	-- запроса к серверу
	local reduction = math.floor(AAHeroStatDamageReduction(self:GetParent():GetStrength()) * 10 + 0.5) / 10
	if reduction ~= self.net_reduction then
		self.net_reduction = reduction
		self:GetParent():SetNetworkableEntityInfo("aa_damage_reduction", reduction)
	end

    local int = self:GetParent():GetIntellect(false)
	if int ~= self.int then
		self.int = int
		local resist = 0.125 * int -- как в доте 7.42: 0.125% сопротивления магии за интеллект
		self:GetParent():SetBaseMagicalResistanceValue(25 - resist)
	end
end
-- интеллект -> усиление заклинаний (формула в начале файла)
function modifier_aa_hero:GetModifierSpellAmplify_Percentage()
	return AAHeroStatSpellAmp(self:GetParent():GetIntellect(false))
end

-- сила -> снижение входящего урона (формула в начале файла)
-- + поправка: все снижения урона на герое стакаются перемножением, а не суммой
-- (lib/combat/damage_reduction_stack.lua)
function modifier_aa_hero:GetModifierIncomingDamage_Percentage(params)
	local own = AAHeroStatDamageReduction(self:GetParent():GetStrength())
	return -own + AADamageReductionStack:Correction(self:GetParent(), params, own, self)
end
