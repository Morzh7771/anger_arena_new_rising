-- Префиксы элитных крипов. В игре: элитный крип с кемпа получает случайный префикс
-- (lib/spawners/creep_leveling.lua -> EliteAffixes:ApplyRandom после расчёта статов).
-- Посмотреть: консоль aa_elite [имя|all] / aa_elite_clear, в чате -aa_elite [имя|all], -aa_elite_clear.
-- Каждый префикс - пассивка elite_affix_<имя> (цифры в npc/abilities/elite_affixes.txt) с
-- модификатором modifier_elite_affix_<имя>: свой цвет модели + свой эффект + одна механика.

EliteAffixes = EliteAffixes or { spawned = {} }

local FILE = "lib/spawners/elite_affixes"

-- имя -> цвет, эффект на крипе
local AFFIX = {
	volatile  = { color = Vector(255, 120, 30),  fx = "particles/units/heroes/hero_huskar/huskar_burning_spear_debuff.vpcf" },
	frozen    = { color = Vector(110, 200, 255), fx = "particles/generic_gameplay/generic_frozen.vpcf" },
	vampiric  = { color = Vector(160, 0, 20),    fx = "particles/items_fx/aura_vlads.vpcf" },
	-- щит Абаддона (Aphotic Shield): читается как щит, а не как Linken's Sphere
	shielded  = { color = Vector(255, 215, 60),  fx = "particles/units/heroes/hero_abaddon/abaddon_aphotic_shield.vpcf" },
	splitting = { color = Vector(90, 255, 90),   fx = "particles/units/heroes/hero_venomancer/venomancer_poison_debuff.vpcf" },
	thorns    = { color = Vector(170, 60, 255),  fx = "particles/units/heroes/hero_centaur/centaur_return_buff.vpcf" },
	swift     = { color = Vector(240, 240, 255), fx = "particles/items2_fx/phase_boots.vpcf" },
	commander = { color = Vector(255, 60, 60),   fx = "particles/items_fx/aura_assault.vpcf" },
	storm     = { color = Vector(60, 90, 255),   fx = "particles/units/heroes/hero_stormspirit/stormspirit_overload_ambient.vpcf" },
	gilded    = { color = Vector(255, 190, 0),   fx = "particles/generic_gameplay/rune_bounty_owner.vpcf" },
}
EliteAffixes.ORDER = { "volatile", "frozen", "vampiric", "shielded", "splitting", "thorns", "swift", "commander", "storm", "gilded" }

local ALL_FX = {
	"particles/econ/events/darkmoon_2017/darkmoon_calldown_marker.vpcf",
	"particles/generic_gameplay/generic_frozen.vpcf",
	"particles/generic_gameplay/generic_lifesteal.vpcf",
	"particles/generic_gameplay/rune_bounty_owner.vpcf",
	"particles/items2_fx/hand_of_midas.vpcf",
	"particles/items2_fx/phase_boots.vpcf",
	"particles/items_fx/aura_assault.vpcf",
	"particles/items_fx/aura_vlads.vpcf",
	"particles/items_fx/blink_dagger_end.vpcf",
	"particles/items_fx/blink_dagger_start.vpcf",
	"particles/items_fx/chain_lightning.vpcf",
	"particles/units/heroes/hero_abaddon/abaddon_aphotic_shield.vpcf",
	"particles/status_fx/status_effect_frost.vpcf",
	"particles/units/heroes/hero_ancient_apparition/ancient_ice_vortex.vpcf",
	"particles/units/heroes/hero_centaur/centaur_return.vpcf",
	"particles/units/heroes/hero_centaur/centaur_return_buff.vpcf",
	"particles/units/heroes/hero_huskar/huskar_burning_spear_debuff.vpcf",
	"particles/units/heroes/hero_stormspirit/stormspirit_overload_ambient.vpcf",
	"particles/units/heroes/hero_techies/techies_land_mine_explode.vpcf",
	"particles/units/heroes/hero_venomancer/venomancer_poison_debuff.vpcf",
	"particles/units/heroes/hero_venomancer/venomancer_ward_cast.vpcf",
	"particles/units/heroes/hero_zuus/zuus_lightning_bolt_glow_fx.vpcf",
	"particles/units/heroes/hero_batrider/batrider_firefly_path.vpcf",
	"particles/units/heroes/hero_batrider/batrider_firefly_debuff.vpcf",
	"particles/units/heroes/hero_crystalmaiden/maiden_crystal_nova.vpcf",
	"particles/units/heroes/hero_crystalmaiden/maiden_frostbite.vpcf",
	"particles/units/heroes/hero_crystalmaiden/maiden_frostbite_buff.vpcf",
}

