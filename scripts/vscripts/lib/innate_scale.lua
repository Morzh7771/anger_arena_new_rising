-- Скейл врождённых от уровня героя в ванильном формате 7.42:
--   "key" { "value" "база" "hero_levelup" "+за уровень" }  ->  база + за_уровень x уровень героя
-- Тултип показывает скейл движком, как у ванильных врождённых.
--
-- InnateScale:Get(ability, key) - итоговое значение для Lua.
-- Если движок сам применил hero_levelup к ability_lua (GetSpecialValueFor уже
-- отличается от "value" из KV), берём как есть. Если нет - досчитываем
-- hero_levelup x уровень сами. Проверка кешируется по имени способности и ключу.
-- На клиенте без GetAbilityKeyValues доверяем движку.

InnateScale = InnateScale or {}
InnateScale._engine = InnateScale._engine or {}	-- [имя..ключ] = true (движок применяет) / false

local function ReadKV(ability, key)
	if not ability.GetAbilityKeyValues then return nil end
	local ok, kv = pcall(ability.GetAbilityKeyValues, ability)
	if not ok or type(kv) ~= "table" then return nil end
	local values = kv.AbilityValues
	local entry = type(values) == "table" and values[key]
	if type(entry) ~= "table" then return nil end
	local base = tonumber(entry.value)
	local lvlup = entry.hero_levelup and tonumber((tostring(entry.hero_levelup):gsub("^%+", "")))
	if not base or not lvlup then return nil end
	return base, lvlup
end

function InnateScale:Get(ability, key)
	if not ability or ability:IsNull() then return 0 end
	local value = ability:GetSpecialValueFor(key)
	local caster = ability:GetCaster()
	if not caster or caster:IsNull() or not caster.GetLevel then return value end

	local cache_key = ability:GetAbilityName() .. "|" .. key
	local engine = InnateScale._engine[cache_key]
	if engine == true then return value end

	local base, lvlup = ReadKV(ability, key)
	if not base or lvlup == 0 then return value end
	local level = caster:GetLevel()

	if engine == nil then
		if math.abs(value - base) > 0.0001 then
			InnateScale._engine[cache_key] = true
			return value
		end
		-- value == база: с уровня 2 движок при любой формуле (L или L-1) дал бы больше, значит не применяет
		if level >= 2 then InnateScale._engine[cache_key] = false end
	end
	return value + lvlup * level
end
