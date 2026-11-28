
local root = arg[1]
local path = "data/entities/projectiles/deck/"
local mod = "mods/spellcraft/extensions/hestiagores/"
local files = {}
local function simple(base)
    return '<Entity><Base file="' .. base .. '"><VelocityComponent gravity_y="2"/><ProjectileComponent damage="1"><config_explosion damage="2"/></ProjectileComponent></Base></Entity>'
end
files["data/entities/base_projectile.xml"] = '<Entity><VelocityComponent gravity_y="0"/><AudioComponent/></Entity>'
files[path.."bullet.xml"] = simple("data/entities/base_projectile.xml")
files[path.."bullet_heavy.xml"] = simple("data/entities/base_projectile.xml")
files[path.."complex.xml"] = '<Entity><VelocityComponent/><ProjectileComponent/><LuaComponent/></Entity>'
files[path.."missing.xml"] = '<Entity><VelocityComponent/></Entity>'
files["mods/foreign/projectile.xml"] = simple("data/entities/base_projectile.xml")
files["data/scripts/gun/gun_actions.lua"] = 'related_projectiles={"'..path..'bullet.xml","'..path..'bullet_heavy.xml","'..path..'complex.xml","'..path..'missing.xml"}'
files["mods/foreign/actions.lua"] = "related_projectiles={'mods/foreign/projectile.xml'}"
files[mod.."generated_fuse_bullet.xml"] = '<Entity><Base file="'..path..'bullet.xml"/></Entity>'
files[mod.."generated_drop_bullet.xml"] = files[mod.."generated_fuse_bullet.xml"]
function ModTextFileGetContent(p) return files[p] end
function ModTextFileSetContent(p,c) files[p]=c end
function ModLuaFileGetAppends(p) return {"mods/foreign/actions.lua"} end
local g = assert(loadfile(root.."/extensions/hestiagores/auto_generator.lua"))()
local production = assert(loadfile(root.."/extensions/hestiagores/generation_rules.lua"))()
production.configure(g)
local empty = g.generate()
assert(empty.generated==0 and empty.skipped==0 and empty.reused==0)
assert(next(assert(load(files[mod.."auto_manifest.lua"]))())==nil)
print("PASS production generator with no registered rules")
local r = assert(loadfile(root.."/../tests/fixtures/hestiagores/extensions/hestiagores/generation_rules.lua"))()
r.configure(g)
local summary = r.summarize(g.generate())
assert(summary.generated==2 and summary.skipped==2 and summary.reused==1 and summary.heavy and summary.bullet)
local manifest = assert(load(files[mod.."auto_manifest.lua"]))()
assert(manifest[path.."bullet.xml"]["engine_lab.fuse"] == mod.."generated_fuse_bullet.xml")
assert(manifest[path.."bullet_heavy.xml"] and manifest["mods/foreign/projectile.xml"])
assert(not manifest[path.."complex.xml"] and not manifest[path.."missing.xml"])
local old_manifest=files[mod.."auto_manifest.lua"]
g.generate()
assert(old_manifest == files[mod.."auto_manifest.lua"])
print("PASS generator, third-party append, rejection, stable manifest")

