local root = arg[1] or 'spellcraft'
local original = dofile
function dofile(path) return original((path:gsub('^mods/spellcraft/', root..'/'))) end
local entities = {[1]={alive=true,children={},hp={hp=2,max_hp=10}},[2]={alive=true,children={},hp={hp=4,max_hp=10}}}
local loaded, bad = 0, false
function EntityGetIsAlive(e) return entities[e] and entities[e].alive end
function EntityGetAllChildren(e) return entities[e].children end
function EntityHasTag(e,t) return entities[e].tag==t end
function EntityGetTransform(e) return 5,6 end
function EntityLoad(path,x,y)
    assert(path=='mods/spellcraft/perks/archangel/controller.xml' and x==5 and y==6)
    loaded=loaded+1
    local e=loaded+10
    entities[e]={alive=true,tag='spellcraft_archangel_controller',children={},record=not bad and {name='spellcraft_archangel_charged',value_bool=false} or nil}
    return e
end
function EntityKill(e) entities[e].alive=false end
function EntityAddChild(p,c) table.insert(entities[p].children,c) end
function EntityGetComponentIncludingDisabled(e,k)
    assert(k=='VariableStorageComponent'); return {entities[e].record}
end
function EntityGetFirstComponentIncludingDisabled(e,k)
    assert(k=='DamageModelComponent'); return entities[e].hp
end
function ComponentGetValue2(c,k) return c[k] end
function ComponentSetValue2(c,k,v) c[k]=v end
local function near(a,b) assert(math.abs(a-b)<1e-9) end
local C=original(root..'/perks/archangel/controller.lua')
local feed=C.new_session(1)
local function hit(seq,kind,amount,attacker,holy)
    return feed({sequence=seq,frame=1,attacker=attacker or 1,target=9,kind=kind,amount=amount,holy_amount=holy})
end
assert(hit(1,'DAMAGE_HOLY',2)); assert(not C.is_charged(1))
assert(C.attach(1)==11 and C.attach(1)==11 and loaded==1)
assert(not C.attach(0) and not C.is_charged(1))
print('PASS attachment is explicit and idempotent')
assert(hit(2,'DAMAGE_HOLY',2)); assert(C.is_charged(1)); near(entities[1].hp.hp,2)
assert(hit(3,'DAMAGE_HOLY',5,2)); assert(C.is_charged(1))
assert(hit(4,'DAMAGE_PROJECTILE',5)); assert(C.is_charged(1))
assert(not hit(4,'DAMAGE_HOLY',5)); assert(C.is_charged(1))
local ok,healed=hit(5,'MIXED',5,1,2); assert(ok and not C.is_charged(1)); near(healed,.32); near(entities[1].hp.hp,2.32)
print('PASS ordered events, attribution, mixed portion, and duplicate rejection')
assert(hit(6,'DAMAGE_HOLY',1)); assert(C.is_charged(1))
C=original(root..'/perks/archangel/controller.lua'); assert(C.attach(1)==11 and C.is_charged(1))
feed=C.new_session(1) -- a new provider session starts at sequence 1
assert(hit(1,'DAMAGE_HOLY',100)); assert(not C.is_charged(1)); near(entities[1].hp.hp,10)
assert(hit(2,'DAMAGE_HOLY',1)); assert(hit(3,'DAMAGE_HOLY',1)); assert(not C.is_charged(1)); near(entities[1].hp.hp,10)
print('PASS stored charge survives Lua reload; HP cap and full-HP consumption')
assert(hit(4,'DAMAGE_HOLY',1)); entities[1].hp.hp=0
assert(hit(5,'DAMAGE_HOLY',5)); assert(C.is_charged(1)); near(entities[1].hp.hp,0)
entities[1].alive=false; assert(hit(6,'DAMAGE_HOLY',5)); assert(not C.is_charged(1))
assert(not C.attach(1))
print('PASS no revival or effect on dead/missing players')
bad=true; assert(not C.attach(2) and not EntityGetIsAlive(12)); bad=false
assert(C.attach(2)==13 and not C.is_charged(2)); near(entities[2].hp.hp,4)
print('PASS invalid controller cleanup and isolated player state')
