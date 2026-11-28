-- EXT-001: conservative automatic XML adapter discovery at mod initialization.
-- No spell actions are executed and no files are written during a shot.
local G = {}
local PREFIX = "mods/spellcraft/extensions/hestiagores/"
local MAIN = "data/scripts/gun/gun_actions.lua"
local MANIFEST = PREFIX .. "auto_manifest.lua"

local function valid_path(p)
    return type(p) == "string" and (p:match("^data/") or p:match("^mods/"))
        and p:match("^[%w_./-]+%.xml$") and not p:find("..", 1, true)
        and not p:find("//", 1, true)
end

local function read(path)
    local ok, content = pcall(ModTextFileGetContent, path)
    if ok and type(content) == "string" and #content > 0 then return content end
end

local function write(path, content)
    local ok = pcall(ModTextFileSetContent, path, content)
    return ok and read(path) == content
end

local function hash(path, seed, factor)
    for i = 1, #path do seed = (seed * factor + path:byte(i)) % 2147483647 end
    return string.format("%08x", seed)
end

-- This is a conservative structural recognizer, not a general XML parser.
-- Inheritance must be a single chain; require explicit, unambiguous movement
-- overrides on the candidate itself. Reject components with complex motion.
-- Parse complete attribute names and quoted values, never suffixes or text
-- inside values. XML attribute names can include dots (Noita vector fields).
local function attributes(tag, name, selfclose)
    local rest = tag:sub(#name + 1)
    if selfclose then rest = rest:gsub("/%s*$", "") end
    local result = {}
    while rest:match("%S") do
        local key, quote, pos = rest:match("^%s+([%a_:][%w_.:-]*)%s*=%s*([\"'])()")
        if not key or result[key] ~= nil then return nil end
        local last = rest:find(quote, pos, true)
        if not last then return nil end
        result[key] = rest:sub(pos, last - 1)
        rest = rest:sub(last + 1)
    end
    return result
end

local function inspect(content)
    -- A UTF-8 BOM is valid at the beginning of an XML document.
    if content:sub(1, 3) == string.char(239, 187, 191) then
        content = content:sub(4)
    end
    content = content:gsub("<!%-%-.-%-%->", ""):gsub("^%s*<%?xml.-%?>", "")
    local stack, base, root_seen, closed = {}, nil, false, false
    local counts = {VelocityComponent=0, ProjectileComponent=0}
    local cursor = 1
    local function reject(reason)
        return nil, nil, reason
    end
    local function unexpected_text(fragment)
        local pos = fragment:find("%S")
        local bytes = {}
        if pos then
            for i = pos, math.min(pos + 7, #fragment) do
                bytes[#bytes+1] = string.format("%02X", fragment:byte(i))
            end
        end
        return "TEXT BYTES " .. table.concat(bytes, " ")
    end
    while true do
        local first, last, tag = content:find("<([^<>]+)>", cursor)
        if not first then
            if content:sub(cursor):match("%S") then return reject(unexpected_text(content:sub(cursor))) end
            break
        end
        if content:sub(cursor, first-1):match("%S") then return reject(unexpected_text(content:sub(cursor, first-1))) end
        cursor = last + 1
        if tag:match("^/") then
            local name = tag:match("^/([%w_]+)%s*$")
            if not name or stack[#stack] ~= name then return reject("CLOSING TAG " .. tostring(name) .. " EXPECTED " .. tostring(stack[#stack])) end
            table.remove(stack)
            if #stack == 0 then closed = true end
        else
            local name = tag:match("^([%w_]+)")
            if not name or closed then return reject("INVALID OR EXTRA TAG " .. tostring(name)) end
            local parent = stack[#stack]
            local selfclose = tag:match("/%s*$") ~= nil
            local attrs = attributes(tag, name, selfclose)
            if not attrs then return reject("INVALID ATTRIBUTES " .. name) end
            if attrs._remove_from_base ~= nil or attrs._enabled == "0" then
                return reject("DISABLED OR REMOVED " .. name)
            end
            if #stack == 0 then
                if root_seen or name ~= "Entity" or selfclose then return reject("INVALID ROOT " .. name) end
                root_seen = true
            elseif name == "Entity" then
                return reject("CHILD ENTITY") -- child entities may implement independent movement
            elseif name == "Base" then
                if #stack ~= 1 or parent ~= "Entity" or base then return reject("AMBIGUOUS BASE") end
                base = attrs.file
                if not valid_path(base) then return reject("INVALID BASE PATH " .. tostring(base)) end
            elseif name == "LuaComponent" or name:match("^Physics") or
                name == "SimplePhysicsComponent" or name == "HomingComponent" or
                name == "SineWaveComponent" or name == "SetStartVelocityComponent" or
                name == "ArcComponent" or name == "BlackHoleComponent" or
                name == "TeleportProjectileComponent" or name == "LightningComponent" then
                return reject("COMPLEX COMPONENT " .. name)
            elseif counts[name] ~= nil then
                if not (#stack == 1 or (#stack == 2 and parent == "Base")) then return reject("NESTED COMPONENT " .. name) end
                counts[name] = counts[name] + 1
                if counts[name] > 1 then return reject("DUPLICATE COMPONENT " .. name) end
            end
            if not selfclose then stack[#stack+1] = name end
        end
    end
    if not root_seen or not closed or #stack ~= 0 then return reject("INCOMPLETE XML") end
    return counts, base
end

local function eligible(path)
    local visited = {}
    for depth = 1, 16 do
        if visited[path] then return false, "BASE CYCLE: " .. path end
        visited[path] = true
        local content = read(path)
        if not content then return false, "READ FAILED: " .. path end
        local counts, parent, reason = inspect(content)
        if not counts then
            return false, "XML REJECTED: " .. tostring(reason) .. " @ " .. path
        end
        if depth == 1 and (counts.VelocityComponent ~= 1 or counts.ProjectileComponent ~= 1) then
            return false, "COMPONENT COUNT: " .. counts.VelocityComponent .. "/" .. counts.ProjectileComponent
        end
        if not parent then return true end
        path = parent
    end
    return false, "BASE DEPTH LIMIT"
end

local function discover()
    local paths = {}
    local function scan(source)
        local content = read(source)
        if not content then return end
        -- Static discovery only. Actual action metadata is checked later.
        local function collect(fragment)
            for path in fragment:gmatch('"([^"\r\n]+)"') do
                if valid_path(path) then paths[path] = true end
            end
            for path in fragment:gmatch("'([^'\r\n]+)'") do
                if valid_path(path) then paths[path] = true end
            end
        end
        for fragment in content:gmatch("related_projectiles%s*=%s*{(.-)}") do collect(fragment) end
    end
    scan(MAIN)
    if type(ModLuaFileGetAppends) == "function" then
        local ok, appends = pcall(ModLuaFileGetAppends, MAIN)
        if ok and type(appends) == "table" then
            for _, source in ipairs(appends) do
                if type(source) == "string" then scan(source) end
            end
        end
    end
    return paths
end

-- Rules are registered in the initialization Lua context, not the gun context.
local rules = {}
local allowed = {
    VelocityComponent = {gravity_y=true},
    ProjectileComponent = {speed_min=true, speed_max=true, die_on_low_velocity=true},
}
local function sorted_keys(t)
    local keys = {}
    for key in pairs(t) do keys[#keys+1] = key end
    table.sort(keys)
    return keys
end

function G.register_rule(id, overrides, options)
    options = options or {}
    if type(id) ~= "string" or not id:match("^[%w_][%w_.-]*$") or rules[id]
        or type(overrides) ~= "table" or not next(overrides) or type(options) ~= "table"
        or (options.accepts ~= nil and type(options.accepts) ~= "function")
        or (options.reuse ~= nil and type(options.reuse) ~= "table") then
        return nil, "invalid or duplicate generation rule"
    end
    local copy, reuse = {}, {}
    for component, fields in pairs(overrides) do
        if not allowed[component] or type(fields) ~= "table" or not next(fields) then
            return nil, "unsupported component"
        end
        copy[component] = {}
        for key, value in pairs(fields) do
            if not allowed[component][key] or type(value) ~= "number" or value ~= value
                or math.abs(value) == math.huge
                or (key == "die_on_low_velocity" and value ~= 0 and value ~= 1) then
                return nil, "unsupported field or value"
            end
            copy[component][key] = value
        end
    end
    for original, variant in pairs(options.reuse or {}) do
        if not valid_path(original) or not valid_path(variant) or original == variant then
            return nil, "invalid reusable variant"
        end
        reuse[original] = variant
    end
    rules[id] = {overrides=copy, accepts=options.accepts, reuse=reuse}
    return true
end

function G.build_variant(id, path)
    local rule = rules[id]
    if not rule or not valid_path(path) then return nil, "unknown rule or invalid path" end
    local lines = {"<Entity>", '    <Base file="' .. path .. '">'}
    for _, component in ipairs(sorted_keys(rule.overrides)) do
        local fields, attrs = rule.overrides[component], {}
        for _, key in ipairs(sorted_keys(fields)) do
            attrs[#attrs+1] = key .. '="' .. tostring(fields[key]) .. '"'
        end
        lines[#lines+1] = "        <" .. component .. " " .. table.concat(attrs, " ") .. " />"
    end
    lines[#lines+1] = "    </Base>"
    lines[#lines+1] = "</Entity>"
    return table.concat(lines, "\n") .. "\n"
end

local function reusable(path, variant)
    local content = variant and read(variant)
    return content and content:gsub("<!%-%-.-%-%->", "")
        :match('^%s*<Entity[^>]*>%s*<Base%s+file="([^"]+)"') == path
end

function G.generate()
    local ids = sorted_keys(rules)
    local found, reserved = #ids > 0 and discover() or {}, {}
    for _, id in ipairs(ids) do
        for path, variant in pairs(rules[id].reuse) do
            reserved[variant] = true
            if reusable(path, variant) then found[path] = true end
        end
    end
    local rows, owners = {}, {}
    local summary = {generated=0, skipped=0, reused=0, paths={}}
    for _, path in ipairs(sorted_keys(found)) do
        local accepted, reason = eligible(path)
        local entries, statuses, generated = {}, {}, false
        summary.paths[path] = statuses
        for _, id in ipairs(ids) do
            local rule = rules[id]
            local variant = rule.reuse[path]
            local allowed_by_rule, rejection = true, nil
            if rule.accepts then
                local ok, result = pcall(rule.accepts, path)
                allowed_by_rule = ok and result == true
                rejection = ok and "RULE REJECTED" or "RULE ERROR: " .. tostring(result)
            end
            if not allowed_by_rule then statuses[id] = rejection
            elseif reusable(path, variant) then
                statuses[id] = "REUSED"
            elseif not accepted then
                variant = nil
                statuses[id] = reason
            else
                local key = id .. "\0" .. path
                local digest = hash(key, 17, 131) .. hash(key, 97, 257)
                variant = PREFIX .. "auto_" .. digest .. ".xml"
                if reserved[variant] or (owners[variant] and owners[variant] ~= key) then
                    statuses[id] = "HASH COLLISION"
                else
                    owners[variant] = key
                    if write(variant, G.build_variant(id, path)) then
                        statuses[id], generated = "READY", true
                    else statuses[id] = "WRITE FAILED" end
                end
            end
            if statuses[id] == "READY" or statuses[id] == "REUSED" then
                entries[#entries+1] = string.format("[%q]=%q,", id, variant)
            end
        end
        if #entries > 0 then
            rows[#rows+1] = string.format("[%q]={%s},", path, table.concat(entries))
            if generated then summary.generated = summary.generated + 1
            else summary.reused = summary.reused + 1 end
        else summary.skipped = summary.skipped + 1 end
    end
    if not write(MANIFEST, "return {\n" .. table.concat(rows,"\n") .. "\n}\n") then
        print("[Hestiagores Auto] MANIFEST ERROR"); return nil
    end
    print(string.format("[Hestiagores Auto] generated=%d skipped=%d reused=%d",summary.generated,summary.skipped,summary.reused))
    return summary
end

return G
