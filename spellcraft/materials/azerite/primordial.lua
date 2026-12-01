-- SpellCraft Azerite, stage 006: one persistent reserve per managed lot.
-- This is an accounting API, not a grid-cell reader or a heat provider.
-- The physical consumer owns the matter and must confirm acquisition and
-- changes of form. Never infer ownership or recharge from coordinates.
local M={version=1}
local definition=dofile("mods/spellcraft/materials/azerite/definition.lua")
local graph=dofile("mods/spellcraft/materials/azerite/transitions.lua")
local environment=dofile("mods/spellcraft/materials/azerite/environment.lua")
local tag="spellcraft_azerite_reserve_v1"
local FPS=60
local MAX_CELLS=2147483647
local function finite(x) return type(x)=="number" and x==x and math.abs(x)<math.huge end
local function positive(x) return finite(x) and x>0 end
local function integer(x,lo,hi) return finite(x) and x>=lo and x<=hi and x==math.floor(x) end
local function frame()
    local f=GameGetFrameNum()
    if not integer(f,0,2147483647) then return nil end
    return f
end
local function locate(owner)
    if not integer(owner,1,4294967295) or not EntityGetIsAlive(owner) then return nil,"invalid owner" end
    local components=EntityGetComponentIncludingDisabled(owner,"VariableStorageComponent",tag) or {}
    if #components>1 then return nil,"duplicate reserve" end
    return components[1] or false
end
local function encode(s)
    return table.concat({"1",s.material,tostring(s.cells),string.format("%.17g",s.mass),
        string.format("%.17g",s.energy),string.format("%.17g",s.correction),
        tostring(s.frame),string.format("%.17g",s.spent),s.overloaded and "1" or "0"},"|")
end
local function decode(value)
    if type(value)~="string" then return nil end
    local material,cells,mass,energy,correction,last,spent,overloaded=value:match(
        "^1|([%w_]+)|([^|]+)|([^|]+)|([^|]+)|([^|]+)|([^|]+)|([^|]+)|([01])$")
    local f=material and definition.describe(material)
    cells,mass,energy,correction,last,spent=tonumber(cells),tonumber(mass),tonumber(energy),
        tonumber(correction),tonumber(last),tonumber(spent)
    if not f or not integer(cells,1,MAX_CELLS) or not positive(mass) or not finite(energy)
        or not finite(correction) or not integer(last,0,2147483647)
        or not finite(spent) or spent<0 then return nil end
    local capacity=f.primordial_energy_capacity_j_kg*mass
    local allowance=f.primordial_transfer_max_w_kg*mass/FPS
    if not positive(capacity) or not positive(allowance) or energy<0 or energy>capacity
        or math.abs(correction)>math.max(1,capacity)*1e-15 or spent>allowance then return nil end
    return {material=f.base_name,cells=cells,mass=mass,energy=energy,correction=correction,
        frame=last,spent=spent,overloaded=overloaded=="1",form=f,capacity=capacity,allowance=allowance}
end
-- Compensated arithmetic retains sub-ULP radiative loss at the large
-- fictional energy densities. Self-discharge and light are the same loss.
local function change(s,delta)
    local y=delta-s.correction
    local t=s.energy+y
    s.correction=(t-s.energy)-y
    s.energy=t
    -- When a tiny loss rounds back to capacity, retain its positive
    -- correction; otherwise a saturated lot would never self-discharge.
    if s.energy<=0 then s.energy=0;s.correction=0
    elseif s.energy>s.capacity or (s.energy==s.capacity and s.correction<0) then
        s.energy=s.capacity;s.correction=0
    end
end
local function sync(s,now)
    if now>s.frame then
        local loss=s.form.primordial_self_discharge_w_kg*s.mass*(now-s.frame)/FPS
        change(s,-math.min(loss,s.energy))
        s.frame=now
        s.spent=0
    elseif now<s.frame then
        -- Loaded/reset frame counters cannot restore old energy or grant
        -- another transfer allowance in the discontinuous frame.
        s.frame=now
        s.spent=s.allowance
    end
end
local function store(component,s)
    local value=encode(s)
    ComponentSetValue2(component,"value_string",value)
    return ComponentGetValue2(component,"value_string")==value
