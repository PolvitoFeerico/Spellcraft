-- Stage 008: persistent primordial bioenergetics, not a new thermal solver.
local M={}
local definition=dofile("mods/spellcraft/materials/azerite/definition.lua")
local primordial=dofile("mods/spellcraft/api/primordial.lua")
local env=dofile("mods/spellcraft/materials/azerite/environment.lua")
local TAG="spellcraft_azerite_biology_v1"
local DRIVER="spellcraft_azerite_bio_driver"
local ROOT="mods/spellcraft/materials/azerite/"
local function finite(x) return type(x)=="number" and x==x and math.abs(x)<math.huge end
local function clamp(x,a,b) return math.max(a,math.min(b,x)) end
local function model(e)
    if not e or e==0 or not EntityGetIsAlive(e) or EntityHasTag(e,"spellcraft_spirit")
        or EntityHasTag(e,"spellcraft_spirit_corpse") then return nil end
    -- Automatic consumers are restricted to corporeal entities with native
    -- biological ingestion. Other organic types need an explicit consumer.
    if not EntityGetFirstComponent(e,"IngestionComponent") then return nil end
    if not EntityHasTag(e,"player_unit") and not EntityGetFirstComponent(e,"GenomeDataComponent") then return nil end
    local m=EntityGetFirstComponent(e,"DamageModelComponent")
    if not m then return nil end
    local hp=ComponentGetValue2(m,"hp")
    local max=ComponentGetValue2(m,"max_hp")
    if not finite(hp) or hp<=0 or not finite(max) or max<=0 then return nil end
    return m,max
end
local function stage(x)
    if x>=1 then return "sustitucion_absoluta" end
    if x>=0.6 then return "supremacia" end
    if x>=0.3 then return "asimilacion" end
    if x>=0.1 then return "corrupcion" end
    return "infusion"
end
local labels={infusion="Infusión primordial",corrupcion="Corrupción primordial",
    asimilacion="Asimilación primordial",supremacia="Supremacía primordial",
    sustitucion_absoluta="Sustitución vital absoluta"}
local function encode(s)
    return table.concat({"1",string.format("%.17g",s.capacity),string.format("%.17g",s.reserve),
        string.format("%.17g",s.replaced),tostring(s.frame),
        string.format("%.17g",s.speed),string.format("%.17g",s.resist),
        tostring(s.event_frame),string.format("%.17g",s.event_used)},"|")
end
local function decode(v)
    if type(v)~="string" then return nil end
    local a,b,c,d,e,f,g,h=v:match("^1|([^|]+)|([^|]+)|([^|]+)|([^|]+)|([^|]+)|([^|]+)|([^|]+)|([^|]+)$")
    a,b,c,d,e,f,g,h=tonumber(a),tonumber(b),tonumber(c),tonumber(d),tonumber(e),tonumber(f),tonumber(g),tonumber(h)
    if not finite(a) or a<=0 or not finite(b) or b<0 or b>a
        or not finite(c) or c<0 or c>1 or not finite(d) or d<0
        or not finite(e) or e<1 or e>3 or not finite(f) or f<1 or f>10
        or not finite(g) or not finite(h) or h<0 or h>a then return nil end
    return {capacity=a,reserve=b,replaced=c,frame=d,speed=e,resist=f,event_frame=g,event_used=h}
end
local function load(e,create)
    local m,max=model(e)
    if not m then return nil,"no living biological receiver" end
    local list=EntityGetComponentIncludingDisabled(e,"VariableStorageComponent",TAG) or {}
    if #list>1 then return nil,"duplicate biological state" end
    local c=list[1]
    if c then
        local s=decode(ComponentGetValue2(c,"value_string"))
        if not s then return nil,"invalid biological state" end
        return s,c,m,max
    end
    if not create then return nil,"no biological state" end
    -- Prototype normalization: a larger health pool requires more energy.
    -- The initial capacity stays fixed; changing max_hp cannot reset corruption.
    local s={capacity=1e9*math.max(1,max),reserve=0,replaced=0,frame=GameGetFrameNum(),
        speed=1,resist=1,event_frame=-1,event_used=0}
    if not finite(s.capacity) then return nil,"invalid receiver capacity" end
    c=EntityAddComponent2(e,"VariableStorageComponent",{_tags=TAG,name=TAG,value_string=encode(s)})
    if not c or c==0 then return nil,"cannot persist biological state" end
    return s,c,m,max
