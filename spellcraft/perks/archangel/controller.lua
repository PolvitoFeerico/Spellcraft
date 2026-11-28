-- Isolated entity adapter. No provider is installed here.
local C = {}
local root = "mods/spellcraft/"
local A = dofile(root.."perks/archangel/state.lua")
local D = dofile(root.."api/damage.lua")
local tag = "spellcraft_archangel_controller"
local function alive(entity)
    return type(entity) == "number" and entity > 0 and EntityGetIsAlive(entity)
end
local function record(controller)
    for _, component in ipairs(EntityGetComponentIncludingDisabled(controller, "VariableStorageComponent") or {}) do
        if ComponentGetValue2(component, "name") == "spellcraft_archangel_charged" then
            return component
        end
    end
end
local function find(player)
    if not alive(player) then return nil end
    for _, child in ipairs(EntityGetAllChildren(player) or {}) do
        if alive(child) and EntityHasTag(child, tag) and record(child) then return child end
    end
end
function C.attach(player)
    if not alive(player) then return nil end
    local existing = find(player)
    if existing then return existing end
    local x, y = EntityGetTransform(player)
    local child = EntityLoad(root.."perks/archangel/controller.xml", x, y)
    if not alive(child) then return nil end
    if not EntityHasTag(child, tag) or not record(child) then
        EntityKill(child)
        return nil
    end
    EntityAddChild(player, child)
    return child
end
function C.is_charged(player)
    local child = find(player)
    return child ~= nil and ComponentGetValue2(record(child), "value_bool") == true
end
-- Create exactly once per ordered provider session, in its Lua state.
-- Recreating this stream requires a new provider session; entity charge is independent.
function C.new_session(player)
    return D.new_stream(function(event)
        local child = find(player)
        if not child or event.attacker ~= player or event.holy_amount <= 0 then return 0 end
        local storage = record(child)
        local model = EntityGetFirstComponentIncludingDisabled(player, "DamageModelComponent")
        if not model then return 0 end
        local hp = ComponentGetValue2(model, "hp")
        local max_hp = ComponentGetValue2(model, "max_hp")
        if type(hp) ~= "number" or hp ~= hp or hp <= 0 or hp == math.huge
            or type(max_hp) ~= "number" or max_hp ~= max_hp or max_hp <= 0 or max_hp == math.huge then return 0 end
        local charged = ComponentGetValue2(storage, "value_bool") == true
        local next_charge, amount = A.transition(charged, player, event)
        -- Persist consumption before applying HP, to avoid replay on failure.
        ComponentSetValue2(storage, "value_bool", next_charge)
        local healed = A.heal_hp(hp, max_hp, amount)
        if healed > hp then ComponentSetValue2(model, "hp", healed) end
        return healed - hp
    end)
end
return C
