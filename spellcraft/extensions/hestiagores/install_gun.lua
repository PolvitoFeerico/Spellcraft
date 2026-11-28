dofile_once("mods/spellcraft/api/hestiagores.lua")

-- Runs after the complete gun_actions.lua, including its appends.
local ok, manifest = pcall(dofile, "mods/spellcraft/extensions/hestiagores/auto_manifest.lua")
if ok and type(manifest) == "table" then
    Hestiagores.register_auto_manifest(manifest, actions or {})
end

Hestiagores.install_gun()