end
local function save(c,s)
    local v=encode(s)
    ComponentSetValue2(c,"value_string",v)
    return ComponentGetValue2(c,"value_string")==v
end
local function snapshot(s)
    local u=s.reserve/s.capacity
    return {reserve_j=s.reserve,capacity_j=s.capacity,replacement=s.replaced,
        stage=stage(s.replaced),movement_factor=1+2*u,tissue_resistance_factor=1+9*u,
        regeneration_factor=1+99*u,
        muscle_factor_max=1+9*u,skin_reaction_factor_max=1+4*u,
        metabolism_factor_max=1+u,cognitive_learning_factor_max=1+9*u,
        cognitive_reasoning_factor_max=1+4*u,neural_efficiency_factor_max=1+2*u,
        bone_nerve_regeneration_factor_max=1+49*u}
end
local function credit(e,c,s,q)
    q=clamp(q,0,s.capacity-s.reserve)
    local old=stage(s.replaced)
    s.reserve=s.reserve+q
    -- Cumulative replacement, never reduced by expenditure or withdrawal.
    s.replaced=math.min(1,s.replaced+q/s.capacity)
    if not save(c,s) then return nil,"biological credit unconfirmed; do not repeat" end
    local new=stage(s.replaced)
    if old~=new and EntityHasTag(e,"player_unit") then GamePrint(labels[new]) end
    return q,snapshot(s)
end
-- Explicit consumer: the caller verifies actual contact between a managed
-- quantity and living tissue. A debit is performed by the stage-006 API.
function M.absorb_managed(receiver,owner,requested_j)
    if receiver==owner or not finite(requested_j) or requested_j<=0 then return nil,"invalid contact" end
    -- Explicit contact may occur outside the automatic player/enemy scan.
    -- Confirm the production driver before debiting the mineral source.
    if not M.attach(receiver) then return nil,"receiver driver unavailable" end
    local s,c=load(receiver,true)
    if not s then return nil,c end
    local q,why=primordial.draw(owner,requested_j,s.capacity-s.reserve,"biological_contact")
    if not q then return nil,why end
    return credit(receiver,c,s,q)
end
-- Native ingestion/inhalation counts are exposure observations, NOT unique
-- pixel identities. Use a bounded one-second dose and nominal material
-- charge. Exact debit of individual loose/stomach cells is not available in
-- the public API contract; do not claim per-pixel energy conservation here.
function M.exposure(receiver,material,count,route)
    local f=definition.describe(material)
    if not f or f.primordial_initial_j_kg<=0 or not finite(count) or count<=0 then return end
    if route=="ingestion" then
        if f.carrier~="liquid" and f.form~="powder" then return end
    elseif route=="inhalation" then
        if f.carrier~="gas" and f.form~="powder" then return end
    else return end
    local s,c=load(receiver,true)
    if not s then return nil,c end
    local now=GameGetFrameNum()
    local epoch=math.floor(now/60)
    if epoch~=s.event_frame then s.event_frame=epoch;s.event_used=0 end
    -- Same receiver budget for all exposure callbacks in a second.
    local mass=math.min(count,4096)*env.reference_cell_mass_kg
    local q=math.min(mass*f.primordial_initial_j_kg,mass*f.primordial_transfer_max_w_kg,
        math.max(0,s.capacity*0.1-s.event_used),s.capacity-s.reserve)
    if q<=0 then return 0 end
    s.event_used=s.event_used+q
    return credit(receiver,c,s,q)
end
function M.read(e)
    local s,c=load(e,false)
    if not s then return nil,c end
    return snapshot(s)