local function Mod(name) return "modifier_elite_affix_" .. name end

local function Enemies(unit, pos, radius)
	return FindUnitsInRadius(unit:GetTeamNumber(), pos, nil, radius, DOTA_UNIT_TARGET_TEAM_ENEMY,
		DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC, DOTA_UNIT_TARGET_FLAG_NONE, FIND_ANY_ORDER, false)
end

-- Красный круг-предупреждение на земле (как у способностей): заполняется от центра к краю
-- за duration сек. CP1.x - радиус, CP2.x - время жизни.
local WARN_FX = "particles/econ/events/darkmoon_2017/darkmoon_calldown_marker.vpcf"
local function Warn(pos, radius, duration)
	local p = ParticleManager:CreateParticle(WARN_FX, PATTACH_WORLDORIGIN, nil)
	ParticleManager:SetParticleControl(p, 0, pos)
	ParticleManager:SetParticleControl(p, 1, Vector(radius, 0, 0))
	ParticleManager:SetParticleControl(p, 2, Vector(duration, 0, 0))
	Timers:CreateTimer(duration, function()
		ParticleManager:DestroyParticle(p, false)
		ParticleManager:ReleaseParticleIndex(p)
	end)
end

local function Fx(path, attach, owner, pos)
	local p = ParticleManager:CreateParticle(path, attach, owner)
	if pos then ParticleManager:SetParticleControl(p, 0, pos) end
	return p
end

-- Aphotic Shield как в ваниле: центр на attach_hitloc, CP1 - размер сферы
local function ShieldFx(path, unit)
	local p = ParticleManager:CreateParticle(path, PATTACH_ABSORIGIN_FOLLOW, unit)
	local size = 75 * unit:GetModelScale()
	ParticleManager:SetParticleControl(p, 1, Vector(size, 0, size))
	ParticleManager:SetParticleControlEnt(p, 0, unit, PATTACH_POINT_FOLLOW, "attach_hitloc", unit:GetAbsOrigin(), true)
	return p
end

--------------------------------------------------------------------------------
-- Общая база: цвет, эффект, размер, гасит эффект при снятии

local Base = {}
function Base:IsHidden() return true end
function Base:V(key) local ab = self:GetAbility() return ab and ab:GetSpecialValueFor(key) or 0 end
function Base:IsPurgable() return false end
function Base:RemoveOnDeath() return true end

function Base:OnCreated()
	if not IsServer() then return end
	local p, a = self:GetParent(), AFFIX[self.affix]
	p:SetRenderColor(a.color.x, a.color.y, a.color.z)
	self.fx = self.affix == "shielded" and ShieldFx(a.fx, p) or Fx(a.fx, PATTACH_ABSORIGIN_FOLLOW, p)
	if self.Init then self:Init() end
end

function Base:OnDestroy()
	if not IsServer() then return end
	if self.fx then ParticleManager:DestroyParticle(self.fx, false) ParticleManager:ReleaseParticleIndex(self.fx) self.fx = nil end
	if self.Done then self:Done() end
end

local function Define(name, t)
	local m = class(t)
	for k, v in pairs(Base) do if m[k] == nil then m[k] = v end end
	m.affix = name
	_G[Mod(name)] = m
	LinkLuaModifier(Mod(name), FILE, LUA_MODIFIER_MOTION_NONE)
	-- пассивка elite_affix_<имя> (npc/abilities/elite_affixes.txt): цифры и тултип там
	local ab = class({})
	ab.GetIntrinsicModifierName = function() return Mod(name) end
	ab.Precache = function(_, context)
		for _, f in ipairs(ALL_FX) do PrecacheResource("particle", f, context) end
		PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_techies.vsndevts", context)
		PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_ancient_apparition.vsndevts", context)
		PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_crystalmaiden.vsndevts", context)
		PrecacheResource("soundfile", "soundevents/game_sounds_heroes/game_sounds_batrider.vsndevts", context)
	end
	_G["elite_affix_" .. name] = ab
	return m
end

local function OnOwnDeath(self, params, fn)
	if IsServer() and params.unit == self:GetParent() then fn(params) end
end

--------------------------------------------------------------------------------
-- Volatile (огненный): оставляет за собой горящий след (ожог от макс. ХП крипа, пока стоишь
-- в огне); после смерти через delay с взрыв, % макс. ХП крипа, круг виден заранее

