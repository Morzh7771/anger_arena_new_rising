-- Урон от статов внутри самого скилла.
-- Подменяем значения из AbilityValues: ключ урона = база (с талантами) + стат * damage_pct / 100.
-- Скилл сам наносит уже увеличенный урон тем же тиком (без доп. инстанса от divine_intervention),
-- строка урона в тултипе показывает итог, как после таланта. Ключи "в секунду" движок сам делит
-- на тики, ключи "за тик" получают бонус за тик - смысл ключа не меняется.
-- Ключ aa_base_damage (заведён в KV скилла с "0") = база ключа cfg.base с талантами, без стата:
-- для описания "Базовый урон: X + Y% интеллекта".

modifier_aa_stat_scaling = modifier_aa_stat_scaling or class({})

local BASE_KEY = "aa_base_damage"

require('lib/combat/stat_scaling_config')
local SCALING = AA_STAT_SCALING


function modifier_aa_stat_scaling:IsHidden() return true end
function modifier_aa_stat_scaling:IsPurgable() return false end
function modifier_aa_stat_scaling:RemoveOnDeath() return false end
function modifier_aa_stat_scaling:GetAttributes() return MODIFIER_ATTRIBUTE_PERMANENT end

function modifier_aa_stat_scaling:DeclareFunctions()
	return {
		MODIFIER_PROPERTY_OVERRIDE_ABILITY_SPECIAL,
		MODIFIER_PROPERTY_OVERRIDE_ABILITY_SPECIAL_VALUE,
	}
end

local function StatValue(hero, stat, mod)
	if stat == "int" then return hero:GetIntellect(false) end
	if stat == "str" then return hero:GetStrength() end
	if stat == "agi" then return hero:GetAgility() end
	if stat == "all" then return hero:GetStrength() + hero:GetAgility() + hero:GetIntellect(false) end
	if stat == "armor" then return hero:GetPhysicalArmorValue(false) end
	-- урон атаки: средний итоговый (база + бонусы). Читается под self.lock, иначе бонус
	-- самого прока (Jinada/Tidebringer дают урон к атаке) зациклил бы подмену.
	-- на клиенте метода нет: сервер кладёт урон атаки в стаки модификатора (OnIntervalThink)
	if stat == "attack" then
		if IsServer() and hero.GetAverageTrueAttackDamage then return hero:GetAverageTrueAttackDamage(nil) end
		if IsServer() then return (hero:GetDamageMin() + hero:GetDamageMax()) / 2 end
		return mod and mod:GetStackCount() or 0
	end
	if stat == "primary" then return hero.GetPrimaryStatValue and hero:GetPrimaryStatValue() or 0 end
	if stat == "max_mana" then return hero:GetMaxMana() end
	if stat == "max_health" then return hero:GetMaxHealth() end
	return 0
end

-- Предметы: клиентский тултип предмета подмену не видит (урон при этом верный).
-- Итоговые значения ключей урона кладём в нет-таблицу aa_ability_values["e<индекс предмета>"],
-- блок "Механика AANR" берёт их оттуда. Пишем только при изменении.
local ITEM_THINK = 0.5

function modifier_aa_stat_scaling:OnCreated()
	if not IsServer() then return end
	self.item_cache = {}
	self:StartIntervalThink(ITEM_THINK)
end

function modifier_aa_stat_scaling:OnIntervalThink()
	local parent = self:GetParent()
	self.lock = true
	local atk = parent.GetAverageTrueAttackDamage and parent:GetAverageTrueAttackDamage(nil)
		or (parent:GetDamageMin() + parent:GetDamageMax()) / 2
	self:SetStackCount(math.floor(atk + 0.5))
	self.lock = false
	for slot = 0, 8 do
		local item = parent:GetItemInSlot(slot)
		local cfg = item and SCALING[item:GetAbilityName()]
		if cfg then
			-- все значения предмета на его уровне (и процент для текста), сравниваем по ключам урона
			local out, sig = {}, "L" .. item:GetLevel() .. ";"
			local kv = item:GetAbilityKeyValues()
			for key in pairs(kv and kv.AbilityValues or {}) do
				out[key] = item:GetSpecialValueFor(key)
			end
			for key in pairs(cfg.keys) do
				local v = item:GetSpecialValueFor(key)
				out[key] = v
				sig = sig .. key .. "=" .. v .. ";"
			end
			local idx = item:entindex()
			if self.item_cache[idx] ~= sig then
				self.item_cache[idx] = sig
				CustomNetTables:SetTableValue("aa_ability_values", "e" .. idx, out)
				-- по игроку и имени: панорама находит без поиска предмета
				local pid = parent:GetPlayerOwnerID()
				if pid and pid >= 0 then
					CustomNetTables:SetTableValue("aa_ability_values", "p" .. pid .. "_" .. item:GetAbilityName(), out)
				end
			end
		end
	end
end

function modifier_aa_stat_scaling:GetConfig(p)
	if self.lock then return nil end
	local ability = p.ability
	if not ability or ability:IsNull() then return nil end
	local cfg = SCALING[ability:GetAbilityName()]
	if not cfg then return nil end
	local key = p.ability_special_value
	if key ~= BASE_KEY and not cfg.keys[key] then return nil end
	return cfg
end

function modifier_aa_stat_scaling:GetModifierOverrideAbilitySpecial(p)
	return self:GetConfig(p) and 1 or 0
end

function modifier_aa_stat_scaling:GetModifierOverrideAbilitySpecialValue(p)
	local cfg = self:GetConfig(p)
	if not cfg then return 0 end
	local ability, key, level = p.ability, p.ability_special_value, p.ability_special_level

	-- пока читаем базу, свой оверрайд выключен: так база берётся вместе с талантами
	-- lock снимается и при ошибке: иначе ломаются все скиллы героя
	self.lock = true
	local ok, pct, base, stat = pcall(function()
	local pctKey = type(cfg.keys[key]) == "string" and cfg.keys[key] or "damage_pct"
	local pct = key ~= BASE_KEY and (ability:GetLevelSpecialValueFor(pctKey, level) or 0) or 0
	local base = ability:GetLevelSpecialValueFor(key == BASE_KEY and cfg.base or key, level) or 0
	local stat = key ~= BASE_KEY and StatValue(self:GetParent(), cfg.key_stat and cfg.key_stat[key] or cfg.stat, self) or 0
	return pct, base, stat
	end)
	self.lock = false
	if not ok then
		if not self.err_logged then self.err_logged = true; print("[stat_scaling] " .. tostring(pct)) end
		return 0
	end

	if key == BASE_KEY then return base end
	-- целое: в тултипе без десятых
	return math.floor(base + stat * pct * (cfg.mult or 1) / 100 + 0.5)
end
