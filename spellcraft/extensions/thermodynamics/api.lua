-- EXT-003 public entry point (API v1). Same Lua state as SpellCraft init.lua.
-- Does not attach a provider, patch memory, create another mailbox or reset it.
local api=SpellCraftThermodynamics
if not api or api.version~=1 or not api.available() then
    return nil,"thermodynamics unavailable in this Lua state"
end
return api