modifier_elite_affix_burn = class({})
function modifier_elite_affix_burn:IsDebuff() return true end
function modifier_elite_affix_burn:GetTexture() return "batrider_firefly" end
function modifier_elite_affix_burn:GetEffectName() return "particles/units/heroes/hero_batrider/batrider_firefly_debuff.vpcf" end
function modifier_elite_affix_burn:GetEffectAttachType() return PATTACH_ABSORIGIN_FOLLOW end
function modifier_elite_affix_burn:OnCreated(kv)
	if not IsServer() then return end
	self.dps = kv.dps or 0
	self:StartIntervalThink(0.5)
end
function modifier_elite_affix_burn:OnRefresh(kv)
	if IsServer() then self.dps = math.max(self.dps or 0, kv.dps or 0) end
end
function modifier_elite_affix_burn:OnIntervalThink()
	local c = self:GetCaster()
	ApplyDamage({ victim = self:GetParent(), attacker = (c and not c:IsNull()) and c or self:GetParent(), damage = self.dps * 0.5,
		damage_type = DAMAGE_TYPE_MAGICAL, damage_flags = DOTA_DAMAGE_FLAG_NO_SPELL_AMPLIFICATION })
end
LinkLuaModifier("modifier_elite_affix_burn", FILE, LUA_MODIFIER_MOTION_NONE)

local TRAIL_FX = "particles/units/heroes/hero_batrider/batrider_firefly_path.vpcf"

Define("volatile", {
	Init = function(self)
		self.patches = {}
		self.lastPos = self:GetParent():GetAbsOrigin()
		self:StartIntervalThink(0.25)
	end,
	OnIntervalThink = function(self)
		local p = self:GetParent()
		local now = GameRules:GetGameTime()
		local pos = p:GetAbsOrigin()
		-- новый огонь каждые trail_step пройденных единиц
		if (pos - self.lastPos):Length2D() >= self:V("trail_step") then
			self.lastPos = pos
			local fx = Fx(TRAIL_FX, PATTACH_WORLDORIGIN, nil, pos)
			table.insert(self.patches, { pos = pos, die = now + self:V("trail_duration"), fx = fx })
		end
		local radius, dps = self:V("trail_radius"), p:GetMaxHealth() * self:V("trail_burn_pct") / 100
		for i = #self.patches, 1, -1 do
			local s = self.patches[i]
			if now >= s.die then
				ParticleManager:DestroyParticle(s.fx, false)
				ParticleManager:ReleaseParticleIndex(s.fx)
				table.remove(self.patches, i)
			else
				for _, e in pairs(Enemies(p, s.pos, radius)) do
					e:AddNewModifier(p, nil, "modifier_elite_affix_burn", { duration = 1, dps = dps })
				end
			end
		end
	end,
	Done = function(self)
		-- след догорает сам ещё trail_duration, но без урона: гасим частицы с задержкой
		local list = self.patches or {}
		self.patches = {}
		Timers:CreateTimer(1.5, function()
			for _, s in ipairs(list) do
				ParticleManager:DestroyParticle(s.fx, false)
				ParticleManager:ReleaseParticleIndex(s.fx)
			end
		end)
	end,
	DeclareFunctions = function() return { MODIFIER_EVENT_ON_DEATH } end,
	OnDeath = function(self, params)
		OnOwnDeath(self, params, function()
			local p = self:GetParent()
			local pos, team, dmg = p:GetAbsOrigin(), p:GetTeamNumber(), p:GetMaxHealth() * self:V("damage_pct") / 100
			local src = p
			local radius, delay = self:V("radius"), self:V("delay")
			Warn(pos, radius, delay)
			EmitSoundOnLocationWithCaster(pos, "Hero_Techies.RemoteMine.Plant", nil)
			Timers:CreateTimer(delay, function()
				local boom = Fx("particles/units/heroes/hero_techies/techies_land_mine_explode.vpcf", PATTACH_WORLDORIGIN, nil, pos)
				ParticleManager:SetParticleControl(boom, 1, Vector(radius, 0, 0))
				ParticleManager:ReleaseParticleIndex(boom)
				EmitSoundOnLocationWithCaster(pos, "Hero_Techies.LandMine.Detonate", nil)
				for _, e in pairs(FindUnitsInRadius(team, pos, nil, radius, DOTA_UNIT_TARGET_TEAM_ENEMY,
						DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC, DOTA_UNIT_TARGET_FLAG_NONE, FIND_ANY_ORDER, false)) do
					-- урон от имени (мёртвого) крипа, а не самоурон: иначе смерть героя шла как суицид
					ApplyDamage({ victim = e, attacker = (src and not src:IsNull()) and src or e, damage = dmg, damage_type = DAMAGE_TYPE_MAGICAL,
						damage_flags = DOTA_DAMAGE_FLAG_NO_SPELL_AMPLIFICATION })
				end
			end)
		end)
	end,
})

