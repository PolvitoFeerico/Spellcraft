table.insert(actions, {
    id = "ENGINE_LAB_CONTROL",
    name = "Engine Lab - Control",
    description = "Experimental control spell",
    sprite = "data/ui_gfx/gun_actions/light_bullet.png",
    type = 8,
    spawn_level = "0",
    spawn_probability = "0",
    price = 0,
    mana = 0,
    action = function()
        add_projectile("data/entities/projectiles/deck/light_bullet.xml")
    end,
})

