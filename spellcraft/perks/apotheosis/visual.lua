-- A cosmetic layer, independent of protection and casting logic.
local V = {}
local ROOT = "mods/spellcraft/perks/apotheosis/"
local TAG = "spellcraft_apotheosis_visual"
local SNAP = "spellcraft_apotheosis_visual_snapshot"
local function children(player)
    local found = {}
    for _, child in ipairs(EntityGetAllChildren(player) or {}) do
        if EntityGetIsAlive(child) and EntityHasTag(child, TAG) then found[#found+1] = child end
    end
    return found
end
local function snapshot(controller)
    local record = EntityGetFirstComponentIncludingDisabled(controller, "VariableStorageComponent", SNAP)
    if not record then
        record = EntityAddComponent2(controller, "VariableStorageComponent", {_tags=SNAP,name=SNAP,value_string=""})
    end
    return record
end
local function alpha(sprite)
    local ok, value = pcall(ComponentGetValue2, sprite, "alpha")
    if ok and type(value)=="number" and value >= 0 and value <= 1 then return value end
end
local function write(player, sprite, value)
    local ok = pcall(ComponentSetValue2, sprite, "alpha", value)
    if ok then pcall(EntityRefreshSprite, player, sprite) end
    return ok
end
function V.sync(player, controller, active, remaining)
    local record = snapshot(controller)
    if not record or record == 0 then return end
    local stored = ComponentGetValue2(record, "value_string") or ""
    local effects = children(player)
    if not active then
        for _, child in ipairs(effects) do EntityKill(child) end
        if stored ~= "" then
            local current = {}
            for _, sprite in ipairs(EntityGetComponentIncludingDisabled(player,"SpriteComponent") or {}) do current[sprite]=true end
            for id, original, applied in stored:gmatch("(%d+):([^,;]+),([^;]+);") do
                id, original, applied = tonumber(id), tonumber(original), tonumber(applied)
                if current[id] and original and applied then
                    local value = alpha(id)
                    if value and math.abs(value-applied)<1e-5 then write(player,id,original) end
                end
            end
            ComponentSetValue2(record,"value_string","")
        end
        return
    end
    if #effects == 0 then
        local x,y = EntityGetTransform(player)
        local child = EntityLoad(ROOT.."visual.xml",x,y)
        if not child or child == 0 then return end
        EntityAddChild(player,child)
        local life=EntityGetFirstComponentIncludingDisabled(child,"LifetimeComponent")
        if life then ComponentSetValue2(life,"lifetime",math.max(1,remaining)) end
    else
        for i=2,#effects do EntityKill(effects[i]) end
    end
    -- Record only once per activation, preserving other mods' changes on expiry.
    if stored == "" then
        local rows={}
        for _, sprite in ipairs(EntityGetComponent(player,"SpriteComponent") or {}) do
            local base=alpha(sprite)
            if base and base>0 and write(player,sprite,base*0.55) then
                local applied=alpha(sprite)
                if applied then rows[#rows+1]=string.format("%d:%.17g,%.17g;",sprite,base,applied) end
            end
        end
        ComponentSetValue2(record,"value_string",#rows>0 and table.concat(rows) or "none")
    end
end
return V
