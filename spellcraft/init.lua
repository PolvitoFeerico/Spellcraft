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


-- EXT-002: production-only native damage provider and its first consumer.
-- An unsupported or conflicting executable leaves existing content untouched.
local death_screen=dofile("mods/spellcraft/mechanics/death_screen.lua")
local damage_provider
local flush_damage
local installed, result = pcall(function()
    return dofile("mods/spellcraft/extensions/damage/native.lua").install()
end)
if installed then damage_provider=result end
if damage_provider then
    ModLuaFileAppend("data/scripts/perks/perk_list.lua", "mods/spellcraft/perks/archangel/register.lua")
    local archangel=dofile("mods/spellcraft/perks/archangel/controller.lua")
    local sessions={}
    function OnWorldInitialized()
        damage_provider.reset()
        sessions={}
        death_screen.reset_events()
    end
    flush_damage=function()
        local events=damage_provider.poll()
        if not events then return end
        for _,event in ipairs(events) do
            -- Attribution is observational; a failure must not interrupt Arcángel.
            pcall(death_screen.observe,event)
            local player=event.attacker
            if event.holy_amount>0 and player>0 and EntityGetIsAlive(player)
                and EntityHasTag(player,"player_unit") and not EntityHasTag(player,"spellcraft_spirit") then
                if not sessions[player] then sessions[player]=archangel.new_session(player) end
                sessions[player](event)
            end
        end
    end
    function OnWorldPostUpdate() flush_damage() end
end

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

-- Respawn and spiritual recovery. Compose existing callbacks.
dofile("mods/spellcraft/mechanics/spirit/filter.lua")
ModMaterialsFileAdd("mods/spellcraft/mechanics/checkpoint/materials.xml")
-- Azerita, etapa 001: registro independiente de EXT-003.
dofile("mods/spellcraft/materials/azerite/definition.lua").register()
-- Stage 006: independent persistent primordial reserve API for consumers.
SpellCraftPrimordial=dofile("mods/spellcraft/api/primordial.lua")
local azerite_biology=dofile("mods/spellcraft/api/azerite_biology.lua")
local last_azerite_biology_scan=-120
ModLuaFileAppend("data/scripts/biomes/temple_altar.lua","mods/spellcraft/mechanics/checkpoint/temple_append.lua")
local respawn = dofile("mods/spellcraft/mechanics/respawn.lua")
respawn.configure(death_screen,flush_damage)
local checkpoint = dofile("mods/spellcraft/mechanics/checkpoint.lua")
local lives_hud = dofile("mods/spellcraft/mechanics/checkpoint/hud.lua")
local spirit_hud = dofile("mods/spellcraft/mechanics/spirit.lua")
local last_statue_scan = -60
local previous_respawn_spawn = OnPlayerSpawned
function OnPlayerSpawned(player)
    respawn.update_player(player)
    if previous_respawn_spawn then previous_respawn_spawn(player) end
    azerite_biology.attach(player)
end
local previous_respawn_pre = OnWorldPreUpdate
function OnWorldPreUpdate()
    respawn.update()
    if previous_respawn_pre then previous_respawn_pre() end
end
local previous_respawn_post = OnWorldPostUpdate
function OnWorldPostUpdate()
    if previous_respawn_post then previous_respawn_post() end
    respawn.update()
    local frame=GameGetFrameNum()
    if frame<last_azerite_biology_scan or frame-last_azerite_biology_scan>=120 then
        last_azerite_biology_scan=frame
        azerite_biology.scan()
    end
    if frame<last_statue_scan or frame-last_statue_scan>=60 then
        checkpoint.ensure_existing()
        last_statue_scan=frame
    end
    local modal=death_screen.is_open()
    lives_hud.draw(modal)
    spirit_hud.draw(modal)
    death_screen.draw(respawn.surrender)
end


-- EXT-003: native thermal storage; no default heat sources or material changes.
-- A conflicting or unsupported executable leaves existing mechanics intact.
-- Public API is published only after a complete successful world initialization.
SpellCraftThermodynamics=nil
local thermal_bridge_module
do
    local ok,module=pcall(dofile,"mods/spellcraft/extensions/thermodynamics/bridge.lua")
    if ok then thermal_bridge_module=module end
end
-- Invalidate a saved readiness marker even if native installation fails.
local previous_thermal_bridge_world=OnWorldInitialized
function OnWorldInitialized()
    if thermal_bridge_module then pcall(thermal_bridge_module.disable) end
    if previous_thermal_bridge_world then previous_thermal_bridge_world() end
end
local thermal_ok,thermal_provider,thermal_reason=pcall(function()
    return dofile("mods/spellcraft/extensions/thermodynamics/native.lua").install()
end)
if not thermal_ok or not thermal_provider then
    print("[SpellCraft EXT-003] V44 installation: "..tostring(thermal_ok and thermal_reason or thermal_provider))
