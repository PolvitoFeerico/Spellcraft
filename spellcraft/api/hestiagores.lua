dofile_once("mods/spellcraft/core/categories.lua")
local modes, warnings = {}, {}
local api = { version = 2 }
Hestiagores = api

local function identifier(value)
    return type(value) == "string" and value:match("^[%w_][%w_.-]*$") ~= nil
end

local function finite(value)
    return type(value) == "number" and value > -math.huge and value < math.huge
end

local function xml(path)
    return type(path) == "string" and (path:match("^mods/") or path:match("^data/"))
        and path:match("^[%w_./-]+%.xml$") and not path:find("..", 1, true)
end

function api.register_mode(id, priority)
    if not identifier(id) or not finite(priority) then return nil, "invalid mode ID or priority" end
    if modes[id] then return nil, "duplicate mode: " .. id end
    modes[id] = { id = id, priority = priority, adapters = {}, auto_adapters = {} }
    return true
end

-- Contract: the variant XML directly inherits the original projectile through Base.
-- Validate once during registration. Callbacks cannot replace the original gun state.
local function register_adapter(mode, action_id, variants, accepts, automatic)
    local m = modes[mode]
    if not m or not identifier(action_id) or type(variants) ~= "table" or
        not next(variants) or (accepts ~= nil and type(accepts) ~= "function") then
        return nil, "invalid adapter"
    end
    local target = automatic and m.auto_adapters or m.adapters
    if target[action_id] then return nil, "duplicate adapter: " .. action_id end
    local paths = {}
    for original, variant in pairs(variants) do
        if not xml(original) or not xml(variant) or original == variant then return nil, "invalid XML path" end
        local ok, content = pcall(ModTextFileGetContent, variant)
        local base = ok and type(content) == "string" and content:gsub("<!%-%-.-%-%->", "")
            :match('^%s*<Entity[^>]*>%s*<Base%s+file="([^"]+)"')
        if base ~= original then return nil, "missing variant or unexpected Base: " .. variant end
        paths[original] = variant
    end
    target[action_id] = { paths = paths, accepts = accepts }
    return true
end

function api.register_adapter(mode, action_id, variants, accepts)
    return register_adapter(mode, action_id, variants, accepts, false)
end

-- Specific adapters override automatic ones within the same mode.
-- An explicit rejection is respected; no implicit retry of that mode.
function api.register_auto_adapter(mode, action_id, variants)
    return register_adapter(mode, action_id, variants, nil, true)
end

-- Manifest format: [original XML] = { [full mode ID] = variant XML }.
-- Only register complete coverage of declared projectile paths per mode.
-- No action is executed here; explicit adapters retain precedence.
function api.register_auto_manifest(manifest, catalog)
    if type(manifest) ~= "table" or type(catalog) ~= "table" then
        return nil, "invalid manifest or catalog"
    end
    local report = { registered = 0, rejected = 0 }
    local ids = {}
    for id in pairs(modes) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, action in ipairs(catalog) do
        if type(action) == "table" and identifier(action.id) and
            action.type == ACTION_TYPE_PROJECTILE and type(action.related_projectiles) == "table" and
            #action.related_projectiles > 0 then
            for _, id in ipairs(ids) do
                local paths, complete = {}, true
                for _, original in ipairs(action.related_projectiles) do
                    local entry = manifest[original]
                    if not xml(original) or type(entry) ~= "table" or type(entry[id]) ~= "string" then
                        complete = false
                        break
                    end
                    paths[original] = entry[id]
                end
                if complete and not modes[id].auto_adapters[action.id] then
                    local ok = api.register_auto_adapter(id, action.id, paths)
                    if ok then report.registered = report.registered + 1
                    else report.rejected = report.rejected + 1 end
                end
            end
        end
    end
    return report
end

-- Describes registration, not the physical result of a cast.
function api.adapter_source(mode, action_id)
    local m = modes[mode]
    if not m then return nil, "unknown mode" end
    if m.adapters[action_id] then return "specific" end
    if m.auto_adapters[action_id] then return "automatic" end
    return "none"
