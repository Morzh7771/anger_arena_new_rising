--[[
	Util - единая библиотека урона и лечения из нашего Lua (1.11f).
	Весь урон из нашего кода идёт через Util:Damage, лечение через Util:Heal: здесь в одном месте
	считаются % от ХП, урон от статов/маны/атаки и учёт Spell Amp. Новая математика - сюда.

	Util:Damage(p) -> raw, applied
	  p.victim, p.attacker          - обязательны
	  p.ability                     - источник (журнал урона, Spell Amp; без ability движок amp не даёт)
	  p.type                        - DAMAGE_TYPE_* (по умолчанию MAGICAL)
	  p.flags                       - DOTA_DAMAGE_FLAG_* (передаются в ApplyDamage как есть)
	  p.mult                        - общий множитель всех частей (тик, доля иллюзии, действенность)
	  p.source_key                  - имя источника для журнала/сайта (AA_DMG_LAST), если ability не тот
	  p.calc_only                   - только посчитать: вернёт damage, flags, raw (см. Util:CalcDamage)
	  Части урона (все в ПРОЦЕНТАХ, кроме flat), режим Spell Amp по умолчанию в скобках:
	    flat                    (full) - плоский урон
	    pct_max_hp              (half) - % макс. ХП жертвы
	    pct_cur_hp              (half) - % текущего ХП жертвы
	    pct_missing_hp          (half) - % недостающего ХП жертвы
	    from_str/agi/int        (full) - % от силы/ловкости/интеллекта атакующего
	    from_all                (full) - % от суммы трёх атрибутов
	    from_primary            (full) - % от основного атрибута (универсал - сумма)
	  Правило мода сейчас: половинный Spell Amp только у % от ХП жертвы, остальное как раньше.
	    pct_max_mana            (full) - % макс. маны жертвы
	    pct_missing_mana        (full) - % недостающей маны жертвы
	    self_pct_max_hp         (full) - % своего макс. ХП
	    self_pct_max_mana       (full) - % своей макс. маны
	    self_pct_cur_mana       (full) - % своей текущей маны
	    from_attack             (full) - % от p.attack_damage (по умолч. средний урон атаки атакующего)
	  Режимы Spell Amp: "full" - полный, "half" - половина, "none" - без.
	    p.amp = "<режим>"            - один режим на все части;
	    p.amp_<часть> = "<режим>"    - на одну часть (p.amp_flat = "none").
	  Движок усиливает весь урон целиком, поэтому части заранее домножаются на (1 + amp*k)/(1 + amp).
	  Если все части "none" - ставится DOTA_DAMAGE_FLAG_NO_SPELL_AMPLIFICATION.
	  raw - урон без Spell Amp (с mult), applied - что вернул ApplyDamage.

	Util:Heal(p) -> amount
	  p.target, p.caster, p.ability, p.mult, p.show (цифра над головой)
	  части: flat, pct_max_hp, pct_cur_hp, pct_missing_hp (ХП цели), from_str/agi/int/all/primary (статы caster)
	  p.amp: nil - target:Heal как раньше; "full" - с усилением лечения; "none" - без (HealWithParams)

	Короткие вызовы (extra - необязательная таблица с любыми полями p: flags, mult, amp_*, source_key):
	  Util:DealPercentMaxHp(victim, attacker, ability, type, pct, flat, extra)
	  Util:DealPercentCurrentHp(victim, attacker, ability, type, pct, flat, extra)
	  Util:DealDamageFromStr/Agi/Int/All/Primary(victim, attacker, ability, type, pct, extra)
	  Util:DealFromMissingMana(victim, attacker, ability, type, pct, extra)
	  Util:HealPercentMaxHp(target, caster, ability, pct, extra)
	  Util:HealFromStr/Agi/Int/All(target, caster, ability, pct, extra)
	Старые вызовы (DealPercentDamage, DealPercentDamageOfMaxHealth, DealDamageFromStats,
	HealUnitOfMaxHealth/OfCurrentHealth) оставлены обёртками.
]]

Util = Util or class({})

local AMP_K = { full = 1, half = 0.5, none = 0 }