function dofile_once(p) end
ACTION_TYPE_HESTIAGORES=8
ACTION_TYPE_PROJECTILE=0
ACTION_TYPE_STATIC_PROJECTILE=1
ACTION_TYPE_MATERIAL=4
actions={}
c={}
assert(loadfile(root.."/api/hestiagores.lua"))()
local api=Hestiagores
assert(api.register_mode("engine_lab.fuse",20))
assert(api.register_mode("engine_lab.drop",10))
local heavy=path.."bullet_heavy.xml"
local specific=mod.."specific.xml"
files[specific]='<Entity><Base file="'..heavy..'"/></Entity>'
assert(api.register_adapter("engine_lab.fuse","SPEC",{[heavy]=specific}))
local function card(id,paths,type_)
    actions[#actions+1]={id=id,type=type_ or 0,related_projectiles=paths,mana=0,action=function() add_projectile(paths[1]) end}
end
card("SPEC",{heavy})
card("AUTO",{heavy})
card("FOREIGN",{"mods/foreign/projectile.xml"})
card("MIXED",{heavy,path.."complex.xml"})
card("STATIC",{heavy},1)
local current
function draw_actions() end
function _start_shot() end
function draw_shot() end
function _draw_actions_for_shot() end
function play_action(a) a.action() end
function add_projectile(p) current=p end
function add_projectile_trigger_timer(p) current=p end
function add_projectile_trigger_hit_world(p) current=p end
function add_projectile_trigger_death(p) current=p end
local original_dofile=dofile
function dofile(p)
    if p==mod.."auto_manifest.lua" then return manifest end
    return original_dofile(p)
end
assert(loadfile(root.."/extensions/hestiagores/install_gun.lua"))()
for _,m in ipairs({"fuse","drop"}) do
    assert(api.declare_card({id=m,name=m,description=m,sprite=m,spawn_level="",spawn_probability="",price=0},"engine_lab."..m))
end
local function run(index, expected)
    _start_shot()
    play_action(actions[6])
    play_action(actions[7])
    play_action(actions[index])
    assert(current==expected, tostring(current).." expected "..expected)
    _draw_actions_for_shot()
    _start_shot()
    play_action(actions[index])
    assert(current==actions[index].related_projectiles[1])
end
run(1,specific)
run(2,manifest[heavy]["engine_lab.fuse"])
run(3,manifest["mods/foreign/projectile.xml"]["engine_lab.fuse"])
run(4,heavy)
run(5,heavy)
print("PASS specific precedence, priority, automatic, external, fallback, isolation")

-- A third mode with an independent manifest must not require gun changes.
assert(api.register_mode("foreign.delivery", 30))
local custom = "mods/foreign/custom.xml"
files[custom] = '<Entity><Base file="'..heavy..'"/></Entity>'
local extra = {[heavy] = {["foreign.delivery"] = custom}}
local report = assert(api.register_auto_manifest(extra, actions))
assert(report.registered == 2 and report.rejected == 0)
assert(api.adapter_source("foreign.delivery", "AUTO") == "automatic")
assert(api.adapter_source("foreign.delivery", "MIXED") == "none")
assert(api.adapter_source("foreign.delivery", "STATIC") == "none")
assert(api.adapter_source("engine_lab.fuse", "SPEC") == "specific")
assert(api.adapter_source("unknown", "AUTO") == nil)
assert(api.register_auto_manifest(extra, actions).registered == 0)
assert(api.declare_card({id="CUSTOM",name="custom",description="custom",sprite="custom",spawn_level="",spawn_probability="",price=0},"foreign.delivery"))
_start_shot(); play_action(actions[6]); play_action(actions[7]); play_action(actions[8]); play_action(actions[2]); assert(current==custom); _draw_actions_for_shot()
_start_shot(); play_action(actions[2]); assert(current==heavy); _draw_actions_for_shot()
assert(api.register_mode("foreign.invalid", 40))
local invalid = assert(api.register_auto_manifest({[heavy]={["foreign.invalid"]="mods/foreign/missing.xml"}}, actions))
assert(invalid.registered==0 and invalid.rejected==2)
assert(api.adapter_source("foreign.invalid", "AUTO")=="none")
print("PASS third-party mode, complete coverage, invalid XML, idempotence, priority and isolation")

-- Independent automatic rules, per-mode rejection and fault isolation.
local g2 = assert(loadfile(root.."/extensions/hestiagores/auto_generator.lua"))()
assert(g2.register_rule("third.float", {VelocityComponent={gravity_y=-20}}, {
    accepts=function(p) return p==heavy end,
}))
assert(g2.register_rule("third.fault", {VelocityComponent={gravity_y=0}}, {
    accepts=function() error("expected predicate error") end,
}))
assert(g2.register_rule("third.writefail", {VelocityComponent={gravity_y=777}}))
assert(not g2.register_rule("third.float", {VelocityComponent={gravity_y=0}}))
assert(not g2.register_rule("third.damage", {ProjectileComponent={damage=100}}))
assert(not g2.register_rule("third.nan", {VelocityComponent={gravity_y=0/0}}))
local old_write=ModTextFileSetContent
ModTextFileSetContent=function(p,content)
    if content:find('gravity_y="777"',1,true) then error("expected write error") end
    old_write(p,content)
end
local next_summary=g2.generate()
local next_manifest=assert(load(files[mod.."auto_manifest.lua"]))()
assert(next_summary.generated==1 and next_summary.skipped==4)
assert(next_summary.paths[heavy]["third.float"]=="READY")
assert(next_summary.paths[heavy]["third.fault"]:match("^RULE ERROR"))
assert(next_summary.paths[heavy]["third.writefail"]=="WRITE FAILED")
assert(next_manifest[heavy]["third.float"] and not next_manifest[heavy]["third.fault"])
assert(not next_manifest[heavy]["third.writefail"] and not next_manifest[path.."complex.xml"])
assert(files[next_manifest[heavy]["third.float"]]:find('gravity_y="-20"',1,true))
assert(not next_manifest[path.."bullet.xml"])
assert(api.register_mode("third.float",50))
assert(api.register_auto_manifest(next_manifest,actions).registered==2)
assert(api.declare_card({id="FLOAT",name="float",description="float",sprite="float",spawn_level="",spawn_probability="",price=0},"third.float"))
_start_shot(); play_action(actions[#actions]); play_action(actions[2]); assert(current==next_manifest[heavy]["third.float"]); _draw_actions_for_shot()
print("PASS independent rule generation, field validation, per-mode rejection, write and callback isolation, cast")

-- Compatibility declarations describe semantics, not just XML availability.
local automatic = assert(api.compatibility("engine_lab.fuse", "AUTO"))
assert(automatic.status=="unknown" and automatic.source=="automatic" and automatic.can_attempt)
assert(automatic.automatic_status=="registered")
local missing = assert(api.compatibility("engine_lab.fuse", "MIXED"))
assert(missing.status=="unknown" and missing.source=="none" and not missing.can_attempt)
assert(missing.automatic_status=="missing_variant")
assert(api.compatibility("engine_lab.fuse", "STATIC").automatic_status=="not_ordinary_projectile")
assert(api.compatibility("foreign.invalid", "AUTO").automatic_status=="invalid_variant")
assert(api.compatibility("unknown", "AUTO")==nil)
assert(not api.declare_compatibility("engine_lab.fuse","MIXED","compatible","no adapter"))
assert(not api.declare_compatibility("engine_lab.fuse","AUTO","partial","requires specific"))
assert(not api.declare_compatibility("engine_lab.fuse","AUTO","invalid","unknown status"))
assert(api.declare_compatibility("engine_lab.fuse","AUTO","compatible","reviewed test fixture"))
assert(api.compatibility("engine_lab.fuse","AUTO").status=="compatible")
assert(not api.declare_compatibility("engine_lab.fuse","AUTO","incompatible","duplicate"))
assert(api.declare_compatibility("foreign.delivery","AUTO","incompatible","intrinsic movement"))
local blocked = api.compatibility("foreign.delivery","AUTO")
assert(blocked.status=="incompatible" and blocked.source=="automatic" and not blocked.can_attempt)
assert(blocked.reason=="intrinsic movement" and blocked.automatic_status=="declared_incompatible")
blocked.status="compatible"
assert(api.compatibility("foreign.delivery","AUTO").status=="incompatible")
_start_shot(); play_action(actions[8]); play_action(actions[2]); assert(current==heavy); _draw_actions_for_shot()
_start_shot(); play_action(actions[8]); play_action(actions[6]); play_action(actions[2]); assert(current==manifest[heavy]["engine_lab.fuse"]); _draw_actions_for_shot()

assert(api.register_mode("third.partial",60))
assert(api.register_adapter("third.partial","MIXED",{[heavy]=specific},function(p) return p.state.allow==true end))
assert(api.declare_compatibility("third.partial","MIXED","partial","preserves secondary emission"))
local partial=api.compatibility("third.partial","MIXED")
assert(partial.status=="partial" and partial.conditional and partial.can_attempt)
assert(api.declare_card({id="PARTIAL",name="partial",description="partial",sprite="partial",spawn_level="",spawn_probability="",price=0},"third.partial"))
local emitted={}
actions[4].action=function()
    add_projectile(heavy); emitted[1]=current
    add_projectile(path.."complex.xml"); emitted[2]=current
end
c.allow=true
_start_shot(); play_action(actions[#actions]); play_action(actions[4]); _draw_actions_for_shot()
assert(emitted[1]==specific and emitted[2]==path.."complex.xml")
c.allow=false
_start_shot(); play_action(actions[#actions]); play_action(actions[4]); _draw_actions_for_shot()
assert(emitted[1]==heavy and emitted[2]==path.."complex.xml")
print("PASS declared compatibility, unknown coverage, explicit veto, lower priority, partial and conditional fallback")