end
-- Direct bioarcane use consumes already assimilated reserve, without
-- decreasing irreversible vital replacement or crediting a new exposure.
function M.spend_arcane(e,requested)
    if not finite(requested) or requested<=0 then return nil,"invalid arcane demand" end
    local s,c=load(e,false)
    if not s then return nil,c end
    local q=math.min(requested,s.reserve)
    s.reserve=s.reserve-q
    if not save(c,s) then return nil,"bioarcane debit unconfirmed; do not repeat" end
    return q,snapshot(s)
end

local movement={"run_velocity","velocity_min_x","velocity_max_x","fly_velocity_x"}
local resistance={"melee","slice","projectile","physics_hit"}
local function apply_factors(e,m,s)
    local u=s.reserve/s.capacity
    local speed=1+2*u
    local resist=1+9*u
    local p=EntityGetFirstComponent(e,"CharacterPlatformingComponent")
    if p and math.abs(speed-s.speed)>1e-6 then
        for _,k in ipairs(movement) do
            local v=ComponentGetValue2(p,k)
            if finite(v) then ComponentSetValue2(p,k,v/s.speed*speed) end
        end
        s.speed=speed
    end
    if math.abs(resist-s.resist)>1e-6 then
        for _,k in ipairs(resistance) do
            local v=ComponentObjectGetValue2(m,"damage_multipliers",k)
            if finite(v) and v>=0 then ComponentObjectSetValue2(m,"damage_multipliers",k,v*s.resist/resist) end
        end
        s.resist=resist
    end
end
function M.update(e)
    local s,c,m,max=load(e,false)
    if not s then return end
    local now=GameGetFrameNum()
    -- Do not run catch-up on unloaded entities or on a backward frame count.
    local dt=clamp((now-s.frame)/60,0,2)
    s.frame=now
    -- Biological use is separate from the extremely slow mineral light loss.
    -- At full replacement a full receiver has roughly three minutes of
    -- ordinary metabolic supply before regeneration expenditure.
    local demand=s.capacity*s.replaced*dt/180
    s.reserve=math.max(0,s.reserve-demand)
    local hp=ComponentGetValue2(m,"hp")
    if finite(hp) and hp>0 and hp<max and dt>0 and s.reserve>0 then
        local heal=math.min(max-hp,max*0.0001*(1+99*s.reserve/s.capacity)*dt,
            s.reserve/(s.capacity/math.max(1,max)))
        if heal>0 then
            s.reserve=math.max(0,s.reserve-heal*(s.capacity/math.max(1,max)))
            ComponentSetValue2(m,"hp",math.min(max,hp+heal))
        end
    end
    apply_factors(e,m,s)
    if not save(c,s) then return end
    -- Respect existing death and spirit mechanics: never heal a dead entity
    -- or bypass the normal damage pipeline with a resurrection.
    if s.replaced>=1 and s.reserve<=0 then
        local x,y=EntityGetTransform(e)
        if finite(x) and finite(y) then
            EntityInflictDamage(e,math.max(max,hp or 0)+1,"DAMAGE_CURSE",
                "Agotamiento primordial","NONE",0,0,0,x,y)
        end
    end
end
function M.attach(e)
    if not model(e) then return false end
    local comps=EntityGetComponentIncludingDisabled(e,"LuaComponent",DRIVER) or {}
    if #comps>0 then return true end
    local c=EntityAddComponent2(e,"LuaComponent",{_tags=DRIVER,
        script_source_file=ROOT.."biology_update.lua",execute_every_n_frame=60,
        script_ingested_material=ROOT.."biology_exposure.lua",
        script_inhaled_material=ROOT.."biology_exposure.lua"})
    return c~=nil and c~=0
end
function M.scan()
    for _,p in ipairs(EntityGetWithTag("player_unit") or {}) do
        M.attach(p)
        local x,y=EntityGetTransform(p)
        if finite(x) and finite(y) then
            for _,e in ipairs(EntityGetInRadiusWithTag(x,y,180,"enemy") or {}) do
                M.attach(e)
            end
        end
    end
end
return M
