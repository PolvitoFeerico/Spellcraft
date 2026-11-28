local generator = dofile("mods/spellcraft/extensions/hestiagores/auto_generator.lua")
local generation_rules = dofile("mods/spellcraft/extensions/hestiagores/generation_rules.lua")
generation_rules.configure(generator)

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

ModLuaFileAppend("data/scripts/gun/gun.lua", "mods/spellcraft/perks/apotheosis/install_gun.lua")
ModLuaFileAppend("data/scripts/perks/perk_list.lua", "mods/spellcraft/perks/perk_list.lua")

local native = dofile("mods/spellcraft/core/native_category.lua")
local lab = dofile("mods/spellcraft/laboratory/player.lua")

local auto_summary
function OnModPostInit()
    local ok, result = pcall(function()
        return generator.generate()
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

    lab.report_generation(auto_summary)
end

lab.wrap_spawn()


-- Temporary EXT-002 laboratory test; no separate mod or save-file extraction.
local damage_probe = dofile("mods/spellcraft/laboratory/damage_probe.lua")
local previous_probe_spawn = OnPlayerSpawned
function OnPlayerSpawned(player)
    previous_probe_spawn(player)
    local ok, err = pcall(damage_probe.start, player)
    if not ok then GamePrint("SC probe: "..tostring(err)); damage_probe.stop() end
end
local previous_probe_update = OnWorldPostUpdate
function OnWorldPostUpdate()
    if previous_probe_update then previous_probe_update() end
    local ok, err = pcall(damage_probe.update)
    if not ok then damage_probe.stop(); GamePrint("SC probe: "..tostring(err)) end
end
