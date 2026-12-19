-- Урон от статов внутри скилла (modifiers/modifier_aa_stat_scaling.lua): скилл -> стат, ключи урона
-- и ключ для aa_base_damage. Процент: true - ключ damage_pct в KV скилла, строка - свой ключ процента.
AA_STAT_SCALING = {
	lina_dragon_slave        = { stat = "int", base = "dragon_slave_damage",       keys = { dragon_slave_damage = true } },
	lina_light_strike_array  = { stat = "int", base = "light_strike_array_damage", keys = { light_strike_array_damage = true } },
	lina_laguna_blade        = { stat = "int", base = "damage",                    keys = { damage = true } },
	venomancer_venomous_gale = { stat = "int", base = "strike_damage",             keys = { strike_damage = "strike_int_pct", tick_damage = "tick_int_pct" } },
	venomancer_poison_sting  = { stat = "int", base = "damage",                    keys = { damage = true } },	-- в секунду
	venomancer_latent_poison = { stat = "int", base = "duration_damage",           keys = { duration_damage = true, explosion_damage = true } },
}

-- mult: множитель к проценту. Axe: damage_pct = урон за 1 брони -> mult 100.
-- Radiance: aura_damage_stats долей (0.1 = 10%) -> mult 100.
AA_STAT_SCALING.axe_counter_helix  = { stat = "armor", base = "damage", mult = 100, keys = { damage = true } }
AA_STAT_SCALING.axe_counter_helix_aa = AA_STAT_SCALING.axe_counter_helix -- Lua-версия (2026-12-16)
AA_STAT_SCALING.axe_battle_hunger  = { stat = "armor", base = "damage_per_second", mult = 100, keys = { damage_per_second = true } }	-- в секунду
AA_STAT_SCALING.axe_culling_blade  = { stat = "armor", base = "damage", mult = 100, keys = { damage = true } }
-- Rot: урон в секунду от силы; по самому Пуджу бонус не убивает (фильтр урона, addon_game_mode.lua)
AA_STAT_SCALING.pudge_rot          = { stat = "str", base = "rot_damage", keys = { rot_damage = true } }
AA_STAT_SCALING.item_radiance      = { stat = "all", base = "aura_damage", mult = 100, keys = { aura_damage = "aura_damage_stats" } }
AA_STAT_SCALING.item_radiance_2    = AA_STAT_SCALING.item_radiance
AA_STAT_SCALING.item_radiance_3    = AA_STAT_SCALING.item_radiance
-- Charon Overload: урон = damage_constant + damage_for_mana_pct% макс. маны; строка "УРОН:" в тултипе - итог
AA_STAT_SCALING.charon_overload    = { stat = "max_mana", base = "damage_constant", keys = { damage_constant = "damage_for_mana_pct" } }