--------------------------------------------------------------------------------
-- Frozen (ледяной): атаки замедляют; после смерти разбрасывает ледяные колбы во врагов вокруг

modifier_elite_affix_slow = class({})
function modifier_elite_affix_slow:IsDebuff() return true end
function modifier_elite_affix_slow:GetTexture() return "crystal_maiden_frostbite" end
function modifier_elite_affix_slow:GetStatusEffectName() return "particles/status_fx/status_effect_frost.vpcf" end
-- сила замедления в стаках: kv есть только на сервере, клиенту число нужно для скорости в HUD
function modifier_elite_affix_slow:OnCreated(kv) if IsServer() then self:SetStackCount(math.abs(kv.slow or 30)) end end
function modifier_elite_affix_slow:OnRefresh(kv) if IsServer() then self:SetStackCount(math.max(self:GetStackCount(), math.abs(kv.slow or 30))) end end
function modifier_elite_affix_slow:DeclareFunctions() return { MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE } end
function modifier_elite_affix_slow:GetModifierMoveSpeedBonus_Percentage() return -self:GetStackCount() end
LinkLuaModifier("modifier_elite_affix_slow", FILE, LUA_MODIFIER_MOTION_NONE)

-- Frostbite (как 2-й скилл Crystal Maiden): рут и запрет атак, урон за всё время
modifier_elite_affix_frostbite = class({})
function modifier_elite_affix_frostbite:IsDebuff() return true end
function modifier_elite_affix_frostbite:IsPurgable() return true end
function modifier_elite_affix_frostbite:GetTexture() return "crystal_maiden_frostbite" end
function modifier_elite_affix_frostbite:GetEffectName() return "particles/units/heroes/hero_crystalmaiden/maiden_frostbite_buff.vpcf" end
function modifier_elite_affix_frostbite:GetEffectAttachType() return PATTACH_ABSORIGIN_FOLLOW end
function modifier_elite_affix_frostbite:CheckState()
	return { [MODIFIER_STATE_ROOTED] = true, [MODIFIER_STATE_DISARMED] = true, [MODIFIER_STATE_INVISIBLE] = false }
end
function modifier_elite_affix_frostbite:OnCreated(kv)
	if not IsServer() then return end
	self.tick = (kv.damage or 0) / math.max(1, math.floor(self:GetDuration() / 0.5))
	self:StartIntervalThink(0.5)
end
function modifier_elite_affix_frostbite:OnIntervalThink()
	local c = self:GetCaster()
	ApplyDamage({ victim = self:GetParent(), attacker = (c and not c:IsNull()) and c or self:GetParent(), damage = self.tick,
		damage_type = DAMAGE_TYPE_MAGICAL, damage_flags = DOTA_DAMAGE_FLAG_NO_SPELL_AMPLIFICATION })
end
LinkLuaModifier("modifier_elite_affix_frostbite", FILE, LUA_MODIFIER_MOTION_NONE)

local NOVA_FX = "particles/units/heroes/hero_crystalmaiden/maiden_crystal_nova.vpcf"
local FROSTBITE_FX = "particles/units/heroes/hero_crystalmaiden/maiden_frostbite.vpcf"

Define("frozen", {
	DeclareFunctions = function() return { MODIFIER_EVENT_ON_ATTACK_LANDED, MODIFIER_EVENT_ON_DEATH } end,
	OnAttackLanded = function(self, params)
		if IsServer() and params.attacker == self:GetParent() and params.target and not params.target:IsNull() then
			params.target:AddNewModifier(self:GetParent(), nil, "modifier_elite_affix_slow", { duration = self:V("attack_slow_duration"), slow = self:V("attack_slow") })
		end
	end,
	-- смерть: ледяная вспышка, Frostbite на всех врагов в frost_radius (рут + урон от макс. ХП крипа)
	OnDeath = function(self, params)
		OnOwnDeath(self, params, function()
			local p = self:GetParent()
			local pos, radius = p:GetAbsOrigin(), self:V("frost_radius")
			local dur = self:V("frost_duration")
			local hero_dur = self:V("frost_duration_hero")
			local dmg = p:GetMaxHealth() * self:V("frost_damage_pct") / 100
			local burst = Fx(NOVA_FX, PATTACH_WORLDORIGIN, nil, pos)
			ParticleManager:SetParticleControl(burst, 1, Vector(radius, 2, radius * 2))
			ParticleManager:ReleaseParticleIndex(burst)
			EmitSoundOnLocationWithCaster(pos, "Hero_Crystal.CrystalNova", p)
			for _, e in pairs(Enemies(p, pos, radius)) do
				local fx = ParticleManager:CreateParticle(FROSTBITE_FX, PATTACH_CUSTOMORIGIN, nil)
				ParticleManager:SetParticleControl(fx, 0, pos + Vector(0, 0, 100))
				ParticleManager:SetParticleControlEnt(fx, 1, e, PATTACH_POINT_FOLLOW, "attach_hitloc", e:GetAbsOrigin(), true)
				ParticleManager:ReleaseParticleIndex(fx)
				e:AddNewModifier(p, nil, "modifier_elite_affix_frostbite", { duration = e:IsHero() and hero_dur or dur, damage = dmg })
				e:EmitSound("hero_Crystal.frostbite")
			end
		end)
	end,
})


