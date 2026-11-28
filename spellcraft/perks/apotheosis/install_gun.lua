-- Keep all adjustments in the cast context, never in persistent wand stats.
local W = dofile("mods/spellcraft/perks/apotheosis/wand.lua")
local start, draw_one, finish, register, reload = _start_shot, draw_action, _draw_actions_for_shot, register_action, StartReload
local active, changed = false, {}
local function restore()
    for action, record in pairs(changed) do action.mana = record.original end
    changed, active = {}, false
end
local function scale_cards()
    for _, cards in ipairs({deck, discarded, hand}) do
        for _, action in ipairs(cards) do
            if not changed[action] then
                local cost = action.mana
                if cost == nil then cost = ACTION_MANA_DRAIN_DEFAULT end
                if type(cost) == "number" and cost > 0 then
                    changed[action] = {original=action.mana}
                    action.mana = cost * 0.3
                end
            end
        end
    end
end
local function shorten(frames)
    if type(frames) == "number" and frames > 0 then return math.floor(frames/3 + 0.5) end
    return frames
end
function _start_shot(...)
    restore()
    local result = start(...)
    if not reflecting then
        local ok, eligible = pcall(function() return W.active(GetUpdatedEntityID()) end)
        active = ok and eligible == true
    end
    return result
end
function draw_action(...)
    if active and not reflecting then scale_cards() end
    local ok, result = pcall(draw_one, ...)
    if not ok then restore(); error(result, 0) end
    return result
end
function register_action(state)
    if not active or reflecting or not root_shot or state ~= root_shot.state then return register(state) end
    local fire, original_reload = state.fire_rate_wait, current_reload_time
    state.fire_rate_wait, current_reload_time = shorten(fire), shorten(original_reload)
    local ok, result = pcall(register, state)
    state.fire_rate_wait, state.reload_time, current_reload_time = fire, original_reload, original_reload
    if not ok then error(result, 0) end
    return result
end
-- Native extra_entities merges components into each projectile of this shot.
-- Register child shots too (including Hestiagores deferred payloads).
local register_with_timing = register_action
local damage_extra = "mods/spellcraft/perks/apotheosis/damage_extra.xml"
function register_action(state)
    if not active or reflecting then return register_with_timing(state) end
    local previous = state.extra_entities
    local list = previous or ""
    if not (","..list..","):find(","..damage_extra..",", 1, true) then
        if list ~= "" and list:sub(-1) ~= "," then list = list.."," end
        state.extra_entities = list..damage_extra.."," 
    end
    local ok, result = pcall(register_with_timing, state)
    state.extra_entities = previous
    if not ok then error(result, 0) end
    return result
end
function StartReload(frames, ...)
    if active and not reflecting then frames = shorten(frames) end
    return reload(frames, ...)
end
function _draw_actions_for_shot(...)
    local ok, result = pcall(finish, ...)
    restore()
    if not ok then error(result, 0) end
    return result
end
