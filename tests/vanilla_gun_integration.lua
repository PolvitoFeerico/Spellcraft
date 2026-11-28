-- Run with texlua tests/vanilla_gun_integration.lua spellcraft /path/to/extracted/gun
-- The second directory must contain the original gun.lua, gun_actions.lua,
-- gun_enums.lua and three *_generated.lua files. No game assets are distributed.
local root, vanilla = assert(arg[1]), assert(arg[2])
local original_dofile = dofile
unpack = unpack or table.unpack
local prefix = 'mods/spellcraft/'
local gunprefix = 'data/scripts/gun/'
local function read(p)
    local f = io.open(p, 'rb')
    if not f then return nil end
    local s = f:read('*a'); f:close(); return s
end
local virtual, loaded = {}, {}
local fixtures = root.."/../tests/fixtures/hestiagores/"
local use_fixtures = false
local function map(p)
    if p:sub(1,#prefix)==prefix then
        local rel = p:sub(#prefix+1)
        if use_fixtures and read(fixtures..rel) then return fixtures..rel end
        return root..'/'..rel
    end
    if p:sub(1,#gunprefix)==gunprefix then return vanilla..'/'..p:sub(#gunprefix+1) end
end
function ModTextFileGetContent(p)
    return virtual[p] or (map(p) and read(map(p)))
end
function ModTextFileSetContent(p,s) virtual[p]=s end
function ModLuaFileGetAppends() return {} end
local skipped = {
    ['data/scripts/gun/procedural/gun_action_utils.lua']=true,
    ['data/scripts/lib/utilities.lua']=true,
    ['data/scripts/gun/gun_extra_modifiers.lua']=true,
}
local function run_file(p)
    if skipped[p] then return end
    if virtual[p] then return assert(load(virtual[p]))() end
    return original_dofile(assert(map(p), p))
end
function dofile(p) return run_file(p) end
function dofile_once(p)
    if not loaded[p] then loaded[p]=true; return run_file(p) end
end
local emitted, triggers, reflections, uses, registered, shotfx, depth, emission_depths
function BeginProjectile(p) emitted[#emitted+1]=p; emission_depths[#emission_depths+1]=depth end
function EndProjectile() end
function BeginTriggerTimer(n) triggers[#triggers+1]='timer:'..n; depth=depth+1 end
function BeginTriggerHitWorld() triggers[#triggers+1]='hit'; depth=depth+1 end
function BeginTriggerDeath() triggers[#triggers+1]='death'; depth=depth+1 end
function EndTrigger() depth=depth-1; assert(depth>=0) end
function Reflection_RegisterProjectile(p) reflections[#reflections+1]=p end
function OnActionPlayed() end
function OnNotEnoughManaForAction() end
function ActionUsed() end
function ActionUsesRemainingChanged(id,n) uses[id]=n; return true end
local timings, reloads
function RegisterGunAction(...) timings[#timings+1]={fire=select(22,...),reload=select(46,...),extras=select(62,...)} end
function RegisterGunShotEffects(...) shotfx={...} end
function SetProjectileConfigs()
    local snapshot={}
    for k,v in pairs(c) do snapshot[k]=v end
    registered[#registered+1]=snapshot
end
function StartReload(n) reloads[#reloads+1]=n end
function SetRandomSeed(a,b) math.randomseed(a+b) end
function Random(a,b) return math.random(a,b) end
function GameGetFrameNum() return 1 end
extra_modifiers={}
-- Fixture XML covers the generated path; other original XML is not available.
local deckpath='data/entities/projectiles/deck/'
virtual[deckpath..'bullet_heavy.xml']='<Entity><VelocityComponent/><ProjectileComponent/></Entity>'
local ext=prefix..'extensions/hestiagores/'
use_fixtures=true
local g=dofile(ext..'auto_generator.lua')
local rules=dofile(ext..'generation_rules.lua')
rules.configure(g)
assert(rules.summarize(g.generate()).heavy)
local manifest=dofile(ext..'auto_manifest.lua')
use_fixtures=false
dofile(gunprefix..'gun.lua')
local function cast(cards, count, permanent, budget)
    emitted,triggers,reflections,uses,registered,shotfx={},{},{},{},{},{}
    depth,emission_depths=0,{}; timings,reloads={},{}
    reflecting=false; start_reload=false; active_extra_modifiers={}
    _clear_deck(false)
    ConfigGun_Init(gun); gun.actions_per_round=count or 1
    state_from_game={}; ConfigGunActionInfo_Init(state_from_game)
    gun.reload_time=60; state_from_game.fire_rate_wait=30
    for i,id in ipairs(cards) do
        local found
        for _,a in ipairs(actions) do if a.id==id then found=a; break end end
        assert(found,id)
        _add_card_to_deck(id,i,found.max_uses or -1,true)
    end
    _start_shot(budget or 10000)
    if permanent then _play_permanent_card(permanent) end
    _draw_actions_for_shot(true)
    assert(depth==0)
    return {paths=emitted,triggers=triggers,uses=uses,states=registered,fx=shotfx,mana=mana,depths=emission_depths,timings=timings,reloads=reloads}
end
local function same(a,b)
    assert(#a==#b)
    for i,v in ipairs(a) do assert(v==b[i],tostring(v)..' ~= '..tostring(b[i])) end
end
-- Baseline with original gun functions, no SpellCraft append.
local representatives={{'LIGHT_BULLET'},{'BOMB_DETONATOR'},{'DAMAGE','LIGHT_BULLET'},
    {'BURST_2','LIGHT_BULLET','BULLET'},{'SOILBALL'},{'OCARINA_A'},
    {'TEMPORARY_WALL'},{'TORCH','LIGHT_BULLET'}}
local baseline={}
for i,cards in ipairs(representatives) do baseline[i]=cast(cards) end
ACTION_TYPE_HESTIAGORES=8
-- First load the actual shipping catalog (without any experimental mode).
dofile(prefix..'spells/actions.lua')
for _,a in ipairs(actions) do assert(not a.id:match('^ENGINE_LAB_')) end
assert(Hestiagores.compatibility('engine_lab.fuse','LIGHT_BULLET')==nil)
dofile(ext..'install_gun.lua')
for i,cards in ipairs(representatives) do
    local r=cast(cards); same(r.paths,baseline[i].paths); same(r.triggers,baseline[i].triggers)
    same(r.fx,baseline[i].fx); assert(r.mana==baseline[i].mana)
    assert(#r.states==#baseline[i].states)
    for j,state in ipairs(r.states) do for k,v in pairs(state) do assert(v==baseline[i].states[j][k],cards[1]..':'..k) end end
end
print('PASS eight original categories: emissions, triggers, state, mana and recoil')
print('PASS production catalog has no archived Engine Lab cards or modes')
local feather='SPELLCRAFT_ANGELIC_FEATHER'
local carrier=ext..'angelic_feather/carrier.xml'
local probe=cast({feather,'LIGHT_BULLET'})
same(probe.paths,{carrier,deckpath..'light_bullet.xml'})
same(probe.triggers,{'death'}); same(probe.depths,{0,1})
assert(probe.mana==baseline[1].mana)
local modified=cast({feather,'DAMAGE','LIGHT_BULLET'})
same(modified.paths,{carrier,deckpath..'light_bullet.xml'})
same(modified.triggers,{'death'})
assert(modified.mana==baseline[3].mana)
assert(modified.states[1].damage_projectile_add==baseline[3].states[1].damage_projectile_add)
local before=cast({'DAMAGE',feather,'LIGHT_BULLET'})
same(before.paths,probe.paths); assert(before.states[1].damage_projectile_add==baseline[3].states[1].damage_projectile_add)
local duplicate=cast({feather,feather,'LIGHT_BULLET'})
same(duplicate.paths,probe.paths); same(duplicate.depths,{0,1}); same(duplicate.triggers,{'death'})
local limited=cast({feather,'BOMB'})
same(limited.paths,{carrier,'data/entities/projectiles/bomb.xml'}); assert(limited.uses[2]==2)
local native_nested=cast({feather,'LIGHT_BULLET_TRIGGER','BULLET'})
same(native_nested.paths,{carrier,deckpath..'light_bullet.xml',deckpath..'bullet.xml'})
same(native_nested.depths,{0,1,2}); same(native_nested.triggers,{'death','hit'})
same(cast({feather,'BURST_2','LIGHT_BULLET','BULLET'}).paths,{carrier,deckpath..'light_bullet.xml',deckpath..'bullet.xml'})
same(cast({feather,'SOILBALL'}).paths,baseline[5].paths)
same(cast({'LIGHT_BULLET'},1,feather).paths,probe.paths)
print('PASS feather native trigger construction, modifiers, duplication, limited uses, nesting, multicast, material fallback and permanent card')
-- Now inject archived fixtures in the same API context, only for regression tests.
use_fixtures=true
loaded[ext..'modes.lua']=nil
dofile(prefix..'spells/actions.lua')
Hestiagores.register_auto_manifest(manifest,actions)
local fuse,drop='ENGINE_LAB_FUSE','ENGINE_LAB_DROP'
local fs,ds=ext..'fuse_light_bullet.xml',ext..'drop_light_bullet.xml'
local spark,bullet=deckpath..'light_bullet.xml',deckpath..'bullet.xml'
local heavy=deckpath..'bullet_heavy.xml'
same(cast({fuse,'LIGHT_BULLET'}).paths,{fs})
same(cast({drop,'LIGHT_BULLET'}).paths,{ds})
same(cast({drop,fuse,'LIGHT_BULLET'}).paths,{fs})
same(cast({fuse,drop,'LIGHT_BULLET'}).paths,{fs})
same(cast({fuse,'HEAVY_BULLET'}).paths,{manifest[heavy]['engine_lab.fuse']})
same(cast({drop,'BULLET'}).paths,{manifest[bullet]['engine_lab.drop']})
print('PASS two modalities, priority both orders, automatic heavy and reused bullet')
local normal=cast({'DAMAGE','LIGHT_BULLET'})
local altered=cast({fuse,'DAMAGE','LIGHT_BULLET'})
same(altered.paths,{fs}); same(altered.fx,normal.fx); assert(altered.mana==normal.mana)
for k,v in pairs(normal.states[1]) do if k~='action_draw_many_count' then assert(altered.states[1][k]==v,k) end end
same(cast({'BURST_2',fuse,'LIGHT_BULLET','BULLET'}).paths,{fs,bullet})
same(cast({'LIGHT_BULLET'}).paths,{spark})
print('PASS damage modifier, multicast isolation, next shot fallback')
local hit=cast({fuse,'LIGHT_BULLET_TRIGGER','BULLET'})
same(hit.paths,{fs,bullet}); same(hit.triggers,{'hit'})
local timer=cast({drop,'LIGHT_BULLET_TIMER','BULLET'})
same(timer.paths,{ds,bullet}); same(timer.triggers,{'timer:10'})
local double=cast({fuse,'LIGHT_BULLET_TRIGGER_2','BULLET','LIGHT_BULLET'})
same(double.paths,{ext..'fuse_light_bullet_blue.xml',bullet,spark}); same(double.triggers,{'hit'})
local nested=cast({fuse,'LIGHT_BULLET_TRIGGER',drop,'LIGHT_BULLET'})
same(nested.paths,{fs,ds})
local death=cast({fuse,'BLACK_HOLE_DEATH_TRIGGER','BULLET'})
same(death.paths,{deckpath..'black_hole.xml',bullet}); same(death.triggers,{'death'})
print('PASS hit, timer, double and nested triggers, death trigger fallback')
local bomb=cast({fuse,'BOMB'}); same(bomb.paths,{'data/entities/projectiles/bomb.xml'}); assert(bomb.uses[2]==2)
same(cast({drop,'BLACK_HOLE_BIG'}).paths,{deckpath..'black_hole_big.xml'})
same(cast({fuse,'SOILBALL'}).paths,{'data/entities/projectiles/chunk_of_soil.xml'})
same(cast({'LIGHT_BULLET'},1,fuse).paths,{fs})
local poor=cast({fuse,'BULLET','LIGHT_BULLET'},1,nil,5); same(poor.paths,{fs}); assert(poor.mana==0)
reflecting=true; reflections={}; for _,a in ipairs(actions) do if a.id=='LIGHT_BULLET' then a.action() end end; reflecting=false
same(reflections,{spark})
print('PASS original fallback, limited uses, permanent modality, low mana and reflection')

-- Deferred and XML modes share one resolver; no special case in card order.
local api=Hestiagores
assert(api.version==4)
assert(api.compatibility('spellcraft.angelic_feather','LIGHT_BULLET').source=='deferred')
assert(api.compatibility('spellcraft.angelic_feather','SOILBALL').can_attempt==false)
for _,cards in ipairs({{feather,fuse,'LIGHT_BULLET'},{fuse,feather,'LIGHT_BULLET'},{feather,drop,'LIGHT_BULLET'},{drop,feather,'LIGHT_BULLET'}}) do
    local r=cast(cards);same(r.paths,{carrier,spark});same(r.depths,{0,1});same(r.triggers,{'death'})
end
assert(api.register_mode('fixture.high',40))
assert(api.register_adapter('fixture.high','LIGHT_BULLET',{[spark]=fs}))
assert(api.declare_card({id='HIGH',name='high',description='high',sprite='high',spawn_level='0',spawn_probability='0',price=0,mana=0},'fixture.high'))
for _,cards in ipairs({{feather,'HIGH','LIGHT_BULLET'},{'HIGH',feather,'LIGHT_BULLET'}}) do
    local r=cast(cards);same(r.paths,{fs});same(r.triggers,{})
end
assert(api.declare_compatibility('spellcraft.angelic_feather','LIGHT_BULLET','incompatible','test veto'))
same(cast({feather,fuse,'LIGHT_BULLET'}).paths,{fs})
same(cast({feather,'LIGHT_BULLET'}).paths,{spark})
assert(not api.compatibility('spellcraft.angelic_feather','LIGHT_BULLET').can_attempt)
assert(not api.register_deferred_mode('fixture.bad',40,'mods/missing.xml'))
assert(api.register_deferred_mode('fixture.reject',50,carrier,function() return false end))
assert(api.declare_card({id='REJECT',name='reject',description='reject',sprite='reject',spawn_level='0',spawn_probability='0',price=0,mana=0},'fixture.reject'))
same(cast({'REJECT',fuse,'LIGHT_BULLET'}).paths,{fs})
print('PASS deferred vs XML priority both orders, higher XML winner, veto, rejection and missing carrier')

-- Apotheosis: original gun scripts, native API mocked.
local blessed=false
function GetUpdatedEntityID() return 101 end
function EntityGetIsAlive() return true end
function EntityGetAllChildren(e) return e==101 and {102} or {} end
function EntityHasTag(e,t) return blessed and e==102 and t=='spellcraft_apotheosis_controller' end
function EntityGetFirstComponentIncludingDisabled() return 103 end
function ComponentGetValue2(_,k) if k=='value_string' then return 'active' elseif k=='value_int' then return 1200 end end
local cases={{'LIGHT_BULLET'},{'DAMAGE','LIGHT_BULLET'},{'LIGHT_BULLET_TRIGGER','BULLET'},{feather,'BOMB'},{'BURST_2','LIGHT_BULLET','BULLET'}}
local regular={}
for i,cards in ipairs(cases) do regular[i]=cast(cards) end
dofile(prefix..'perks/apotheosis/install_gun.lua')
for i,cards in ipairs(cases) do
    blessed=true; local r=cast(cards); local normal=regular[i]
    same(r.paths,normal.paths);same(r.triggers,normal.triggers)
    assert(math.abs((10000-r.mana)-(10000-normal.mana)*0.3)<1e-8,cards[1]..': mana')
    local last=r.timings[#r.timings]; local n=normal.timings[#normal.timings]
    assert(last.fire==(n.fire>0 and math.floor(n.fire/3+0.5) or n.fire))
    assert(last.reload==(n.reload>0 and math.floor(n.reload/3+0.5) or n.reload))
    for j,v in ipairs(r.reloads) do assert(v==math.floor(normal.reloads[j]/3+0.5)) end
    blessed=false; local restored=cast(cards); assert(restored.mana==normal.mana);same(restored.paths,normal.paths)
end
blessed=true; local poor=cast({'LIGHT_BULLET'},1,nil,2);same(poor.paths,{spark});assert(math.abs(poor.mana-0.5)<1e-8)
blessed=false; assert(#cast({'LIGHT_BULLET'},1,nil,2).paths==0)
print('PASS Apotheosis cast mana, affordability, timings, trigger and multicast regression, inactive restoration')

-- Extra component is sent to native registration for every blessed shot only.
local damage_extra=prefix..'perks/apotheosis/damage_extra.xml'
local function contains_once(list)
    local count=0
    for p in (list or ''):gmatch('[^,]+') do if p==damage_extra then count=count+1 end end
    return count==1
end
local holy_cases={{'LANCE_HOLY'},{'HEAL_BULLET'},{'REGENERATION_FIELD'},
    {'LIGHT_BULLET_TRIGGER','HEAL_BULLET'},{feather,'LANCE_HOLY'},{'DAMAGE','HEAL_BULLET'}}
-- Earlier fixture veto affected only LIGHT_BULLET, not LANCE_HOLY.
for _,cards in ipairs(holy_cases) do
    blessed=false; local normal=cast(cards)
    blessed=true; local r=cast(cards)
    same(r.paths,normal.paths);same(r.triggers,normal.triggers)
    assert(#r.timings==#normal.timings and #r.timings>0)
    for i,t in ipairs(r.timings) do
        assert(contains_once(t.extras), cards[1])
        local stripped=t.extras:gsub(damage_extra:gsub('(%W)','%%%1')..',','')
        assert(stripped==(normal.timings[i].extras or ''),cards[1])
    end
    blessed=false; local after=cast(cards)
    for i,t in ipairs(after.timings) do assert(t.extras==normal.timings[i].extras) end
end
print('PASS holy and healing marker in native root and trigger registration; unblessed state restored')
