dofile_once("mods/spellcraft/api/hestiagores.lua")

-- Runs after the complete gun_actions.lua, including its appends.
-- Register only ordinary projectile cards whose declared paths are all covered.
local ok, manifest = pcall(dofile, "mods/spellcraft/extensions/hestiagores/auto_manifest.lua")
if ok and type(manifest) == "table" then
    for _, action in ipairs(actions or {}) do
        if action.type == ACTION_TYPE_PROJECTILE and type(action.related_projectiles) == "table"
            and #action.related_projectiles > 0 then
            for _, mode in ipairs({"fuse","drop"}) do
                local paths, complete = {}, true
                for _, original in ipairs(action.related_projectiles) do
                    local entry = manifest[original]
                    if type(entry) ~= "table" or type(entry[mode]) ~= "string" then
                        complete = false
                        break
                    end
                    paths[original] = entry[mode]
                end
                if complete then
                    Hestiagores.register_auto_adapter("engine_lab." .. mode, action.id, paths)
                end
            end
        end
    end
end

Hestiagores.install_gun()
