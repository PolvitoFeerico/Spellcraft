-- Verify that init never grants Pluma angelical directly.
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
    error('unexpected dofile '..p)
end
function dofile_once(p) if p=="data/scripts/perks/perk.lua" then return end; assert(p:match('/categories.lua$'));EngineLabCategories={get=function(id) assert(id==8);return {key='$inventory_actiontype_hestiagores',label='Hestiagores'} end} end
function ModTextFileGetContent() return 'inventory_actiontype_passive,'..string.rep('Passive,',12)..'Passive\n' end
function ModTextFileSetContent() end
function ModLuaFileAppend() end
function GameTextGet() return 'Hestiagores' end
function GamePrint(s) error(s) end
function CreateItemActionEntity(id) error('unexpected initial grant: '..id) end
local probe, flag = 0, false
function GameHasFlagRun(f) assert(f=="spellcraft_apotheosis_probe_spawned"); return flag end
function GameAddFlagRun(f) assert(f=="spellcraft_apotheosis_probe_spawned"); flag=true end
function EntityGetTransform() return 10,20 end
function perk_spawn(x,y,id) assert(x==40 and y==20 and id=="SPELLCRAFT_APOTHEOSIS");probe=probe+1;return 123 end
raw(root..'/init.lua');OnModPostInit();OnPlayerSpawned(1);OnPlayerSpawned(1)
assert(native_calls==4 and reports==2 and wraps==1 and probe==1 and flag)
print('PASS no automatic feather grant on player spawn or resume')
