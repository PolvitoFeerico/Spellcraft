-- Stage 003: directional graph from the five technical sheets.
-- Physical references are kept separate from the experimental per-cell scale.
local M={}
local prefix="spellcraft_azerite_"
local reference_pressure_pa=101325
local melting_c,boiling_c,ionization_c=6000,9000,30000
local molar_mass_kg=0.200
local R=8.314462618
local fusion_j_kg,vaporization_j_kg=2e6,6e6
local sublimation_j_kg=fusion_j_kg+vaporization_j_kg
local routes={
    {from="solid",to="liquid",trigger="melting",direction="heating",threshold_c=6000,latent_j_kg=2e6,reference_pressure_pa=101325},
    {from="powder",to="liquid",trigger="melting",direction="heating",threshold_c=6000,latent_j_kg=2e6,reference_pressure_pa=101325},
    {from="liquid",to="gas",trigger="vaporization",direction="heating",threshold_c=9000,latent_j_kg=6e6,reference_pressure_pa=101325},
    {from="gas",to="liquid",trigger="condensation",direction="cooling",threshold_c=9000,latent_j_kg=6e6,reference_pressure_pa=101325},
    {from="gas",to="plasma",trigger="thermal_ionization",direction="heating",threshold_c=30000,
        -- First ionization only: 12 eV/atom, molar mass 0.200 kg/mol.
        -- Minimum experimental input, not a complete plasma enthalpy.
        latent_j_kg=12*96485.33212/0.200,reference_pressure_pa=101325,provisional=true},
    {from="plasma",to="solid",trigger="recrystallization",direction="cooling",threshold_c=6000,
        -- Prototype proxy: first recombination + crystal-ordering energy.
        -- Not a measured enthalpy; the sheet leaves both this and the surface
        -- requirement open. Native solid placement checks still apply.
        latent_j_kg=12*96485.33212/0.200+2e6,provisional=true,
        surface_condition="native_placement_only"},
    {from="solid",to="gas",trigger="sublimation",direction="heating",latent_j_kg=sublimation_j_kg,condition="low_pressure_world",provisional=true},
    {from="powder",to="gas",trigger="sublimation",direction="heating",latent_j_kg=sublimation_j_kg,condition="low_pressure_world",provisional=true},
    {from="solid",to="powder",trigger="pulverization",mechanical=true,implementation="native_fragment_mode4",fragment_mode=4,provisional=true},
    {from="gas",to="plasma",trigger="nonthermal_ionization",blocked="nonthermal_energy_coupling"},
}
function M.list()
    local out={}
    for i,r in ipairs(routes) do
        local item={}
        for k,v in pairs(r) do item[k]=v end
        item.from=prefix..r.from
        item.to=prefix..r.to
        out[i]=item
    end
    return out
end

-- Explicit experimental mass: 1 mg per converted cell, independent of phase.
-- This follows the normalization of the existing water profile (0.00418 J/K).
-- It is NOT a volume/density model. No mass is created or removed by this
-- Lua manifest; native geometry and actual conservation remain engine limits.
-- The active mass is supplied by environment.lua at catalogue declaration.

-- Constant latent enthalpy, ideal gas, negligible condensed-phase volume.
-- The liquid vapor curve is anchored at 1 atm / 9000 C. The solid vapor
-- curve meets it at 6000 C, with a sublimation latent heat of fusion+vapor.
-- These are prototype approximations, not a dynamic pressure solver.
function M.pressure_thresholds(pressure_pa)
    if type(pressure_pa)~="number" or pressure_pa~=pressure_pa
        or pressure_pa<=0 or pressure_pa==math.huge then
        return nil,"invalid reference pressure"
    end
    local tm,tb=melting_c+273.15,boiling_c+273.15
    local lv=vaporization_j_kg*molar_mass_kg
    local ls=sublimation_j_kg*molar_mass_kg
    local log_ref=math.log(reference_pressure_pa)
    local log_triple=log_ref-lv/R*(1/tm-1/tb)
    local log_p=math.log(pressure_pa)
    local inv_liquid=1/tb-R/lv*(log_p-log_ref)
    if inv_liquid<=0 then return nil,"pressure outside vapor-curve model" end
    local boiling=pressure_pa==reference_pressure_pa and boiling_c or 1/inv_liquid-273.15
    if boiling~=boiling or boiling<=-273.15 or boiling>=ionization_c then
        return nil,"pressure overlaps thermal ionization threshold"
    end
    local low=log_p<log_triple
    local sublimation
    if low then
        local inv_solid=1/tm-R/ls*(log_p-log_triple)
        sublimation=1/inv_solid-273.15
        if sublimation~=sublimation or sublimation<=-273.15 or sublimation>melting_c then
            return nil,"invalid sublimation threshold"
        end
    end
    return {pressure_pa=pressure_pa,triple_pressure_pa=math.exp(log_triple),
        boiling_c=boiling,sublimation_c=sublimation,low_pressure=low}
