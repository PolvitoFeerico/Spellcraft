-- Stage 003: directional graph from the five technical sheets.
-- Physical references are kept separate from the experimental per-cell scale.
local M={}
local prefix="spellcraft_azerite_"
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
    {from="solid",to="gas",trigger="sublimation",blocked="pressure_curve_and_trigger"},
    {from="powder",to="gas",trigger="sublimation",blocked="pressure_curve_and_trigger"},
    {from="solid",to="powder",trigger="pulverization",mechanical=true,implementation="native_break_destination",provisional=true},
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
M.reference_cell_mass_kg=1e-6
function M.profiles(definition,cell_mass_kg)
    if type(cell_mass_kg)~="number" or cell_mass_kg~=cell_mass_kg
        or cell_mass_kg<=0 or cell_mass_kg==math.huge then
        return nil,"invalid reference cell mass"
    end
    local profiles={}
    for _,form in ipairs(definition.list()) do
        local capacity=form.heat_capacity_j_kg_k*cell_mass_kg
        if capacity<=0 or capacity==math.huge then return nil,"invalid heat capacity" end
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
        if not r.blocked and r.direction then
            local p=profiles[r.from]
            if not p or not profiles[r.to] then return nil,"unknown Azerite route" end
            p.transitions=p.transitions or {}
            if p.transitions[r.direction] then return nil,"duplicate Azerite direction" end
            local latent=r.latent_j_kg*cell_mass_kg
            if latent==math.huge or latent<=0 then return nil,"invalid latent heat" end
            p.transitions[r.direction]={to=r.to,threshold=r.threshold_c,latent_heat=latent}
        end
    end
    return profiles
end
return M