end
local function load(owner)
    local c,why=locate(owner)
    if not c then return nil,why or "no managed reserve" end
    local s=decode(ComponentGetValue2(c,"value_string"))
    local now=frame()
    if not s or not now then return nil,"invalid saved reserve or frame" end
    sync(s,now)
    return s,c
end
local function snapshot(s)
    local e=s.energy
    local charge
    if e==0 then charge="depleted"
    elseif s.correction==0 and e==s.capacity then charge="saturated"
    elseif s.correction==0 and e==s.form.primordial_energy_natural_j_kg*s.mass then charge="natural" end
    local light=e>0 and s.form.primordial_radiant_power_w_kg*s.mass or 0
    return {material=s.material,cells=s.cells,mass_kg=s.mass,energy_j=e,capacity_j=s.capacity,
        saturation=e/s.capacity,depleted=e==0,overloaded=s.overloaded,
        primordial_light_w=light,blue_light_w=light*0.60,gold_light_w=light*0.40,
        transfer_remaining_j=math.max(0,s.allowance-s.spent),
        native_endpoint=charge and definition.material_for(s.material,charge) or nil}
end
-- One-time initialization, only by a trusted consumer that has acquired a
-- previously untracked quantity. Native endpoints determine its initial J.
-- No pixels are created, removed or claimed by this API.
function M.create(owner,material,cells)
    local existing,why=locate(owner)
    if existing~=false then return nil,why or "reserve already initialized" end
    local f=definition.describe(material)
    local now=frame()
    if not f or not now or not integer(cells,1,MAX_CELLS) then return nil,"invalid material quantity" end
    local mass=environment.reference_cell_mass_kg*cells
    local capacity=mass*f.primordial_energy_capacity_j_kg
    local energy=mass*f.primordial_initial_j_kg
    local allowance=f.primordial_transfer_max_w_kg*mass/FPS
    if not positive(mass) or not positive(capacity) or not finite(energy)
        or energy<0 or energy>capacity or not positive(allowance) then return nil,"invalid reserve scale" end
    local s={material=f.base_name,cells=cells,mass=mass,energy=energy,correction=0,frame=now,
        spent=0,overloaded=false,form=f,capacity=capacity,allowance=allowance}
    local value=encode(s)
    local c=EntityAddComponent2(owner,"VariableStorageComponent",{_tags=tag,name=tag,value_string=value})
    if not c or c==0 or ComponentGetValue2(c,"value_string")~=value then return nil,"reserve not confirmed" end
    return snapshot(s)
end
function M.read(owner)
    local s,c=load(owner)
    if not s then return nil,c end
    if not store(c,s) then return nil,"reserve write unconfirmed" end
    return snapshot(s)
end
local function channel_allowed(channel)
    return channel=="biological_contact" or channel=="arcane_channel"
end
-- Contact/canalization and receiver capacity are verified by the respective
-- consumer (008/009); this API only authorizes and debits energy.
local function debit(s,wanted,room)
    local q=math.min(wanted,room,s.energy,math.max(0,s.allowance-s.spent))
    if q>0 then change(s,-q);s.spent=math.min(s.allowance,s.spent+q) end
    return q
end
function M.draw(owner,requested_j,receiver_room_j,channel)
    if not channel_allowed(channel) or not positive(requested_j)
        or not finite(receiver_room_j) or receiver_room_j<0 then return nil,"invalid coupling or request" end
    local s,c=load(owner)
    if not s then return nil,c end
    local q=debit(s,requested_j,receiver_room_j)
    if not store(c,s) then return nil,"reserve write unconfirmed; do not repeat" end
    return q,snapshot(s)
end
-- Only energy already supplied by a trusted primordial source is admissible.
-- The mechanism of recharge from living beings is not specified by the sheet.
function M.recharge(owner,supplied_j,channel)
    if channel~="external_primordial" or not positive(supplied_j) then return nil,"invalid source" end
    local s,c=load(owner)
    if not s then return nil,c end
    local permitted=math.min(supplied_j,math.max(0,s.allowance-s.spent))
    local room=math.max(0,s.capacity-s.energy)
    local accepted=math.min(permitted,room)
    local overload=math.max(0,permitted-accepted)
    if accepted>0 then change(s,accepted) end
    s.spent=math.min(s.allowance,s.spent+permitted)
    s.overloaded=overload>0
    if not store(c,s) then return nil,"reserve write unconfirmed; do not repeat" end
    return {accepted_j=accepted,returned_j=supplied_j-accepted,overload_j=overload,reserve=snapshot(s)}
