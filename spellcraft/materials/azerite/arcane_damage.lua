-- Scale only positive projectile damage, once per projectile. A chain of
-- identical or different modifiers cannot multiply beyond a single tier.
local M={}
local tag="spellcraft_azerite_arcane_scaled"
function M.apply(entity,factor)
    if factor~=2 and factor~=5 and factor~=10 then return end
    if EntityHasTag(entity,tag) then return end
    EntityAddTag(entity,tag)
    for _,p in ipairs(EntityGetComponentIncludingDisabled(entity,"ProjectileComponent") or {}) do
        local v=ComponentGetValue2(p,"damage")
        if type(v)=="number" and v>0 and v<math.huge then ComponentSetValue2(p,"damage",v*factor) end
    end
end
return M
