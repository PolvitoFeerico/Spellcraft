-- Native callback signatures, matching data/scripts/magic/alchemy.lua.
local bio=dofile("mods/spellcraft/materials/azerite/biology.lua")
function ingested_material(material,count)
    bio.exposure(GetUpdatedEntityID(),material,count,"ingestion")
end
function inhaled_material(material,count)
    bio.exposure(GetUpdatedEntityID(),material,count,"inhalation")
end