--------------------------------------------------------------------------------
-- Vampiric: вампиризм с атак; при смерти кровавый пир - свои крипы вокруг лечатся на % их макс. ХП

Define("vampiric", {
	DeclareFunctions = function() return { MODIFIER_EVENT_ON_ATTACK_LANDED, MODIFIER_EVENT_ON_DEATH } end,
	OnAttackLanded = function(self, params)
		if IsServer() and params.attacker == self:GetParent() and params.damage and params.damage > 0 then
			self:GetParent():Heal(params.damage * self:V("lifesteal") / 100, nil)
			ParticleManager:ReleaseParticleIndex(Fx("particles/generic_gameplay/generic_lifesteal.vpcf", PATTACH_ABSORIGIN_FOLLOW, self:GetParent()))
		end
	end,
	OnDeath = function(self, params)
		OnOwnDeath(self, params, function()
			local p = self:GetParent()
			local pos = p:GetAbsOrigin()
			EmitSoundOnLocationWithCaster(pos, "DOTA_Item.Satanic.Activate", p)
			for _, a in pairs(FindUnitsInRadius(p:GetTeamNumber(), pos, nil, self:V("heal_radius"), DOTA_UNIT_TARGET_TEAM_FRIENDLY,
					DOTA_UNIT_TARGET_BASIC, DOTA_UNIT_TARGET_FLAG_NONE, FIND_ANY_ORDER, false)) do
				if a ~= p then
					a:Heal(a:GetMaxHealth() * self:V("heal_pct") / 100, nil)
					ParticleManager:ReleaseParticleIndex(Fx("particles/generic_gameplay/generic_lifesteal.vpcf", PATTACH_ABSORIGIN_FOLLOW, a))
				end
			end
		end)
	end,
})

--------------------------------------------------------------------------------
-- Shielded: щит 25% макс. ХП, полностью восстанавливается, если 4 с не получать урон

Define("shielded", {
	Init = function(self)
		self.max = self:GetParent():GetMaxHealth() * self:V("shield_pct") / 100
		self.shield, self.last = self.max, 0
		-- стаки = текущие ХП щита: по ним клиент рисует полоску щита (был % - всегда 100)
		self:SetStackCount(math.ceil(self.shield))
		self:StartIntervalThink(0.25)
	end,
	OnIntervalThink = function(self)
		if self.shield < self.max and GameRules:GetGameTime() - self.last >= self:V("regen_delay") then
			self.shield = self.max
			self:SetStackCount(math.ceil(self.shield))
			if not self.fx then self.fx = ShieldFx(AFFIX.shielded.fx, self:GetParent()) end
		end
	end,
	DeclareFunctions = function() return { MODIFIER_PROPERTY_INCOMING_DAMAGE_CONSTANT } end,
	GetModifierIncomingDamageConstant = function(self, params)
		if not IsServer() then return self:GetStackCount() end
		self.last = GameRules:GetGameTime()
		if self.shield <= 0 then return 0 end
		local absorb = math.min(self.shield, params.damage)
		self.shield = self.shield - absorb
		self:SetStackCount(math.ceil(self.shield))
		if self.shield <= 0 and self.fx then
			ParticleManager:DestroyParticle(self.fx, false)
			ParticleManager:ReleaseParticleIndex(self.fx)
			self.fx = nil
		end
		return -absorb
	end,
})

--------------------------------------------------------------------------------
-- Splitting: после смерти 2 копии по 30% ХП, меньше размером, без префикса

