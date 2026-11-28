-- Prototype: native death-trigger carrier, speed bonus and per-owner capacity.
local feather = GetUpdatedEntityID()
local function component(entity, kind)
    return EntityGetFirstComponentIncludingDisabled(entity, kind)
end
local phase = component(feather, "VariableStorageComponent")
local projectile = component(feather, "ProjectileComponent")
local velocity = component(feather, "VelocityComponent")
if not phase then return end
local state = ComponentGetValue2(phase, "value_int")
if state == 3 then
    -- Only destroy after the component holding the native payload is gone.
    if projectile then
        EntitySetComponentIsEnabled(feather, projectile, false)
        EntityRemoveComponent(feather, projectile)
    else
        EntityKill(feather)
    end
    return
end
if not projectile or not velocity then return end
if state == 2 then return end
if state == 0 then
    local owner = ComponentGetValue2(projectile, "mWhoShot")
    if not owner or owner == 0 then return end
    local controls = component(owner, "ControlsComponent")
    if not controls then return end
    local x, y = ComponentGetValue2(controls, "mMousePosition")
    if type(x) ~= "number" or type(y) ~= "number" then return end
    EntitySetTransform(feather, x, y)
    ComponentSetValue2(velocity, "mVelocity", 0, 0)
    ComponentSetValue2(phase, "value_float", GameGetFrameNum())
    ComponentSetValue2(phase, "value_int", 1)
    local active = {}
    for _, other in ipairs(EntityGetWithTag("spellcraft_feather_probe") or {}) do
        if EntityGetIsAlive(other) then
            local p, shot = component(other, "VariableStorageComponent"), component(other, "ProjectileComponent")
            if p and shot and ComponentGetValue2(p, "value_int") == 1
                and ComponentGetValue2(shot, "mWhoShot") == owner then
                active[#active+1] = {entity=other, phase=p, projectile=shot,
                    frame=ComponentGetValue2(p, "value_float") or 0}
            end
        end
    end
    table.sort(active, function(a,b)
        if a.frame == b.frame then return a.entity < b.entity end
        return a.frame < b.frame
    end)
    for i = 1, #active - 3 do
        local old = active[i]
        -- Cancel before removal, never use the contact/expiration path.
        ComponentSetValue2(old.phase, "value_int", 3)
        for _, sprite in ipairs(EntityGetComponentIncludingDisabled(old.entity, "SpriteComponent") or {}) do
            EntitySetComponentIsEnabled(old.entity, sprite, false)
        end
        EntitySetComponentIsEnabled(old.entity, old.projectile, false)
        EntityRemoveComponent(old.entity, old.projectile)
    end
    return
end

local x, y = EntityGetTransform(feather)
local seen, selected, distance, dx, dy = {}, nil, nil, nil, nil
for _, tag in ipairs({"player_unit", "enemy", "hittable"}) do
    for _, entity in ipairs(EntityGetInRadiusWithTag(x, y, 24, tag) or {}) do
        if entity ~= feather and not seen[entity] then
            seen[entity] = true
            local character = component(entity, "CharacterDataComponent")
            local motion = character or component(entity, "VelocityComponent")
            if EntityGetIsAlive(entity) and motion and component(entity, "DamageModelComponent") then
                local ex, ey = EntityGetFirstHitboxCenter(entity)
                if ex and ey then
                    local d = (ex-x)^2 + (ey-y)^2
                    local vx, vy = ComponentGetValue2(motion, "mVelocity")
                    if character and ComponentGetValue2(character, "is_on_ground") then vy = 0 end
                    if type(vx) == "number" and type(vy) == "number" then
                        local length = math.sqrt(vx*vx + vy*vy)
                        if d <= 100 and length >= 1 and (not distance or d < distance or
                                (d == distance and entity < selected)) then
                            selected, distance, dx, dy = entity, d, vx/length, vy/length
                        end
                    end
                end
            end
        end
    end
end
if selected then
    -- Hide only the carrier marker; native expiration still releases the payload.
    for _, sprite in ipairs(EntityGetComponentIncludingDisabled(feather, "SpriteComponent") or {}) do
        EntitySetComponentIsEnabled(feather, sprite, false)
    end
    -- Direction must be nonzero before native expiration releases its payload.
    ComponentSetValue2(phase, "value_int", 2)
    ComponentSetValue2(velocity, "mVelocity", dx * 200, dy * 200)
    ComponentSetValue2(projectile, "lifetime", 1)
    -- The payload is already armed: an unsupported movement model must not stop it.
    local ok, applied, reason = pcall(function()
        local speed = dofile("mods/spellcraft/extensions/hestiagores/angelic_feather/speed.lua")
        return speed.apply(selected)
    end)
    if ok and applied then
        GamePrint("Pluma: velocidad +40% (5 s)")
    else
        print("[SpellCraft Feather] speed: " .. tostring(ok and reason or applied))
        GamePrint("Pluma: contacto detectado")
    end
end
