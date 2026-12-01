-- Loaded only inside EXT-003's synchronous material declaration callback.
-- Do not install a second provider, register mid-world or bypass its scheduler.
local definition=dofile("mods/spellcraft/materials/azerite/definition.lua")
local graph=dofile("mods/spellcraft/materials/azerite/transitions.lua")
local environment=dofile("mods/spellcraft/materials/azerite/environment.lua")
local profiles,why=graph.profiles(definition,environment.reference_cell_mass_kg,environment.reference_pressure_pa)
if not profiles then
    print("[SpellCraft Azerite] phase declarations unavailable: "..tostring(why))
    return
end

-- Match the existing catalogue's class ordering. Decline the whole family
-- if any carrier is absent/misclassified, rather than disabling EXT-003.
local classes={
    {"solid",CellFactory_GetAllSolids},
    {"powder",CellFactory_GetAllSands},
    {"fire",CellFactory_GetAllFires},
    {"gas",CellFactory_GetAllGases},
    {"liquid",CellFactory_GetAllLiquids},
}
local found={}
for _,entry in ipairs(classes) do
    if type(entry[2])~="function" then return end
    local ok,names=pcall(entry[2],true,false)
    if not ok or type(names)~="table" then return end
    for _,name in ipairs(names) do
        if profiles[name] and not found[name] then found[name]=entry[1] end
    end
end
for _,form in ipairs(definition.variants()) do
    if found[form.name]~=form.carrier then
        print("[SpellCraft Azerite] incompatible carrier: "..form.name)
        return
    end
end
for _,form in ipairs(definition.variants()) do
    SpellCraftRegisterThermalMaterial(form.name,profiles[form.name],true)
end
