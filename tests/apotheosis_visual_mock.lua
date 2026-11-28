local root=arg[1] or 'spellcraft'
local V=dofile(root..'/perks/apotheosis/visual.lua')
local entities, components, next_e, next_c, refreshed, fail
local function reset()
    entities={[1]={children={2,3},sprites={10,11}},[2]={tag='controller'},[3]={tag='external'}}
    components={[10]={alpha=1},[11]={alpha=.6}}
    next_e,next_c,refreshed,fail=100,1000,0,false
end
function EntityGetAllChildren(e) return entities[e].children end
function EntityGetIsAlive(e) return entities[e] and not entities[e].dead end
function EntityHasTag(e,t) return entities[e].tag==t end
function EntityGetComponent(e,k) assert(k=='SpriteComponent');return entities[e].sprites end
EntityGetComponentIncludingDisabled=EntityGetComponent
function EntityGetFirstComponentIncludingDisabled(e,k,t)
    if k=='VariableStorageComponent' and t=='spellcraft_apotheosis_visual_snapshot' then return entities[e].snapshot end
    if k=='LifetimeComponent' then return entities[e].life end
end
function EntityAddComponent2(e,k,data) next_c=next_c+1;components[next_c]=data;entities[e].snapshot=next_c;return next_c end
function ComponentGetValue2(c,k) return components[c][k] end
function ComponentSetValue2(c,k,v) components[c][k]=v end
function EntityRefreshSprite(e,s) assert(e==1);refreshed=refreshed+1 end
function EntityGetTransform() return 10,20 end
function EntityLoad(p,x,y)
    assert(p:match('visual.xml$') and x==10 and y==20)
    if fail then return 0 end
    next_e=next_e+1;next_c=next_c+1;components[next_c]={lifetime=1200}
    entities[next_e]={tag='spellcraft_apotheosis_visual',life=next_c};return next_e
end
function EntityAddChild(e,c) entities[e].children[#entities[e].children+1]=c end
function EntityKill(e) entities[e].dead=true end
local function eq(a,b) assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b)) end
reset();V.sync(1,2,true,1200);assert(EntityGetIsAlive(101));eq(components[10].alpha,.55);eq(components[11].alpha,.33)
V.sync(1,2,true,1100);assert(next_e==101);eq(components[10].alpha,.55)
V.sync(1,2,false,0);assert(not EntityGetIsAlive(101) and EntityGetIsAlive(3));eq(components[10].alpha,1);eq(components[11].alpha,.6)
assert(components[entities[2].snapshot].value_string=='');print('PASS visual creation, alpha once, restoration, external entity untouched')
reset();fail=true;V.sync(1,2,true,1200);eq(components[10].alpha,1);fail=false;V.sync(1,2,true,900);eq(components[entities[101].life].lifetime,900)
EntityKill(101);V.sync(1,2,true,500);eq(components[entities[102].life].lifetime,500);eq(components[10].alpha,.55)
components[10].alpha=.8;V.sync(1,2,false,0);eq(components[10].alpha,.8);eq(components[11].alpha,.6)
print('PASS load failure, visual recovery, original duration and external alpha edits')
