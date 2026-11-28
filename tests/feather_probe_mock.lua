local root = arg[1] or "spellcraft"
local dir = root .. "/extensions/hestiagores/angelic_feather/"
local raw_dofile = dofile
local buff_target
function dofile(path)
    if path == "mods/spellcraft/extensions/hestiagores/angelic_feather/speed.lua" then
        return {apply=function(entity) buff_target=entity; return true, "applied" end}
    end
    return raw_dofile(path)
end
local function tick() dofile(dir .. "contact.lua") end
local data, positions, tags, messages, writes, frame, updated
local function reset()
    data = {
        [1] = {VariableStorageComponent={value_int=0}, ProjectileComponent={mWhoShot=2,lifetime=-1}, VelocityComponent={mVelocity={0,0}}, SpriteComponent={enabled=true}},
        [2] = {ControlsComponent={mMousePosition={100,50}}, CharacterDataComponent={mVelocity={100,60},is_on_ground=true}, DamageModelComponent={}},
        [3] = {CharacterDataComponent={mVelocity={-40,60},is_on_ground=true}, DamageModelComponent={}},
        [4] = {VelocityComponent={mVelocity={0,-50}}, DamageModelComponent={}},
        [5] = {VelocityComponent={mVelocity={20,0}}},
    }
    positions = {[1]={0,0},[2]={0,0},[3]={140,50},[4]={140,50},[5]={100,50}}
    tags = {player_unit={2},enemy={3,4},hittable={2,3,4,5}}
    messages,writes=0,0; buff_target=nil; frame=100; updated=1
end
function GetUpdatedEntityID() return updated end
function GameGetFrameNum() return frame end
function EntityGetWithTag(tag) assert(tag=="spellcraft_feather_probe"); local result={}; for e,c in pairs(data) do if c.VariableStorageComponent then result[#result+1]=e end end; return result end
function EntityRemoveComponent(e,c) assert(data[e].ProjectileComponent==c and c.enabled==false); data[e].ProjectileComponent=nil end
function EntityKill(e) assert(not data[e].ProjectileComponent); data[e]=nil end
function EntityGetFirstComponentIncludingDisabled(e,k) return data[e] and data[e][k] end
function ComponentGetValue2(c,k) local v=c[k]; if type(v)=="table" then return table.unpack(v) end; return v end
function ComponentSetValue2(c,k,...) if select('#',...)>1 then c[k]={...} else c[k]=(...) end; writes=writes+1 end
function EntitySetTransform(e,x,y) positions[e]={x,y} end
function EntityGetTransform(e) return table.unpack(positions[e]) end
function EntityGetFirstHitboxCenter(e) return EntityGetTransform(e) end
function EntityGetIsAlive(e) return data[e]~=nil end
function EntityGetInRadiusWithTag(x,y,r,t) return tags[t] end
function EntityGetComponentIncludingDisabled(e,k) local c=data[e] and data[e][k]; return c and {c} or nil end
function EntitySetComponentIsEnabled(e,c,enabled) assert(data[e]); c.enabled=enabled; writes=writes+1 end
function GamePrint() messages=messages+1 end
reset(); tick(); assert(positions[1][1]==100 and positions[1][2]==50)
assert(data[1].VariableStorageComponent.value_int==1 and data[1].ProjectileComponent.lifetime==-1)
tick(); assert(messages==0 and data[1].SpriteComponent.enabled)
positions[2]={100,50}; tick(); assert(messages==1 and data[1].ProjectileComponent.lifetime==1)
assert(not data[1].SpriteComponent.enabled and buff_target==2)
assert(data[1].VelocityComponent.mVelocity[1]==200 and data[1].VelocityComponent.mVelocity[2]==0)
local before=writes; tick(); assert(messages==1 and writes==before)
print("PASS placement, no premature activation, marker hidden on contact, self activation and one-shot state")
reset(); tick(); positions[3]={100,50}; tick(); assert(data[1].VelocityComponent.mVelocity[1]==-200 and buff_target==3)
reset(); tick(); positions[4]={100,50}; tick(); assert(data[1].VelocityComponent.mVelocity[2]==-200 and buff_target==4)
print("PASS creature activation and direction")
reset(); tick(); positions[2]={100,50}; data[2].CharacterDataComponent.mVelocity={0,60}; tick(); assert(messages==0)
positions[3]={105,50}; positions[4]={101,50}; tick(); assert(data[1].VelocityComponent.mVelocity[2]==-200 and buff_target==4)
print("PASS stationary and non-creature ignored, closest moving activator")
reset()
local function place(id, owner, time)
    frame=time; updated=id
    data[id]={VariableStorageComponent={value_int=0},ProjectileComponent={mWhoShot=owner,lifetime=-1},VelocityComponent={mVelocity={0,0}},SpriteComponent={enabled=true}}
    positions[id]={0,0}; tick()
end
-- Owner 3 has controls for placement in this fixture.
data[3].ControlsComponent={mMousePosition={300,50}}
place(10,2,100); place(11,2,101); place(12,2,101); place(20,3,101); place(13,2,102)
assert(data[10].VariableStorageComponent.value_int==3 and not data[10].ProjectileComponent and not data[10].SpriteComponent.enabled)
assert(data[11].VariableStorageComponent.value_int==1 and data[12].VariableStorageComponent.value_int==1 and data[13].VariableStorageComponent.value_int==1 and data[20].VariableStorageComponent.value_int==1)
assert(messages==0 and buff_target==nil)
updated=10; tick(); assert(not data[10])
place(14,2,103); assert(data[11].VariableStorageComponent.value_int==3 and data[12].VariableStorageComponent.value_int==1)
data[12].VariableStorageComponent.value_int=2
place(15,2,104); assert(data[13].VariableStorageComponent.value_int==1 and data[14].VariableStorageComponent.value_int==1 and data[15].VariableStorageComponent.value_int==1)
print("PASS per-owner cap, oldest-first replacement, ties, no activation, cleanup and consumed exclusion")
actions={}; ACTION_TYPE_HESTIAGORES=8
local mode, carrier, priority, card
Hestiagores={
    register_deferred_mode=function(id,p,path) mode,priority,carrier=id,p,path;return true end,
    declare_card=function(def,id) assert(id==mode);card=def;return true end,
}
dofile(dir.."card.lua")
assert(mode=="spellcraft.angelic_feather" and priority==30 and carrier:match("/carrier.xml$"))
assert(card.id=="SPELLCRAFT_ANGELIC_FEATHER" and card.type==8 and card.action==nil)
print("PASS card delegates to shared deferred delivery registry")
assert(card.spawn_level=="1,2,3,4,5" and card.spawn_probability=="0.6,0.6,0.8,0.6,0.6")
assert(card.price==140 and card.mana==0 and card.max_uses==nil)
print("PASS natural spawn weights and price, unchanged mana and uses")