end

function M.profiles(definition,cell_mass_kg,pressure_pa)
    if type(cell_mass_kg)~="number" or cell_mass_kg~=cell_mass_kg
        or cell_mass_kg<=0 or cell_mass_kg==math.huge then
        return nil,"invalid reference cell mass"
    end
    local environment,why=M.pressure_thresholds(pressure_pa or reference_pressure_pa)
    if not environment then return nil,why end
    local profiles={}
    for _,form in ipairs(definition.list()) do
        local capacity=form.heat_capacity_j_kg_k*cell_mass_kg
        if capacity~=capacity or capacity<=0 or capacity==math.huge then return nil,"invalid heat capacity" end
        local p={
            temperature=form.reference_temperature_c or 20,
            conductivity=form.thermal_conductivity_w_m_k,
            heat_capacity=capacity,
            reservoir=false,
        }
        if form.phase=="plasma" then p.phase="plasma" end
        profiles[form.name]=p
    end
    for _,r in ipairs(M.list()) do
        local selected=not r.blocked and r.direction
        if r.trigger=="melting" and environment.low_pressure then selected=false end
        if r.trigger=="sublimation" and not environment.low_pressure then selected=false end
        if selected then
            local threshold=r.threshold_c
            if r.trigger=="sublimation" then threshold=environment.sublimation_c end
            if r.trigger=="vaporization" or r.trigger=="condensation" then
                threshold=environment.boiling_c
            end
            if type(threshold)~="number" or threshold~=threshold or threshold<=-273.15
                or threshold==math.huge then return nil,"invalid transition threshold" end
            local p=profiles[r.from]
            if not p or not profiles[r.to] then return nil,"unknown Azerite route" end
            p.transitions=p.transitions or {}
            if p.transitions[r.direction] then return nil,"duplicate Azerite direction" end
            local latent=r.latent_j_kg*cell_mass_kg
            if latent~=latent or latent==math.huge or latent<=0 then return nil,"invalid latent heat" end
            p.transitions[r.direction]={to=r.to,threshold=threshold,latent_heat=latent}
        end
    end
    -- V37's controlled fragment replacement can carry sensible and latent
    -- energy only when the source and granular destination profiles agree.
    -- Do not publish mismatched declarations or silently lose that invariant.
    local s,p=profiles[prefix.."solid"],profiles[prefix.."powder"]
    if not s or not p or s.temperature~=p.temperature
        or s.conductivity~=p.conductivity or s.heat_capacity~=p.heat_capacity
        or s.reservoir~=p.reservoir then
        return nil,"incompatible crystal and powder thermal profiles"
    end
    for _,direction in ipairs({"heating","cooling"}) do
        local a=s.transitions and s.transitions[direction]
        local b=p.transitions and p.transitions[direction]
        if (a==nil)~=(b==nil) or (a and
            (a.to~=b.to or a.threshold~=b.threshold or a.latent_heat~=b.latent_heat)) then
            return nil,"incompatible crystal and powder phase rules"
        end
    end
    -- The provider tracks native material identity through motion, save and
    -- conversion. Each charge endpoint follows the same directional graph;
    -- no thermal rule can recharge, discharge or change charge level.
    for _,form in ipairs(definition.variants()) do
        if form.charge~="natural" then
            local src=profiles[form.base_name]
            if not src then return nil,"unknown base charge profile" end
            local p={}
            for k,v in pairs(src) do if k~="transitions" then p[k]=v end end
            if src.transitions then
                p.transitions={}
                for direction,t in pairs(src.transitions) do
                    local dest=definition.material_for(t.to,form.charge)
                    if not dest then return nil,"unknown charge destination" end
                    p.transitions[direction]={to=dest,threshold=t.threshold,latent_heat=t.latent_heat}
                end
            end
            profiles[form.name]=p
        end
    end
    return profiles
end
return M
