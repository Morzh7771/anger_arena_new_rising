PercentDamage = PercentDamage or class({})

function PercentDamage:_init()
	_G.skill_callback = {}
	-- PercentDamage:ListenAbilityCallback("item_radiance", 						Radiance ) -- теперь modifier_aa_stat_scaling
	-- PercentDamage:ListenAbilityCallback("item_radiance_2", 						Radiance ) -- теперь modifier_aa_stat_scaling
	-- PercentDamage:ListenAbilityCallback("item_radiance_3", 						Radiance ) -- теперь modifier_aa_stat_scaling
	-- PercentDamage:ListenAbilityCallback("pudge_rot", 							PudgeRot) -- теперь modifier_aa_stat_scaling
	PercentDamage:ListenAbilityCallback("bane_brain_sap",						BaneBrainSap)
	-- PercentDamage:ListenAbilityCallback("pugna_life_drain", LifeDrain ) -- теперь modifier_aa_stat_scaling
	-- PercentDamage:ListenAbilityCallback("axe_counter_helix",						axe_counter_helix ) -- теперь modifier_aa_stat_scaling
	-- PercentDamage:ListenAbilityCallback("axe_battle_hunger",						axe_battle_hunger ) -- теперь modifier_aa_stat_scaling
	-- PercentDamage:ListenAbilityCallback("snapfire_scatterblast",						snapfire_scatterblast ) -- теперь modifier_aa_stat_scaling
	-- PercentDamage:ListenAbilityCallback("axe_culling_blade",						axe_culling_blade ) -- теперь modifier_aa_stat_scaling
	PercentDamage:ListenAbilityCallback("lion_mana_drain",						lion_mana_drain )
	PercentDamage:ListenAbilityCallback("beastmaster_drums_of_slom",						beastmaster_drums_of_slom )
	PercentDamage:ListenAbilityCallback("ancient_apparition_death_rime",						ancient_apparition_death_rime )
	-- PercentDamage:ListenAbilityCallback("shadow_shaman_shackles", shadow_shaman_shackles ) -- теперь modifier_aa_stat_scaling, хил ванильный от урона
	-- PercentDamage:ListenAbilityCallback("oracle_purifying_flames",					oracle_purifying_flames ) -- теперь modifier_aa_stat_scaling
	-- Ethereal Blade: урон от суммы атрибутов ЦЕЛИ, а не кастера (движковый множитель в KV = 0)
	PercentDamage:ListenAbilityCallback("item_ethereal_blade",					EtherealBlast )
	PercentDamage:ListenAbilityCallback("item_ethereal_blade_2",				EtherealBlast )
	PercentDamage:ListenAbilityCallback("item_ethereal_blade_3",				EtherealBlast )


	local MagicalDamageFromStr = {
		-- перенесены из урона от всех атрибутов
		-- "dragon_knight_breathe_fire", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "dragon_knight_fireball", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "dragon_knight_dragon_tail", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "night_stalker_void", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "night_stalker_crippling_fear", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "ogre_magi_fireblast", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "ogre_magi_unrefined_fireblast", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "ogre_magi_ignite", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "omniknight_purification", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "pudge_meat_hook", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "sandking_epicenter", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "dark_seer_ion_shell", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "sandking_sand_storm", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "rattletrap_battery_assault", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "rattletrap_rocket_flare", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "rattletrap_hookshot", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "bristleback_quill_spray", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "centaur_hoof_stomp", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "undying_decay", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "earthshaker_fissure", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "earthshaker_aftershock", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "earthshaker_echo_slam", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "tiny_avalanche", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "tiny_toss", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "treant_overgrowth", -- урон от стата внутри скилла: modifier_aa_stat_scaling 
		-- "kunkka_ghostship", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "tusk_ice_shards", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "tusk_snowball", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "earth_spirit_boulder_smash", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "earth_spirit_geomagnetic_grip", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "earth_spirit_petrify", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "earth_spirit_magnetize", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		"spirit_breaker_greater_bash",
		-- "spirit_breaker_nether_strike", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "legion_commander_overwhelming_odds", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "mars_spear", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "primal_beast_uproar", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "kunkka_torrent", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "satan_breath", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "doom_bringer_scorched_earth", -- урон от стата внутри скилла: modifier_aa_stat_scaling	-- 2026-11-24: Дум снова силовик, x3
		-- "primal_beast_rock_throw", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "primal_beast_pulverize", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "primal_beast_onslaught", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "slardar_slithereen_crush", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "tidehunter_ravage", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "tidehunter_gush", -- урон от стата внутри скилла: modifier_aa_stat_scaling
	}
	local MagicalDamageFromAgi = {
		-- "ursa_earthshock", -- урон от стата внутри скилла: modifier_aa_stat_scaling	-- 2026-11-22: фарм
		-- перенесены из урона от всех атрибутов
		-- "mirana_arrow", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "mirana_starfall", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "razor_plasma_field", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		"razor_unstable_current",
		-- "razor_eye_of_the_storm", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "luna_lucent_beam", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "slark_dark_pact", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "naga_siren_rip_tide", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "naga_siren_deluge", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "gyrocopter_rocket_barrage", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "sniper_shrapnel", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "sniper_assassinate", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "faceless_void_time_lock", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "phantom_lancer_spirit_lance", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "ember_spirit_searing_chains", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "ember_spirit_flame_guard", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "nevermore_shadowraze1", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "nevermore_shadowraze2", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "nevermore_shadowraze3", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "juggernaut_blade_fury", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		"spectre_desolate",
		-- "spectre_spectral_dagger", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "sniper_assassinate", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		"broodmother_silken_bola",
		-- "nevermore_requiem", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "bloodseeker_blood_bath", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "riki_blink_strike", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "hoodwink_bushwhack", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "hoodwink_sharpshooter", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "gyrocopter_call_down", -- урон от стата внутри скилла: modifier_aa_stat_scaling	-- 1.11f: damage_pct был задан, но не подключён
		-- "meepo_poof", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		"meepo_ransack",
		-- "monkey_king_primal_spring", -- урон от стата внутри скилла: modifier_aa_stat_scaling
	}
	local MagicalDamageFromInt = {
		-- перенесены из урона от всех атрибутов / добавлены
		-- "lina_dragon_slave", -- урон от инты внутри скилла: modifier_aa_stat_scaling
		-- "lina_light_strike_array", -- урон от инты внутри скилла: modifier_aa_stat_scaling
		-- "lina_laguna_blade", -- урон от инты внутри скилла: modifier_aa_stat_scaling
		-- "bane_enfeeble", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "bane_brain_sap", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "bane_fiends_grip", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "dark_willow_bramble_maze", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "dark_willow_shadow_realm", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "dark_willow_bedlam", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "lich_chain_frost", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "lion_finger_of_death", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "lion_impale", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "necrolyte_death_pulse", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "nyx_assassin_impale", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "nyx_assassin_vendetta", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "oracle_fortunes_end", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "oracle_purifying_flames", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "oracle_rain_of_destiny", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "pugna_nether_blast", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "queenofpain_shadow_strike", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "queenofpain_scream_of_pain", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "queenofpain_sonic_wave", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "crystal_maiden_crystal_nova", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "crystal_maiden_frostbite", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "crystal_maiden_freezing_field", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "venomancer_venomous_gale", -- урон от инты внутри скилла: modifier_aa_stat_scaling
		-- "venomancer_poison_sting", -- урон от инты внутри скилла: modifier_aa_stat_scaling
		-- "venomancer_latent_poison", -- урон от инты внутри скилла: modifier_aa_stat_scaling
		-- "shadow_demon_demonic_purge", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "shadow_demon_shadow_poison", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "keeper_of_the_light_illuminate", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "keeper_of_the_light_spirit_form_illuminate", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "puck_illusory_orb", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "puck_waning_rift", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "puck_dream_coil", -- урон от стата внутри скилла: modifier_aa_stat_scaling	-- 1.11f: damage_pct был задан, но не подключён
		-- "techies_sticky_bomb", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "invoker_sun_strike", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "invoker_chaos_meteor", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "invoker_cold_snap", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "invoker_tornado", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "invoker_emp", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "invoker_ice_wall", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "invoker_deafening_blast", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "shadow_shaman_ether_shock", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "zuus_heavenly_jump", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "zuus_lightning_bolt", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		"witch_doctor_voodoo_restoration",
		-- "storm_spirit_overload", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "storm_spirit_static_remnant", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "leshrac_split_earth", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "leshrac_diabolic_edict", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "leshrac_lightning_storm", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "leshrac_pulse_nova", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "jakiro_liquid_fire", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "jakiro_dual_breath", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "jakiro_macropyre", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "grimstroke_ink_creature", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "grimstroke_spirit_walk", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "grimstroke_dark_artistry", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "disruptor_thunder_strike", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "disruptor_static_storm", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "skywrath_mage_concussive_shot", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "skywrath_mage_mystic_flare", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		"enchantress_enchant",
		"witch_doctor_maledict",
		-- "lich_frost_nova", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "silencer_last_word", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "silencer_curse_of_the_silent", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "rubick_fade_bolt", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		"ringmaster_impalement",
		-- "ringmaster_tame_the_beasts", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "ringmaster_wheel", -- урон от стата внутри скилла: modifier_aa_stat_scaling
	}
	--"ancient_apparition_chilling_touch",
	--"ancient_apparition_ice_vortex",
	--"ancient_apparition_cold_feet",

	local MagicalDamageFromAll = {
		-- универсалы: урон от суммы атрибутов
		-- "enigma_malefice", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "enigma_black_hole", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		"pangolier_swashbuckle",
		-- "pangolier_gyroshell", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "batrider_flamebreak", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "batrider_firefly", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "muerta_dead_shot", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "vengefulspirit_magic_missile", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "void_spirit_dissimilate", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "void_spirit_resonant_pulse", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "snapfire_scatterblast", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "snapfire_mortimer_kisses", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "snapfire_firesnap_cookie", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "windrunner_powershot", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "bounty_hunter_shuriken_toss", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "viper_viper_strike", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "viper_corrosive_skin", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "viper_nethertoxin", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "viper_poison_attack", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "death_prophet_carrion_swarm", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "death_prophet_exorcism", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "shredder_flamethrower", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "shredder_whirling_death", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "shredder_timber_chain", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "shredder_chakram", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		"shredder_chakram_2",
		-- "shredder_twisted_chakram", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "beastmaster_primal_roar", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "brewmaster_cinder_brew", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "brewmaster_thunder_clap", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "furion_sprout", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "furion_wrath_of_nature", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "magnataur_shockwave", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "abaddon_frostmourne", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		-- "wisp_spirits", -- урон от стата внутри скилла: modifier_aa_stat_scaling
		
	}

	-- урон от максимального здоровья кастера, ключ max_health_damage_pct
	-- Феникс считает % от своего макс. здоровья сам, внутри тиков (heroes/phoenix/*_aa.lua)
	local MagicalDamageFromMaxHealth = {
	}

	for _, skillname in pairs(MagicalDamageFromStr) do 
		PercentDamage:ListenAbilityCallback(skillname, DamageFromStr)
	end 
	
	for _, skillname in pairs(MagicalDamageFromAgi) do 
		PercentDamage:ListenAbilityCallback(skillname, DamageFromAgi)
	end 

	for _, skillname in pairs(MagicalDamageFromInt) do 
		PercentDamage:ListenAbilityCallback(skillname, DamageFromInt)
	end 

	for _, skillname in pairs(MagicalDamageFromAll) do 
		PercentDamage:ListenAbilityCallback(skillname, DamageFromAll)
	end

	for _, skillname in pairs(MagicalDamageFromMaxHealth) do 
		PercentDamage:ListenAbilityCallback(skillname, DamageFromMaxHealth)
	end  
end	

function shadow_shaman_shackles( keys )
	local ability 			= keys.ability
	local caster 			= keys.caster
	local target 			= keys.target
	local damage 			= keys.damage

	local percent_damage 	= ability:GetSpecialValueFor("damage_pct") / 100

	Util:DealPercentDamage(target, caster, DAMAGE_TYPE_MAGICAL, caster:GetIntellect(false) * percent_damage, 0)

	local heal = caster:GetIntellect(false) * percent_damage

	caster:Heal(heal, caster)
end

function oracle_purifying_flames( keys )
	local ability 			= keys.ability
	local caster 			= keys.caster
	local target 			= keys.target
	local damage 			= keys.damage

	local percent_damage 	= ability:GetSpecialValueFor("damage_pct") / 100
	if caster:GetTeamNumber() == target:GetTeamNumber() then return end
	Util:DealPercentDamage(target, caster, DAMAGE_TYPE_MAGICAL, caster:GetIntellect(false) * percent_damage, 0)

end



function LifeDrain( keys )
	local ability 			= keys.ability
	local caster 			= keys.caster
	local target 			= keys.target
	local damage 			= keys.damage
	if not ability then print("Pugna 4 skill nil ability for percent damage"); return end
	
	local percent_damage 	= ability:GetSpecialValueFor("damage_pct") / 100
	
	if target:IsMagicImmune() then return end 
	
	Util:DealPercentDamageOfMaxHealth(target, caster, DAMAGE_TYPE_MAGICAL, caster:GetIntellect(false) * percent_damage, 0)

	local heal = caster:GetIntellect(false) * percent_damage
	
	caster:Heal(heal, caster) 
end
function ancient_apparition_death_rime( keys )
	local ability 			= keys.ability
	local caster 			= keys.caster
	local target 			= keys.target
	local damage 			= keys.damage

	local percent_damage = ability:GetSpecialValueFor("damage_pct") / 100 * target:FindModifierByName("modifier_ancient_apparition_death_rime"):GetStackCount()
	if target:IsMagicImmune() then return end 

	Util:DealPercentDamage(target, caster, DAMAGE_TYPE_MAGICAL, caster:GetIntellect(false) * percent_damage, 0)

	--local modifier_count = target:GetModifierCount()
	--for i = 0, modifier_count - 1 do
        --local modifier_name = target:GetModifierNameByIndex(i)
        --print("Modifier " .. i .. ": " .. modifier_name)
    --end 

  
end
function beastmaster_drums_of_slom( keys )
	local ability 			= keys.ability
	local caster 			= keys.caster
	local target 			= keys.target
	local damage 			= keys.damage
	
	local percent_damage = ability:GetSpecialValueFor("damage_pct") / 100
	
	if target:IsMagicImmune() then return end 

	Util:DealPercentDamage(target, caster, DAMAGE_TYPE_MAGICAL,(caster:GetStrength()+caster:GetAgility()+caster:GetIntellect(false)) * percent_damage, 0)

	local heal = (caster:GetStrength()+caster:GetAgility()+caster:GetIntellect(false)) * percent_damage * (ability:GetSpecialValueFor("heal_pct")/100)

	SendOverheadEventMessage(caster, OVERHEAD_ALERT_HEAL , caster, heal,nil)
	caster:Heal(heal, caster) 
end
function lion_mana_drain( keys )
	local ability 			= keys.ability
	local caster 			= keys.caster
	local target 			= keys.target
	local damage 			= keys.damage

	if target:IsMagicImmune() then return end 
	
	local percent_damage = ability:GetSpecialValueFor("mana_damage_pct")/100
	return (percent_damage * caster:GetMana()/7.5)
end
function axe_counter_helix(keys)
	local ability 			= keys.ability
	local caster 			= keys.caster
	local target 			= keys.target
	local damage 			= keys.damage

	if not ability then return end
	
	local percent_damage = ability:GetSpecialValueFor("damage_pct")
	return (percent_damage * caster:GetPhysicalArmorValue(false))
end
function axe_battle_hunger(keys)
	local ability 			= keys.ability
	local caster 			= keys.caster

	if not ability then return end

	local percent_damage = ability:GetSpecialValueFor("damage_pct")
	return (percent_damage * caster:GetPhysicalArmorValue(false))
end
function axe_culling_blade(keys)
	local ability 			= keys.ability
	local caster 			= keys.caster
	local target 			= keys.target
	local damage 			= keys.damage

	if not ability then return end
	
	local percent_damage = ability:GetSpecialValueFor("damage_pct")
	return (percent_damage * caster:GetPhysicalArmorValue(false))
end
function EtherealBlast(keys)
	local ability = keys.ability
	local target = keys.target

	if not ability or not target or not target:IsHero() then return end

	local mult = ability:GetSpecialValueFor("victim_stat_multiplier")

	return mult * (target:GetStrength() + target:GetAgility() + target:GetIntellect(false))
end

function DamageFromAll(keys)
	local ability 			= keys.ability
	local caster 			= keys.caster
	local target 			= keys.target
	local damage 			= keys.damage

	if not ability then return end
	
	local percent_damage = ability:GetSpecialValueFor("damage_pct") / 100
	
	return (percent_damage * caster:GetAgility()) + (percent_damage * caster:GetStrength()) + (percent_damage * caster:GetIntellect(false))
end
function DamageFromAgi(keys)
	local ability 			= keys.ability
	local caster 			= keys.caster
	local target 			= keys.target
	local damage 			= keys.damage

	if not ability then return end
	-- сплеш Desolate уже несёт долю урона от ловкости
	if ability._aa_no_attr_bonus then return end
	
	local percent_damage = ability:GetSpecialValueFor("damage_pct") / 100
	return percent_damage * caster:GetAgility()
end

function DamageFromStr(keys)
	local ability 			= keys.ability
	local caster 			= keys.caster
	local target 			= keys.target
	local damage 			= keys.damage

	if not ability then return end
	
	local percent_damage = ability:GetSpecialValueFor("damage_pct") / 100
	
	return percent_damage * caster:GetStrength()
end 

function DamageFromMaxHealth(keys)
	local ability 			= keys.ability
	local caster 			= keys.caster

	if not ability then return end

	local percent_damage = ability:GetSpecialValueFor("max_health_damage_pct") / 100

	return percent_damage * caster:GetMaxHealth()
end

function DamageFromInt(keys)
	local ability 			= keys.ability
	local caster 			= keys.caster
	local target 			= keys.target
	local damage 			= keys.damage

	if not ability then return end
	
	local percent_damage = ability:GetSpecialValueFor("damage_pct") / 100
	
	return percent_damage * caster:GetIntellect(false)
end 

function Radiance( keys )
	local ability 			= keys.ability
	local caster 			= keys.caster
	local target 			= keys.target
	local damage 			= keys.damage

	if not ability then 
		print("null ability for radiance ")
		return 
	end
	
	local pct 				= ability:GetSpecialValueFor("aura_damage_stats")

	if not ability or not caster or not target or not damage or not pct then return end

	if not caster:IsRealHero() and not caster:IsIllusion() then
		caster = caster:GetPlayerOwner()
		if not IsValidEntity(caster) then return end
		caster = caster:GetAssignedHero()
	end

	-- урон от статов - от лица divine_intervention (keys.inflictor), как у остальных колбэков:
	-- на сайт уходит "<radiance>#bonus" отдельно от самой Radiance (AA_DamageKey в addon_game_mode.lua)
	if _G.AA_DMG_LAST and keys.skill_name then
		_G.AA_DMG_LAST[caster:entindex() .. ":" .. target:entindex()] = keys.skill_name
	end

	Util:DealDamageFromAll(target, caster, keys.inflictor, DAMAGE_TYPE_MAGICAL, pct * 100)
end

function PercentDamage:ListenAbilityCallback(ability_name, func) -- return callback id
	if type(ability_name) ~= "string" or type(func) ~= "function" then 
		print("Failure to attach function! skill name or function have wrong type.")
		print("Ability Name = ", ability_name)
		return
	end
	_G.skill_callback[ability_name] = _G.skill_callback[ability_name] or {}

	table.insert(_G.skill_callback[ability_name], func)

	return #_G.skill_callback[ability_name];
end

function BaneBrainSap( keys )
	local caster 			= keys.caster
	local target 			= keys.target
	local damage 			= keys.damage
	local ability 			= keys.ability
	local multipler 		= (ability:GetSpecialValueFor("heal_int_pct") or 0) /100

	local int = caster:GetIntellect(false) * multipler
	caster:Heal(int, ability)
end
function PudgeRot(keys)
	local ability 			= keys.ability
	local caster 			= keys.caster
	local target 			= keys.target
	local damage 			= keys.damage

	if not ability then return end

	local percent_damage 	= ability:GetSpecialValueFor("damage_pct") / 100
	
	local damage = percent_damage * caster:GetPrimaryStatValue() 

	-- Rot бьёт и по самому Пуджу: урон от силы по себе оставляем, но убивать он не должен.
	-- Одного NON_LETHAL мало, поэтому ещё и режем урон так, чтобы всегда оставалось минимум 1 HP.
	if caster == target then
		local max_self_damage = caster:GetHealth() - 1

		if max_self_damage <= 0 then return end
		if damage > max_self_damage then damage = max_self_damage end
	end

	ApplyDamage({ 	victim = target,
					attacker = caster,
					damage = damage,
					damage_type = ability:GetAbilityDamageType(),
					damage_flags = DOTA_DAMAGE_FLAG_NON_LETHAL,
					ability = keys.inflictor
				})


end
function snapfire_scatterblast(keys)
	local ability 			= keys.ability
	local caster 			= keys.caster
	local target 			= keys.target
	local damage 			= keys.damage

	if not ability then return end
	
	local percent_damage = ability:GetSpecialValueFor("damage_pct_stat") / 100
	
	return (percent_damage * caster:GetAgility()) + (percent_damage * caster:GetStrength()) + (percent_damage * caster:GetIntellect(false))
end
PercentDamage:_init();

