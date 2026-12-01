-- Stage 001/002: declarative identity. SI references are not native cell units.
-- Thermal phase rules are supplied by a separate declaration to EXT-003.
local M={}
local common={
    element="azerite", symbol="Az", magical_atomic_number=80,
    natural_phase="solid",
    primordial_energy_natural_j_kg=1e15,
    primordial_energy_capacity_j_kg=1e16,
    primordial_transfer_max_w_kg=1e12,
    primordial_self_discharge_w_kg=1,
    primordial_radiant_power_w_kg=1,
    primordial_amplification_max=10,
}
-- The granular form changes packing and fire sensitivity, not the
-- composition or the intrinsic properties of the crystal particles.
local crystal={
    density_kg_m3=4200,heat_capacity_j_kg_k=1800,
    thermal_conductivity_w_m_k=0.8,electrical_conductivity_s_m=1e-14,
}
local function crystalline(form)
    for k,v in pairs(crystal) do form[k]=v end
    return form
end
local forms={
    crystalline{name="spellcraft_azerite_solid",phase="solid",carrier="solid",flammable=false},
    {name="spellcraft_azerite_liquid",phase="liquid",carrier="liquid",
        density_kg_m3=3900,heat_capacity_j_kg_k=2100,thermal_conductivity_w_m_k=1.2,
        electrical_conductivity_s_m=1e-12,viscosity_pa_s=0.035,
        surface_tension_n_m=0.35,kinematic_viscosity_m2_s=8.97e-6,
        bulk_modulus_pa=8e9,volumetric_expansion_per_k=1e-4,
        miscible_with_conventional_liquids=false,reference_temperature_c=20,flammable=false},
    {name="spellcraft_azerite_gas",phase="gas",carrier="gas",
        density_kg_m3=0.237,heat_capacity_j_kg_k=104,heat_capacity_cv_j_kg_k=62.4,
        thermal_conductivity_w_m_k=0.008,viscosity_pa_s=5e-5,
        kinematic_viscosity_m2_s=2.11e-4,molar_mass_kg_mol=0.200,
        specific_gas_constant_j_kg_k=41.57,heat_capacity_ratio=1.67,surface_tension_n_m=0,
        reference_temperature_c=10000,reference_pressure_pa=101325,flammable=false},
    {name="spellcraft_azerite_plasma",phase="plasma",carrier="liquid",
        density_kg_m3=1800,heat_capacity_j_kg_k=1500,thermal_conductivity_w_m_k=25,
        electrical_conductivity_s_m=2e4,viscosity_pa_s=0.12,
        surface_tension_n_m=0.80,kinematic_viscosity_m2_s=6.67e-5,
        primordial_self_confined=true,confinement_requires_primordial_reserve=false,
        reference_temperature_c=10000,flammable=false},
    crystalline{name="spellcraft_azerite_powder",phase="solid",form="powder",carrier="powder",
        bulk_density_kg_m3=2520,porosity=0.40,primordial_fire_reaction=true},
}
-- Charge is not a new phase. Keep the original five material IDs as
-- natural-charge forms; internal variants encode exact endpoint states.
local by_name={}
local variants={}
for _,form in ipairs(forms) do
    form.base_name=form.name
    form.charge="natural"
    form.primordial_initial_j_kg=common.primordial_energy_natural_j_kg
    by_name[form.name]=form
    variants[#variants+1]=form
end
for _,charge in ipairs({"depleted","saturated"}) do
    for _,base in ipairs(forms) do
        local form={}
        for k,v in pairs(base) do form[k]=v end
        form.name=base.name.."_"..charge
        form.charge=charge
        if charge=="depleted" and form.form=="powder" then form.primordial_fire_reaction=false end
        form.primordial_initial_j_kg=charge=="depleted" and 0 or common.primordial_energy_capacity_j_kg
        by_name[form.name]=form
        variants[#variants+1]=form
    end
end

function M.material_for(name,charge)
    local form=by_name[name]
    if not form or (charge~="natural" and charge~="depleted" and charge~="saturated") then return nil end
    return charge=="natural" and form.base_name or form.base_name.."_"..charge
end

-- Each caller receives a copy; changes cannot mutate the common definition.
function M.describe(name)
    local form=by_name[name]
    if not form then return nil end
    local out={}
    for k,v in pairs(common) do out[k]=v end
    for k,v in pairs(form) do out[k]=v end
    return out
end

function M.list()
    local out={}
    for i,form in ipairs(forms) do out[i]=M.describe(form.name) end
    return out
end

-- The original list retains exactly five phase/form descriptors.
function M.variants()
    local out={}
    for i,form in ipairs(variants) do out[i]=M.describe(form.name) end
    return out
end

-- Native UI keys are shared across languages until localized translations exist.
local labels={
    {"mat_spellcraft_azerite_solid","Azerita sólida"},
    {"mat_spellcraft_azerite_liquid","Azerita líquida"},
    {"mat_spellcraft_azerite_gas","Azerita gaseosa"},
    {"mat_spellcraft_azerite_plasma","Azerita plasmática"},
    {"mat_spellcraft_azerite_powder","Pólvora de Azerita"},
}
local base_label_count=#labels
for _,charge in ipairs({"depleted","saturated"}) do
    local suffix=charge=="depleted" and " (agotada)" or " (saturada)"
    for i=1,base_label_count do
        labels[#labels+1]={labels[i][1].."_"..charge,labels[i][2]..suffix}
    end
end
function M.register()
    local path="data/translations/common.csv"
    local csv=ModTextFileGetContent(path)
    local reference=csv and csv:match("inventory_actiontype_passive,[^\r\n]+")
    if reference then
        local _,columns=reference:gsub(",","")
        local rows={}
        for _,entry in ipairs(labels) do
            if not ("\n"..csv):find("\n"..entry[1]..",",1,true) then
                rows[#rows+1]=entry[1]..string.rep(","..entry[2],columns)
            end
        end
        if #rows>0 then
            ModTextFileSetContent(path,csv:gsub("[\r\n]+$","").."\n"..table.concat(rows,"\n").."\n")
        end
    end
    ModMaterialsFileAdd("mods/spellcraft/materials/azerite/materials.xml")
    ModLuaFileAppend("mods/spellcraft/extensions/thermodynamics/material_definitions.lua",
        "mods/spellcraft/materials/azerite/thermal_materials.lua")
end
return M