end

local scope, emission
function api.declare_card(def, mode)
    if type(actions) ~= "table" or type(def) ~= "table" or not identifier(def.id) or
        not modes[mode] or type(def.name) ~= "string" or type(def.description) ~= "string" or
        type(def.sprite) ~= "string" or type(def.spawn_level) ~= "string" or
        type(def.spawn_probability) ~= "string" or not finite(def.price) or
        (def.mana ~= nil and not finite(def.mana)) or
        (def.max_uses ~= nil and (not finite(def.max_uses) or def.max_uses < 1 or def.max_uses % 1 ~= 0)) or
        def.action ~= nil or (def.type ~= nil and def.type ~= ACTION_TYPE_HESTIAGORES) then
        return nil, "invalid card definition"
    end
    for _, card in ipairs(actions) do
        if card.id == def.id then return nil, "duplicate card: " .. def.id end
    end
    local card = {}
    for key, value in pairs(def) do card[key] = value end
    card.type = ACTION_TYPE_HESTIAGORES
    card.action = function()
        if not reflecting and scope then scope[mode] = true end
        draw_actions(1, true)
    end
    table.insert(actions, card)
    return true
end

local function properties(action)
    local state = {}
    for key, value in pairs(c) do
        local t = type(value)
        if t == "string" or t == "boolean" or t == "number" then state[key] = value end
    end
    return {id = action.id, type = action.type, mana = action.mana, state = state,
        permanent = action.permanently_attached == true, uses_remaining = action.uses_remaining}
end

local function resolve(pending, action)
    local winner, selected
    for id in pairs(pending) do
        local mode = modes[id]
        local adapter = mode.adapters[action.id] or mode.auto_adapters[action.id]
        if adapter then
            local ok, accept = true, true
            if adapter.accepts then ok, accept = pcall(adapter.accepts, properties(action)) end
            if not ok then
                local key = id .. "/" .. action.id
                if not warnings[key] then
                    warnings[key] = tostring(accept)
                    print("[Hestiagores] " .. key .. ": " .. warnings[key])
                end
            elseif accept == true and (not winner or mode.priority > winner.priority or
                    (mode.priority == winner.priority and mode.id < winner.id)) then
                winner, selected = mode, adapter.paths
            end
        end
    end
    return selected
end

function api.diagnostics()
    local result = {}
    for key, value in pairs(warnings) do result[key] = value end
    return result
end

local installed = false
function api.install_gun()
    if installed then return end
    installed = true
    local start, draw, play, finish = _start_shot, draw_shot, play_action, _draw_actions_for_shot

    function _start_shot(...)
        scope, emission = {}, nil
        return start(...)
    end

    function draw_shot(shot, ...)
        local parent, outer = scope, emission
        if shot ~= root_shot or not scope then scope = {} end
        emission = nil
        local ok, result = pcall(draw, shot, ...)
        scope, emission = parent, outer
        if not ok then error(result, 0) end
        return result
    end

    function play_action(action, ...)
        local parent = emission
        emission = nil
        if not reflecting and scope and next(scope) and
            (action.type == ACTION_TYPE_PROJECTILE or action.type == ACTION_TYPE_STATIC_PROJECTILE
                or action.type == ACTION_TYPE_MATERIAL) then
            local pending = scope
            scope = {}
            emission = resolve(pending, action)
        end
        local ok, result = pcall(play, action, ...)
        emission = parent
        if not ok then scope = nil; error(result, 0) end
        return result
    end

    for _, name in ipairs({"add_projectile", "add_projectile_trigger_timer",
            "add_projectile_trigger_hit_world", "add_projectile_trigger_death"}) do
        local original = _G[name]
        _G[name] = function(path, ...)
            if emission and not reflecting then path = emission[path] or path end
            return original(path, ...)
        end
    end

    function _draw_actions_for_shot(...)
        local ok, result = pcall(finish, ...)
        scope, emission = nil, nil
        if not ok then error(result, 0) end
        return result
    end
end

