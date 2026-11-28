-- Temporary per-entity locomotion effect. No global magic-number changes.
local S = {}
local TAG = "spellcraft_feather_speed"
local FILE = "mods/spellcraft/extensions/hestiagores/angelic_feather/speed_effect.xml"
local FIELDS = {"run_velocity", "velocity_min_x", "velocity_max_x", "fly_velocity_x",
    "fly_speed_max_up", "fly_speed_max_down"}
local function first(entity, kind)
    return EntityGetFirstComponentIncludingDisabled(entity, kind)
end
local function storage(effect)
    return first(effect, "VariableStorageComponent")
end
local function get_number(component, field)
    local ok, value = pcall(ComponentGetValue2, component, field)
    if ok and type(value) == "number" and value == value and math.abs(value) < math.huge then
        return value
    end
end

function S.apply(entity)
    local deadline = GameGetFrameNum() + 300
    for _, child in ipairs(EntityGetAllChildren(entity) or {}) do
        if EntityHasTag(child, TAG) and EntityGetIsAlive(child) then
            local record = storage(child)
            if record then
                ComponentSetValue2(record, "value_int", deadline)
                return true, "renewed"
            end
        end
    end
    local movement = first(entity, "CharacterPlatformingComponent")
    if not movement then return false, "unsupported locomotion" end
    local snapshot = {}
    for _, field in ipairs(FIELDS) do
        local base = get_number(movement, field)
        if base and base ~= 0 then snapshot[#snapshot+1] = {field, base} end
    end
    if #snapshot == 0 then return false, "no movement fields" end
    local x, y = EntityGetTransform(entity)
    local effect = EntityLoad(FILE, x, y)
    if not effect or effect == 0 then return false, "effect load failed" end
    local record = storage(effect)
    if not record then EntityKill(effect); return false, "missing effect storage" end
    EntityAddChild(entity, effect)
    ComponentSetValue2(record, "value_int", deadline)
    local rows = {}
    for _, entry in ipairs(snapshot) do
        local field, base = entry[1], entry[2]
        local ok = pcall(ComponentSetValue2, movement, field, base * 1.4)
        local applied = get_number(movement, field)
        if ok and applied and applied ~= base then
            rows[#rows+1] = string.format("%s=%.17g,%.17g;", field, base, applied)
            -- Save after each successful write so expiry can restore partial application.
            ComponentSetValue2(record, "value_string", table.concat(rows))
        end
    end
    if #rows == 0 then EntityKill(effect); return false, "no writable fields" end
    return true, "applied"
end

function S.update(effect)
    local record = storage(effect)
    local entity = EntityGetParent(effect)
    if not record or not entity or entity == 0 or not EntityGetIsAlive(entity) then
        EntityKill(effect)
        return
    end
    if GameGetFrameNum() < ComponentGetValue2(record, "value_int") then return end
    local movement = first(entity, "CharacterPlatformingComponent")
    if movement then
        local snapshot = ComponentGetValue2(record, "value_string") or ""
        for field, base, applied in snapshot:gmatch("([%w_]+)=([^,;]+),([^;]+);") do
            local current = get_number(movement, field)
            base, applied = tonumber(base), tonumber(applied)
            -- Do not overwrite another system's subsequent edit to a field.
            if current and base and applied and math.abs(current-applied) <= math.max(1,math.abs(applied))*1e-6 then
                ComponentSetValue2(movement, field, base)
            end
        end
    end
    EntityKill(effect)
end
return S