end
if thermal_ok and thermal_provider then
    local thermal_scheduler,thermal_bridge,last_thermal_frame
    local thermal_prepared=false
    local function start_thermal_bridge()
        if not thermal_bridge_module or not thermal_scheduler then return end
        local ok,owner=pcall(thermal_bridge_module.start,thermal_scheduler.api)
        if ok then thermal_bridge=owner end
    end
    local function stop_thermal_bridge()
        if thermal_bridge then pcall(thermal_bridge.stop); thermal_bridge=nil end
        if thermal_bridge_module then pcall(thermal_bridge_module.disable) end
    end
    local function retire_thermal_session()
        SpellCraftThermodynamics=nil
        stop_thermal_bridge()
        last_thermal_frame=nil
        local old=thermal_scheduler
        thermal_scheduler=nil
        thermal_prepared=false
        if old then pcall(old.stop) end
        -- A successful pcall is not a successful native reset.
        -- The native admission gate retires catalogue/staging and records.
        local ok,accepted,why=pcall(thermal_provider.reset)
        if not ok or accepted~=true then
            print("[SpellCraft EXT-003] session reset rejected: "..tostring(ok and why or accepted))
            return false
        end
        return true
    end
    local function suspend_thermal_session(reason)
        SpellCraftThermodynamics=nil
        stop_thermal_bridge()
        if thermal_scheduler then pcall(thermal_scheduler.suspend) end
        thermal_prepared=false
        thermal_scheduler=nil
        last_thermal_frame=nil
        -- Keep the native state; the last operation may have been applied.
        -- Only a later confirmed world initialization can request reset.
        print("[SpellCraft EXT-003] session suspended: "..tostring(reason))
    end
    local function start_thermal_session(prepare_only)
        local ok,controller=pcall(function()
            local config=dofile("mods/spellcraft/extensions/thermodynamics/configuration.lua")
            local module=dofile("mods/spellcraft/extensions/thermodynamics/scheduler.lua")
            local instance,err=module.new(thermal_provider,config)
            if not instance then error(err or "invalid thermal configuration") end
            local started,reason=instance.start()
            if not started then error(reason or "thermal initialization rejected") end
            -- Persistence must be ready before native chunk reconstruction.
            -- A failure disables only persistence, not ordinary thermodynamics.
            local persisted,why=pcall(function()
                local codec,err=instance.persistence_codec()
                if not codec then error(err) end
                local blob,err=codec.native_catalog(thermal_provider)
                if not blob then error(err) end
                local accepted,err=thermal_provider.configure_persistence(blob)
                if not accepted then error(err) end
            end)
            if not persisted then
                thermal_provider.disable_persistence()
                print("[SpellCraft EXT-003] persistence unavailable: "..tostring(why))
            end
            return instance
        end)
        if ok and controller then
            thermal_scheduler=controller
            if prepare_only then
                thermal_prepared=true
            else
                SpellCraftThermodynamics=controller.api
                start_thermal_bridge()
            end
            return true
        else
            -- Discard any partially registered defaults during initialization.
            print("[SpellCraft EXT-003] thermal initialization: "..tostring(controller))
            local reset_ok,reset_accepted=pcall(thermal_provider.reset)
            if not reset_ok or reset_accepted~=true then
                print("[SpellCraft EXT-003] incomplete initialization retained; native reset rejected")
            end
        end
    end
    local previous_thermal_post_init=OnModPostInit
    function OnModPostInit()
        if previous_thermal_post_init then previous_thermal_post_init() end
        if retire_thermal_session() then start_thermal_session(true) end
    end
    local previous_thermal_world=OnWorldInitialized
    function OnWorldInitialized()
        local prepared=thermal_prepared and thermal_scheduler
        thermal_prepared=false
        local retired=prepared or retire_thermal_session()
        if previous_thermal_world then previous_thermal_world() end
        if prepared then
            SpellCraftThermodynamics=prepared.api
            start_thermal_bridge()
        elseif retired then start_thermal_session() end
    end
    local previous_thermal_post=OnWorldPostUpdate
    function OnWorldPostUpdate()
        if previous_thermal_post then previous_thermal_post() end
        if thermal_scheduler and not thermal_prepared then
            local at=GameGetFrameNum()
            if last_thermal_frame and at<last_thermal_frame then
                -- A backwards frame counter is not a proven world boundary.
                suspend_thermal_session("frame discontinuity")
                return
            end
            local ok,why=pcall(thermal_scheduler.update,at)
            if not ok then
                suspend_thermal_session(why)
                return
            end
            if not thermal_scheduler.api.available() then
                suspend_thermal_session("native operation unconfirmed")
                return
            end
            last_thermal_frame=at
            if thermal_bridge then
                local ok,alive=pcall(thermal_bridge.update,at)
                if not ok or not alive then stop_thermal_bridge() end
            end
        end
    end
end
