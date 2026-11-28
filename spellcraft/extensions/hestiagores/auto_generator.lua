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

function G.generate()
    local found = discover()
    local paths = {}
    for path in pairs(found) do paths[#paths+1] = path end
    table.sort(paths)
    local rows, owners = {}, {}
    local count, rejected = 0, 0
    local bullet = "data/entities/projectiles/deck/bullet.xml"
    local verified_bullet = read(PREFIX .. "generated_fuse_bullet.xml")
        and read(PREFIX .. "generated_drop_bullet.xml")
    local heavy_generated = false
    local heavy_path = "data/entities/projectiles/deck/bullet_heavy.xml"
    local heavy_reason = "NOT DISCOVERED"
    if found[heavy_path] then
        local accepted, reason = eligible(heavy_path)
        heavy_reason = accepted and "ELIGIBLE; CHECK GENERATION" or reason
    end
    for _, path in ipairs(paths) do
        local id = hash(path, 17, 131) .. hash(path, 97, 257)
        if path == bullet and verified_bullet then
            -- Reuse the earlier validated resource; do not generate a duplicate.
        elseif not owners[id] and eligible(path) then
            owners[id] = path
            local variants = {}
            for _, spec in ipairs({{"fuse",0},{"drop",850}}) do
                local target = PREFIX .. "auto_" .. spec[1] .. "_" .. id .. ".xml"
                local content = string.format([[
<Entity>
    <Base file="%s">
        <VelocityComponent gravity_y="%d" />
        <ProjectileComponent speed_min="0" speed_max="0" die_on_low_velocity="0" />
    </Base>
</Entity>
]], path, spec[2])
                if write(target, content) then
                    variants[spec[1]] = target
                elseif path == heavy_path then
                    heavy_reason = "WRITE FAILED: " .. spec[1]
                end
            end
            if variants.fuse and variants.drop then
                rows[#rows+1] = string.format("[%q]={[\"engine_lab.fuse\"]=%q,[\"engine_lab.drop\"]=%q},",path,variants.fuse,variants.drop)
                count = count + 1
                if path == "data/entities/projectiles/deck/bullet_heavy.xml" then
                    heavy_generated = true
                end
            else rejected = rejected + 1 end
        else
            rejected = rejected + 1
            if path == heavy_path and owners[id] then heavy_reason = "HASH COLLISION" end
        end
    end
    -- The previously verified BULLET variants also cover its trigger/timer cards.
    if verified_bullet then
        rows[#rows+1] = string.format("[%q]={[\"engine_lab.fuse\"]=%q,[\"engine_lab.drop\"]=%q},", bullet,
            PREFIX .. "generated_fuse_bullet.xml", PREFIX .. "generated_drop_bullet.xml")
    end
    local ok = write(MANIFEST, "return {\n" .. table.concat(rows,"\n") .. "\n}\n")
    if not ok then
        print("[Hestiagores Auto] MANIFEST ERROR")
        return nil
    end
    print(string.format("[Hestiagores Auto] generated=%d skipped=%d",count,rejected))
    return {generated=count, skipped=rejected, heavy=heavy_generated, bullet=not not verified_bullet, heavy_reason=heavy_generated and "READY" or heavy_reason}
end

return G
