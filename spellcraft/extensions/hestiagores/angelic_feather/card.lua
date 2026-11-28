-- Contact delivery participates in the same priority resolver as XML modalities.
local carrier = "mods/spellcraft/extensions/hestiagores/angelic_feather/carrier.xml"
local mode = "spellcraft.angelic_feather"
assert(Hestiagores.register_deferred_mode(mode, 30, carrier))
assert(Hestiagores.declare_card({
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
}, mode))
