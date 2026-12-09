-- Значения для блока "Механика AANR" в тултипе (panorama aa_ability_changes.js), когда у героя нет
-- этого скилла: экран пика, чужие скиллы. Кладём AbilityValues из KV в нет-таблицу aa_ability_values.
require('lib/combat/stat_scaling_config')

local function ValueString(v)
	if type(v) == "table" then v = v.value end
	if v == nil then return nil end
	return tostring(v)
end

local function Publish()
	for name in pairs(AA_STAT_SCALING) do
		local kv = GetAbilityKeyValuesByName(name)
		local values = kv and kv.AbilityValues
		if values then
			local out = {}
			for key, v in pairs(values) do
				local s = ValueString(v)
				if s then out[key] = s end
			end
			out._aa_base_key = AA_STAT_SCALING[name].base
			CustomNetTables:SetTableValue("aa_ability_values", name, out)
		end
	end
end

local ok, err = pcall(Publish)
if not ok then print("[ability_changes] " .. tostring(err)) end
