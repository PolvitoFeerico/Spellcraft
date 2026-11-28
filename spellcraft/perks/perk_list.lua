-- Appended to the original perk catalog; never replace vanilla perks.
local id = "SPELLCRAFT_APOTHEOSIS"
for _, perk in ipairs(perk_list) do
    if perk.id == id then return end
end
perk_list[#perk_list+1] = {
    id = id,
    ui_name = "Apoteosis",
    ui_description = "Con 30% de vida o menos, obtienes inmunidad durante 20 segundos. Reutilizacion: 60 segundos tras finalizar.",
    ui_icon = "data/ui_gfx/perk_icons/electricity.png",
    perk_icon = "data/items_gfx/perks/electricity.png",
    stackable = false,
    usable_by_enemies = false,
    func = function(entity_perk_item, entity_who_picked)
        local apotheosis = dofile("mods/spellcraft/perks/apotheosis/state.lua")
        apotheosis.attach(entity_who_picked)
    end,
}
