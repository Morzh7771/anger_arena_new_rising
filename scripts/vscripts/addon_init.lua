-- Вне tools mode движок не отдаёт библиотеку debug - ни на сервере, ни на
-- клиенте. Обработчик ошибок у самого движка зовёт debug.traceback, поэтому
-- ЛЮБАЯ ошибка луа превращалась в глухое "Script Runtime Error: error in error
-- handling": ни файла, ни строки, ни текста. Ставим минимальную заглушку -
-- стека в ней нет, но сообщение об ошибке снова видно в консоли.
if not rawget(_G, "debug") then
    _G.debug = {
        traceback = function(msg, level) return msg end,
        getinfo   = function() return nil end,
    }
end

local function safe_require(name)
    local ok, res = xpcall(function()
        return require(name)
    end, function(err)
        err = tostring(err)
        print("!!! require FAILED:", name)
        print(err)
        -- debug на боевом сервере nil, без проверки падает сам обработчик
        if debug and debug.traceback then
            print(debug.traceback("Traceback:", 2))
        end
        return err
    end)

    if not ok then
        error("safe_require failed: " .. name .. " | " .. tostring(res))
    end

    return res
end

safe_require('lib/combat/talent_support')
safe_require('lib/base_lua_helpers')
-- ошибки Lua и лаги -> события матча, оборачивает ListenToGameEvent (только сервер)
safe_require('lib/admin/error_report')
-- действенность атаки (Item Potency) для наших проков, нужна и клиенту (тултипы дебафов)
safe_require('lib/combat/attack_potency')
safe_require('lib/combat/innate_scale')
safe_require('lib/special_bonus_base_aa/Special_bonus_base_aa')