-- порядок частей и режим Spell Amp по умолчанию
local DAMAGE_PARTS = {
	{ "flat",              "full" },
	{ "pct_max_hp",        "half" },
	{ "pct_cur_hp",        "half" },
	{ "pct_missing_hp",    "half" },
	{ "from_str",          "full" },
	{ "from_agi",          "full" },
	{ "from_int",          "full" },
	{ "from_all",          "full" },
	{ "from_primary",      "full" },
	{ "pct_max_mana",      "full" },
	{ "pct_missing_mana",  "full" },
	{ "self_pct_max_hp",   "full" },
	{ "self_pct_max_mana", "full" },
	{ "self_pct_cur_mana", "full" },
	{ "from_attack",       "full" },
}

local function Valid(unit)
	return unit ~= nil and not unit:IsNull()
end

local function Stat(unit, name)
	if not unit.GetStrength then return 0 end
	if name == "str" then return unit:GetStrength() end
	if name == "agi" then return unit:GetAgility() end
	if name == "int" then return unit:GetIntellect(false) end
	local all = unit:GetStrength() + unit:GetAgility() + unit:GetIntellect(false)
	if name == "all" then return all end
	-- primary: универсал (DOTA_ATTRIBUTE_ALL) - сумма
	local attr = unit.GetPrimaryAttribute and unit:GetPrimaryAttribute()
	if attr == DOTA_ATTRIBUTE_STRENGTH then return unit:GetStrength() end
	if attr == DOTA_ATTRIBUTE_AGILITY then return unit:GetAgility() end
	if attr == DOTA_ATTRIBUTE_INTELLECT then return unit:GetIntellect(false) end
	return all
end

-- база части (до процента), victim/attacker уже проверены
local function PartBase(part, p)
	local v, a = p.victim, p.attacker
	if part == "pct_max_hp" then return v:GetMaxHealth() end
	if part == "pct_cur_hp" then return v:GetHealth() end
	if part == "pct_missing_hp" then return math.max(0, v:GetMaxHealth() - v:GetHealth()) end
	if part == "from_str" then return Stat(a, "str") end
	if part == "from_agi" then return Stat(a, "agi") end
	if part == "from_int" then return Stat(a, "int") end
	if part == "from_all" then return Stat(a, "all") end
	if part == "from_primary" then return Stat(a, "primary") end
	if part == "pct_max_mana" then return v:GetMaxMana() end
	if part == "pct_missing_mana" then return math.max(0, v:GetMaxMana() - v:GetMana()) end
	if part == "self_pct_max_hp" then return a:GetMaxHealth() end
	if part == "self_pct_max_mana" then return a:GetMaxMana() end
	if part == "self_pct_cur_mana" then return a:GetMana() end
	if part == "from_attack" then return p.attack_damage or a:GetAverageTrueAttackDamage(nil) end
	return 0
end

local function HasFlag(flags, flag)
	return flags % (2 * flag) >= flag
end

-- Spell Amp, который движок даст этому урону (0 - не даст)
local function EngineAmp(p, flags)
	if not p.ability or not p.attacker.GetSpellAmplification then return 0 end
	if HasFlag(flags, DOTA_DAMAGE_FLAG_NO_SPELL_AMPLIFICATION) then return 0 end
	return math.max(0, p.attacker:GetSpellAmplification(false) or 0)
end

