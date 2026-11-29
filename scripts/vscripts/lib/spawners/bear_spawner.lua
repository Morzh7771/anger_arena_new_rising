if not IsServer() then return end
require('lib/base_lua_helpers')
LinkLuaModifier("modifier_stuck_count", 'lib/spawners/modifier_stuck_count', LUA_MODIFIER_MOTION_NONE)
BearSpawner = BearSpawner or class({})
local spawner_name = 'target_mark_spawner_jungle_type0'
local CREEP_RANDOM_OFFSET = 50
local death = 1
local BearRespawnTime = 1.3
-- награда Не-Медведя от счётчика death (см. ReSpawnBear)
local BEAR_GOLD_PER_DEATH = 1.0
local BEAR_GOLD_CAP = 600
local BEAR_XP_PER_DEATH = 3.5
local BEAR_XP_CAP = 2500
function emptyFunc(...)
end 

function BearSpawner:Init()
	self.onDeathCallbacks = {}
    
end 
function BearSpawner:GetSpawner()
    local entity = Entities:FindByName( nil, spawner_name )
    if not entity then 
        print( "Failed to parse point, there is not point on map, point =", spawner_name )
    else 
        local spawner_info = { 	name = spawner_name, 
                                pos = entity:GetAbsOrigin(),
                                direction = entity:GetForwardVector(),
                                spawner_type = 'bear' }
        return spawner_info
    end
    return nil
end
function BearSpawner:SpawnBear()
    local spawner = BearSpawner:GetSpawner()
    if spawner == nil then
        print('error404notfound')
    end
    for i=1,3 do
        local offset = RandomVector( CREEP_RANDOM_OFFSET )
        local spawner_pos = spawner.pos + offset
        local creep = CreateUnitByName("npc_aa_creep_centaur_big", spawner_pos, true, nil, nil, DOTA_TEAM_NEUTRALS)
        creep:AddNewModifier(creep, nil,'modifier_stuck_count', {duration = -1} ):SetStackCount(death)
        BearSpawner:TagForTelemetry(creep)
    end
end
function BearSpawner:ReSpawnBear()
    local spawner = BearSpawner:GetSpawner()
    if spawner == nil then
        print('error404notfound')
    end
    local offset = RandomVector( CREEP_RANDOM_OFFSET )
    local spawner_pos = spawner.pos + offset
    local creep = CreateUnitByName("npc_aa_creep_centaur_big", spawner_pos, true, nil, nil, DOTA_TEAM_NEUTRALS)
    creep:AddNewModifier(creep, nil,'modifier_stuck_count', {duration = -1} ):SetStackCount(death)
    if death < math.floor(GameRules:GetDOTATime( false, false ) / 60 * 18) then
        death = death + 1
    end
    -- Награда растёт линейно от счётчика и упирается в потолок (2026-11-29). Раньше было
    -- 10 + 0.007 * death^2: к 50-й минуте медведь давал ~5500 золота, мид приносил в ~10 раз
    -- больше лесного фарма. Потолок: мид примерно в 1.7 раза богаче леса на 100-м уровне.
    creep:SetDeathXP( math.min(BEAR_XP_CAP, 10 + BEAR_XP_PER_DEATH * death) )
	creep:SetMaximumGoldBounty( math.min(BEAR_GOLD_CAP, 10 + BEAR_GOLD_PER_DEATH * death) )
	creep:SetMinimumGoldBounty( math.min(BEAR_GOLD_CAP, 10 + BEAR_GOLD_PER_DEATH * death) * 0.94 )

	creep:SetBaseMaxHealth( creep:GetMaxHealth() + death * 35 )
	creep:SetMaxHealth( creep:GetMaxHealth() + death * 35 )

	creep:SetPhysicalArmorBaseValue( death * 0.1 )
	creep:SetBaseDamageMin( death * 2.5 )
	creep:SetBaseDamageMax( death * 3 )

	creep:SetHealth( creep:GetMaxHealth() )
	BearSpawner:TagForTelemetry(creep)
end

-- "Не-Медведи" на миде в телеметрии лагерей (lib/match_telemetry.lua: camp_gold, creep_kill) идут как кемп "bear" (юнит npc_aa_creep_centaur_big, в игре "It's not a Bear");
-- уровень кемпа - счётчик death, от него растут баунти и статы
function BearSpawner:TagForTelemetry(creep)
	creep._aa_camp = 'bear'
	creep._aa_camp_level = death
	creep._aa_spawned_at = GameRules:GetGameTime()
end
function BearSpawner:InitDeath()
    Timers:CreateTimer(BearRespawnTime+0.00075*death, function()
        BearSpawner:ReSpawnBear()
    end)
end

function BearSpawner:SetDeath(count)
    death = count
end

