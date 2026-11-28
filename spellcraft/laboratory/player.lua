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
    local count = math.min(20, #pool)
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
                            GamePrint("SpellCraft Lab: Random wand ready (" .. result .. " spells)")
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
