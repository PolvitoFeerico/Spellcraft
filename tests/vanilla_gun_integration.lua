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
local emitted, triggers, reflections, uses, registered, shotfx
function BeginProjectile(p) emitted[#emitted+1]=p end
function EndProjectile() end
function BeginTriggerTimer(n) triggers[#triggers+1]='timer:'..n end
function BeginTriggerHitWorld() triggers[#triggers+1]='hit' end
function BeginTriggerDeath() triggers[#triggers+1]='death' end
function EndTrigger() end
function Reflection_RegisterProjectile(p) reflections[#reflections+1]=p end
function OnActionPlayed() end
function OnNotEnoughManaForAction() end
function ActionUsed() end
function ActionUsesRemainingChanged(id,n) uses[id]=n; return true end
function RegisterGunAction(...) end
function RegisterGunShotEffects(...) shotfx={...} end
function SetProjectileConfigs()
    local snapshot={}
    for k,v in pairs(c) do snapshot[k]=v end
    registered[#registered+1]=snapshot
end
function StartReload() end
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
    reflecting=false; start_reload=false; active_extra_modifiers={}
    _clear_deck(false)
    ConfigGun_Init(gun); gun.actions_per_round=count or 1
    state_from_game={}; ConfigGunActionInfo_Init(state_from_game)
    for i,id in ipairs(cards) do
        local found
        for _,a in ipairs(actions) do if a.id==id then found=a; break end end
        assert(found,id)
        _add_card_to_deck(id,i,found.max_uses or -1,true)
    end
    _start_shot(budget or 10000)
    if permanent then _play_permanent_card(permanent) end
    _draw_actions_for_shot(true)
    return {paths=emitted,triggers=triggers,uses=uses,states=registered,fx=shotfx,mana=mana}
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
same(probe.triggers,{'death'})
assert(probe.mana==baseline[1].mana)
local modified=cast({feather,'DAMAGE','LIGHT_BULLET'})
same(modified.paths,{carrier,deckpath..'light_bullet.xml'})
same(modified.triggers,{'death'})
assert(modified.mana==baseline[3].mana)
assert(modified.states[1].damage_projectile_add==baseline[3].states[1].damage_projectile_add)
print('PASS feather native trigger construction and payload modifier state')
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
