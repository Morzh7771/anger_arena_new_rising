-- Disarm в BKB (1.11f): под иммунитетом к дебаффам (BKB, Mini BKB и т.п.)
-- вражеский дизарм действует вдвое меньше.
-- Зовётся из единственного SetModifierGainedFilter (lib/cosmetics/events_fx.lua).
-- Какой модификатор дизармит, по имени не понять (любой Lua/движковый), поэтому:
-- запоминаем, был ли юнит уже обезоружен, и через тик смотрим - если новый
-- модификатор жив и юнит стал обезоружен, режем остаток вдвое.

AA_BKB_DISARM_MULT = 0.5

local IMMUNE_MODIFIERS = {
	"modifier_generic_debuff_immune",
	"modifier_black_king_bar_immune",
}

-- заведомые дизармы: их режем, даже если юнит уже был обезоружен
local KNOWN_DISARMS = {
	modifier_disarmed = true,
	modifier_heavens_halberd_debuff = true,
	modifier_invoker_deafening_blast_disarm = true,
	modifier_oracle_fates_edict = true,
}

local function IsDebuffImmune(unit)
	if unit.IsDebuffImmune then
		local ok, res = pcall(unit.IsDebuffImmune, unit)
		if ok and res then return true end
	end

	for _, name in ipairs(IMMUNE_MODIFIERS) do
		if unit:HasModifier(name) then return true end
	end

	return false
end

-- Дизармы, которые не должны сниматься диспелом: через тик меняем движковый
-- модификатор на modifier_aa_disarm_undispellable с тем же остатком
-- (под иммунитетом к дебаффам - вдвое меньше, как у остальных дизармов).
local UNDISPELLABLE_DISARMS = {
	modifier_invoker_deafening_blast_disarm = true,
}

local function ReplaceWithUndispellable(parent, name)
	Timers:CreateTimer(0, function()
		if parent:IsNull() or not parent:IsAlive() then return end
		for _, m in ipairs(parent:FindAllModifiersByName(name)) do
			local left = m:GetRemainingTime()
			local caster, ability = m:GetCaster(), m:GetAbility()
			m:Destroy()
			if left and left > 0 then
				if IsDebuffImmune(parent) then left = left * AA_BKB_DISARM_MULT end
				parent:AddNewModifier(caster, ability, "modifier_aa_disarm_undispellable", { duration = left })
			end
		end
	end)
end

function AABkbDisarmOnModifierGained(keys)
	local duration = keys.duration or -1
	if duration <= 0 then return end

	local parent = keys.entindex_parent_const and EntIndexToHScript(keys.entindex_parent_const)
	if not parent or parent:IsNull() or not parent.IsDisarmed then return end

	local caster = keys.entindex_caster_const and EntIndexToHScript(keys.entindex_caster_const)
	if caster and not caster:IsNull() and caster.GetTeamNumber and caster:GetTeamNumber() == parent:GetTeamNumber() then return end

	local name = keys.name_const
	if not name then return end

	if UNDISPELLABLE_DISARMS[name] then
		ReplaceWithUndispellable(parent, name)
		return
	end

	local was_disarmed = parent:IsDisarmed()
	if was_disarmed and not KNOWN_DISARMS[name] then return end

	-- лаги 1.11f: фильтр зовётся на каждый наложенный модификатор в игре - таймер заводим
	-- только тому, кто прямо сейчас под иммунитетом к дебаффам (иначе резать нечего)
	if not IsDebuffImmune(parent) then return end

	Timers:CreateTimer(0, function()
		if parent:IsNull() or not parent:IsAlive() then return end
		if not parent:IsDisarmed() or not IsDebuffImmune(parent) then return end

		for _, mod in ipairs(parent:FindAllModifiersByName(name)) do
			if not mod.aa_bkb_disarm_halved then
				local left = mod:GetRemainingTime()

				mod.aa_bkb_disarm_halved = true
				if left and left > 0 then
					mod:SetDuration(left * AA_BKB_DISARM_MULT, true)
				end
			end
		end
	end)
end
