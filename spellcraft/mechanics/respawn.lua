-- Logical death, checkpoint return and spiritual recovery in the same world.
-- Keep the original player entity until the respawn is complete; no native
-- binary patch, new player, inventory transfer or world restart.
local R = {}
local checkpoint = dofile("mods/spellcraft/mechanics/checkpoint.lua")
local spirit = dofile("mods/spellcraft/mechanics/spirit.lua")
local death_screen,flush_damage
function R.configure(screen,flush)
    death_screen,flush_damage=screen,flush
end
function R.surrender(player) return spirit.surrender(player) end
local function finite(n)
    return type(n)=="number" and n==n and math.abs(n)<math.huge
end
local function get_destination()
    -- Unlimited fallback when no Holy Mountain checkpoint remains.
    local x=tonumber(MagicNumbersGetValue("DESIGN_PLAYER_START_POS_X"))
    local y=tonumber(MagicNumbersGetValue("DESIGN_PLAYER_START_POS_Y"))
    if finite(x) and finite(y) then return x,y end
end
local owned={}
local function get_model(player)
    if type(player)~="number" or player<=0 or not EntityGetIsAlive(player)
        or not EntityHasTag(player,"player_unit")
        or EntityHasTag(player,"polymorphed_player") then return nil end
    return EntityGetFirstComponent(player,"DamageModelComponent")
end
function R.update_player(player)
    if GameHasFlagRun("spellcraft_run_surrendered") then return end
    if spirit.active(player) then spirit.update(player); return end
    local model=get_model(player)
    if not model then return end
    -- Respect explicit native/scripted kills and the normal completed ending.
    if GameHasFlagRun("ending_game_completed") then
        if owned[player]==model then
            ComponentSetValue2(model,"wait_for_kill_flag_on_death",false)
            owned[player]=nil
        end
        return
    end
    if ComponentGetValue2(model,"kill_now") then return end
    local x,y=get_destination()
    local hp=ComponentGetValue2(model,"hp")
    local max_hp=ComponentGetValue2(model,"max_hp")
    if x==nil or y==nil or not finite(hp) or not finite(max_hp) or max_hp<=0 then
        -- Do not keep a player in a deferred-death state without a destination.
        if owned[player]==model then
            ComponentSetValue2(model,"wait_for_kill_flag_on_death",false)
            owned[player]=nil
        end
        return
    end
    if not ComponentGetValue2(model,"wait_for_kill_flag_on_death") then
        ComponentSetValue2(model,"wait_for_kill_flag_on_death",true)
        owned[player]=model
    end
    -- Use the native lethal threshold; do not trigger on positive low HP.
    if hp>0 then return end
    if flush_damage then flush_damage() end
    local next_state
    x,y,next_state=checkpoint.destination(x,y)
    if spirit.enter(player,model,x,y) then
        checkpoint.commit(next_state)
        if death_screen then death_screen.open(player) end
        return
    end
    -- Retain the entity and its existing state. Full HP is provisional.
    EntitySetTransform(player,x,y)
    local character=EntityGetFirstComponent(player,"CharacterDataComponent")
    if character then ComponentSetValue2(character,"mVelocity",0,0) end
    ComponentSetValue2(model,"hp",max_hp)
    checkpoint.commit(next_state)
end
function R.update()
    local live={}
    for _,player in ipairs(EntityGetWithTag("player_unit") or {}) do
        live[player]=true
        R.update_player(player)
    end
    for player in pairs(owned) do
        if not live[player] then owned[player]=nil end
    end
end
return R
