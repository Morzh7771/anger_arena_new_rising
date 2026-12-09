LinkLuaModifier( "modifier_base_butterfly", "items/item_butterfly", LUA_MODIFIER_MOTION_NONE )
LinkLuaModifier( "modifier_burning_butterfly", "items/item_butterfly", LUA_MODIFIER_MOTION_NONE )
LinkLuaModifier( "modifier_item_butterfly_flutter_aa", "items/item_butterfly", LUA_MODIFIER_MOTION_NONE )
LinkLuaModifier( "modifier_item_butterfly_replay_aa", "items/item_butterfly", LUA_MODIFIER_MOTION_NONE )
LinkLuaModifier( "modifier_item_butterfly_no_truestrike_aa", "items/item_butterfly", LUA_MODIFIER_MOTION_NONE )

item_sacred_butterfly = class({

    Precache = function (self, context)
        PrecacheResource("particle", "particles/econ/items/faceless_void/faceless_void_bracers_of_aeons/fv_bracers_of_aeons_backtrack.vpcf", context)
    end,
    GetIntrinsicModifierName = function (self) return "modifier_base_butterfly" end
})

-- Сгенерировано: ресурсы, на которые ссылается этот скрипт.
-- Движок зовёт этот метод при прекеше юнита со способностью, поэтому
-- партиклы приезжают вместе с героем (пик/репик), а не на старте карты.
function item_sacred_butterfly:Precache(context)
	PrecacheResource("particle", "particles/econ/items/faceless_void/faceless_void_bracers_of_aeons/fv_bracers_of_aeons_backtrack.vpcf", context)
	PrecacheResource("particle", "particles/items2_fx/butterfly_active.vpcf", context)
end

-- 1.11f: активка Flutter на всех уровнях Butterfly
function item_sacred_butterfly:OnSpellStart()
	local caster = self:GetCaster()
	caster:RemoveModifierByName("modifier_item_butterfly_replay_aa")
	caster:AddNewModifier(caster, self, "modifier_item_butterfly_flutter_aa", { duration = self:GetSpecialValueFor("flutter_duration") })
	caster:EmitSound("DOTA_Item.Butterfly")
end

item_burning_butterfly = item_sacred_butterfly
item_butterfly = item_sacred_butterfly
    
modifier_base_butterfly = class({
    DeclareFunctions = function (self)
        local funcs = {
            MODIFIER_PROPERTY_STATS_AGILITY_BONUS,
            MODIFIER_PROPERTY_PREATTACK_BONUS_DAMAGE,
            MODIFIER_PROPERTY_ATTACKSPEED_PERCENTAGE,
            MODIFIER_PROPERTY_ATTACKSPEED_BONUS_CONSTANT,
            MODIFIER_PROPERTY_EVASION_CONSTANT,
            MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE,
        }
        if self:GetAbility():GetName() == "item_burning_butterfly" then table.insert(funcs, MODIFIER_PROPERTY_INCOMING_DAMAGE_PERCENTAGE ) end
        return funcs
    end,
    IsBuff = function (self) return true end,
    IsDebuff = function (self) return false end,
    IsHidden = function (self) return true end,
    GetAttributes = function (self) return MODIFIER_ATTRIBUTE_PERMANENT + MODIFIER_ATTRIBUTE_MULTIPLE end,
    GetModifierMoveSpeedBonus_Percentage = function (self) return self:GetAbility():GetSpecialValueFor("bonus_mvspd_pct") end,
    GetModifierEvasion_Constant = function (self) return self:GetAbility():GetSpecialValueFor("bonus_evasion") end,
    GetModifierPreAttack_BonusDamage = function (self) return self:GetAbility():GetSpecialValueFor("bonus_damage") end,
    GetModifierAttackSpeedPercentage = function (self) return self:GetAbility():GetSpecialValueFor("bonus_attack_speed_pct") end,
    GetModifierBonusStats_Agility = function (self) return self:GetAbility():GetSpecialValueFor("bonus_agi") + self:GetAbility():GetSpecialValueFor("bonus_agility") end,
    -- у item_butterfly (1-й уровень) скорость атаки плоская, у 2-3 - в процентах
    GetModifierAttackSpeedBonus_Constant = function (self) return self:GetAbility():GetSpecialValueFor("bonus_attack_speed") end,
    GetModifierIncomingDamage_Percentage = function (self)
        if RollPercentage(self:GetAbility():GetSpecialValueFor("absorb_chance")) then
            local backtrack_fx = ParticleManager:CreateParticle("particles/econ/items/faceless_void/faceless_void_bracers_of_aeons/fv_bracers_of_aeons_backtrack.vpcf", PATTACH_ABSORIGIN, self:GetCaster())
            ParticleManager:SetParticleControl(backtrack_fx, 0, self:GetCaster():GetAbsOrigin())
            ParticleManager:ReleaseParticleIndex(backtrack_fx)
            SendOverheadEventMessage(nil, OVERHEAD_ALERT_EVADE, self:GetCaster(), 0,nil)
            return -100
        end
    end,
})


