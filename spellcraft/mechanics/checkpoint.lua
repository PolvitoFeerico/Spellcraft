-- Stage 2: explicitly activated, movable Holy Mountain statue.
local C = {}
local KEY = "spellcraft_respawn_checkpoint_v2"
local TAG = "spellcraft_checkpoint_statue"
local ID_TAG = "spellcraft_checkpoint_id"
local LIVES = 5
local function finite(n)
    return type(n)=="number" and n==n and math.abs(n)<math.huge
end
local function alive(e)
    return type(e)=="number" and e>0 and EntityGetIsAlive(e)
end
local function encode(id,x,y,lives)
    return string.format("%s|%.17g|%.17g|%d",id,x,y,lives)
end
local function read()
    local id,x,y,lives=GlobalsGetValue(KEY,""):match("^([%-]?%d+:[%-]?%d+)|([^|]+)|([^|]+)|(%d+)$")
    x,y,lives=tonumber(x),tonumber(y),tonumber(lives)
    if not id or not finite(x) or not finite(y) or not lives
        or lives<1 or lives>LIVES then return nil end
    return {id=id,x=x,y=y,lives=lives}
end
local function identity(statue)
    if not alive(statue) or not EntityHasTag(statue,TAG) then return nil end
    local c=EntityGetFirstComponentIncludingDisabled(statue,"VariableStorageComponent",ID_TAG)
    if c then
        local id=ComponentGetValue2(c,"value_string")
        if type(id)=="string" and id:match("^[%-]?%d+:[%-]?%d+$") then return id end
    end
end
local function position(statue)
    local x,y=EntityGetTransform(statue)
    if finite(x) and finite(y) then return x,y end
end
function C.spawn(x,y)
    if not finite(x) or not finite(y) then return nil end
    local id=string.format("%d:%d",math.floor(x+0.5),math.floor(y+0.5))
    local flag="spellcraft_checkpoint_statue_spawned_"..id
    if GameHasFlagRun(flag) then return nil end
    -- A second call (generation or migration) must not duplicate a saved statue.
    for _,statue in ipairs(EntityGetWithTag(TAG) or {}) do
        if identity(statue)==id then
            GameAddFlagRun(flag)
            return statue
        end
    end
    local statue=EntityLoad("mods/spellcraft/mechanics/checkpoint/statue.xml",x-48,y-28)
    if not alive(statue) then return nil end
    local c=EntityGetFirstComponentIncludingDisabled(statue,"VariableStorageComponent",ID_TAG)
    if not c then EntityKill(statue); return nil end
    ComponentSetValue2(c,"value_string",id)
    GameAddFlagRun(flag)
    return statue
end
-- Older saves can contain the native co-op respawn marker at spawn_hp's origin.
-- It is independent of the heart, so consuming the heart does not prevent migration.
function C.ensure_existing()
    for _,marker in ipairs(EntityGetWithTag("coop_respawn") or {}) do
        if alive(marker) then
            local x,y=EntityGetTransform(marker)
            C.spawn(x,y)
        end
    end
end
function C.activate(player,statue)
    if not alive(player) or not EntityHasTag(player,"player_unit")
        or EntityHasTag(player,"polymorphed_player")
        or EntityHasTag(player,"spellcraft_spirit") then return false end
    local model=EntityGetFirstComponent(player,"DamageModelComponent")
    if not model then return false end
    local hp=ComponentGetValue2(model,"hp")
    if not finite(hp) or hp<=0 or ComponentGetValue2(model,"kill_now") then return false end
    local id=identity(statue)
    if not id then return false end
    local x,y=position(statue)
    if not x then return false end
    local active=read()
    if active and active.id==id then
        -- A return to the active statue is never a refill.
        C.track(statue)
        GamePrint("Checkpoint activo: "..active.lives.."/5 vidas")
        return true
    end
    GlobalsSetValue(KEY,encode(id,x,y,LIVES))
    GamePrint("Checkpoint activado: 5/5 vidas")
    return true
end
function C.track(statue)
    local active=read()
    if not active or identity(statue)~=active.id then return end
    local x,y=position(statue)
    if x and (x~=active.x or y~=active.y) then
        GlobalsSetValue(KEY,encode(active.id,x,y,active.lives))
    end
end
function C.remaining()
    local active=read()
    return active and active.lives or nil
end
function C.destination(start_x,start_y)
    local active=read()
    if not active then return start_x,start_y,nil end
    local remaining=active.lives-1
    if remaining==0 then return start_x,start_y,"" end
    -- Use the current transform if loaded, otherwise the last saved position.
    for _,statue in ipairs(EntityGetWithTag(TAG) or {}) do
        if identity(statue)==active.id then
            local x,y=position(statue)
            if x then active.x,active.y=x,y end
            break
        end
    end
    -- Reappear alongside the rigid body, not inside its image shape.
    return active.x-24,active.y-8,encode(active.id,active.x,active.y,remaining)
end
function C.commit(next_state)
    if next_state~=nil then GlobalsSetValue(KEY,next_state) end
end
return C
