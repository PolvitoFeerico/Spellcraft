local dir = (arg[1] or "spellcraft") .. "/extensions/hestiagores/angelic_feather/"
local S = dofile(dir .. "speed.lua")
local frame, entities, next_id
local function reset()
    frame, next_id = 100, 10
    entities = {
        [1]={children={}, CharacterPlatformingComponent={run_velocity=100, velocity_min_x=-120,velocity_max_x=120,fly_velocity_x=80,fly_speed_max_up=-60,fly_speed_max_down=50}},
        [2]={children={}, CharacterPlatformingComponent={run_velocity=50,velocity_max_x=60}},
        [3]={children={}},
    }
end
function GameGetFrameNum() return frame end
function EntityGetAllChildren(e) return entities[e].children end
function EntityHasTag(e,t) return entities[e].tag == t end
function EntityGetIsAlive(e) return entities[e] and not entities[e].dead end
function EntityGetFirstComponentIncludingDisabled(e,k) return entities[e] and entities[e][k] end
function ComponentGetValue2(c,k) return c[k] end
function ComponentSetValue2(c,k,v) c[k]=v end
function EntityGetTransform() return 0,0 end
function EntityLoad(file) assert(file:match("speed_effect.xml$")); next_id=next_id+1; entities[next_id]={tag="spellcraft_feather_speed",VariableStorageComponent={value_int=0,value_string=""}};return next_id end
function EntityAddChild(e,c) entities[e].children[#entities[e].children+1]=c;entities[c].parent=e end
function EntityGetParent(e) return entities[e].parent end
function EntityKill(e) entities[e].dead=true end
local function eq(a,b) assert(math.abs(a-b)<1e-8, tostring(a).." ~= "..tostring(b)) end
reset(); assert(S.apply(1)); local m=entities[1].CharacterPlatformingComponent
local e=entities[1].children[1]; eq(m.run_velocity,140);eq(m.velocity_min_x,-168);eq(m.velocity_max_x,168);eq(m.fly_velocity_x,112);eq(m.fly_speed_max_up,-84);eq(m.fly_speed_max_down,70)
frame=399; S.update(e);assert(EntityGetIsAlive(e));frame=400; S.update(e);assert(not EntityGetIsAlive(e));eq(m.run_velocity,100);eq(m.velocity_min_x,-120);eq(m.fly_velocity_x,80)
print("PASS 40% movement fields, exact 300-frame expiry and restore")
reset();assert(S.apply(1));e=entities[1].children[1];m=entities[1].CharacterPlatformingComponent;frame=250;local ok,why=S.apply(1);assert(ok and why=="renewed" and #entities[1].children==1);eq(m.run_velocity,140);frame=400;S.update(e);assert(EntityGetIsAlive(e));frame=550;S.update(e);eq(m.run_velocity,100)
print("PASS refresh without stacking")
reset();assert(S.apply(1));assert(S.apply(2));assert(not S.apply(3));eq(entities[2].CharacterPlatformingComponent.run_velocity,70);assert(#entities[3].children==0);m=entities[1].CharacterPlatformingComponent;m.run_velocity=175;frame=400;S.update(entities[1].children[1]);eq(m.run_velocity,175);eq(m.velocity_max_x,120);S.update(entities[2].children[1]);eq(entities[2].CharacterPlatformingComponent.run_velocity,50)
print("PASS independent targets, unsupported locomotion and external changes")
reset();assert(S.apply(1));e=entities[1].children[1];entities[1].dead=true;S.update(e);assert(not EntityGetIsAlive(e))
print("PASS dead target cleanup")