--------------------------------------------------------------------------------
-- Flutter (1.11f): N сек атаки по владельцу - промахи (100% уклонение, как у
-- Butterfly: эффекты при попадании - молнии Mjollnir, баши и т.п. - не срабатывают),
-- а удары копятся. После Flutter каждый удар повторяется настоящей атакой того,
-- кто бил (PerformAttack: криты, баши, молнии срабатывают).
-- True Strike Flutter не пробивает: у того, кто начал атаку по владельцу, состояние
-- "не промахивается" выключено (modifier_item_butterfly_no_truestrike_aa), а снятие
-- уклонения с владельца (EVADE_DISABLED, Bloodthorn и т.п.) перебито. Если удар всё же
-- попал (источник True Strike не через состояние) - урон не проходит, удар копится. Потом все атаки проигрываются по владельцу за replay_duration сек
-- равномерно, каждая заново проверяет уклонение (True Strike атакующего не
-- учитывается). Смерть или телепорт (дуэль, TP) - список сгорает.
--------------------------------------------------------------------------------
local TELEPORT_JUMP = 1200 -- скачок позиции за 0.1 сек = телепорт

modifier_item_butterfly_flutter_aa = class({
	IsHidden = function(self) return false end,
	IsPurgable = function(self) return false end,
	IsDebuff = function(self) return false end,
	RemoveOnDeath = function(self) return true end,
	GetTexture = function(self) return self:GetAbility() and self:GetAbility():GetAbilityTextureName() or "item_butterfly" end,
	GetEffectName = function(self) return "particles/items2_fx/butterfly_active.vpcf" end,
	GetEffectAttachType = function(self) return PATTACH_ABSORIGIN_FOLLOW end,
	DeclareFunctions = function(self) return {
		MODIFIER_PROPERTY_EVASION_CONSTANT,
		MODIFIER_EVENT_ON_ATTACK_FAIL,
		MODIFIER_EVENT_ON_ATTACK_START,
		MODIFIER_PROPERTY_INCOMING_DAMAGE_PERCENTAGE,
		MODIFIER_PROPERTY_TOOLTIP,
	} end,
	GetModifierEvasion_Constant = function(self) return 100 end,
	GetPriority = function(self) return MODIFIER_PRIORITY_SUPER_ULTRA end,
	CheckState = function(self) return { [MODIFIER_STATE_EVADE_DISABLED] = false } end,
	OnTooltip = function(self) return self.hits and #self.hits or 0 end,
})

