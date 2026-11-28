-- Appended to the original perk catalog; never replace vanilla perks.
local id = "SPELLCRAFT_APOTHEOSIS"
for _, perk in ipairs(perk_list) do
    if perk.id == id then return end
end
perk_list[#perk_list+1] = {
    id = id,
    ui_name = "Apoteosis",
    ui_description = "una transformación sacra que otorga un momento de seguridad. rézale a tu dios",
    ui_icon = "mods/spellcraft/perks/apotheosis/perk_ui.png",
    perk_icon = "mods/spellcraft/perks/apotheosis/perk_world.png",
    stackable = false,
    usable_by_enemies = false,
    func = function(entity_perk_item, entity_who_picked)
        local apotheosis = dofile("mods/spellcraft/perks/apotheosis/state.lua")
        apotheosis.attach(entity_who_picked)
    end,
}
