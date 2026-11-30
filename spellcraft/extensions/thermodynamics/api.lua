-- EXT-003 public entry point (API v1).
-- Same-state consumers use the scheduler directly. Other states use Globals.
local api=SpellCraftThermodynamics
if api and api.version==1 and api.available() then return api end
return dofile("mods/spellcraft/extensions/thermodynamics/bridge.lua").client()
