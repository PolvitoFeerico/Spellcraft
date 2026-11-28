local root=arg[1] or 'spellcraft'
local dir=root..'/perks/apotheosis/'
local A=dofile(dir..'state.lua')
local original=dofile
function dofile(p) if p:match("/visual.lua$") then return {sync=function() end} end; if p:match("/wand.lua$") then return original(dir.."wand.lua") end;return original(p) end
local entities, frame, next_id, messages, fail
local function reset()
    entities={[1]={children={},DamageModelComponent={hp=31,max_hp=100}},[2]={tag='external',GameEffectComponent={frames=-1},parent=1}}
    entities[1].children={2};frame=100;next_id=10;messages={};fail=false
end
function EntityGetAllChildren(e) return entities[e].children end
function EntityGetIsAlive(e) return entities[e] and not entities[e].dead end
function EntityHasTag(e,t) return entities[e].tag==t end
function EntityGetFirstComponentIncludingDisabled(e,k) return entities[e] and entities[e][k] end
function EntityGetTransform() return 0,0 end
function EntityGetName(e) return entities[e].name end
function EntityGetParent(e) return entities[e].parent end
function EntityAddChild(e,c) entities[e].children[#entities[e].children+1]=c;entities[c].parent=e end
function EntityLoad(p) assert(p:match('controller.xml$'));next_id=next_id+1;entities[next_id]={tag='spellcraft_apotheosis_controller',VariableStorageComponent={value_int=0,value_string='ready'}};return next_id end
function LoadGameEffectEntityTo(e,p) assert(p:match('protection.xml$'));if fail then return 0 end;next_id=next_id+1;entities[next_id]={tag='spellcraft_apotheosis_protection',GameEffectComponent={frames=1200}};EntityAddChild(e,next_id);return next_id end
function EntityKill(e) entities[e].dead=true end
function ComponentGetValue2(c,k) return c[k] end
function ComponentSetValue2(c,k,v) c[k]=v end
function GameGetFrameNum() return frame end
function GamePrint(s) messages[#messages+1]=s end
local function init()
    reset();assert(A.attach(1));assert(A.attach(1));assert(next_id==11)
    return entities[11].VariableStorageComponent,entities[1].DamageModelComponent
end
local s,h=init();A.tick(11);assert(s.value_string=='ready');h.hp=30;A.tick(11);assert(s.value_string=='active' and s.value_int==1300 and next_id==12 and entities[12].GameEffectComponent.frames==1200)
frame=1299;h.hp=90;A.tick(11);assert(s.value_string=='active' and next_id==12);frame=1300;A.tick(11);assert(s.value_string=='cooldown' and s.value_int==4900 and not EntityGetIsAlive(12) and EntityGetIsAlive(2));assert(h.hp==90)
print('PASS threshold, idempotent pickup, full active duration, unchanged HP, own immunity cleanup')
h.hp=1;frame=4899;A.tick(11);assert(s.value_string=='cooldown' and next_id==12);frame=4900;A.tick(11);assert(s.value_string=='active' and s.value_int==6100 and next_id==13)
print('PASS 3600-frame cooldown after end, automatic retrigger below threshold')
s,h=init();h.hp=20;fail=true;A.tick(11);assert(s.value_string=='ready' and next_id==11);fail=false;A.tick(11);assert(s.value_string=='active');EntityKill(12);frame=500;A.tick(11);assert(entities[13].GameEffectComponent.frames==800 and s.value_int==1300);frame=1500;A.tick(11);assert(s.value_int==5100)
print('PASS failed effect load, recovery within original deadline, late expiry conservative cooldown')
s,h=init();h.hp=0;A.tick(11);assert(s.value_string=='ready');entities[1].dead=true;A.tick(11);assert(not EntityGetIsAlive(11));print('PASS no revival and dead owner cleanup')
reset();perk_list={{id='VANILLA'}};function dofile(p) assert(p:match('state.lua$'));return A end
original(root..'/perks/perk_list.lua');original(root..'/perks/perk_list.lua');assert(#perk_list==2 and perk_list[2].id=='SPELLCRAFT_APOTHEOSIS' and not perk_list[2].stackable and not perk_list[2].usable_by_enemies);perk_list[2].func(0,1);assert(next_id==11)
print('PASS additive non-stackable perk registration and pickup')
local W=original(dir..'wand.lua')
reset();assert(A.attach(1));local record=entities[11].VariableStorageComponent
record.value_string='active';record.value_int=1200;assert(W.active(1));assert(not W.active(2));frame=1200;assert(not W.active(1))
print('PASS active state is owner-specific and deadline bounded')
entities[20]={name='inventory_quick',children={21,22,23}};entities[1].children[#entities[1].children+1]=20
entities[21]={AbilityComponent={use_gun_script=true,mNextFrameUsable=1500,mReloadNextFrameUsable=1600,mReloadFramesLeft=400}}
entities[22]={AbilityComponent={use_gun_script=true,mNextFrameUsable=1100,mReloadNextFrameUsable=1400,mReloadFramesLeft=200}}
entities[23]={AbilityComponent={use_gun_script=false,mNextFrameUsable=1500}}
function EntityGetName(e) return entities[e].name end
W.reset(1);local a,b=entities[21].AbilityComponent,entities[22].AbilityComponent
assert(a.mNextFrameUsable==1200 and a.mReloadNextFrameUsable==1200 and a.mReloadFramesLeft==0)
assert(b.mNextFrameUsable==1100 and b.mReloadNextFrameUsable==1200 and b.mReloadFramesLeft==0 and entities[23].AbilityComponent.mNextFrameUsable==1500)
print('PASS reset only equipped wands, without altering elapsed timers or other items')
local perk=perk_list[2]
assert(perk.ui_icon=='mods/spellcraft/perks/apotheosis/perk_ui.png' and perk.perk_icon=='mods/spellcraft/perks/apotheosis/perk_world.png')
for _,path in ipairs({perk.ui_icon,perk.perk_icon}) do
    local f=assert(io.open(root..path:sub(#'mods/spellcraft'+1),'rb'))
    assert(f:read(8)=='\137PNG\r\n\26\n');f:close()
end
print('PASS original perk icons registered and PNG resources present')
assert(perk.ui_description=='una transformación sacra que otorga un momento de seguridad. rézale a tu dios')
print('PASS exact Apotheosis description')
