local lab = {}

function lab.report_generation(summary)
    if GameHasFlagRun("spellcraft_lab_generation_reported") then return end
    if summary then
        GamePrint("Auto XML: " .. summary.generated .. " generated, " ..
            summary.skipped .. " skipped, " .. summary.reused .. " reused")
    else
        GamePrint("Auto XML: NO SUMMARY")
    end
    GameAddFlagRun("spellcraft_lab_generation_reported")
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

local function randomize_wand(player, wand, ability)
    dofile_once("data/scripts/gun/gun_enums.lua")
    dofile_once("data/scripts/gun/gun_actions.lua")
    local pool, seen = {}, {}
    for _, card in ipairs(actions or {}) do
        if card.type == ACTION_TYPE_PROJECTILE and type(card.id) == "string"
            and card.id ~= "" and not card.id:match("^ENGINE_LAB_")
            and (card.max_uses == nil or card.max_uses == -1)
            and not seen[card.id] then
            pool[#pool + 1] = card.id
            seen[card.id] = true
        end
    end
    if #pool == 0 then return false, "no unlimited projectiles" end
    table.sort(pool)
    local x, y = EntityGetTransform(player)
    SetRandomSeed(x + 817, y + 1291)
    local staged = {}
    local count = 1
    for i = 1, count do
        local j = Random(i, #pool)
        pool[i], pool[j] = pool[j], pool[i]
        local entity = CreateItemActionEntity(pool[i], x, y)
        if entity and entity ~= 0 then staged[#staged + 1] = entity end
        local item = entity and entity ~= 0 and EntityGetFirstComponentIncludingDisabled(entity, "ItemComponent")
        local action = entity and entity ~= 0 and EntityGetFirstComponentIncludingDisabled(entity, "ItemActionComponent")
        if not item or not action or ComponentGetValue2(action, "action_id") ~= pool[i] then
            for _, card in ipairs(staged) do EntityKill(card) end
            return false, "could not create " .. pool[i]
        end
        ComponentSetValue2(item, "uses_remaining", -1)
        ComponentSetValue2(item, "inventory_slot", i - 1, 0)
        EntitySetComponentsWithTagEnabled(entity, "enabled_in_world", false)
    end

    local old = EntityGetAllChildren(wand) or {}
    ComponentObjectSetValue2(ability, "gun_config", "deck_capacity", 26)
    ComponentObjectSetValue2(ability, "gun_config", "shuffle_deck_when_empty", Random(0, 1) == 1)
    ComponentObjectSetValue2(ability, "gun_config", "actions_per_round", Random(1, 3))
    ComponentObjectSetValue2(ability, "gun_config", "reload_time", Random(12, 60))
    ComponentObjectSetValue2(ability, "gunaction_config", "fire_rate_wait", Random(3, 30))
    ComponentObjectSetValue2(ability, "gunaction_config", "spread_degrees", Random(-5, 15))
    ComponentObjectSetValue2(ability, "gunaction_config", "speed_multiplier", Random(80, 120) / 100)
    ComponentSetValue2(ability, "mana_max", 1000000)
    ComponentSetValue2(ability, "mana", 1000000)
    ComponentSetValue2(ability, "mana_charge_speed", 1000000)
    ComponentSetValue2(ability, "ui_name", "For Azeroth")
    local wand_item = EntityGetFirstComponentIncludingDisabled(wand, "ItemComponent")
    if wand_item then
        ComponentSetValue2(wand_item, "item_name", "For Azeroth")
        ComponentSetValue2(wand_item, "always_use_item_name_in_ui", true)
    end

    for _, child in ipairs(old) do
        if EntityGetFirstComponentIncludingDisabled(child, "ItemActionComponent") then
            EntityRemoveFromParent(child)
            EntityKill(child)
        end
    end
    for _, card in ipairs(staged) do EntityAddChild(wand, card) end
    local inventory = EntityGetFirstComponentIncludingDisabled(player, "Inventory2Component")
    if inventory then
        ComponentSetValue2(inventory, "mForceRefresh", true)
        ComponentSetValue2(inventory, "mActualActiveItem", 0)
    end
    return true, count
end

function OnPlayerSpawned(player)
    previous_spawn_wand(player)
    if GameHasFlagRun("spellcraft_lab_wand_configured") then return end
    for _, child in ipairs(EntityGetAllChildren(player) or {}) do
        if EntityGetName(child) == "inventory_quick" then
            for _, wand in ipairs(EntityGetAllChildren(child) or {}) do
                local ability = EntityGetFirstComponentIncludingDisabled(wand, "AbilityComponent")
                local item = EntityGetFirstComponentIncludingDisabled(wand, "ItemComponent")
                if ability and item and ComponentGetValue2(ability, "use_gun_script") then
                    local slot_x, slot_y = ComponentGetValue2(item, "inventory_slot")
                    if slot_x == 0 and slot_y == 0 then
                        local called, ok, result = pcall(randomize_wand, player, wand, ability)
                        if called and ok then
                            GameAddFlagRun("spellcraft_lab_wand_configured")
                            GamePrint("SpellCraft Lab: For Azeroth (1 spell)")
                        else
                            GamePrint("SpellCraft Lab: Random wand failed")
                            print("[SpellCraft Lab] " .. tostring(called and result or ok))
                        end
                        return
                    end
                end
            end
        end
    end
end
end

return lab
