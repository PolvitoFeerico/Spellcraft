-- Small, read-only HUD under the native wand hotbar.
local H={}
local C=dofile("mods/spellcraft/mechanics/checkpoint.lua")
local gui
function H.draw()
    gui=gui or GuiCreate()
    GuiStartFrame(gui)
    local players=EntityGetWithTag("player_unit") or {}
    if #players==0 and #(EntityGetWithTag("polymorphed_player") or {})==0 then return end
    local lives=C.remaining()
    if lives then
        GuiColorSetForNextWidget(gui,1,0.85,0.55,1)
        GuiText(gui,7,32,"Vidas: "..lives.."/5")
    else
        GuiColorSetForNextWidget(gui,0.8,0.8,0.8,1)
        GuiText(gui,7,32,"Vidas: sin límite (inicio)")
    end
end
return H