end
-- Amplification costs exactly the extra output; never amplify conventional heat.
function M.amplify(owner,base_j,factor,receiver_extra_room_j,channel)
    if not channel_allowed(channel) or not positive(base_j) or not finite(factor)
        or factor<1 or factor>10 or not finite(receiver_extra_room_j) or receiver_extra_room_j<0
        or not finite(base_j*factor) then return nil,"invalid amplification" end
    local s,c=load(owner)
    if not s then return nil,c end
    local q=debit(s,base_j*(factor-1),receiver_extra_room_j)
    if not store(c,s) then return nil,"reserve write unconfirmed; do not repeat" end
    return {output_j=base_j+q,consumed_j=q,factor=1+q/base_j,reserve=snapshot(s)}
end
-- Called after the matter owner confirms an allowed physical transformation.
-- The amount, energy, discharge clock and rate budget do not reset.
function M.confirm_form(owner,destination)
    local s,c=load(owner)
    if not s then return nil,c end
    local dest=definition.describe(destination)
    if not dest then return nil,"unknown form" end
    local permitted=false
    for _,r in ipairs(graph.list()) do
        if not r.blocked and r.from==s.material and r.to==dest.base_name then permitted=true;break end
    end
    if not permitted then return nil,"forbidden phase route" end
    s.material=dest.base_name
    s.form=definition.describe(dest.base_name)
    if not store(c,s) then return nil,"reserve write unconfirmed" end
    return snapshot(s)
end
-- Nonthermal arcane ionization of a managed confined gas lot. The
-- consumer must supply already paid arcane energy and own the gas; no
-- heat or primordial charge is synthesized by changing its identity.
function M.ionize_arcane(owner,supplied_j)
    if not positive(supplied_j) then return nil,"invalid arcane input" end
    local s,c=load(owner)
    if not s then return nil,c end
    if s.form.phase~="gas" then return nil,"only gas can be ionized" end
    local needed=(12*96485.33212/0.200)*s.mass
    if supplied_j<needed then return nil,"insufficient ionization energy" end
    s.material=definition.material_for("spellcraft_azerite_plasma","natural")
    s.form=definition.describe(s.material)
    if not store(c,s) then return nil,"ionization write unconfirmed; do not repeat" end
    return {consumed_j=needed,unused_j=supplied_j-needed,reserve=snapshot(s)}
end
-- Reaction consumer for a managed powder lot, never for an unclaimed grid
-- cell. The caller must establish actual fire contact and own the lot;
-- native material reactions handle loose pixels independently.
-- The fictional discharge is abrupt, not an ordinary rate-limited transfer.
-- Full remaining reserve is released to match the depleted grid endpoint.
function M.release_reaction(owner)
    local s,c=load(owner)
    if not s then return nil,c end
    if s.form.form~="powder" then return nil,"only granular Azerite reacts to fire" end
    if s.energy<=0 then return nil,"depleted reserve" end
    local released=s.energy-s.correction
    if not positive(released) then return nil,"depleted reserve" end
    s.energy=0;s.correction=0;s.overloaded=false;s.spent=s.allowance
    if not store(c,s) then return nil,"reaction debit unconfirmed; do not repeat" end
    return {released_j=released,residue=definition.material_for(s.material,"depleted"),reserve=snapshot(s)}
end

-- One-shot overload leakage for managed reserves. No energy is generated:
-- the caller applies only the returned primordial release, after the debit.
-- A conservative provisional fraction; structural damage is not automatic.
function M.release_overload(owner)
    local s,c=load(owner)
    if not s then return nil,c end
    if not s.overloaded then return nil,"no unresolved overload" end
    local released=math.min(math.max(0,s.energy-s.correction),s.capacity*0.01)
    if released>0 then change(s,-released) end
    s.overloaded=false;s.spent=s.allowance
    if not store(c,s) then return nil,"overload debit unconfirmed; do not repeat" end
    return {released_j=released,reserve=snapshot(s)}
end
return M
