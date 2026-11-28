local lab = {}

function lab.spawn_cards(player, auto_summary)
    if GameHasFlagRun("engine_lab_spawned") then

        return
    end

    if auto_summary then
        GamePrint("Auto XML: " .. auto_summary.generated .. " generated, " ..
            auto_summary.skipped .. " skipped")
        GamePrint("Auto heavy reason: " .. tostring(auto_summary.heavy_reason))
        GamePrint("Auto bullet variants: " .. (auto_summary.bullet and "READY" or "MISSING"))
    else
        GamePrint("Auto XML: NO SUMMARY")
    end
    GameAddFlagRun("engine_lab_spawned")
    local x, y = EntityGetTransform(player)
    CreateItemActionEntity("ENGINE_LAB_CONTROL", x + 20, y)
    CreateItemActionEntity("ENGINE_LAB_FUSE", x + 32, y)
    CreateItemActionEntity("ENGINE_LAB_DROP", x + 44, y)
    CreateItemActionEntity("BULLET", x + 116, y)
    CreateItemActionEntity("BULLET_TRIGGER", x + 128, y)
    CreateItemActionEntity("HEAVY_BULLET", x + 140, y)
    CreateItemActionEntity("LIGHT_BULLET", x + 56, y)
    CreateItemActionEntity("LIGHT_BULLET_TRIGGER", x + 68, y)
    CreateItemActionEntity("LIGHT_BULLET_TIMER", x + 80, y)
    CreateItemActionEntity("LIGHT_BULLET_TRIGGER_2", x + 92, y)
    CreateItemActionEntity("FIREBALL", x + 104, y)
end

function lab.wrap_spawn()
-- SPELLCRAFT_LAB_WAND_EDIT
local previous_player_spawn = OnPlayerSpawned

function OnPlayerSpawned(player)
    previous_player_spawn(player)

    if GameHasFlagRun("PERK_PICKED_EDIT_WANDS_EVERYWHERE") then
        return
    end

    dofile_once("data/scripts/perks/perk.lua")

    local x, y = EntityGetTransform(player)
    local perk = perk_spawn(x, y, "EDIT_WANDS_EVERYWHERE")

    if perk and perk ~= 0 then
        perk_pickup(perk, player, EntityGetName(perk), false, false)
        GamePrint("SpellCraft Lab: Wand editing enabled")
    end
end

-- SPELLCRAFT_LAB_STARTING_WAND
local previous_spawn_wand = OnPlayerSpawned

function OnPlayerSpawned(player)
    previous_spawn_wand(player)

    if GameHasFlagRun("spellcraft_lab_wand_configured") then
        return
    end

    for _, child in ipairs(EntityGetAllChildren(player) or {}) do
        if EntityGetName(child) == "inventory_quick" then
            for _, wand in ipairs(EntityGetAllChildren(child) or {}) do

                local ability = EntityGetFirstComponentIncludingDisabled(
                    wand, "AbilityComponent"
                )

                local item = EntityGetFirstComponentIncludingDisabled(
                    wand, "ItemComponent"
                )

                if ability and item
                    and ComponentGetValue2(ability, "use_gun_script") then

                    local slot_x, slot_y =
                        ComponentGetValue2(item, "inventory_slot")

                    if slot_x == 0 and slot_y == 0 then

                        ComponentObjectSetValue2(
                            ability, "gun_config", "deck_capacity", 26
                        )

                        ComponentObjectSetValue2(
                            ability, "gun_config",
                            "shuffle_deck_when_empty", false
                        )

                        ComponentObjectSetValue2(
                            ability, "gun_config", "actions_per_round", 1
                        )

                        ComponentSetValue2(ability, "mana_max", 1000000)
                        ComponentSetValue2(ability, "mana", 1000000)
                        ComponentSetValue2(ability, "mana_charge_speed", 1000000)

                        GameAddFlagRun("spellcraft_lab_wand_configured")
                        GamePrint("SpellCraft Lab: Test wand ready")
                        return
                    end
                end
            end
        end
    end
end
end

return lab
