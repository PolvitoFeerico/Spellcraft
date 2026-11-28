local root = arg[1] or 'spellcraft'
local V = dofile(root..'/perks/archangel/visual.lua')
local function near(a,b) assert(math.abs(a-b)<1e-8) end
near(V.alpha_at(0,true),.2); near(V.alpha_at(30,true),.5)
near(V.alpha_at(60,true),.8); near(V.alpha_at(90,true),.5)
near(V.alpha_at(120,true),.2); near(V.alpha_at(60,false),0)
for f=0,240 do local a=V.alpha_at(f,true); assert(a>=.2-1e-9 and a<=.8+1e-9) end
print('PASS breathing curve, bounds, period, inactive opacity')
local frame, charged, alpha, refresh, parent, dead, missing = 0,false,0,0,1,false,false
function EntityGetIsAlive(e) return e==1 or e==2 and not dead end
function EntityHasTag(e,t) return e==2 and t=='spellcraft_archangel_controller' end
function EntityGetParent(e) assert(e==2); return parent end
function EntityGetFirstComponentIncludingDisabled(e,k,t)
    assert(e==2)
    if k=='VariableStorageComponent' and t=='spellcraft_archangel_charge' then return not missing and 10 or nil end
    if k=='SpriteComponent' and t=='spellcraft_archangel_aura' then return 11 end
end
function ComponentGetValue2(c,k)
    if c==10 then assert(k=='value_bool'); return charged end
    assert(c==11 and k=='alpha'); return alpha
end
function ComponentSetValue2(c,k,v) assert(c==11 and k=='alpha'); alpha=v end
function EntityRefreshSprite(e,c) assert(e==2 and c==11); refresh=refresh+1 end
function GameGetFrameNum() return frame end
function EntityKill(e) assert(e==2); dead=true end
assert(V.sync(2)); near(alpha,0); assert(refresh==0)
charged=true; frame=60; assert(V.sync(2)); near(alpha,.8); assert(refresh==1)
assert(V.sync(2)); assert(refresh==1)
charged=false; assert(V.sync(2)); near(alpha,0); assert(refresh==2)
print('PASS charge-only visibility and refresh only on changes')
charged=true; assert(V.sync(2)); missing=true; assert(V.sync(2)); near(alpha,0)
assert(not V.sync(1) and not dead)
parent=0; assert(not V.sync(2) and dead)
print('PASS missing charge hides aura, unrelated entities untouched, orphan cleanup')
