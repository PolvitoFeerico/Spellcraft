-- A backend supplies the exact bindings validated for this game build.
local supported = {
    [8] = {
        constant = "ACTION_TYPE_HESTIAGORES",
        key = "$inventory_actiontype_hestiagores",
        background = "mods/spellcraft/assets/item_bg_hestiagores.png",
    },
}
local registered = {}
EngineLabCategories = { version = 1 }

function EngineLabCategories.register(def)
    if type(def) ~= "table" then return nil, "expected a category" end
    local binding = supported[def.id]
    if not binding then return nil, "no validated native slot" end
    if registered[def.id] then return nil, "category already registered" end
    for field, expected in pairs(binding) do
        if def[field] ~= expected then return nil, "native binding mismatch: " .. field end
    end
    if type(def.label) ~= "string" or not def.label:match("^[^,\r\n]+$") or
        type(def.color) ~= "string" or not def.color:match("^#%x%x%x%x%x%x$") then
        return nil, "invalid label or color"
    end
    local record = {}
    for _, key in ipairs({"id", "constant", "key", "background", "label", "color"}) do
        record[key] = def[key]
    end
    registered[def.id] = record
    return true
end

function EngineLabCategories.get(id)
    if not registered[id] then return nil end
    local copy = {}
    for k, v in pairs(registered[id]) do copy[k] = v end
    return copy
end

assert(EngineLabCategories.register({
    id = 8, constant = "ACTION_TYPE_HESTIAGORES", label = "Hestiagores", color = "#EA7317",
    key = "$inventory_actiontype_hestiagores", background = "mods/spellcraft/assets/item_bg_hestiagores.png",
}))
ACTION_TYPE_HESTIAGORES = 8

