local checkpoint=dofile_once("mods/spellcraft/mechanics/checkpoint.lua")
function interacting(entity_who_interacted,entity_interacted,interactable_name)
    if interactable_name=="spellcraft_checkpoint" then
        checkpoint.activate(entity_who_interacted,entity_interacted)
    end
end
