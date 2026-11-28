-- Standalone opt-in diagnostic mod. Never installed with production SpellCraft.
local ROOT="mods/spellcraft_damage_probe/"
local player,start,index,targets=nil,nil,1,{}
local cases={
    {label="holy",kind="DAMAGE_HOLY",amount=1,scale=1},
    {label="projectile",kind="DAMAGE_PROJECTILE",amount=1,scale=1},
    {label="holy_half",kind="DAMAGE_HOLY",amount=1,scale=0.5},
    {label="holy_blocked",kind="DAMAGE_HOLY",amount=1,scale=0},
    {label="holy_pair",kind="DAMAGE_HOLY",amount=1,scale=1,count=2},
    {label="holy_unowned",kind="DAMAGE_HOLY",amount=1,scale=1,unowned=true},
}
function OnPlayerSpawned(entity)
    if GameHasFlagRun("spellcraft_damage_probe_started") then return end
    GameAddFlagRun("spellcraft_damage_probe_started")
    player,start=entity,GameGetFrameNum()+120
    GlobalsSetValue("spellcraft_damage_probe_log","")
    GamePrint("SC DAMAGE: prueba controlada en 2 segundos")
end
function OnWorldPostUpdate()
    if not start or GameGetFrameNum()<start then return end
    if not EntityGetIsAlive(player) then start=nil;return end
    local case=cases[index]
    if not case then
        for _,target in ipairs(targets) do if EntityGetIsAlive(target) then EntityKill(target) end end
        start=nil
        print("[SC DAMAGE] END\n"..GlobalsGetValue("spellcraft_damage_probe_log",""))
        GamePrint("SC DAMAGE: prueba terminada. Revisar log.")
        return
    end
    local x,y=EntityGetTransform(player)
    local target=EntityLoad(ROOT.."target.xml",x+32,y-24)
    if not target or target==0 then print("[SC DAMAGE] target load failed");start=nil;return end
    targets[#targets+1]=target
    local record=EntityGetFirstComponentIncludingDisabled(target,"VariableStorageComponent")
    local model=EntityGetFirstComponentIncludingDisabled(target,"DamageModelComponent")
    if not record or not model then print("[SC DAMAGE] target components missing");start=nil;return end
    ComponentSetValue2(record,"value_string",case.label)
    ComponentObjectSetValue2(model,"damage_multipliers","holy",case.scale)
    ComponentObjectSetValue2(model,"damage_multipliers","projectile",1)
    local attacker=case.unowned and 0 or player
    print(string.format("[SC DAMAGE] INPUT %s type=%s amount=%g holy_multiplier=%g attacker=%d target=%d",case.label,case.kind,case.amount,case.scale,attacker,target))
    for i=1,case.count or 1 do
        EntityInflictDamage(target,case.amount,case.kind,"SC probe","NONE",0,0,attacker,x+32,y-24,0)
    end
    index=index+1;start=GameGetFrameNum()+30
end