-- Усиления нейтралок от Dormant Curio и Enchanter's Bauble (их вешает
-- lib/neutral/madstone_system.lua). Линкуем тут, а не в lib-модуле: этот
-- файл грузится и на клиенте, иначе клиент пишет "unknown modifier type" и
-- тултипы предметов показывают старые числа.
LinkLuaModifier("modifier_boss_slayer_fatigue", "modifiers/modifier_boss_slayer_fatigue", LUA_MODIFIER_MOTION_NONE)
-- анти-пермастан боссов, видимый бафф (lib/boss/modifier_boss_mechanics.lua)
LinkLuaModifier("modifier_aa_damage_log", "modifiers/match/modifier_aa_damage_log", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_boss_mechanics", "lib/boss/modifier_boss_mechanics", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_boss_cc_resist", "lib/boss/modifier_boss_mechanics", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_aa_disarm_undispellable", "heroes/invoker/modifier_aa_disarm_undispellable", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_aa_match_freeze", "modifiers/match/modifier_aa_match_freeze", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_aa_match_removed", "modifiers/match/modifier_aa_match_removed", LUA_MODIFIER_MOTION_NONE)
-- "Отстающая команда" - механика камбэка (lib/economy/underdog.lua)
LinkLuaModifier("modifier_aa_underdog", "modifiers/modifier_aa_underdog", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_mars_arena_regen_aa", "heroes/mars/mars_arena_warriors_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_spike_conclusion", "heroes/spike/spike_conclusion", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_spike_conclusion_kills", "heroes/spike/spike_conclusion", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_spike_conclusion_damage", "heroes/spike/spike_conclusion", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_aa_dominating", "modifiers/modifier_aa_dominating", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_pugna_oblivion_savant_bosses_aa", "modifiers/modifier_pugna_oblivion_savant_bosses_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_lina_flame_cloak_echo_aa", "modifiers/modifier_lina_flame_cloak_echo_aa", LUA_MODIFIER_MOTION_NONE)
-- мана выше 65 535: видимый бафф с настоящими числами (1.11f)
LinkLuaModifier("modifier_aa_mana_display", "modifiers/modifier_aa_mana_display", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_aa_stat_scaling", "modifiers/modifier_aa_stat_scaling", LUA_MODIFIER_MOTION_NONE)
-- Фарм героев: эффекты способностей против крипов (lib/economy/hero_farm.lua)
LinkLuaModifier("modifier_aa_hero_farm", "modifiers/modifier_aa_hero_farm", LUA_MODIFIER_MOTION_NONE)
-- Terrorblade: +% урона атаки в Metamorphosis (lib/economy/hero_farm.lua, 1.11f)
LinkLuaModifier("modifier_aa_terrorblade_meta_damage", "heroes/terrorblade/modifier_aa_terrorblade_meta_damage", LUA_MODIFIER_MOTION_NONE)
-- Ursa: Fury Swipes x0.5 по боссам (lib/economy/hero_farm.lua, 1.11f)
LinkLuaModifier("modifier_aa_ursa_boss_swipes", "heroes/ursa/modifier_aa_ursa_boss_swipes", LUA_MODIFIER_MOTION_NONE)
-- доп. урон проков от урона атаки (lib/combat/attack_pct_bonus.lua)
LinkLuaModifier("modifier_aa_attack_pct_bonus", "modifiers/modifier_aa_attack_pct_bonus", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_aa_lich_ice_spire", "heroes/lich/modifier_aa_lich_ice_spire", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_aa_phantom_strike_agi", "heroes/phantom_assassin/modifier_aa_phantom_strike_agi", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_aa_duel_wins", "modifiers/match/modifier_aa_duel_wins", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_aa_slardar_haze_pct", "heroes/slardar/modifier_aa_slardar_haze_pct", LUA_MODIFIER_MOTION_NONE)
-- аганим медведя Лон Друида (Summon Lone Druid)
LinkLuaModifier("modifier_lone_druid_summon_druid_aa_bear", "heroes/lone_druid/lone_druid_spirit_bear_summon_druid_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_lone_druid_summon_druid_aa_guard", "heroes/lone_druid/lone_druid_spirit_bear_summon_druid_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_lone_druid_summon_druid_aa_stored", "heroes/lone_druid/lone_druid_spirit_bear_summon_druid_aa", LUA_MODIFIER_MOTION_NONE)
-- заряды Unknown Amulet на герое (items/item_unknown_amulet.lua)
LinkLuaModifier("modifier_item_unknown_amulet_charges", "items/modifiers/modifier_item_unknown_amulet_charges", LUA_MODIFIER_MOTION_NONE)
-- замах крипов перед скиллом (2026-11-22)
-- Vladmir's Pact: аура и активка на суммонах (items/item_ristuls_devotion_2.lua)
LinkLuaModifier("modifier_item_ristuls_devotion_2_aura", "items/item_ristuls_devotion_2", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_item_ristuls_devotion_2_pact", "items/item_ristuls_devotion_2", LUA_MODIFIER_MOTION_NONE)
-- пассивка Manta Style на иллюзиях (lib/combat/manta_illusions.lua)
LinkLuaModifier("modifier_item_manta_illusion_aa", "items/modifiers/modifier_item_manta_illusion_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_aa_creep_telegraph", "modifiers/modifier_aa_creep_telegraph", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_aa_creep_windup", "modifiers/modifier_aa_creep_telegraph", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_aa_creep_telegraph_hub", "modifiers/modifier_aa_creep_telegraph", LUA_MODIFIER_MOTION_NONE)
-- боссы: "!" на замахе и канал телепорта ротации (lib/boss/boss_spawner.lua)
LinkLuaModifier("modifier_boss_cast_alert", "lib/boss/modifier_boss_cast_alert", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_boss_rotation", "lib/boss/modifier_boss_rotation", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_boss_true_sight", "lib/boss/modifier_boss_true_sight", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_boss_leash", "lib/boss/modifier_boss_leash", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_aa_farm_burn", "modifiers/modifier_aa_hero_farm", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_aa_farm_jingu", "modifiers/modifier_aa_hero_farm", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_aa_farm_jingu_counter", "modifiers/modifier_aa_hero_farm", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_aa_farm_flux", "modifiers/modifier_aa_hero_farm", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_aa_neutral_potency", "modifiers/modifier_aa_neutral_potency", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_creep_shard_haste", "modifiers/modifier_creep_shard", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_creep_shard_damage", "modifiers/modifier_creep_shard", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_creep_shard_regen", "modifiers/modifier_creep_shard", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_aa_enchanters_bauble", "modifiers/modifier_aa_neutral_potency", LUA_MODIFIER_MOTION_NONE)
-- Общий модификатор статов всех чар (item_aa_enhancement_*)
LinkLuaModifier("modifier_item_aa_enhancement", "items/item_aa_enhancement", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_fountain_attack_swipes", "fountain/fountain_attack", LUA_MODIFIER_MOTION_NONE)

-- Модификатор круга захвата рун (lib/capture_points). Линкуем здесь, а не в
-- самом lib-файле: тот серверный, и клиент без этого модификатор не знает -
-- а состояния круга (нет полоски здоровья, не выделяется, нет на миникарте)
-- нужны именно клиенту.
LinkLuaModifier("capture_point_area", "lib/capture_points/capture_point_area", LUA_MODIFIER_MOTION_NONE)

-- Защита крипов от доминейта (lib/spawners/creep_spawner). Та же история:
-- линк только в серверном lib-файле, и клиент спамил "Attempted to create
-- unknown modifier type modifier_dominate_protection" на каждый спавн крипа.
LinkLuaModifier("modifier_dominate_protection", "lib/spawners/modifier_dominate_protection", LUA_MODIFIER_MOTION_NONE)
-- активки нейтралов (abilities/creeps_neutral_active): замедление/броня, клиенту для тултипа
LinkLuaModifier("modifier_neutral_creep_active", "abilities/creeps_neutral_active/modifier_neutral_creep_active", LUA_MODIFIER_MOTION_NONE)
-- то же у медведей (lib/spawners/bear_spawner): иконка счётчика смертей
LinkLuaModifier("modifier_stuck_count", "lib/spawners/modifier_stuck_count", LUA_MODIFIER_MOTION_NONE)

-- брейк Silver Edge 3 (items/item_dark_edge): клиенту для тултипа и иконки
LinkLuaModifier("modifier_item_dark_edge_debuff", "items/item_dark_edge", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_item_chainmail_eaten", "items/item_chainmail_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_item_dark_edge_cold", "items/item_dark_edge", LUA_MODIFIER_MOTION_NONE)

-- Fallen Sky, Vile Phial, Rattlecage (items/item_*): клиенту для тултипов и иконок статусов
LinkLuaModifier("modifier_item_fallen_sky_land", "items/item_fallen_sky", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_item_fallen_sky_stun", "items/item_fallen_sky", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_item_fallen_sky_burn", "items/item_fallen_sky", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_item_vile_phial_counter", "items/item_vile_phial", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_item_vile_phial_poison", "items/item_vile_phial", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_item_rattlecage_slow", "items/item_rattlecage", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_item_desolator_2_disarmor", "items/item_desolator_2", LUA_MODIFIER_MOTION_NONE)

-- Void Shackles, Rebels Sword: клиенту для тултипов, иконок и партиклов дебафов
LinkLuaModifier("modifier_item_void_shackles_passive", "items/item_void_shackles", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_item_void_shackles_root", "items/item_void_shackles", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_item_void_shackles_nullify", "items/item_void_shackles", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_bloodstone", "items/item_bloodstone", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_rebels_sword_disarmor", "items/rebels_sword/rebels_sword", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_rebels_sword_leash", "items/rebels_sword/rebels_sword", LUA_MODIFIER_MOTION_NONE)

-- Модификаторы суммонов по имени юнита (creeps/armor_table_summon): линк был
-- только на сервере, клиент спамил "unknown modifier type" и не видел их статы
for _, name in ipairs({
	"modifier_summon", "modifier_broodmother_spiders", "modifier_shadowshaman_wards",
	"modifier_warlock_golems", "modifier_witch_doctor_ward", "modifier_summon_undying",
	"modifier_visage_familiars", "modifier_summon_plague_ward", "modifier_summon_eidolon",
	"modifier_lycan_wolfes",
}) do
	LinkLuaModifier(name, "modifiers/summons/" .. name, LUA_MODIFIER_MOTION_NONE)
end

-- Фамильяры Визажа на Lua (heroes/visage/visage_familiars)
for _, name in ipairs({
	"modifier_visage_familiar_lua",
	"modifier_visage_familiar_invis_lua",
	"modifier_visage_familiar_stone_lua",
	"modifier_visage_familiar_recall_lua",
	"modifier_visage_familiar_armor_reduction_lua",
}) do
	LinkLuaModifier(name, "heroes/visage/visage_familiars", LUA_MODIFIER_MOTION_NONE)
end

-- Баффы портала (abilities/match/mid_teleport). Способность выдаётся и снимается
-- на лету, так что клиент может не успеть загрузить её скрипт - без линка
-- тут у иконок баффов не было ни названия, ни описания.
LinkLuaModifier("modifier_mid_teleport_cd", "abilities/match/mid_teleport", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_mid_teleport_speed", "abilities/match/mid_teleport", LUA_MODIFIER_MOTION_NONE)
-- усиление суммонов от хозяина (lib/combat/summon_power)
-- бонусы героя от статов: клиенту нужен для панели статов и тултипов
LinkLuaModifier("modifier_aa_hero", "modifiers/modifier_aa_hero", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_summon_power", "modifiers/modifier_summon_power", LUA_MODIFIER_MOTION_NONE)
-- потолок скорости паучков Broodmother в паутине (lib/combat/brood_spider_limit)
LinkLuaModifier("modifier_brood_spider_speed_cap", "heroes/broodmother/modifier_brood_spider_speed_cap", LUA_MODIFIER_MOTION_NONE)
-- урна/вессел на Lua (items/item_urn_aa) и их стаки за убийства (lib/combat/urn_charges)
LinkLuaModifier("modifier_urn_soul_stacks", "items/modifiers/modifier_urn_soul_stacks", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_item_urn_aa_passive", "items/item_urn_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_item_urn_aa_heal", "items/item_urn_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_item_urn_aa_damage", "items/item_urn_aa", LUA_MODIFIER_MOTION_NONE)

-- Сларк: кража ловкости с крипов и вечная ловкость за убийства (heroes/slark/slark_essence_shift_creeps)
LinkLuaModifier("modifier_slark_essence_shift_creeps", "heroes/slark/slark_essence_shift_creeps", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_slark_essence_shift_creeps_buff", "heroes/slark/slark_essence_shift_creeps", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_slark_essence_shift_creeps_permanent", "heroes/slark/slark_essence_shift_creeps", LUA_MODIFIER_MOTION_NONE)
-- Witch Doctor: Voodoo Restoration на Lua
LinkLuaModifier("modifier_witch_doctor_voodoo_restoration_lua", "heroes/witch_doctor/witch_doctor_voodoo_restoration", LUA_MODIFIER_MOTION_NONE)
-- пет премиум-косметики (lib/cosmetics/core.lua): клиент видит состояние пета
LinkLuaModifier("modifier_aa_cosmetic_pet", "modifiers/cosmetics/modifier_aa_cosmetic_pet", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_aa_cos_body", "modifiers/cosmetics/modifier_aa_cos_body", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_aa_cos_hex_model", "modifiers/cosmetics/modifier_aa_cos_hex_model", LUA_MODIFIER_MOTION_NONE)
-- невидимый юнит-кастер косметических умений (lib/cosmetics/caster.lua)
LinkLuaModifier("modifier_aa_cosmetic_caster", "modifiers/cosmetics/modifier_aa_cosmetic_caster", LUA_MODIFIER_MOTION_NONE)

function CEntityInstance:GetNetworkableEntityInfo(key)
    local t = CustomNetTables:GetTableValue("custom_entity_values", tostring(self:GetEntityIndex())) or {}
    return t[key]
end
LinkLuaModifier("modifier_tiny_insurmountable_lua", "heroes/tiny/tiny_insurmountable", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_bat", "modifiers/modifier_bat", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_spectre_desolate_aa", "heroes/spectre/spectre_desolate", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_underlord_atrophy_pct", "heroes/abyssal_underlord/modifier_underlord_atrophy_pct", LUA_MODIFIER_MOTION_NONE)

-- Enigma: Midnight Pulse на Lua (heroes/enigma/enigma_midnight_pulse)
LinkLuaModifier("modifier_enigma_midnight_pulse_thinker_aa", "heroes/enigma/enigma_midnight_pulse", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_enigma_midnight_pulse_damage_aa", "heroes/enigma/enigma_midnight_pulse", LUA_MODIFIER_MOTION_NONE)

-- Zeus: Thundergod's Wrath и Static Field на Lua (heroes/zuus)
LinkLuaModifier("modifier_zuus_static_field_aa", "heroes/zuus/zuus_static_field", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_zuus_thundergods_wrath_aa_reveal", "heroes/zuus/zuus_thundergods_wrath", LUA_MODIFIER_MOTION_NONE)

-- Elder Titan Earth Splitter, Doom Infernal Blade на Lua
LinkLuaModifier("modifier_elder_titan_earth_splitter_aa", "heroes/elder_titan/elder_titan_earth_splitter", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_doom_bringer_infernal_blade_aa", "heroes/doom_bringer/doom_bringer_infernal_blade", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_doom_bringer_infernal_blade_aa_burn", "heroes/doom_bringer/doom_bringer_infernal_blade", LUA_MODIFIER_MOTION_NONE)

-- Kez Raptor Dance, PA Fan of Knives, Bloodseeker Rupture/Bloodrage, Huskar Life Break на Lua
LinkLuaModifier("modifier_kez_raptor_dance_aa", "heroes/kez/kez_raptor_dance", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_kez_raptor_dance_invuln_aa", "heroes/kez/kez_raptor_dance", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_kez_raptor_dance_immune_aa", "heroes/kez/kez_raptor_dance", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_phantom_assassin_fan_of_knives_aa", "heroes/phantom_assassin/phantom_assassin_fan_of_knives", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_phantom_assassin_fan_of_knives_ring_aa", "heroes/phantom_assassin/phantom_assassin_fan_of_knives", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_bloodseeker_rupture_aa", "heroes/bloodseeker/bloodseeker_rupture", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_bloodseeker_bloodrage_aa", "heroes/bloodseeker/bloodseeker_bloodrage", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_dawnbreaker_fire_wreath_aa", "heroes/dawnbreaker/dawnbreaker_fire_wreath_aa", LUA_MODIFIER_MOTION_HORIZONTAL)
LinkLuaModifier("modifier_dawnbreaker_fire_wreath_aa_slow", "heroes/dawnbreaker/dawnbreaker_fire_wreath_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_dawnbreaker_fire_wreath_aa_proc", "heroes/dawnbreaker/dawnbreaker_fire_wreath_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_huskar_life_break_aa_charge", "heroes/huskar/huskar_life_break", LUA_MODIFIER_MOTION_HORIZONTAL)
LinkLuaModifier("modifier_huskar_life_break_aa_slow", "heroes/huskar/huskar_life_break", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_huskar_life_break_aa_taunt", "heroes/huskar/huskar_life_break", LUA_MODIFIER_MOTION_NONE)

-- Necrophos Reaper's Scythe, Venomancer Noxious Plague на Lua
LinkLuaModifier("modifier_necrolyte_reapers_scythe_aa", "heroes/necrolyte/necrolyte_reapers_scythe", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_necrolyte_reapers_scythe_aa_regen", "heroes/necrolyte/necrolyte_reapers_scythe", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_venomancer_noxious_plague_aa", "heroes/venomancer/venomancer_noxious_plague", LUA_MODIFIER_MOTION_NONE)

-- Ringmaster Impalement, Winter Wyvern Arctic Burn, Jakiro Liquid Fire/Frost на Lua
LinkLuaModifier("modifier_ringmaster_impalement_bleed_aa", "heroes/ringmaster/ringmaster_impalement", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_winter_wyvern_arctic_burn_flight_aa", "heroes/winter_wyvern/winter_wyvern_arctic_burn", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_winter_wyvern_arctic_burn_slow_aa", "heroes/winter_wyvern/winter_wyvern_arctic_burn", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_jakiro_liquid_orb_aa", "heroes/jakiro/jakiro_liquid", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_jakiro_liquid_fire_burn_aa", "heroes/jakiro/jakiro_liquid", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_jakiro_liquid_ice_debuff_aa", "heroes/jakiro/jakiro_liquid", LUA_MODIFIER_MOTION_NONE)

-- Enigma Black Hole на Lua
LinkLuaModifier("modifier_enigma_black_hole_thinker_aa", "heroes/enigma/enigma_black_hole", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_enigma_black_hole_pull_aa", "heroes/enigma/enigma_black_hole", LUA_MODIFIER_MOTION_HORIZONTAL)
LinkLuaModifier("modifier_enigma_black_hole_pull_scepter_aa", "heroes/enigma/enigma_black_hole", LUA_MODIFIER_MOTION_HORIZONTAL)

LinkLuaModifier("modifier_ringmaster_the_box_buff_aa", "heroes/ringmaster/ringmaster_the_box", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_scepter_charges_aa", "modifiers/modifier_scepter_charges_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_possessed_lifesteal", "creeps/boss/possessed/modifiers/modifier_possessed_lifesteal", LUA_MODIFIER_MOTION_NONE)

-- префиксы элитов (вешаются элитам с кемпов): модификаторы нужны и клиенту
require('lib/spawners/elite_affixes')

-- заряды Дагона за убийства: модификатор нужен и клиенту
require('items/dagon_kills')
LinkLuaModifier("modifier_gyrocopter_wingmen_aa", "heroes/gyrocopter/gyrocopter_wingmen_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_gyrocopter_wingman_aa_unit", "heroes/gyrocopter/gyrocopter_wingmen_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_mars_arena_warriors_aa", "heroes/mars/mars_arena_warriors_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_mars_arena_warrior_aa_unit", "heroes/mars/mars_arena_warriors_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_axe_counter_helix_aa", "heroes/axe/axe_counter_helix_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_axe_counter_helix_aa_debuff", "heroes/axe/axe_counter_helix_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_axe_counter_helix_aa_frenzy", "heroes/axe/axe_counter_helix_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_axe_counter_helix_aa_combo", "heroes/axe/axe_counter_helix_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_slardar_crush_wave_aa", "heroes/slardar/slardar_crush_wave_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_slardar_crush_wave_aa_slow", "heroes/slardar/slardar_crush_wave_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_nether_swap_barrier_aa", "modifiers/modifier_nether_swap_barrier_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_wave_of_terror_armor_pct_aa", "modifiers/modifier_wave_of_terror_armor_pct_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_nevermore_shadowraze_debuff_aa", "heroes/nevermore/nevermore_shadowraze_aa", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_nevermore_shadowraze_proc_aa", "heroes/nevermore/nevermore_shadowraze_aa", LUA_MODIFIER_MOTION_NONE)
