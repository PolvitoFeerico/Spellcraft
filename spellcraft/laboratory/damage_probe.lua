-- Temporary test inside the existing SpellCraft laboratory. Remove hook after validation.
local P = {}
local player, next_frame, active, index, started = nil,nil,nil,1,false
local results = {}
local cases = {
    {"S","DAMAGE_HOLY",1,1}, {"P","DAMAGE_PROJECTILE",1,1},
    {"R","DAMAGE_HOLY",0.5,1}, {"B","DAMAGE_HOLY",0,1},
    {"D","DAMAGE_HOLY",1,2}, {"N","DAMAGE_HOLY",1,1,true},
}
local function alive(e) return e and e ~= 0 and EntityGetIsAlive(e) end
function P.stop()
    if alive(active) then EntityKill(active) end
    active,next_frame=nil,nil
end
function P.start(entity)
    if started or not alive(entity) then return end
    started,player,next_frame=true,entity,GameGetFrameNum()+120
    GamePrint("SpellCraft: prueba de dano en curso")
end
function P.update()
    if not next_frame or GameGetFrameNum()<next_frame then return end
    if not alive(player) then P.stop(); return end
    if active then
        if not alive(active) then error("probe target lost") end
        local record=EntityGetFirstComponentIncludingDisabled(active,"VariableStorageComponent")
        if not record then error("probe record lost") end
        local data=ComponentGetValue2(record,"value_string")
        results[#results+1]=cases[index-1][1].."="..(data~="" and data or "sin callback")
        EntityKill(active); active=nil
    end
    local case=cases[index]
    if not case then
        next_frame=nil
        GamePrint("SC dano / autor / GetDamageDetails")
        for i=1,#results,2 do GamePrint(results[i].."  "..(results[i+1] or "")) end
        GamePrint("SC: prueba terminada")
        return
    end
    local x,y=EntityGetTransform(player)
    active=EntityLoad("mods/spellcraft/laboratory/damage_probe_target.xml",x+32,y-24)
    if not alive(active) then error("probe target load failed") end
    local record=EntityGetFirstComponentIncludingDisabled(active,"VariableStorageComponent")
    local model=EntityGetFirstComponentIncludingDisabled(active,"DamageModelComponent")
    if not record or not model then error("probe components missing") end
    local owner=case[5] and 0 or player
    ComponentSetValue2(record,"value_int",owner)
    ComponentObjectSetValue2(model,"damage_multipliers","holy",case[3])
    ComponentObjectSetValue2(model,"damage_multipliers","projectile",1)
    for i=1,case[4] do
        EntityInflictDamage(active,1,case[2],"SC probe","NONE",0,0,owner,x+32,y-24,0)
    end
    index=index+1
    next_frame=GameGetFrameNum()+30
end
return P