-- промах по владельцу (уклонение Flutter): удар - в список на проигрыш
function modifier_item_butterfly_flutter_aa:OnAttackFail(params)
	if not IsServer() or not self.hits then return end
	local parent = self:GetParent()
	if params.target ~= parent then return end
	local attacker = params.attacker
	if not attacker or attacker:IsNull() or attacker == parent then return end
	if attacker:GetTeamNumber() == parent:GetTeamNumber() then return end

	table.insert(self.hits, { attacker = attacker })
	self:SetStackCount(#self.hits)
end

-- атаку по владельцу начали: у атакующего выключаем True Strike против владельца, пока идёт Flutter
-- Событие глобальное (все атаки на карте). Атака началась по владельцу - у атакующего
-- выключаем True Strike (модификатор без условий: состояния движок пересчитывает при
-- добавлении/снятии модификатора, а не каждый кадр - условие внутри CheckState не
-- срабатывало, и Desolator 3 / MKB пробивали Flutter). Тот же атакующий начал атаку
-- по другой цели - модификатор снимаем, там True Strike работает как обычно.
function modifier_item_butterfly_flutter_aa:OnAttackStart(params)
	if not IsServer() then return end
	local parent = self:GetParent()
	local attacker = params.attacker
	if not attacker or attacker:IsNull() or attacker == parent then return end

	if params.target ~= parent then
		if self.blinded and self.blinded[attacker] then
			attacker:RemoveModifierByNameAndCaster("modifier_item_butterfly_no_truestrike_aa", parent)
			self.blinded[attacker] = nil
		end
		return
	end

	if attacker:GetTeamNumber() == parent:GetTeamNumber() then return end
	self.blinded = self.blinded or {}
	if self.blinded[attacker] and attacker:HasModifier("modifier_item_butterfly_no_truestrike_aa") then return end

	attacker:AddNewModifier(parent, self:GetAbility(), "modifier_item_butterfly_no_truestrike_aa", { duration = self:GetRemainingTime() + 1 })
	self.blinded[attacker] = true
end

-- удар всё-таки попал (True Strike не через состояние): урона нет, удар копится
function modifier_item_butterfly_flutter_aa:GetModifierIncomingDamage_Percentage(params)
	if not IsServer() or not self.hits then return 0 end
	if params.inflictor or params.damage_type ~= DAMAGE_TYPE_PHYSICAL then return 0 end
	if params.damage_category ~= nil and params.damage_category ~= DOTA_DAMAGE_CATEGORY_ATTACK then return 0 end
	local attacker = params.attacker
	if not attacker or attacker:IsNull() or attacker == self:GetParent() then return 0 end
	if attacker:GetTeamNumber() == self:GetParent():GetTeamNumber() then return 0 end

	table.insert(self.hits, { attacker = attacker })
	self:SetStackCount(#self.hits)
	return -100
end

function modifier_item_butterfly_flutter_aa:OnCreated()
	if not IsServer() then return end
	self.hits = {}
	self.lastPos = self:GetParent():GetAbsOrigin()
	-- длительность проигрыша запоминаем сразу: предмет могут выбросить/продать во время Flutter
	local ab = self:GetAbility()
	self.replayDuration = (ab and not ab:IsNull()) and ab:GetSpecialValueFor("replay_duration") or 2
	-- при проигрыше атак уклоняемся только уклонением самой Butterfly, не общим уклонением героя
	self.evasion = (ab and not ab:IsNull()) and ab:GetSpecialValueFor("bonus_evasion") or 0
	self:StartIntervalThink(0.1)
end

function modifier_item_butterfly_flutter_aa:OnIntervalThink()
	local pos = self:GetParent():GetAbsOrigin()
	if (pos - self.lastPos):Length2D() > TELEPORT_JUMP then
		self.hits = {}
		self.burned = true
		self:Destroy()
		return
	end
	self.lastPos = pos
end

function modifier_item_butterfly_flutter_aa:OnDestroy()
	if not IsServer() then return end
	local parent = self:GetParent()

	-- атакующим возвращаем True Strike: повторные удары - обычные атаки
	for attacker in pairs(self.blinded or {}) do
		if not attacker:IsNull() then attacker:RemoveModifierByNameAndCaster("modifier_item_butterfly_no_truestrike_aa", parent) end
	end
	self.blinded = nil
	if self.burned or not parent:IsAlive() or #self.hits == 0 then return end

	local ab = self:GetAbility()
	if ab and ab:IsNull() then ab = nil end
	local dur = self.replayDuration or 2
	local replay = parent:AddNewModifier(parent, ab, "modifier_item_butterfly_replay_aa", { duration = dur + 0.1 })
	if replay then replay.evasion = self.evasion or 0; replay:Start(self.hits, dur) end
end

modifier_item_butterfly_replay_aa = class({
	-- снятие уклонения с владельца (Bloodthorn и т.п.) на повторные удары не действует
	GetPriority = function(self) return MODIFIER_PRIORITY_SUPER_ULTRA end,
	CheckState = function(self) return { [MODIFIER_STATE_EVADE_DISABLED] = false } end,
	IsHidden = function(self) return false end,
	IsPurgable = function(self) return false end,
	IsDebuff = function(self) return true end,
	RemoveOnDeath = function(self) return true end,
	GetTexture = function(self) return self:GetAbility() and self:GetAbility():GetAbilityTextureName() or "item_butterfly" end,
})

function modifier_item_butterfly_replay_aa:Start(hits, duration)
	self.hits = hits
	self.index = 1
	self.lastPos = self:GetParent():GetAbsOrigin()
	self:SetStackCount(#hits)
	self:StartIntervalThink(math.max(duration / #hits, FrameTime()))
end

function modifier_item_butterfly_replay_aa:OnIntervalThink()
	local parent = self:GetParent()
	local pos = parent:GetAbsOrigin()
	if not parent:IsAlive() or (pos - self.lastPos):Length2D() > TELEPORT_JUMP then
		self:Destroy()
		return
	end
	self.lastPos = pos

	local hit = self.hits[self.index]
	self.index = self.index + 1
	if not hit then self:Destroy() return end

	self:SetStackCount(#self.hits - self.index + 1)

	-- проигрываем не урон, а сам удар: полноценная атака того, кто бил (крит, баш, молнии
	-- Mjollnir и прочие эффекты при попадании срабатывают). Уклонение и True Strike - как у
	-- обычной атаки, но True Strike атакующего не учитывается: на время удара он выключен
	-- (удар мгновенный, без снаряда). Мёртвый или исчезнувший атакующий удар не наносит.
	local attacker = hit.attacker
	if attacker and not attacker:IsNull() and attacker:IsAlive() then
		local noTs = attacker:AddNewModifier(parent, self:GetAbility(), "modifier_item_butterfly_no_truestrike_aa", { duration = 0.1 })
		attacker:PerformAttack(parent, true, true, true, true, false, false, false)
		if noTs and not noTs:IsNull() then noTs:Destroy() end
	end

	if self.index > #self.hits then self:Destroy() end
end

-- True Strike выключен у атакующего, пока он бьёт владельца Flutter (вешает/снимает
-- modifier_item_butterfly_flutter_aa:OnAttackStart) и на время повторного удара.
modifier_item_butterfly_no_truestrike_aa = class({
	IsHidden = function(self) return true end,
	IsPurgable = function(self) return false end,
	IsDebuff = function(self) return true end,
	RemoveOnDeath = function(self) return true end,
	GetAttributes = function(self) return MODIFIER_ATTRIBUTE_MULTIPLE end,
	GetPriority = function(self) return MODIFIER_PRIORITY_SUPER_ULTRA end,
})

-- Висит на атакующем, только пока он бьёт владельца Flutter (или на время повторного
-- удара) - поэтому без условий. Перебивает True Strike любого источника (приоритет).
function modifier_item_butterfly_no_truestrike_aa:CheckState()
	return { [MODIFIER_STATE_CANNOT_MISS] = false }
end
