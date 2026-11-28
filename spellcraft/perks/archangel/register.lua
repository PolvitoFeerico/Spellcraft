-- Appended only when EXT-002 is installed on a compatible executable.
local id = "SPELLCRAFT_ARCHANGEL"
for _,perk in ipairs(perk_list) do
    if perk.id == id then return end
end
perk_list[#perk_list+1] = {
    id = id,
    ui_name = "Arcángel",
    ui_description = "El primer impacto sagrado te carga; el siguiente te cura un 16 % del daño sagrado causado.",
    ui_icon = "mods/spellcraft/perks/archangel/perk_ui.png",
    perk_icon = "mods/spellcraft/perks/archangel/perk_world.png",
    stackable = false,
    usable_by_enemies = false,
    func = function(entity_perk_item, entity_who_picked)
        local archangel = dofile("mods/spellcraft/perks/archangel/controller.lua")
        archangel.attach(entity_who_picked)
    end,
}