Define("splitting", {
	DeclareFunctions = function() return { MODIFIER_EVENT_ON_DEATH } end,
	OnDeath = function(self, params)
		OnOwnDeath(self, params, function()
			local p = self:GetParent()
			local name, pos, team, hp = p:GetUnitName(), p:GetAbsOrigin(), p:GetTeamNumber(), p:GetMaxHealth()
			local dmgMin, dmgMax = p:GetBaseDamageMin(), p:GetBaseDamageMax()
			local pct = self:V("copy_health_pct") / 100
			for i = 1, self:V("copies") do
				local spot = pos + RandomVector(120)
				local c = CreateUnitByName(name, spot, true, nil, nil, team)
				if c then
					c:SetBaseMaxHealth(math.max(1, hp * pct))
					c:SetMaxHealth(math.max(1, hp * pct))
					c:SetHealth(c:GetMaxHealth())
					c:SetBaseDamageMin(dmgMin * 0.5)
					c:SetBaseDamageMax(dmgMax * 0.5)
					c:SetModelScale(p:GetModelScale() * 0.7)
					c:SetMinimumGoldBounty(0)
					c:SetMaximumGoldBounty(0)
					c:SetDeathXP(0)
					c:SetRenderColor(AFFIX.splitting.color.x, AFFIX.splitting.color.y, AFFIX.splitting.color.z)
					table.insert(EliteAffixes.spawned, c)
				end
			end
			ParticleManager:ReleaseParticleIndex(Fx("particles/units/heroes/hero_venomancer/venomancer_ward_cast.vpcf", PATTACH_WORLDORIGIN, nil, pos))
		end)
	end,
})

--------------------------------------------------------------------------------
-- Thorns: возвращает часть урона атак (дальникам меньше)

Define("thorns", {
	DeclareFunctions = function() return { MODIFIER_EVENT_ON_ATTACK_LANDED } end,
	OnAttackLanded = function(self, params)
		local p = self:GetParent()
		if not IsServer() or params.target ~= p or not params.attacker or params.attacker:IsNull() or params.attacker:GetTeamNumber() == p:GetTeamNumber() then return end
		-- дальникам отражение слабее (return_pct_ranged)
		local pct = params.attacker:IsRangedAttacker() and self:V("return_pct_ranged") or self:V("return_pct")
		ApplyDamage({ victim = params.attacker, attacker = p, damage = params.damage * pct / 100, damage_type = DAMAGE_TYPE_PHYSICAL,
			damage_flags = DOTA_DAMAGE_FLAG_REFLECTION + DOTA_DAMAGE_FLAG_NO_SPELL_AMPLIFICATION })
		local fx = Fx("particles/units/heroes/hero_centaur/centaur_return.vpcf", PATTACH_POINT_FOLLOW, p)
		ParticleManager:SetParticleControlEnt(fx, 0, p, PATTACH_POINT_FOLLOW, "attach_hitloc", p:GetAbsOrigin(), true)
		ParticleManager:SetParticleControlEnt(fx, 1, params.attacker, PATTACH_POINT_FOLLOW, "attach_hitloc", params.attacker:GetAbsOrigin(), true)
		ParticleManager:ReleaseParticleIndex(fx)
	end,
})

--------------------------------------------------------------------------------
-- Swift: +40% скорости; раз в 6 с блинк к цели атаки дальше 350

Define("swift", {
	Init = function(self) self.next = 0 self:StartIntervalThink(0.2) end,
	OnIntervalThink = function(self)
		local p = self:GetParent()
		local t = p:GetAggroTarget()
		if not t or GameRules:GetGameTime() < self.next then return end
		local d = (t:GetAbsOrigin() - p:GetAbsOrigin()):Length2D()
		if d < self:V("blink_min") or d > self:V("blink_max") then return end
		self.next = GameRules:GetGameTime() + self:V("blink_cooldown")
		ParticleManager:ReleaseParticleIndex(Fx("particles/items_fx/blink_dagger_start.vpcf", PATTACH_WORLDORIGIN, nil, p:GetAbsOrigin()))
		FindClearSpaceForUnit(p, t:GetAbsOrigin() + (p:GetAbsOrigin() - t:GetAbsOrigin()):Normalized() * 100, true)
		ParticleManager:ReleaseParticleIndex(Fx("particles/items_fx/blink_dagger_end.vpcf", PATTACH_ABSORIGIN, p))
		p:EmitSound("DOTA_Item.BlinkDagger.Activate")
	end,
	DeclareFunctions = function() return { MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE } end,
	GetModifierMoveSpeedBonus_Percentage = function(self) return self:V("movespeed") end,
})

