-- Add the statue at the native Holy Mountain heart/refresh spawn point.
local previous_spawn_hp=spawn_hp
if type(previous_spawn_hp)=="function" then
    function spawn_hp(x,y)
        previous_spawn_hp(x,y)
        local checkpoint=dofile_once("mods/spellcraft/mechanics/checkpoint.lua")
        checkpoint.spawn(x,y)
    end
end
