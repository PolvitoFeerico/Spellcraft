local A = {active_frames=1200, cooldown_frames=3600, threshold=0.30}
local root = "mods/spellcraft/perks/apotheosis/"
local controller_tag = "spellcraft_apotheosis_controller"
local protection_tag = "spellcraft_apotheosis_protection"
local function first(entity, kind)
    return EntityGetFirstComponentIncludingDisabled(entity, kind)
end
local function tagged_children(entity, tag)
    local result = {}
    for _, child in ipairs(EntityGetAllChildren(entity) or {}) do
        if EntityGetIsAlive(child) and EntityHasTag(child, tag) then
            result[#result+1] = child
        end
    end
    return result
end
function A.attach(player)
    if not player or player == 0 or not EntityGetIsAlive(player) then return false end
    if #tagged_children(player, controller_tag) > 0 then return true end
    local x, y = EntityGetTransform(player)
    local child = EntityLoad(root.."controller.xml", x, y)
    if not child or child == 0 then return false end
    EntityAddChild(player, child)
    return true
end
local function phase(record, state, deadline)
    ComponentSetValue2(record, "value_string", state)
    ComponentSetValue2(record, "value_int", deadline)
end
local function clear_protection(player)
    for _, child in ipairs(tagged_children(player, protection_tag)) do EntityKill(child) end
end
local function protect(player, remaining)
    local children = tagged_children(player, protection_tag)
    for _, child in ipairs(children) do
        if first(child, "GameEffectComponent") then return true end
        EntityKill(child)
    end
    local child = LoadGameEffectEntityTo(player, root.."protection.xml")
    if not child or child == 0 then return false end
    -- Never alter an immunity owned by another perk or potion.
    if not EntityHasTag(child, protection_tag) then return false end
    local effect = first(child, "GameEffectComponent")
    if not effect then EntityKill(child); return false end
    ComponentSetValue2(effect, "frames", remaining)
    return true
end
local function visual(player, controller, active, remaining)
    local ok, reason = pcall(function()
        dofile(root.."visual.lua").sync(player, controller, active, remaining)
    end)
    if not ok then print("[SpellCraft Apotheosis] visual: "..tostring(reason)) end
end
function A.tick(controller)
    local player = EntityGetParent(controller)
    if not player or player == 0 or not EntityGetIsAlive(player) then
        EntityKill(controller); return
    end
    local record = first(controller, "VariableStorageComponent")
    if not record then return end
    local now = GameGetFrameNum()
    local state = ComponentGetValue2(record, "value_string")
    local deadline = ComponentGetValue2(record, "value_int")
    if state == "active" then
        if now >= deadline then
            clear_protection(player)
            visual(player, controller, false, 0)
            phase(record, "cooldown", now + A.cooldown_frames)
            GamePrint("Apoteosis: finalizada. Reutilizacion: 60 s")
        else
            protect(player, deadline-now)
            visual(player, controller, true, deadline-now)
        end
        return
    end
    if state == "cooldown" then
        if now < deadline then return end
        phase(record, "ready", 0)
        GamePrint("Apoteosis: disponible")
    elseif state ~= "ready" then return end
    local damage = first(player, "DamageModelComponent")
    if not damage then return end
    local hp = ComponentGetValue2(damage, "hp")
    local max_hp = ComponentGetValue2(damage, "max_hp")
    if type(hp) ~= "number" or type(max_hp) ~= "number" or max_hp <= 0 or hp <= 0 then return end
    if hp <= max_hp*A.threshold then
        if protect(player, A.active_frames) then
            phase(record, "active", now+A.active_frames)
            visual(player, controller, true, A.active_frames)
            local ok, reason = pcall(function()
                dofile(root.."wand.lua").reset(player)
            end)
            if not ok then print("[SpellCraft Apotheosis] reset: "..tostring(reason)) end
            GamePrint("Apoteosis: activa (20 s)")
        end
    end
end
return A
