-- Temporary card for native payload verification. Not a production mode yet.
local carrier = "mods/spellcraft/extensions/hestiagores/angelic_feather/carrier.xml"
table.insert(actions, {
    id = "SPELLCRAFT_ANGELIC_FEATHER",
    name = "Pluma angelical",
    description = "Coloca una pluma que libera el hechizo siguiente al contacto y otorga un 40% de velocidad durante 5 segundos. Máximo 3 plumas.",
    type = ACTION_TYPE_HESTIAGORES,
    sprite = "mods/spellcraft/extensions/hestiagores/angelic_feather/icon.png",
    related_projectiles = {carrier},
    spawn_level = "0",
    spawn_probability = "0",
    price = 0,
    mana = 0,
    action = function()
        add_projectile_trigger_death(carrier, 1)
    end,
})