-- перевод со старой схемы percent_damage.lua (разовый урон и урон за тик)
AA_STAT_SCALING.bloodseeker_blood_bath = { stat = "agi", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.faceless_void_time_lock = { stat = "agi", base = "bonus_damage", keys = { bonus_damage = true } }
AA_STAT_SCALING.gyrocopter_call_down = { stat = "agi", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.hoodwink_bushwhack = { stat = "agi", base = "total_damage", keys = { total_damage = true } }
AA_STAT_SCALING.hoodwink_sharpshooter = { stat = "agi", base = "max_damage", keys = { max_damage = true } }
AA_STAT_SCALING.monkey_king_primal_spring = { stat = "agi", base = "impact_damage", keys = { impact_damage = true } }
AA_STAT_SCALING.naga_siren_rip_tide = { stat = "agi", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.nevermore_shadowraze1 = { stat = "agi", base = "shadowraze_damage", keys = { shadowraze_damage = true } }
AA_STAT_SCALING.nevermore_shadowraze1_aa = AA_STAT_SCALING.nevermore_shadowraze1 -- Lua-версия (2026-12-19)
AA_STAT_SCALING.nevermore_shadowraze2 = { stat = "agi", base = "shadowraze_damage", keys = { shadowraze_damage = true } }
AA_STAT_SCALING.nevermore_shadowraze2_aa = AA_STAT_SCALING.nevermore_shadowraze2 -- Lua-версия (2026-12-19)
AA_STAT_SCALING.nevermore_shadowraze3 = { stat = "agi", base = "shadowraze_damage", keys = { shadowraze_damage = true } }
AA_STAT_SCALING.nevermore_shadowraze3_aa = AA_STAT_SCALING.nevermore_shadowraze3 -- Lua-версия (2026-12-19)
AA_STAT_SCALING.razor_eye_of_the_storm = { stat = "agi", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.razor_plasma_field = { stat = "agi", base = "damage_min", keys = { damage_min = true, damage_max = true } }
AA_STAT_SCALING.riki_blink_strike = { stat = "agi", base = "bonus_damage", keys = { bonus_damage = true } }
AA_STAT_SCALING.sniper_shrapnel = { stat = "agi", base = "shrapnel_damage", keys = { shrapnel_damage = true } }
AA_STAT_SCALING.spectre_spectral_dagger = { stat = "agi", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.beastmaster_primal_roar = { stat = "all", base = "damage", keys = { damage = true, side_damage = true } }
AA_STAT_SCALING.brewmaster_thunder_clap = { stat = "all", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.death_prophet_carrion_swarm = { stat = "all", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.death_prophet_exorcism = { stat = "all", base = "min_damage", keys = { min_damage = true, max_damage = true } }
AA_STAT_SCALING.enigma_malefice = { stat = "all", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.furion_sprout = { stat = "all", base = "sprout_damage", keys = { sprout_damage = true } }
AA_STAT_SCALING.furion_wrath_of_nature = { stat = "all", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.muerta_dead_shot = { stat = "all", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.shredder_timber_chain = { stat = "all", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.shredder_twisted_chakram = { stat = "all", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.snapfire_firesnap_cookie = { stat = "all", base = "impact_damage", keys = { impact_damage = true } }
AA_STAT_SCALING.windrunner_powershot = { stat = "all", base = "powershot_damage", keys = { powershot_damage = true } }
AA_STAT_SCALING.crystal_maiden_crystal_nova = { stat = "int", base = "nova_damage", keys = { nova_damage = true } }
AA_STAT_SCALING.crystal_maiden_freezing_field = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.dark_willow_bedlam = { stat = "int", base = "attack_damage", keys = { attack_damage = true } }
AA_STAT_SCALING.invoker_deafening_blast = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.jakiro_dual_breath = { stat = "int", base = "burn_damage", keys = { burn_damage = true } }
AA_STAT_SCALING.leshrac_diabolic_edict = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.leshrac_lightning_storm = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.leshrac_pulse_nova = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.lich_chain_frost = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.lion_finger_of_death = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.lion_impale = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.nyx_assassin_impale = { stat = "int", base = "impale_damage", keys = { impale_damage = true } }
AA_STAT_SCALING.oracle_fortunes_end = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.puck_dream_coil = { stat = "int", base = "coil_initial_damage", keys = { coil_initial_damage = true, coil_break_damage = true } }
AA_STAT_SCALING.puck_waning_rift = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.pugna_nether_blast = { stat = "int", base = "blast_damage", keys = { blast_damage = true } }
AA_STAT_SCALING.queenofpain_scream_of_pain = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.shadow_shaman_ether_shock = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.skywrath_mage_concussive_shot = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.skywrath_mage_mystic_flare = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.zuus_heavenly_jump = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.zuus_lightning_bolt = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.centaur_hoof_stomp = { stat = "str", base = "stomp_damage", keys = { stomp_damage = true } }
AA_STAT_SCALING.dragon_knight_dragon_tail = { stat = "str", base = "damage", keys = { damage = "aa_stat_pct" } }
AA_STAT_SCALING.earth_spirit_boulder_smash = { stat = "str", base = "rock_damage", keys = { rock_damage = true } }
AA_STAT_SCALING.earth_spirit_geomagnetic_grip = { stat = "str", base = "rock_damage", keys = { rock_damage = true } }
AA_STAT_SCALING.earth_spirit_petrify = { stat = "str", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.earthshaker_aftershock = { stat = "str", base = "aftershock_damage", keys = { aftershock_damage = true } }
AA_STAT_SCALING.earthshaker_echo_slam = { stat = "str", base = "echo_slam_initial_damage", keys = { echo_slam_initial_damage = true, echo_slam_echo_damage = true } }
AA_STAT_SCALING.legion_commander_overwhelming_odds = { stat = "str", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.primal_beast_onslaught = { stat = "str", base = "knockback_damage", keys = { knockback_damage = true } }
AA_STAT_SCALING.primal_beast_pulverize = { stat = "str", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.primal_beast_rock_throw = { stat = "str", base = "base_damage", keys = { base_damage = true } }
AA_STAT_SCALING.pudge_meat_hook = { stat = "str", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.rattletrap_battery_assault = { stat = "str", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.rattletrap_hookshot = { stat = "str", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.rattletrap_rocket_flare = { stat = "str", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.spirit_breaker_nether_strike = { stat = "str", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.tidehunter_gush = { stat = "str", base = "gush_damage", keys = { gush_damage = true } }
AA_STAT_SCALING.tiny_toss = { stat = "str", base = "toss_damage", keys = { toss_damage = true } }
AA_STAT_SCALING.tusk_snowball = { stat = "str", base = "snowball_damage", keys = { snowball_damage = true } }

-- перевод со старой схемы percent_damage.lua (разовый урон и урон за тик)
AA_STAT_SCALING.ember_spirit_flame_guard = { stat = "agi", base = "damage_per_second", keys = { damage_per_second = true, absorb_amount = "aa_heal_pct" } }
AA_STAT_SCALING.ember_spirit_searing_chains = { stat = "agi", base = "damage_per_second", keys = { damage_per_second = true } }
AA_STAT_SCALING.batrider_firefly = { stat = "all", base = "damage_per_second", keys = { damage_per_second = true } }
AA_STAT_SCALING.crystal_maiden_frostbite = { stat = "int", base = "damage_per_second", keys = { damage_per_second = true } }
AA_STAT_SCALING.dark_seer_ion_shell = { stat = "all", base = "damage_per_second", keys = { damage_per_second = true } }	-- в секунду
AA_STAT_SCALING.dark_seer_vacuum = { stat = "all", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.dragon_knight_fireball = { stat = "str", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.earth_spirit_magnetize = { stat = "str", base = "damage_per_second", keys = { damage_per_second = true } }
AA_STAT_SCALING.night_stalker_crippling_fear = { stat = "str", base = "dps", keys = { dps = true } }

-- перевод со старой схемы percent_damage.lua (разовый урон и урон за тик)
AA_STAT_SCALING.shredder_flamethrower = { stat = "all", base = "damage_per_second", keys = { damage_per_second = true } }
AA_STAT_SCALING.disruptor_static_storm = { stat = "int", base = "damage_max", keys = { damage_max = true } }
AA_STAT_SCALING.treant_overgrowth = { stat = "str", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.shredder_whirling_death = { stat = "all", base = "whirling_damage", keys = { whirling_damage = true } }
AA_STAT_SCALING.invoker_ice_wall = { stat = "int", base = "damage_per_second", keys = { damage_per_second = true } }
AA_STAT_SCALING.puck_illusory_orb = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.night_stalker_void = { stat = "str", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.tusk_ice_shards = { stat = "str", base = "shard_damage", keys = { shard_damage = true } }
AA_STAT_SCALING.mars_spear = { stat = "str", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.brewmaster_cinder_brew = { stat = "all", base = "total_ignite_damage", keys = { total_ignite_damage = true } }

-- перевод со старой схемы percent_damage.lua (разовый урон и урон за тик)
AA_STAT_SCALING.batrider_flamebreak = { stat = "all", base = "damage_impact", keys = { damage_impact = "aa_hit_pct", damage_per_second = "aa_dot_pct" } }
AA_STAT_SCALING.shredder_chakram = { stat = "all", base = "pass_damage", keys = { pass_damage = "aa_hit_pct", damage_per_second = "aa_dot_pct" } }
AA_STAT_SCALING.snapfire_mortimer_kisses = { stat = "all", base = "damage_per_impact", keys = { damage_per_impact = "aa_hit_pct", burn_damage = "aa_dot_pct" } }
AA_STAT_SCALING.grimstroke_ink_creature = { stat = "int", base = "pop_damage", keys = { pop_damage = "aa_hit_pct", damage_per_second = "aa_dot_pct" } }
AA_STAT_SCALING.grimstroke_spirit_walk = { stat = "int", base = "max_damage", keys = { max_damage = "aa_hit_pct", damage_per_tick = "aa_dot_pct" } }
AA_STAT_SCALING.invoker_chaos_meteor = { stat = "int", base = "main_damage", keys = { main_damage = "aa_hit_pct", burn_dps = "aa_dot_pct" } }

-- перевод со старой схемы percent_damage.lua (разовый урон и урон за тик)
AA_STAT_SCALING.abaddon_frostmourne = { stat = "all", base = "curse_dps", keys = { curse_dps = true } }
AA_STAT_SCALING.magnataur_shockwave = { stat = "all", base = "shock_damage", keys = { shock_damage = true } }
AA_STAT_SCALING.viper_corrosive_skin = { stat = "all", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.viper_nethertoxin = { stat = "all", base = "min_damage", keys = { min_damage = true, max_damage = true } }
AA_STAT_SCALING.viper_viper_strike = { stat = "all", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.lich_frost_nova = { stat = "int", base = "damage", keys = { damage = true, aoe_damage = true } }
AA_STAT_SCALING.silencer_last_word = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.storm_spirit_static_remnant = { stat = "int", base = "static_remnant_damage", keys = { static_remnant_damage = true } }
AA_STAT_SCALING.storm_spirit_overload = { stat = "int", base = "overload_damage", keys = { overload_damage = true } }
AA_STAT_SCALING.phantom_lancer_spirit_lance = { stat = "agi", base = "lance_damage", keys = { lance_damage = true } }
AA_STAT_SCALING.bounty_hunter_shuriken_toss = { stat = "all", base = "bonus_damage", keys = { bonus_damage = true } }
AA_STAT_SCALING.enigma_black_hole = { stat = "all", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.dark_willow_shadow_realm = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.jakiro_liquid_fire = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.dragon_knight_breathe_fire = { stat = "str", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.ogre_magi_fireblast = { stat = "str", base = "fireblast_damage", keys = { fireblast_damage = true } }
AA_STAT_SCALING.ogre_magi_ignite = { stat = "str", base = "burn_damage", keys = { burn_damage = true } }
AA_STAT_SCALING.sandking_epicenter = { stat = "str", base = "epicenter_damage", keys = { epicenter_damage = true } }
AA_STAT_SCALING.satan_breath = { stat = "str", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.undying_decay = { stat = "str", base = "decay_damage", keys = { decay_damage = true } }
AA_STAT_SCALING.nyx_assassin_vendetta = { stat = "int", base = "bonus_damage", keys = { bonus_damage = true } }
AA_STAT_SCALING.juggernaut_blade_fury = { stat = "agi", base = "blade_fury_damage", keys = { blade_fury_damage = true } }
AA_STAT_SCALING.luna_lucent_beam = { stat = "agi", base = "beam_damage", keys = { beam_damage = true } }
AA_STAT_SCALING.meepo_poof = { stat = "agi", base = "poof_damage", keys = { poof_damage = true } }
AA_STAT_SCALING.mirana_starfall = { stat = "agi", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.naga_siren_deluge = { stat = "agi", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.slark_dark_pact = { stat = "agi", base = "total_damage", keys = { total_damage = true } }
AA_STAT_SCALING.sniper_assassinate = { stat = "agi", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.vengefulspirit_magic_missile = { stat = "attack", base = "magic_missile_damage", keys = { magic_missile_damage = true } }
AA_STAT_SCALING.viper_poison_attack = { stat = "all", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.void_spirit_resonant_pulse = { stat = "all", base = "damage", keys = { damage = true, base_absorb_amount = true, absorb_per_hero_hit = true } }	-- щит тем же процентом
AA_STAT_SCALING.bane_brain_sap = { stat = "int", base = "brain_sap_damage", keys = { brain_sap_damage = true } }
AA_STAT_SCALING.bane_enfeeble = { stat = "int", base = "enfeeble_tick_damage", keys = { enfeeble_tick_damage = true } }
AA_STAT_SCALING.bane_fiends_grip = { stat = "int", base = "fiend_grip_damage", keys = { fiend_grip_damage = true } }
AA_STAT_SCALING.dark_willow_bramble_maze = { stat = "int", base = "damage_per_tick", keys = { damage_per_tick = true } }
AA_STAT_SCALING.grimstroke_dark_artistry = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.invoker_cold_snap = { stat = "int", base = "freeze_damage", keys = { freeze_damage = true, freeze_heal = true } }
AA_STAT_SCALING.invoker_sun_strike = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.jakiro_macropyre = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.keeper_of_the_light_illuminate = { stat = "int", base = "total_damage", keys = { total_damage = true } }
AA_STAT_SCALING.keeper_of_the_light_spirit_form_illuminate = { stat = "int", base = "total_damage", keys = { total_damage = true } }
AA_STAT_SCALING.oracle_rain_of_destiny = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.queenofpain_sonic_wave = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.ringmaster_tame_the_beasts = { stat = "int", base = "damage_min", keys = { damage_min = true, damage_max = true } }
AA_STAT_SCALING.rubick_fade_bolt = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.shadow_demon_demonic_purge = { stat = "int", base = "purge_damage", keys = { purge_damage = true } }
AA_STAT_SCALING.techies_sticky_bomb = { stat = "int", base = "damage", keys = { damage = true } }
AA_STAT_SCALING.bristleback_quill_spray = { stat = "str", base = "quill_base_damage", keys = { quill_base_damage = true, quill_stack_damage = true } }
AA_STAT_SCALING.doom_bringer_scorched_earth = { stat = "str", base = "damage_per_second", keys = { damage_per_second = true } }
AA_STAT_SCALING.earthshaker_fissure = { stat = "str", base = "fissure_damage", keys = { fissure_damage = true } }
AA_STAT_SCALING.kunkka_torrent = { stat = "str", base = "torrent_damage", keys = { torrent_damage = true } }
AA_STAT_SCALING.sandking_sand_storm = { stat = "str", base = "sand_storm_damage", keys = { sand_storm_damage = true } }
AA_STAT_SCALING.tiny_avalanche = { stat = "str", base = "avalanche_damage", keys = { avalanche_damage = true } }
AA_STAT_SCALING.oracle_purifying_flames = { stat = "int", base = "damage", keys = { damage = true, heal_per_second = "aa_heal_pct" } }	-- лечение: тот же % на весь хил, размазан на duration

-- перевод со старой схемы percent_damage.lua (разовый урон и урон за тик)
AA_STAT_SCALING.invoker_tornado = { stat = "int", base = "base_damage", keys = { base_damage = "aa_hit_pct", twister_damage = "aa_dot_pct" } }
AA_STAT_SCALING.queenofpain_shadow_strike = { stat = "int", base = "strike_damage", keys = { strike_damage = "aa_hit_pct", duration_damage = "aa_dot_pct", duration_heal = "aa_dot_pct" } }
AA_STAT_SCALING.ringmaster_wheel = { stat = "int", base = "explosion_damage", keys = { explosion_damage = "aa_hit_pct", aura_damage = "aa_dot_pct" } }
AA_STAT_SCALING.disruptor_thunder_strike = { stat = "int", base = "strike_damage", keys = { strike_damage = "aa_hit_pct", strike_damage_bonus = "aa_dot_pct" } }
AA_STAT_SCALING.silencer_curse_of_the_silent = { stat = "int", base = "application_damage", keys = { application_damage = "aa_hit_pct", damage = "aa_dot_pct" } }
AA_STAT_SCALING.shadow_demon_shadow_poison = { stat = "int", base = "hit_damage", keys = { hit_damage = "aa_hit_pct", stack_damage = "aa_dot_pct", bonus_stack_damage = "aa_dot_pct" } }
AA_STAT_SCALING.snapfire_scatterblast = { stat = "all", base = "damage", keys = { damage = "damage_pct_stat" } }
AA_STAT_SCALING.mirana_arrow = { stat = "agi", base = "AbilityDamage", keys = { AbilityDamage = true } }
AA_STAT_SCALING.nevermore_requiem = { stat = "agi", base = "AbilityDamage", keys = { AbilityDamage = true } }
AA_STAT_SCALING.pangolier_gyroshell = { stat = "all", base = "AbilityDamage", keys = { AbilityDamage = "aa_stat_pct" } }
AA_STAT_SCALING.void_spirit_dissimilate = { stat = "all", base = "AbilityDamage", keys = { AbilityDamage = true } }
AA_STAT_SCALING.leshrac_split_earth = { stat = "int", base = "AbilityDamage", keys = { AbilityDamage = true } }
AA_STAT_SCALING.necrolyte_death_pulse = { stat = "int", base = "AbilityDamage", keys = { AbilityDamage = true, heal = true } }
AA_STAT_SCALING.kunkka_ghostship = { stat = "str", base = "AbilityDamage", keys = { AbilityDamage = true } }
AA_STAT_SCALING.tidehunter_ravage = { stat = "str", base = "AbilityDamage", keys = { AbilityDamage = true } }
AA_STAT_SCALING.ursa_earthshock = { stat = "agi", base = "AbilityDamage", keys = { AbilityDamage = true } }
AA_STAT_SCALING.invoker_emp = { stat = "int", base = "mana_burned", keys = { mana_burned = true } }
AA_STAT_SCALING.omniknight_purification = { stat = "str", base = "heal", keys = { heal = true } }
AA_STAT_SCALING.primal_beast_uproar = { stat = "str", base = "projectile_damage", keys = { projectile_damage = true } }
AA_STAT_SCALING.ogre_magi_unrefined_fireblast = { stat = "str", base = "base_damage", keys = { base_damage = true } }
AA_STAT_SCALING.wisp_spirits = { stat = "all", base = "hero_damage", keys = { hero_damage = "aa_hero_pct", creep_damage = "aa_creep_pct" } }
AA_STAT_SCALING.gyrocopter_rocket_barrage = { stat = "agi", base = "rocket_damage", keys = { rocket_damage = true } }
AA_STAT_SCALING.slardar_slithereen_crush = { stat = "str", base = "crush_damage", keys = { crush_damage = true } }

-- проки атаки "+X% от урона атаки" (ключ attack_damage_pct): бонус внутри урона самого прока,
-- раньше был отдельный инстанс урона из modifier_aa_attack_pct_bonus
AA_STAT_SCALING.bounty_hunter_jinada = { stat = "attack", base = "bonus_damage", keys = { bonus_damage = "attack_damage_pct" } }
AA_STAT_SCALING.kunkka_tidebringer = { stat = "attack", base = "damage_bonus", keys = { damage_bonus = "attack_damage_pct" } }
AA_STAT_SCALING.slardar_bash = { stat = "attack", base = "bonus_damage", keys = { bonus_damage = "attack_damage_pct" } }
AA_STAT_SCALING.sniper_headshot = { stat = "attack", base = "damage", keys = { damage = "attack_damage_pct" } }

-- 1.11g: старая схема давала 50% интеллекта на каждый тик (0.25 с) -> 200% в секунду, лечение идёт от урона
AA_STAT_SCALING.pugna_life_drain = { stat = "int", base = "health_drain", keys = { health_drain = true, ally_healing = true } }
AA_STAT_SCALING.shadow_shaman_shackles = { stat = "int", base = "total_damage", keys = { total_damage = true } }	-- хил = heal_percentage от урона, растёт сам

-- Bex: урон от интеллекта и атаки, барьер ульты от макс. ХП.
-- key_stat: свой стат для отдельного ключа (иначе cfg.stat). Shriek: attack_pct за снаряд (5 снарядов/с).
AA_STAT_SCALING.bex_cosmic_horrors = { stat = "int", base = "impact_damage", keys = { impact_damage = true } }
AA_STAT_SCALING.bex_eldritch_grasp = { stat = "int", base = "pull_damage", keys = { pull_damage = "pull_int_pct", damage_per_second = "dps_int_pct" } }	-- в секунду
AA_STAT_SCALING.bex_shriek = { stat = "attack", base = "damage", keys = { damage = "attack_pct", damage_per_second_tooltip = "attack_dps_pct" } }
AA_STAT_SCALING.bex_tendril = { stat = "attack", base = "damage", keys = { damage = "attack_pct" } }
AA_STAT_SCALING.bex_howling_mass = { stat = "attack", base = "damage_per_second",
	keys = { damage_per_second = "attack_dps_pct", shield_base = "shield_hp_pct", horror_release_threshold = "threshold_hp_pct" },
	key_stat = { shield_base = "max_health", horror_release_threshold = "max_health" } }
AA_STAT_SCALING.bex_engorge = { stat = "attack", base = "engorge_damage",
	keys = { engorge_damage = "attack_pct", shield_per_hero = "shield_hero_hp_pct" },
	key_stat = { shield_per_hero = "max_health" } }

-- Largo (2026-12-19): урон Fight Song и хил Good Vibrations от силы - нативно в ключах песен.
-- Раньше - отдельный урон/хил по dota_player_used_ability (lib/combat/attack_pct_bonus.lua),
-- песни гитары это событие не шлют, и надстройка не срабатывала.
AA_STAT_SCALING.largo_song_fight_song = { stat = "str", base = "burst_damage", keys = { burst_damage = true } }
AA_STAT_SCALING.largo_song_good_vibrations = { stat = "str", base = "heal_burst", keys = { heal_burst = "str_heal_pct" } }
