-- Temporary card for native payload verification. Not a production mode yet.
local carrier = "mods/spellcraft/extensions/hestiagores/angelic_feather/carrier.xml"
table.insert(actions, {
    id = "SPELLCRAFT_ANGELIC_FEATHER",
    name = "Pluma angelical (prueba)",
    description = "Coloca un portador que libera el hechizo siguiente al contacto.",
    type = ACTION_TYPE_HESTIAGORES,
    sprite = "data/ui_gfx/gun_actions/light_bullet.png",
    related_projectiles = {carrier},
    spawn_level = "0",
    spawn_probability = "0",
    price = 0,
    mana = 0,
    action = function()
        add_projectile_trigger_death(carrier, 1)
    end,
})
