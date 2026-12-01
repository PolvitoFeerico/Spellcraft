-- Declarative material data, not engine cases. Other mods may append here
-- before world initialization and call SpellCraftRegisterThermalMaterial.
-- Optional vanilla overrides are skipped when the named material is absent.
local register=SpellCraftRegisterThermalMaterial
register("ice_glass",{
    temperature=-10,conductivity=2.2,heat_capacity=0.0021,
    transitions={heating={to="water",threshold=0,latent_heat=0.334}},
},true)
register("rock_box2d",{
    conductivity=2.5,heat_capacity=0.001,
    transitions={heating={to="lava",threshold=1100,latent_heat=0.4}},
},true)
-- Generic cooling rules; inverse transitions use the same latent heat.
register("water",{
    conductivity=0.6,heat_capacity=0.00418,
    transitions={cooling={to="ice_glass",threshold=0,latent_heat=0.334}},
},true)
register("lava",{
    temperature=1400,conductivity=1.5,heat_capacity=0.0012,reservoir=false,
    transitions={cooling={to="rock_box2d",threshold=1100,latent_heat=0.4}},
},true)
-- Lava has finite capacity so conservative contacts can cool it.
-- No artificial transition destination is assigned to unconfigured matter.
-- V39: a mod can declare phase="plasma" on its separately registered liquid
-- material, with explicit temperature, conductivity and heat_capacity.
-- Gas -> plasma and plasma -> solid are normal declarative rules, with no
-- implicit inverse or automatic conversion of fire. No example material
-- is registered here: content supplies its own identities and thresholds.
