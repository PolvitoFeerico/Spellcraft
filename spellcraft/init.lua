-- EXT001_GENERATOR_TEST
for _, spec in ipairs({
    {"fuse", 0},
    {"drop", 850}
}) do
    local path = "mods/spellcraft/extensions/hestiagores/generated_"
        .. spec[1] .. "_bullet.xml"

    local content = string.format([[
<Entity>
    <Base file="data/entities/projectiles/deck/bullet.xml">
        <VelocityComponent gravity_y="%d" />
        <ProjectileComponent speed_min="0"
            speed_max="0" die_on_low_velocity="0" />
    </Base>
</Entity>
]], spec[2])

    ModTextFileSetContent(path, content)
end

dofile_once("mods/spellcraft/core/categories.lua")
local category = EngineLabCategories.get(8)
local translation_path = "data/translations/common.csv"
local translations = ModTextFileGetContent(translation_path)

local reference = translations:match(
    "inventory_actiontype_passive,[^\r\n]+"
)

if reference then
    local _, separators = reference:gsub(",", "")

    local row = category.key:sub(2)
        .. string.rep("," .. category.label, 11)
        .. string.rep(",", separators - 11)

    if not translations:find(
        category.key:sub(2) .. ",", 1, true
    ) then
        ModTextFileSetContent(
            translation_path,
            (translations .. "\n" .. row .. "\n"):gsub("\r", ""):gsub("\n\n+", "\n")
        )
    end
end

ModLuaFileAppend(
    "data/scripts/gun/gun_actions.lua",
    "mods/spellcraft/spells/actions.lua"
)

ModLuaFileAppend("data/scripts/gun/gun_enums.lua", "mods/spellcraft/extensions/hestiagores/export_enum.lua")
ModLuaFileAppend("data/scripts/gun/gun.lua", "mods/spellcraft/extensions/hestiagores/install_gun.lua")

local native = dofile("mods/spellcraft/core/native_category.lua")
local lab = dofile("mods/spellcraft/laboratory/player.lua")

local auto_summary
function OnModPostInit()
    local ok, result = pcall(function()
        return dofile("mods/spellcraft/extensions/hestiagores/auto_generator.lua").generate()
    end)
    if ok then auto_summary = result
    else print("[Hestiagores Auto] " .. tostring(result)) end
end

function OnPlayerSpawned(player)

    local translation = GameTextGet(category.key)

    if translation ~= category.label then
        GamePrint("SpellCraft: TRANSLATION ERROR")
        return
    end

    local called, ok, message = pcall(native.install_label)
    if not called then
        GamePrint("SpellCraft: LUA ERROR")
        print(tostring(ok))
        return
    end
    if not ok then GamePrint("SpellCraft: " .. message); return end

    local graphics_called, graphics_ok, graphics_message = pcall(native.install_graphics)
    if not graphics_called then
        GamePrint("SpellCraft Graphics: LUA ERROR")
        print(tostring(graphics_ok))
        return
    end
    if not graphics_ok then GamePrint("SpellCraft Graphics: " .. graphics_message); return end

    lab.spawn_cards(player, auto_summary)
end

lab.wrap_spawn()
