-- Verify that init never grants Pluma angelical or Apoteosis directly.
local root=arg[1] or 'spellcraft'
local raw=dofile
local native_calls,reports,wraps=0,0,0
function dofile(p)
    if p:match('/auto_generator.lua$') then return {generate=function() return {generated=0} end} end
    if p:match('/generation_rules.lua$') then return {configure=function() end} end
    if p:match('/native_category.lua$') then
        local function install() native_calls=native_calls+1;return true end
        return {install_label=install,install_graphics=install}
    end
    if p:match('/laboratory/player.lua$') then return {report_generation=function(s) assert(s.generated==0);reports=reports+1 end,wrap_spawn=function() wraps=wraps+1 end} end
    if p:match('/laboratory/damage_probe.lua
end
function dofile_once(p) assert(p:match('/categories.lua$'));EngineLabCategories={get=function(id) assert(id==8);return {key='$inventory_actiontype_hestiagores',label='Hestiagores'} end} end
function ModTextFileGetContent() return 'inventory_actiontype_passive,'..string.rep('Passive,',12)..'Passive\n' end
function ModTextFileSetContent() end
local appends={}
function ModLuaFileAppend(target,source) appends[target]=appends[target] or {};table.insert(appends[target],source) end
function GameTextGet() return 'Hestiagores' end
function GamePrint(s) error(s) end
function CreateItemActionEntity(id) error('unexpected initial grant: '..id) end
function perk_spawn(x,y,id) error('unexpected initial perk: '..id) end
raw(root..'/init.lua');OnModPostInit();OnPlayerSpawned(1);OnPlayerSpawned(1)
assert(native_calls==4 and reports==2 and wraps==1)
assert(appends['data/scripts/perks/perk_list.lua'][1]=='mods/spellcraft/perks/perk_list.lua')
print('PASS no automatic feather or Apotheosis grant on player spawn or resume; native perk catalog appended')
) then return {start=function() end,update=function() end,stop=function() end} end
    error('unexpected dofile '..p)
end
function dofile_once(p) assert(p:match('/categories.lua$'));EngineLabCategories={get=function(id) assert(id==8);return {key='$inventory_actiontype_hestiagores',label='Hestiagores'} end} end
function ModTextFileGetContent() return 'inventory_actiontype_passive,'..string.rep('Passive,',12)..'Passive\n' end
function ModTextFileSetContent() end
local appends={}
function ModLuaFileAppend(target,source) appends[target]=appends[target] or {};table.insert(appends[target],source) end
function GameTextGet() return 'Hestiagores' end
function GamePrint(s) error(s) end
function CreateItemActionEntity(id) error('unexpected initial grant: '..id) end
function perk_spawn(x,y,id) error('unexpected initial perk: '..id) end
raw(root..'/init.lua');OnModPostInit();OnPlayerSpawned(1);OnPlayerSpawned(1)
assert(native_calls==4 and reports==2 and wraps==1)
assert(appends['data/scripts/perks/perk_list.lua'][1]=='mods/spellcraft/perks/perk_list.lua')
print('PASS no automatic feather or Apotheosis grant on player spawn or resume; native perk catalog appended')
