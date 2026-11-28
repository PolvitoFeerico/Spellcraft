-- Experimental rules; the generator itself knows no concrete mode IDs.
local R = {}
local prefix = "mods/spellcraft/extensions/hestiagores/"
local bullet = "data/entities/projectiles/deck/bullet.xml"
local heavy = "data/entities/projectiles/deck/bullet_heavy.xml"
local specs = {{"fuse",0},{"drop",850}}

function R.configure(g)
    for _, spec in ipairs(specs) do
        local id = "engine_lab." .. spec[1]
        local target = prefix .. "generated_" .. spec[1] .. "_bullet.xml"
        assert(g.register_rule(id, {
            VelocityComponent={gravity_y=spec[2]},
            ProjectileComponent={speed_min=0,speed_max=0,die_on_low_velocity=0},
        }, {reuse={[bullet]=target}}))
        -- Preserve the already validated BULLET exception and its early creation.
        ModTextFileSetContent(target, assert(g.build_variant(id, bullet)))
    end
end

function R.summarize(summary)
    if not summary then return nil end
    local function status(path, name)
        return (summary.paths[path] or {})["engine_lab." .. name] or "NOT DISCOVERED"
    end
    local function ready(value) return value == "READY" or value == "REUSED" end
    local fuse, drop = status(heavy,"fuse"), status(heavy,"drop")
    summary.heavy = ready(fuse) and ready(drop)
    summary.heavy_reason = summary.heavy and "READY" or (not ready(fuse) and fuse or drop)
    summary.bullet = ready(status(bullet,"fuse")) and ready(status(bullet,"drop"))
    return summary
end

return R
