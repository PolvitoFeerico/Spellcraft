dofile_once("mods/spellcraft/core/categories.lua")
local modes, warnings = {}, {}
local api = { version = 4 }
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
    modes[id] = { id = id, priority = priority, adapters = {}, auto_adapters = {}, declarations = {}, auto_status = {} }
    return true
end

-- Deferred delivery uses the native death-trigger carrier; ordinary projectile
-- actions are eligible by default, subject to the author predicate and veto.
function api.register_deferred_mode(id, priority, carrier, accepts)
    if not xml(carrier) or (accepts ~= nil and type(accepts) ~= "function") then
        return nil, "invalid deferred delivery"
    end
    local ok, content = pcall(ModTextFileGetContent, carrier)
    if not ok or type(content) ~= "string" or not content:match("<Entity[%s>]")
        or not content:match("<ProjectileComponent[%s>/]") then
        return nil, "missing or invalid carrier"
    end
    local registered, reason = api.register_mode(id, priority)
    if not registered then return nil, reason end
    modes[id].deferred = { carrier = carrier, accepts = accepts }
    return true
end

local function deferred_candidate(mode, action)
    if mode.deferred and action and action.type == ACTION_TYPE_PROJECTILE then
        return mode.deferred
    end
end

local function catalog_action(id)
    for _, action in ipairs(actions or {}) do
        if action.id == id then return action end
    end
end

-- Contract: the variant XML directly inherits the original projectile through Base.
-- Validate once during registration. Callbacks cannot replace the original gun state.
local function register_adapter(mode, action_id, variants, accepts, automatic)
    local m = modes[mode]
    if not m or m.deferred or not identifier(action_id) or type(variants) ~= "table" or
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
    local manifest_modes = {}
    for _, entry in pairs(manifest) do
        if type(entry) == "table" then
            for id in pairs(entry) do manifest_modes[id] = true end
        end
    end
    local ids = {}
    for id in pairs(modes) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, action in ipairs(catalog) do
        if type(action) == "table" and identifier(action.id) then
            for _, id in ipairs(ids) do
                local mode = modes[id]
                local declaration = mode.declarations[action.id]
                local status
                if declaration and declaration.status == "incompatible" then
                    status = "declared_incompatible"
                elseif mode.deferred then
                    status = "deferred_mode"
                elseif mode.auto_adapters[action.id] then
                    status = "registered"
                elseif action.type ~= ACTION_TYPE_PROJECTILE then
                    status = "not_ordinary_projectile"
                elseif type(action.related_projectiles) ~= "table" or #action.related_projectiles == 0 then
                    status = "no_declared_paths"
                else
                    local paths, complete = {}, true
                    for _, original in ipairs(action.related_projectiles) do
                        if not xml(original) then
                            status, complete = "invalid_declared_path", false
                            break
                        end
                        local entry = manifest[original]
                        if type(entry) ~= "table" or type(entry[id]) ~= "string" then
                            status, complete = "missing_variant", false
                            break
                        end
                        paths[original] = entry[id]
                    end
                    if complete then
                        local ok = api.register_auto_adapter(id, action.id, paths)
                        if ok then
                            report.registered = report.registered + 1
                            status = "registered"
                        else
                            report.rejected = report.rejected + 1
                            status = "invalid_variant"
                        end
                    end
                end
                if manifest_modes[id] or not mode.auto_status[action.id] then
                    mode.auto_status[action.id] = status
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
    if deferred_candidate(m, catalog_action(action_id)) then return "deferred" end
    if m.adapters[action_id] then return "specific" end
    if m.auto_adapters[action_id] then return "automatic" end
    return "none"
end

-- Semantic compatibility is explicitly declared by the mode author.
-- A registered adapter alone is not evidence of the physical result.
function api.declare_compatibility(mode, action_id, status, reason)
    local m = modes[mode]
    if not m or not identifier(action_id) or type(reason) ~= "string" or not reason:match("%S")
        or (status ~= "compatible" and status ~= "partial" and status ~= "incompatible") then
        return nil, "invalid compatibility declaration"
    end
    if m.declarations[action_id] then return nil, "duplicate compatibility declaration" end
    if status == "partial" and not m.adapters[action_id] then
        return nil, "partial compatibility requires a specific adapter"
    end
    if status == "compatible" and not (m.adapters[action_id] or m.auto_adapters[action_id] or deferred_candidate(m, catalog_action(action_id))) then
        return nil, "compatible declaration requires an adapter"
    end
    m.declarations[action_id] = {status=status, reason=reason}
    return true
end

function api.compatibility(mode, action_id)
    local m = modes[mode]
    if not m or not identifier(action_id) then return nil, "unknown mode or invalid action ID" end
    local declared = m.declarations[action_id]
    local adapter = m.adapters[action_id] or m.auto_adapters[action_id] or deferred_candidate(m, catalog_action(action_id))
    return {
        status = declared and declared.status or "unknown",
        reason = declared and declared.reason or nil,
        source = api.adapter_source(mode, action_id),
        automatic_status = declared and declared.status == "incompatible" and "declared_incompatible"
            or (m.auto_adapters[action_id] and "registered" or m.auto_status[action_id] or "not_evaluated"),
        conditional = adapter ~= nil and adapter.accepts ~= nil,
        can_attempt = adapter ~= nil and not (declared and declared.status == "incompatible"),
    }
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
        local adapter = mode.adapters[action.id] or mode.auto_adapters[action.id] or deferred_candidate(mode, action)
        local declared = mode.declarations[action.id]
        if adapter and not (declared and declared.status == "incompatible") then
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
                winner, selected = mode, adapter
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

-- Open a native child shot without drawing another card. The target has
-- already been drawn and paid for by Noita; invoke its original play once.
local function play_deferred(carrier, play, action, ...)
    local outer_state, outer_scope, outer_emission = c, scope, emission
    local child = {}
    for key, value in pairs(outer_state) do child[key] = value end
    BeginProjectile(carrier)
    BeginTriggerDeath()
    c, scope, emission = child, {}, nil
    local ok, result = pcall(play, action, ...)
    if ok then
        ok, result = pcall(function()
            register_action(child)
            SetProjectileConfigs()
        end)
    end
    c, scope, emission = outer_state, outer_scope, outer_emission
    EndTrigger()
    EndProjectile()
    if not ok then error(result, 0) end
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
        local delivery
        emission = nil
        if not reflecting and scope and next(scope) and
            (action.type == ACTION_TYPE_PROJECTILE or action.type == ACTION_TYPE_STATIC_PROJECTILE
                or action.type == ACTION_TYPE_MATERIAL) then
            local pending = scope
            scope = {}
            delivery = resolve(pending, action)
            emission = delivery and delivery.paths or nil
        end
        local ok, result
        if delivery and delivery.carrier then
            ok, result = pcall(play_deferred, delivery.carrier, play, action, ...)
        else
            ok, result = pcall(play, action, ...)
        end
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

