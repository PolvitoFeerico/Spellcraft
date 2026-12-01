-- Stage 009: actual wand consumer; no global modification of other spells.
local M={}
local ROOT="mods/spellcraft/materials/azerite/"
local primordial=dofile("mods/spellcraft/api/primordial.lua")
local biology=dofile("mods/spellcraft/api/azerite_biology.lua")
local definition=dofile(ROOT.."definition.lua")
local RESERVE_TAG="spellcraft_azerite_reserve_v1"
local J_PER_MANA=1000 -- provisional game balance; not SI conversion
local BASE_ARCANE_J=1000
local function finite(x) return type(x)=="number" and x==x and math.abs(x)<math.huge end
local function wand_of(player)
    if not player or player==0 or not EntityGetIsAlive(player)
        or EntityHasTag(player,"spellcraft_spirit") then return nil end
    local inv=EntityGetFirstComponent(player,"Inventory2Component")
    if not inv then return nil end
    local wand=ComponentGetValue2(inv,"mActiveItem")
    if not wand or wand==0 or not EntityGetIsAlive(wand) or EntityGetRootEntity(wand)~=player then return nil end
    local ability=EntityGetFirstComponentIncludingDisabled(wand,"AbilityComponent")
    if not ability or not ComponentGetValue2(ability,"use_gun_script") then return nil end
    return wand
end
-- Restrict acquisition to a pure, actual carried material container. Sum the
-- vector rather than guessing whether its material-ID index is zero based.
local function contents(item)
    local list=EntityGetComponentIncludingDisabled(item,"MaterialInventoryComponent") or {}
    if #list~=1 then return nil end
    local counts=ComponentGetValue2(list[1],"count_per_material_type")
    if type(counts)~="table" then return nil end
    local total,nonzero=0,0
    for _,v in pairs(counts) do
        if not finite(v) or v<0 then return nil end
        if v>0 then nonzero=nonzero+1;total=total+v end
    end
    if nonzero>1 or total~=math.floor(total) or total>2147483647 then return nil end
    local id=GetMaterialInventoryMainMaterial(item,false)
    if total==0 then return 0,nil end
    if not finite(id) or id<=0 then return nil end
    return total,CellFactory_GetName(id)
end
local function acquire(player,wand)
    -- Never initialize over an existing (even malformed) reserve.
    if #(EntityGetComponentIncludingDisabled(wand,"VariableStorageComponent",RESERVE_TAG) or {})>0 then return nil end
    for _,item in ipairs(GameGetAllInventoryItems(player) or {}) do
        if item~=wand and EntityGetIsAlive(item) and EntityGetRootEntity(item)==player
            and EntityGetFirstComponentIncludingDisabled(item,"PotionComponent") then
            local count,name=contents(item)
            local f=name and definition.describe(name)
            if count and count>=1 and f and f.primordial_initial_j_kg>0 then
                -- AddMaterialInventoryMaterial sets the count, not a delta.
                -- Verify acquisition BEFORE creating a reserve. Never retry
                -- or refund an uncertain mutation.
                AddMaterialInventoryMaterial(item,name,count-1)
                local remaining,after=contents(item)
                if remaining~=count-1 or (remaining>0 and after~=name) then return nil end
                return primordial.create(wand,name,1)
            end
        end
    end
end
function M.prepare(context,requested_mana)
    if not context or context==0 or not EntityGetIsAlive(context) then return nil end
    -- Accept the caster or its active wand, never another carried item.
    local player=EntityGetRootEntity(context)
    local wand=wand_of(player)
    if context~=player and context~=wand then return nil end
    if not wand or not finite(requested_mana) or requested_mana<0 then return nil end
    local reserve=primordial.read(wand)
    if not reserve then reserve=acquire(player,wand) end
    local cost=math.min(requested_mana,100000)*J_PER_MANA
    -- First pay the next card's mana cost, then use the remaining frame
    -- allowance for a bounded resonance. No free credit to the wand.
    local wanted=cost+BASE_ARCANE_J*9
    local q
    if reserve and not reserve.depleted then
        q=primordial.draw(wand,wanted,wanted,"arcane_channel")
        if q==nil then return nil end
    else
        -- Direct bioarcane power draws already absorbed energy, not a
        -- newly created mineral reserve. Existing corruption is unchanged.
        q=biology.spend_arcane(player,math.min(wanted,BASE_ARCANE_J*10))
    end
    if not finite(q) or q<=0 then return nil end
    local paid=math.min(q,cost)
    local extra=q-paid
    local factor=extra>=BASE_ARCANE_J*9 and 10 or extra>=BASE_ARCANE_J*4 and 5
        or extra>=BASE_ARCANE_J and 2 or 1
    return {mana_credit=paid/J_PER_MANA,factor=factor,spent_j=q}
end
return M
