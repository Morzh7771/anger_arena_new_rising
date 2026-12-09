-- Активка Iron Talon для Battle Fury и ренж-сплешей (Twin Quiver / Specialist's Array / Hydra's Breath).
-- Цель - дерево: срубает его (КД из KV, как у топорика).
-- Цель - вражеский крип (не эншент, не герой/босс): урон talon_damage_pct% от макс. ХП, КД talon_cooldown.
IronTalon = IronTalon or {}

local function IsTree(target)
	-- у деревьев нет методов CDOTA_BaseNPC
	return target.IsCreep == nil
end

local function IsValidCreep(target)
	return target:IsCreep() and not target:IsAncient() and not target:IsConsideredHero() and not target:IsHero()
end

function IronTalon:CastFilterResultTarget(ability, target)
	if not target or IsTree(target) then return UF_SUCCESS end
	if target:GetTeamNumber() == ability:GetCaster():GetTeamNumber() then return UF_FAIL_FRIENDLY end
	if target:IsHero() or target:IsConsideredHero() then return UF_FAIL_HERO end
	if target:IsAncient() then return UF_FAIL_ANCIENT end
	if not target:IsCreep() then return UF_FAIL_CUSTOM end
	return UF_SUCCESS
end

function IronTalon:OnSpellStart(ability)
	local target = ability:GetCursorTarget()
	if not target then return end
	if IsTree(target) then
		GridNav:DestroyTreesAroundPoint(target:GetAbsOrigin(), 10, true)
		return
	end
	if target:IsNull() or not target:IsAlive() or not IsValidCreep(target) then return end
	local caster = ability:GetCaster()
	local damage = target:GetMaxHealth() * ability:GetSpecialValueFor("talon_damage_pct") / 100
	ApplyDamage({
		victim = target,
		attacker = caster,
		ability = ability,
		damage = damage,
		damage_type = DAMAGE_TYPE_PURE,
		damage_flags = DOTA_DAMAGE_FLAG_NO_SPELL_AMPLIFICATION,
	})
	target:EmitSound("DOTA_Item.IronTalon.Activate")
	local fx = ParticleManager:CreateParticle("particles/items3_fx/iron_talon_active.vpcf", PATTACH_ABSORIGIN_FOLLOW, target)
	ParticleManager:ReleaseParticleIndex(fx)
	-- по крипу КД длиннее, чем по дереву
	local cd = ability:GetSpecialValueFor("talon_cooldown")
	if cd > 0 then
		ability:EndCooldown()
		ability:StartCooldown(cd * caster:GetCooldownReduction())
	end
end
