dofile_once("mods/spellcraft/api/hestiagores.lua")
dofile_once("mods/spellcraft/extensions/hestiagores/modes.lua")
table.insert(actions, {
    id = "ENGINE_LAB_CONTROL",
    name = "SpellCraft - Control",
    description = "Experimental control spell",
    sprite = "data/ui_gfx/gun_actions/light_bullet.png",
    type = ACTION_TYPE_HESTIAGORES,
    spawn_level = "0",
    spawn_probability = "0",
    price = 0,
    mana = 0,
    action = function()
        add_projectile("data/entities/projectiles/deck/light_bullet.xml")
    end,
})


for _, spec in ipairs({
    {"FUSE", "Mecha inmóvil", "La chispa o bola de fuego queda suspendida hasta el impacto o el fin de su vida.", "fuse"},
    {"DROP", "Caída", "La chispa o bola de fuego cae desde el punto de emisión.", "drop"},
}) do
    assert(Hestiagores.declare_card({
        id = "ENGINE_LAB_" .. spec[1], name = spec[2], description = spec[3],
        sprite = "data/ui_gfx/gun_actions/" .. (spec[1] == "FUSE" and "mine" or "gravity") .. ".png",
        spawn_level = "0", spawn_probability = "0", price = 0, mana = 0,
    }, "engine_lab." .. spec[4]))
end