--------------------------------------------------------------------------------
-- Commander: аура 600 своим крипам +25% урона и +50 скорости атаки

modifier_elite_affix_commander_buff = class({})
function modifier_elite_affix_commander_buff:GetTexture() return "vengefulspirit_command_aura" end
function modifier_elite_affix_commander_buff:GetEffectName() return "particles/items_fx/aura_assault.vpcf" end
function modifier_elite_affix_commander_buff:DeclareFunctions()
	return { MODIFIER_PROPERTY_BASEDAMAGEOUTGOING_PERCENTAGE, MODIFIER_PROPERTY_ATTACKSPEED_BONUS_CONSTANT }
end
function modifier_elite_affix_commander_buff:OnCreated()
	local ab = self:GetAbility()
	self.dmg = ab and ab:GetSpecialValueFor("damage_pct") or 0
	self.as = ab and ab:GetSpecialValueFor("attack_speed") or 0
end
function modifier_elite_affix_commander_buff:GetModifierBaseDamageOutgoing_Percentage() return self.dmg end
function modifier_elite_affix_commander_buff:GetModifierAttackSpeedBonus_Constant() return self.as end
LinkLuaModifier("modifier_elite_affix_commander_buff", FILE, LUA_MODIFIER_MOTION_NONE)

Define("commander", {
	Init = function(self) self:GetParent():SetModelScale(self:GetParent():GetModelScale() * 1.2) end,
	IsAura = function() return true end,
	GetAuraRadius = function(self) return self:V("radius") end,
	GetModifierAura = function() return "modifier_elite_affix_commander_buff" end,
	GetAuraSearchTeam = function() return DOTA_UNIT_TARGET_TEAM_FRIENDLY end,
	GetAuraSearchType = function() return DOTA_UNIT_TARGET_BASIC end,
	GetAuraEntityReject = function(self, e) return e == self:GetParent() end,
})

--------------------------------------------------------------------------------
-- Storm: раз в 4 с цепная молния по 3 целям в 600, урон 8% макс. ХП крипа