-- -> damage (для ApplyDamage), flags, raw (без Spell Amp)
function Util:CalcDamage(p)
	local flags = p.flags or 0
	local mult = p.mult or 1
	local amp = EngineAmp(p, flags)
	local raw, damage, any_amp = 0, 0, false
	local parts = {}

	for _, d in ipairs(DAMAGE_PARTS) do
		local part = d[1]
		local value = p[part]
		if value and value ~= 0 then
			local base = part == "flat" and value or PartBase(part, p) * value / 100
			local mode = p["amp_" .. part] or p.amp or d[2]
			local k = AMP_K[mode] or 1
			if k > 0 then any_amp = true end
			raw = raw + base
			parts[#parts + 1] = { base, k }
		end
	end

	if amp > 0 and not any_amp then
		-- все части без Spell Amp - честным флагом, без деления
		flags = flags + DOTA_DAMAGE_FLAG_NO_SPELL_AMPLIFICATION
		amp = 0
	end

	for _, pk in ipairs(parts) do
		damage = damage + pk[1] * (amp > 0 and (1 + amp * pk[2]) / (1 + amp) or 1)
	end

	return damage * mult, flags, raw * mult
end

function Util:Damage(p)
	if not p or not Valid(p.victim) or not Valid(p.attacker) then return 0, 0 end

	local damage, flags, raw = Util:CalcDamage(p)
	if p.calc_only then return damage, flags, raw end
	if damage <= 0 then return 0, 0 end

	if p.source_key and _G.AA_DMG_LAST then
		_G.AA_DMG_LAST[p.attacker:entindex() .. ":" .. p.victim:entindex()] = p.source_key
	end

	local applied = ApplyDamage({
		victim       = p.victim,
		attacker     = p.attacker,
		damage       = damage,
		damage_type  = p.type or DAMAGE_TYPE_MAGICAL,
		damage_flags = flags,
		ability      = p.ability,
	})

	return raw, applied
end

local HEAL_PARTS = { "flat", "pct_max_hp", "pct_cur_hp", "pct_missing_hp",
	"from_str", "from_agi", "from_int", "from_all", "from_primary" }

function Util:Heal(p)
	if not p or not Valid(p.target) or not p.target:IsAlive() then return 0 end

	local t, c = p.target, p.caster
	local heal = 0
	for _, part in ipairs(HEAL_PARTS) do
		local value = p[part]
		if value and value ~= 0 then
			if part == "flat" then heal = heal + value
			elseif part == "pct_max_hp" then heal = heal + t:GetMaxHealth() * value / 100
			elseif part == "pct_cur_hp" then heal = heal + t:GetHealth() * value / 100
			elseif part == "pct_missing_hp" then heal = heal + math.max(0, t:GetMaxHealth() - t:GetHealth()) * value / 100
			elseif Valid(c) then heal = heal + Stat(c, string.sub(part, 6)) * value / 100
			end
		end
	end
	heal = heal * (p.mult or 1)
	if heal <= 0 then return 0 end

	if p.amp == nil then
		t:Heal(heal, p.ability)
	else
		t:HealWithParams(heal, p.ability, false, p.amp ~= "none", Valid(c) and c or t, false)
	end

	if p.show then
		SendOverheadEventMessage(nil, OVERHEAD_ALERT_HEAL, t, heal, nil)
	end

	return heal
end

------------------------------------- Короткие вызовы --------------------------------------

local function With(p, extra)
	if extra then for k, v in pairs(extra) do p[k] = v end end
	return p
end

function Util:DealPercentMaxHp(victim, attacker, ability, damage_type, pct, flat, extra)
	return Util:Damage(With({ victim = victim, attacker = attacker, ability = ability, type = damage_type,
		pct_max_hp = pct, flat = flat }, extra))
end

function Util:DealPercentCurrentHp(victim, attacker, ability, damage_type, pct, flat, extra)
	return Util:Damage(With({ victim = victim, attacker = attacker, ability = ability, type = damage_type,
		pct_cur_hp = pct, flat = flat }, extra))
end

local function StatDamage(part)
	return function(self, victim, attacker, ability, damage_type, pct, extra)
		return Util:Damage(With({ victim = victim, attacker = attacker, ability = ability, type = damage_type,
			[part] = pct }, extra))
	end
end
Util.DealDamageFromStr     = StatDamage("from_str")
Util.DealDamageFromAgi     = StatDamage("from_agi")
Util.DealDamageFromInt     = StatDamage("from_int")
Util.DealDamageFromAll     = StatDamage("from_all")
Util.DealDamageFromPrimary = StatDamage("from_primary")
Util.DealFromMissingMana   = StatDamage("pct_missing_mana")

function Util:HealPercentMaxHp(target, caster, ability, pct, extra)
	return Util:Heal(With({ target = target, caster = caster, ability = ability, pct_max_hp = pct }, extra))
end

local function StatHeal(part)
	return function(self, target, caster, ability, pct, extra)
		return Util:Heal(With({ target = target, caster = caster, ability = ability, [part] = pct }, extra))
	end
end
Util.HealFromStr = StatHeal("from_str")
Util.HealFromAgi = StatHeal("from_agi")
Util.HealFromInt = StatHeal("from_int")
Util.HealFromAll = StatHeal("from_all")

------------------------------------- Старые вызовы (обёртки) ------------------------------

-- % от ТЕКУЩЕГО ХП + плоский; вернёт урон без Spell Amp
function Util:DealPercentDamage(victim, attacker, damage_type, damage_const, damage_pct, ability)
	return (Util:Damage({ victim = victim, attacker = attacker, ability = ability, type = damage_type,
		flat = damage_const, pct_cur_hp = damage_pct }))
end

function Util:DealPercentDamageOfMaxHealth(victim, attacker, damage_type, damage_const, damage_pct, ability)
	return (Util:Damage({ victim = victim, attacker = attacker, ability = ability, type = damage_type,
		flat = damage_const, pct_max_hp = damage_pct }))
end

-- *_damage - множители на единицу стата (0.5 = 50%); spell_amp false - без Spell Amp
function Util:DealDamageFromStats(victim, attacker, damage_type, str_damage, agi_damage, int_damage, spell_amp, ability)
	-- раньше флаг spell_amp ничего не делал (урон всегда усиливался) - поведение сохранено
	local amp = "full"
	return (Util:Damage({ victim = victim, attacker = attacker, ability = ability, type = damage_type,
		from_str = (str_damage or 0) * 100, from_agi = (agi_damage or 0) * 100, from_int = (int_damage or 0) * 100,
		amp = amp }))
end

function Util:HealUnitOfMaxHealth(target, caster, heal_const, heal_pct)
	return Util:Heal({ target = target, caster = caster, flat = heal_const, pct_max_hp = heal_pct })
end

function Util:HealUnitOfCurrentHealth(target, caster, heal_const, heal_pct)
	return Util:Heal({ target = target, caster = caster, flat = heal_const, pct_cur_hp = heal_pct })
end

------------------------------------- Прочее ----------------------------------------------

function Util:PrintName( keys )
	local string 	= keys.text
	local unit 		= keys.unit 

	if not unit or not IsValidEntity(unit) then return end

	print(string, unit:GetUnitName() )
end

function Util:PrintKeys( keys )
	if not keys or type(keys) ~= "table" then print("[UTIL] PrintKeys, expected table, got " .. type(keys) ); return; end

	for key, value in pairs(keys) do print(key, value) end
end

function Util:EmitSoundOnClient(playerid, sound_name)
	local player = PlayerResource:GetPlayer(playerid)

	if not player then return end

  	if player then
	    CustomGameEventManager:Send_ServerToPlayer(player, "cont_emit_client_sound", { sound = sound_name })
  	end
end

function Util:testflag(set, flag)
    return set % (2*flag) >= flag
end

function Util:ArmorDamageReductionByNumber(armor)
    local base = 1
    local factor = 0.06

    local dmg_mult = 1 - (factor * armor) / (base + factor * math.abs(armor))

    return dmg_mult
end

function Util:ArmorDamageReductionByUnit(unit)
    local armor = unit:GetPhysicalArmorValue(false)

    return Util:ArmorDamageReductionByNumber(armor)
end

function Util:GetReallyCooldown(caster, ability)
	local multipler = 1
	
	if caster:HasItemInInventory("item_octarine_core") then
		multipler = 0.75
	end
	if caster:HasItemInInventory("item_octarine_core_2") then
        multipler = 0.7
    end
    if caster:HasItemInInventory("item_octarine_core_3") then
        multipler = 0.65
    end

	return ability:GetCooldown(ability:GetLevel() - 1) * multipler
end

function _GetNearestUnitUnderPoint(point, radius)
    local flags = DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES + DOTA_UNIT_TARGET_FLAG_INVULNERABLE

    local units = FindUnitsInRadius(DOTA_TEAM_GOODGUYS, point, nil, radius, DOTA_UNIT_TARGET_TEAM_BOTH, DOTA_UNIT_TARGET_ALL, flags, 0, false)

    if not units or #units < 0 then return nil end

    local res_unit = nil
    local res_len = nil

    for _, unit in pairs(units) do
        local ln = 999999

        if unit and unit.GetAbsOrigin then
            ln = (unit:GetAbsOrigin() - point):Length()
        end

        if not res_len or ln < res_len then
            res_unit = unit
            res_len = ln
        end
    end

    return res_unit
end
