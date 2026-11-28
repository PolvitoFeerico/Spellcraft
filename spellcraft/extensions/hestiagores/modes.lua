local api = Hestiagores
for _, spec in ipairs({ {"fuse", 20}, {"drop", 10} }) do
    local name, priority = unpack(spec)
    local mode = "engine_lab." .. name
    assert(api.register_mode(mode, priority))
    local spark = "data/entities/projectiles/deck/light_bullet.xml"
    local spark_variants = {[spark] = "mods/spellcraft/extensions/hestiagores/" .. name .. "_light_bullet.xml"}
    for _, card in ipairs({"LIGHT_BULLET", "LIGHT_BULLET_TRIGGER", "LIGHT_BULLET_TIMER"}) do
        assert(api.register_adapter(mode, card, spark_variants))
    end
    local blue = "data/entities/projectiles/deck/light_bullet_blue.xml"
    assert(api.register_adapter(mode, "LIGHT_BULLET_TRIGGER_2", {
        [blue] = "mods/spellcraft/extensions/hestiagores/" .. name .. "_light_bullet_blue.xml",
    }))
    local fireball = "data/entities/projectiles/deck/fireball.xml"
    assert(api.register_adapter(mode, "FIREBALL", {
        [fireball] = "mods/spellcraft/extensions/hestiagores/" .. name .. "_fireball.xml",
    }))
end


-- EXT001_GENERATOR_TEST
for _, name in ipairs({"fuse", "drop"}) do
    local ok, err = Hestiagores.register_adapter(
        "engine_lab." .. name,
        "BULLET",
        {
            ["data/entities/projectiles/deck/bullet.xml"] =
                "mods/spellcraft/extensions/hestiagores/generated_"
                .. name .. "_bullet.xml"
        }
    )

    if not ok then
        print("[Hestiagores Generator] " .. tostring(err))
    end
end