Define("storm", {
	Init = function(self) self:StartIntervalThink(self:V("interval")) end,
	OnIntervalThink = function(self)
		local p = self:GetParent()
		local first = Enemies(p, p:GetAbsOrigin(), self:V("radius"))[1]
		if not first then return end
		local mark = first:GetAbsOrigin()
		Warn(mark, 200, 1)
		ParticleManager:ReleaseParticleIndex(Fx("particles/units/heroes/hero_zuus/zuus_lightning_bolt_glow_fx.vpcf", PATTACH_WORLDORIGIN, nil, mark))
		Timers:CreateTimer(1, function()
			if not self:IsNull() and p:IsAlive() then self:Strike(mark) end
		end)
	end,
	Strike = function(self, mark)
		local p = self:GetParent()
		local list = Enemies(p, mark, 200)
		for _, e in ipairs(Enemies(p, p:GetAbsOrigin(), self:V("radius"))) do
			if #list >= self:V("targets") then break end
			local dup = false
			for _, x in ipairs(list) do if x == e then dup = true end end
			if not dup then table.insert(list, e) end
		end
		local from, dmg = p, p:GetMaxHealth() * self:V("damage_pct") / 100
		for i = 1, math.min(self:V("targets"), #list) do
			local e = list[i]
			local fx = Fx("particles/items_fx/chain_lightning.vpcf", PATTACH_ABSORIGIN_FOLLOW, from)
			ParticleManager:SetParticleControlEnt(fx, 0, from, PATTACH_POINT_FOLLOW, "attach_hitloc", from:GetAbsOrigin(), true)
			ParticleManager:SetParticleControlEnt(fx, 1, e, PATTACH_POINT_FOLLOW, "attach_hitloc", e:GetAbsOrigin(), true)
			ParticleManager:ReleaseParticleIndex(fx)
			ApplyDamage({ victim = e, attacker = p, damage = dmg, damage_type = DAMAGE_TYPE_MAGICAL })
			from = e
		end
		if #list > 0 then p:EmitSound("Item.Maelstrom.Chain_Lightning") end
	end,
})

--------------------------------------------------------------------------------
-- Gilded: не опасный, золото и опыт x3, при смерти золотая вспышка

Define("gilded", {
	Init = function(self)
		local p = self:GetParent()
		local m = self:V("bounty_mult")
		p:SetMinimumGoldBounty(p:GetMinimumGoldBounty() * m)
		p:SetMaximumGoldBounty(p:GetMaximumGoldBounty() * m)
		p:SetDeathXP(p:GetDeathXP() * m)
	end,
	DeclareFunctions = function() return { MODIFIER_EVENT_ON_DEATH } end,
	OnDeath = function(self, params)
		OnOwnDeath(self, params, function()
			ParticleManager:ReleaseParticleIndex(Fx("particles/items2_fx/hand_of_midas.vpcf", PATTACH_ABSORIGIN_FOLLOW, self:GetParent()))
			self:GetParent():EmitSound("DOTA_Item.Hand_Of_Midas")
		end)
	end,
})

--------------------------------------------------------------------------------
-- Тест

function EliteAffixes:Apply(unit, name)
	if not AFFIX[name] then return end
	unit.aa_elite = true -- элиток нельзя приручить: проверка в фильтре приказов (addon_game_mode, forbidden_dominate)
	local ab = unit:AddAbility("elite_affix_" .. name)
	if ab then ab:SetLevel(1) end
end

-- Частицы и звуки префиксов прекешим один раз асинхронно при первом элите
function EliteAffixes:PrecacheAll()
	if self.precached then return end
	self.precached = true
	for _, name in ipairs(self.ORDER) do PrecacheItemByNameAsync("elite_affix_" .. name, function() end) end
end

-- Элит с кемпа: случайный префикс. Звать после того, как creep_leveling выставил ХП и награду
-- (щит, урон и награда префиксов считаются от них).
function EliteAffixes:ApplyRandom(unit)
	if not unit or unit:IsNull() then return end
	self:PrecacheAll()
	local name = self.ORDER[RandomInt(1, #self.ORDER)]
	self:Apply(unit, name)
	unit:SetCustomHealthLabel(name:sub(1, 1):upper() .. name:sub(2), AFFIX[name].color.x, AFFIX[name].color.y, AFFIX[name].color.z)
	return name
end

local TEST_UNIT = "npc_dota_neutral_centaur_khan"

function EliteAffixes:Spawn(hero, which)
	if not hero then return end
	local list = {}
	if not which or which == "" or which == "all" then list = EliteAffixes.ORDER
	elseif AFFIX[which] then list = { which }
	else print("[AA.elite] aa_elite <" .. table.concat(EliteAffixes.ORDER, "|") .. "|all>") return end
	local left = #list
	for _, name in ipairs(list) do
		PrecacheItemByNameAsync("elite_affix_" .. name, function()
			left = left - 1
			if left == 0 then self:SpawnNow(hero, list) end
		end)
	end
end

function EliteAffixes:SpawnNow(hero, list)
	if not hero or hero:IsNull() then return end
	local center = hero:GetAbsOrigin() + hero:GetForwardVector() * 700
	for i, name in ipairs(list) do
		local ang = (i - 1) / #list * math.pi * 2
		local pos = #list == 1 and center or center + Vector(math.cos(ang), math.sin(ang), 0) * 450
		local u = CreateUnitByName(TEST_UNIT, pos, true, nil, nil, DOTA_TEAM_NEUTRALS)
		if u then
			u:SetBaseMaxHealth(3000) u:SetMaxHealth(3000) u:SetHealth(3000)
			u:SetModelScale(u:GetModelScale() * 1.3)
			u:FaceTowards(hero:GetAbsOrigin())
			self:Apply(u, name)
			u:SetCustomHealthLabel(name, AFFIX[name].color.x, AFFIX[name].color.y, AFFIX[name].color.z)
			table.insert(self.spawned, u)
		end
	end
end

function EliteAffixes:Clear()
	for _, u in ipairs(self.spawned) do
		if u and not u:IsNull() and u:IsAlive() then u:ForceKill(false) end
	end
	self.spawned = {}
end

local function Allowed()
	if IsInToolsMode() or GameRules:IsCheatMode() then return true end
	return false
end

local function CallerHero()
	local player = Convars:GetCommandClient()
	return player and player.GetAssignedHero and player:GetAssignedHero()
end

if IsServer() and not EliteAffixes.registered then
	EliteAffixes.registered = true
	Convars:RegisterCommand("aa_elite", function(_, name)
		if Allowed() then EliteAffixes:Spawn(CallerHero(), name) end
	end, "aa_elite [имя|all] - элиты с префиксами перед героем", 0)
	Convars:RegisterCommand("aa_elite_clear", function()
		if Allowed() then EliteAffixes:Clear() end
	end, "убрать элитов aa_elite", 0)
end

-- Элитный крип: на нём висит хоть один аффикс
function EliteAffixes:IsElite(unit)
	return unit and not unit:IsNull() and unit.aa_elite == true
end
