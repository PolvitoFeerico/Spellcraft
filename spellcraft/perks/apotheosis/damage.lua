-- Applied once to a projectile emitted by a blessed cast; no global multipliers.
local D = {}
local tag = "spellcraft_apotheosis_damage_scaled"
local function number(value)
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end
local function scale_type(component, field, positive)
    local ok, value = pcall(ComponentObjectGetValue2, component, "damage_by_type", field)
    if ok and number(value) and ((positive and value > 0) or (not positive and value < 0)) then
        pcall(ComponentObjectSetValue2, component, "damage_by_type", field, value * 1.1)
    end
end
function D.apply(entity)
    if EntityHasTag(entity, tag) then return false end
    EntityAddTag(entity, tag)
    for _, component in ipairs(EntityGetComponentIncludingDisabled(entity, "ProjectileComponent") or {}) do
        scale_type(component, "holy", true)
        scale_type(component, "healing", false)
    end
    for _, component in ipairs(EntityGetComponentIncludingDisabled(entity, "AreaDamageComponent") or {}) do
        local ok, kind = pcall(ComponentGetValue2, component, "damage_type")
        if not ok or type(kind) ~= "string" then
            ok, kind = pcall(ComponentGetValue, component, "damage_type")
        end
        if ok and (kind == "DAMAGE_HOLY" or kind == "DAMAGE_HEALING") then
            local read, value = pcall(ComponentGetValue2, component, "damage_per_frame")
            if read and number(value) and ((kind == "DAMAGE_HOLY" and value > 0)
                or (kind == "DAMAGE_HEALING" and value < 0)) then
                pcall(ComponentSetValue2, component, "damage_per_frame", value * 1.1)
            end
        end
    end
    return true
end
return D
