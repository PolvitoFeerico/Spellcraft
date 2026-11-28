local folder=arg[1] or 'tests/manual_damage_probe'
local frame,nextid,flags,globals,entities,events=0,10,{},{},{[1]={alive=true}},{}
function GameHasFlagRun(k) return flags[k] or false end
function GameAddFlagRun(k) flags[k]=true end
function GameGetFrameNum() return frame end
function GlobalsSetValue(k,v) globals[k]=v end
function GlobalsGetValue(k,v) return globals[k] or v end
function GamePrint() end
function EntityGetIsAlive(e) return entities[e] and entities[e].alive end
function EntityGetTransform() return 5,10 end
function EntityLoad(path,x,y)
    assert(path=='mods/spellcraft_damage_probe/target.xml' and x==37 and y==-14)
    nextid=nextid+1;entities[nextid]={alive=true,record={},model={hp=100,damage_multipliers={}}};return nextid
end
function EntityGetFirstComponentIncludingDisabled(e,k)
    return k=='VariableStorageComponent' and entities[e].record or entities[e].model
end
function ComponentSetValue2(c,k,v) c[k]=v end
function ComponentGetValue2(c,k) return c[k] end
function ComponentObjectSetValue2(c,o,k,v) c[o][k]=v end
function EntityKill(e) assert(e~=1);entities[e].alive=false end
local current
function GetUpdatedEntityID() return current end
dofile(folder..'/observe.lua')
function EntityInflictDamage(e,amount,kind,msg,rag,x,y,owner,px,py,kb)
    assert(e~=1 and amount==1 and msg=='SC probe')
    local model=entities[e].model
    local dmg=amount*model.damage_multipliers[kind=='DAMAGE_HOLY' and 'holy' or 'projectile']
    events[#events+1]={frame=frame,target=e,kind=kind,owner=owner,damage=dmg}
    model.hp=model.hp-dmg;current=e
    damage_received(dmg,msg,owner,false,0)
end
dofile(folder..'/init.lua')
OnPlayerSpawned(1);OnPlayerSpawned(1)
for f=0,340 do frame=f;OnWorldPostUpdate() end
assert(#events==7 and events[1].frame==120 and events[1].kind=='DAMAGE_HOLY')
assert(events[2].kind=='DAMAGE_PROJECTILE' and events[3].damage==.5 and events[4].damage==0)
assert(events[5].frame==events[6].frame and events[5].target==events[6].target and events[7].owner==0)
for id=11,nextid do assert(not EntityGetIsAlive(id)) end
assert(EntityGetIsAlive(1) and globals.spellcraft_damage_probe_log:find('holy_pair',1,true))
print('PASS diagnostic schedule, distinct test targets, paired impacts, attribution, cleanup (simulated engine)')
