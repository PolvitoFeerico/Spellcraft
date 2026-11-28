local root=arg[1] or 'spellcraft'
local D=dofile(root..'/perks/apotheosis/damage.lua')
local entities={}
function EntityHasTag(e,t) return entities[e].tags[t] or false end
function EntityAddTag(e,t) entities[e].tags[t]=true end
function EntityGetComponentIncludingDisabled(e,k) return entities[e][k] end
function ComponentObjectGetValue2(c,k,f) return c[k][f] end
function ComponentObjectSetValue2(c,k,f,v) c[k][f]=v end
function ComponentGetValue2(c,k) return c[k] end
function ComponentGetValue(c,k) return c.legacy_kind end
function ComponentSetValue2(c,k,v) c[k]=v end
local function eq(a,b) assert(math.abs(a-b)<1e-9,tostring(a)..' ~= '..tostring(b)) end
local mixed={damage=2,damage_by_type={holy=1.75,healing=-.35,fire=2,explosion=3,projectile=4}}
local anti={damage_by_type={holy=-1,healing=1}}
entities[1]={tags={},ProjectileComponent={mixed,anti}}
assert(D.apply(1));eq(mixed.damage_by_type.holy,1.925);eq(mixed.damage_by_type.healing,-.385)
eq(mixed.damage,2);eq(mixed.damage_by_type.fire,2);eq(mixed.damage_by_type.explosion,3);eq(mixed.damage_by_type.projectile,4)
eq(anti.damage_by_type.holy,-1);eq(anti.damage_by_type.healing,1)
assert(not D.apply(1));eq(mixed.damage_by_type.holy,1.925)
print('PASS typed holy and healing scaling, other damage unchanged, sign and duplicate guard')
local holy={damage_type='DAMAGE_HOLY',damage_per_frame=.14}
local heal={damage_type='DAMAGE_HEALING',damage_per_frame=-.1}
local fire={damage_type='DAMAGE_FIRE',damage_per_frame=.5}
local fallback={damage_type=123,legacy_kind='DAMAGE_HOLY',damage_per_frame=.2}
local other={damage_type=124,damage_per_frame=1}
entities[2]={tags={},AreaDamageComponent={holy,heal,fire,fallback,other}}
assert(D.apply(2));eq(holy.damage_per_frame,.154);eq(heal.damage_per_frame,-.11);eq(fire.damage_per_frame,.5);eq(fallback.damage_per_frame,.22);eq(other.damage_per_frame,1)
assert(not D.apply(2));eq(heal.damage_per_frame,-.11)
print('PASS area holy and healing, enum fallback, unknown type unchanged')
entities[3]={tags={},ProjectileComponent={{damage_by_type={}}}}
entities[4]={tags={}}
assert(D.apply(3));assert(D.apply(4));assert(not D.apply(4))
print('PASS missing components and damage fields, harmless empty carrier')
